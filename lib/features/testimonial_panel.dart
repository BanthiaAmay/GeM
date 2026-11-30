import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../core/tokens.dart';
import '../data/app_store.dart';
import 'components.dart';
import 'widgets.dart';

/// Testimonial form. Submission is fully server-side: the app calls the
/// `submit-testimonial` Edge Function, which stores it and emails the team.
class TestimonialPanel extends StatefulWidget {
  final AppStore s;
  const TestimonialPanel(this.s, {super.key});
  @override
  State<TestimonialPanel> createState() => _TestimonialPanelState();
}

class _TestimonialPanelState extends State<TestimonialPanel> {
  final name = TextEditingController(),
      email = TextEditingController(),
      text = TextEditingController();
  // One id per submission: a retry after a network error is idempotent.
  String id = const Uuid().v4();
  bool busy = false;
  String? error, done;

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    text.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    final s = widget.s;
    final mail = email.text.trim();
    if (name.text.trim().isEmpty || text.text.trim().isEmpty) {
      return setState(
        () => error = s.t(
          'Enter your name and your testimonial.',
          'अपना नाम और प्रशंसा संदेश लिखें।',
        ),
      );
    }
    if (mail.isNotEmpty && !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(mail)) {
      return setState(
        () => error = s.t(
          'Enter a valid email address.',
          'सही ईमेल पता लिखें।',
        ),
      );
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await s.submitTestimonial(id, name.text.trim(), mail, text.text.trim());
      if (!mounted) return;
      name.clear();
      email.clear();
      text.clear();
      setState(() {
        id = const Uuid().v4();
        done = s.t(
          'Thank you! Your testimonial has been submitted successfully.',
          'धन्यवाद! आपका प्रशंसा संदेश सफलतापूर्वक भेज दिया गया है।',
        );
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => error = s.t(
            'Testimonial not sent. Please retry when connected.',
            'प्रशंसा संदेश नहीं भेजा गया। कनेक्शन होने पर फिर कोशिश करें।',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            s.t('Share your experience', 'अपना अनुभव साझा करें'),
            style: AppText.h2,
          ),
          const SizedBox(height: AppSpace.sm),
          Text(
            s.t(
              'Tell us how Bid2Scale has helped you. Our team reads every message.',
              'बताएँ कि Bid2Scale ने आपकी कैसे मदद की। हमारी टीम हर संदेश पढ़ती है।',
            ),
            style: AppText.secondary(AppText.body),
          ),
          const SizedBox(height: AppSpace.lg),
          TextField(
            controller: name,
            maxLength: 120,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: s.t('Your name', 'आपका नाम'),
            ),
          ),
          TextField(
            controller: email,
            keyboardType: TextInputType.emailAddress,
            decoration: InputDecoration(
              labelText: s.t('Email (optional)', 'ईमेल (वैकल्पिक)'),
            ),
          ),
          const SizedBox(height: AppSpace.lg),
          TextField(
            controller: text,
            maxLength: 2000,
            maxLines: 5,
            decoration: InputDecoration(
              labelText: s.t('Your testimonial', 'आपका प्रशंसा संदेश'),
            ),
          ),
          const SizedBox(height: AppSpace.md),
          AppButton(
            label: s.t('Submit testimonial', 'प्रशंसा संदेश भेजें'),
            onPressed: busy ? null : submit,
            loading: busy,
          ),
          if (error != null || done != null)
            Semantics(
              liveRegion: true,
              child: Padding(
                padding: const EdgeInsets.only(top: AppSpace.lg),
                child: Text(
                  error ?? done!,
                  style: AppText.bodyStrong.copyWith(
                    color: error != null ? AppColors.danger : AppColors.brand,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
