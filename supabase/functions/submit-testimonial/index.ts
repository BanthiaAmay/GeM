// submit-testimonial: stores a testimonial, then emails it to the Bid2Scale
// inbox through Resend. The testimonial is saved first, so an email failure
// never loses it. The row's `email_status` is claimed atomically before
// sending, and Resend gets an idempotency key, so retries of the same
// submission (same `id`) never produce a second email.
//
// Uses the same Resend account and sender as the bid-alert worker
// (scripts/bid_worker.py). Secrets (supabase secrets set …): RESEND_API_KEY
// and EMAIL_FROM (e.g. "Bid2Scale <alerts@yourdomain.in>"); optional
// TESTIMONIAL_TO (default bid2scale@gmail.com). SUPABASE_URL and
// SUPABASE_SERVICE_ROLE_KEY are provided.
import { createClient } from "npm:@supabase/supabase-js@2";

const TO = Deno.env.get("TESTIMONIAL_TO") || "bid2scale@gmail.com";
const SUBJECT = "New Testimonial Received – Bid2Scale";
const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
const EMAIL = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });

const esc = (s: string) =>
  s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");

type Row = {
  id: string; user_id: string | null; name: string; email: string | null;
  message: string; rating: number | null; language: string; created_at: string;
};

function render(t: Row) {
  const when = new Date(t.created_at);
  const ist = when.toLocaleString("en-IN", { timeZone: "Asia/Kolkata", dateStyle: "medium", timeStyle: "short" });
  const fields: [string, string][] = [
    ["Name", esc(t.name)],
    ["Email", t.email ? esc(t.email) : "Not provided"],
    ["Rating", t.rating ? "★".repeat(t.rating) + "☆".repeat(5 - t.rating) + ` (${t.rating}/5)` : "Not given"],
    ["Submitted", `${esc(ist)} IST (${when.toISOString()})`],
    ["App language", esc(t.language)],
    ["Signed-in user", t.user_id ? esc(t.user_id) : "No"],
    ["Reference", esc(t.id)],
  ];
  const html = `<div style="font-family:Arial,sans-serif;max-width:600px;margin:0 auto;color:#151515">
<h2 style="color:#22654C;margin:0 0 16px">New Testimonial Received</h2>
<blockquote style="margin:0 0 20px;padding:16px;background:#F5F6F4;border-left:4px solid #22654C;white-space:pre-wrap">${esc(t.message)}</blockquote>
<table style="border-collapse:collapse;width:100%;font-size:14px">${fields
    .map(([k, v]) => `<tr><td style="padding:6px 12px 6px 0;color:#5F6873;white-space:nowrap;vertical-align:top">${k}</td><td style="padding:6px 0">${v}</td></tr>`)
    .join("")}</table></div>`;
  const text = `New testimonial\n\n${t.message}\n\n` +
    fields.map(([k, v]) => `${k}: ${v.replace(/&amp;/g, "&").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, '"')}`).join("\n");
  return { html, text };
}

async function sendEmail(t: Row) {
  const key = Deno.env.get("RESEND_API_KEY");
  const from = Deno.env.get("EMAIL_FROM");
  if (!key || !from) throw new Error("RESEND_API_KEY or EMAIL_FROM is not set");
  const { html, text } = render(t);
  const res = await fetch("https://api.resend.com/emails", {
    method: "POST",
    headers: {
      Authorization: `Bearer ${key}`,
      "Content-Type": "application/json",
      "User-Agent": "Bid2Scale-testimonials/1.0",
      "Idempotency-Key": `testimonial-${t.id}`,
    },
    body: JSON.stringify({
      from, to: [TO], subject: SUBJECT, html, text,
      ...(t.email ? { reply_to: t.email } : {}),
    }),
  });
  if (!res.ok) throw new Error(`Resend ${res.status}: ${(await res.text()).slice(0, 300)}`);
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);

  let b: Record<string, unknown>;
  try { b = await req.json(); } catch { return json({ error: "invalid_json" }, 400); }
  const id = String(b.id ?? "");
  const name = String(b.name ?? "").trim();
  const message = String(b.message ?? "").trim();
  const email = String(b.email ?? "").trim() || null;
  const rating = b.rating == null ? null : Number(b.rating);
  const language = String(b.language ?? "en").slice(0, 8);
  if (!UUID.test(id) || !name || name.length > 120 || !message || message.length > 2000 ||
      (email && (email.length > 254 || !EMAIL.test(email))) ||
      (rating !== null && !(Number.isInteger(rating) && rating >= 1 && rating <= 5))) {
    return json({ error: "invalid_input" }, 400);
  }

  const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
    auth: { persistSession: false },
  });

  // Optional: link the testimonial to the signed-in user (anonymous app keys fail this check).
  let userId: string | null = null;
  const token = (req.headers.get("Authorization") ?? "").replace(/^Bearer\s+/i, "");
  if (token) {
    const { data } = await db.auth.getUser(token);
    userId = data?.user?.id ?? null;
  }

  // 1. Store first. A repeated id is ignored, so retries are safe.
  const { error: insertError } = await db.from("testimonials").upsert(
    { id, user_id: userId, name, email, message, rating, language },
    { onConflict: "id", ignoreDuplicates: true },
  );
  if (insertError) {
    console.error("testimonial insert failed", insertError.message);
    return json({ error: "storage_failed" }, 500);
  }

  // 2. Claim the email send. Only one caller can move pending/failed -> sending.
  const { data: claimed } = await db.from("testimonials")
    .update({ email_status: "sending" })
    .eq("id", id).in("email_status", ["pending", "failed"])
    .select("id,user_id,name,email,message,rating,language,created_at");
  if (!claimed?.length) return json({ ok: true, emailed: false });

  // 3. Send. Failure is logged and recorded; the testimonial stays stored.
  try {
    await sendEmail(claimed[0] as Row);
    await db.from("testimonials")
      .update({ email_status: "sent", email_sent_at: new Date().toISOString(), email_error: null })
      .eq("id", id);
    return json({ ok: true, emailed: true });
  } catch (e) {
    const msg = e instanceof Error ? e.message : String(e);
    console.error("testimonial email failed", id, msg);
    await db.from("testimonials")
      .update({ email_status: "failed", email_error: msg.slice(0, 500) })
      .eq("id", id);
    return json({ ok: true, emailed: false });
  }
});
