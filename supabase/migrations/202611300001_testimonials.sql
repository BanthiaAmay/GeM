-- Testimonials submitted from the app. Rows are written only by the
-- submit-testimonial Edge Function (service role), which also sends the
-- notification email. The email outcome is tracked so a failed send never
-- loses the testimonial and a retry never sends a second email.
begin;

create table public.testimonials (
 id uuid primary key,
 user_id uuid references auth.users(id) on delete cascade,
 name text not null check(length(name) between 1 and 120),
 email text check(email is null or length(email) <= 254),
 message text not null check(length(message) between 1 and 2000),
 language text not null default 'en' check(length(language) <= 8),
 created_at timestamptz not null default now(),
 email_status text not null default 'pending' check(email_status in ('pending','sending','sent','failed')),
 email_sent_at timestamptz,
 email_error text check(email_error is null or length(email_error) <= 500)
);

alter table public.testimonials enable row level security;
revoke all on public.testimonials from anon, authenticated;
grant all on public.testimonials to service_role;

commit;
