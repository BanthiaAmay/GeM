import 'dart:async';

import 'package:flutter/material.dart';
import '../core/models.dart';
import '../core/motion.dart';
import '../core/theme.dart';
import '../data/app_store.dart';
import 'components.dart';
import 'glass.dart';

class LanguagePage extends StatefulWidget {
  final AppStore store;
  const LanguagePage({super.key, required this.store});

  @override
  State<LanguagePage> createState() => _LanguagePageState();
}

class _LanguagePageState extends State<LanguagePage> {
  late String selected = widget.store.language;

  void select(String language) {
    setState(() => selected = language);
    widget.store.setLanguage(language);
  }

  void back() => Navigator.of(context).canPop()
      ? Navigator.of(context).pop()
      : Navigator.of(context).pushReplacementNamed('/home');

  void continueToApp() {
    widget.store.setLanguage(selected);
    Navigator.of(
      context,
    ).pushNamed(widget.store.signedIn ? '/gem-check' : '/onboarding-auth');
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: Column(
          children: [
            GlassBar.top(
              child: Align(
                alignment: Alignment.centerLeft,
                child: AppIconButton(
                  onPressed: back,
                  icon: Icons.arrow_back_ios_new,
                  tooltip: tr(selected, 'Back', 'वापस'),
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.gutter,
                  AppSpace.xl,
                  AppSpace.gutter,
                  60,
                ),
                child: Column(
                  children: [
                    _GreetingIntro(
                      store: widget.store,
                      language: selected,
                      style: AppText.display.copyWith(
                        fontSize: size.width < 430 ? 56 : 64,
                        fontWeight: FontWeight.w700,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 32),
                    AnimatedSwitcher(
                      duration: Motion.of(context, Motion.fast),
                      child: Text(
                        tr(selected, 'Choose your language', 'अपनी भाषा चुनें'),
                        key: ValueKey('head_$selected'),
                        style: AppText.h2.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(height: 6),
                    AnimatedSwitcher(
                      duration: Motion.of(context, Motion.fast),
                      child: Text(
                        tr(
                          selected,
                          'You can change this later.',
                          'आप इसे बाद में बदल सकते हैं।',
                        ),
                        key: ValueKey('sub_$selected'),
                        style: AppText.secondary(AppText.body),
                      ),
                    ),
                    const SizedBox(height: 32),
                    _LanguageList(
                      selected: selected,
                      onSelect: select,
                    ),
                  ],
                ),
              ),
            ),
            FloatingActionArea(
              child: AppButton(
                label: tr(selected, 'Continue', 'जारी रखें'),
                onPressed: continueToApp,
                size: AppButtonSize.lg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LanguageList extends StatelessWidget {
  final String selected;
  final ValueChanged<String> onSelect;
  const _LanguageList({required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.border, width: 0.5)),
      ),
      child: Column(
        children: [
          for (final lang in supportedLanguages)
            _LanguageRow(
              code: lang[0],
              native: lang[1],
              english: lang[2],
              isSelected: selected == lang[0],
              onTap: () => onSelect(lang[0]),
            ),
        ],
      ),
    );
  }
}

class _LanguageRow extends StatelessWidget {
  final String code;
  final String native;
  final String english;
  final bool isSelected;
  final VoidCallback onTap;

  const _LanguageRow({
    required this.code,
    required this.native,
    required this.english,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final dur = Motion.of(context, Motion.fast);
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: dur,
        curve: Motion.standard,
        decoration: BoxDecoration(
          color: isSelected ? AppColors.surfaceMuted : AppColors.surface,
          border: Border(
            bottom: BorderSide(color: AppColors.border, width: 0.5),
          ),
        ),
        padding: EdgeInsets.symmetric(
          horizontal: isSelected ? 14 : 6,
          vertical: 14,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    native,
                    style: AppText.title.copyWith(
                      fontWeight: FontWeight.w700,
                      fontSize: 18,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    english,
                    style: AppText.caption.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            AnimatedContainer(
              duration: dur,
              curve: Motion.standard,
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isSelected ? AppColors.ink : Colors.transparent,
                border: Border.all(
                  color: isSelected ? AppColors.ink : AppColors.borderStrong,
                  width: 1.5,
                ),
              ),
              child: AnimatedOpacity(
                duration: dur,
                opacity: isSelected ? 1.0 : 0.0,
                child: const Icon(
                  Icons.check,
                  size: 15,
                  color: AppColors.surface,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The big "Hello." headline — plus, the very first time a device reaches
/// this screen, a brief tour through every other supported language's own
/// greeting before settling on [language].
class _GreetingIntro extends StatefulWidget {
  final AppStore store;
  final String language;
  final TextStyle style;
  const _GreetingIntro({
    required this.store,
    required this.language,
    required this.style,
  });

  @override
  State<_GreetingIntro> createState() => _GreetingIntroState();
}

class _GreetingIntroState extends State<_GreetingIntro> {
  static const _frameHold = Duration(milliseconds: 360);

  late String _shown = widget.language;
  bool _playingIntro = false;
  List<String> _sequence = const [];
  int _step = 0;
  Timer? _timer;
  bool _decided = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_decided) return;
    _decided = true;
    if (Motion.reduced(context) || widget.store.hasSeenGreetingIntro) {
      unawaited(widget.store.markGreetingIntroSeen());
      return;
    }
    _startIntro();
  }

  void _startIntro() {
    final others = [
      for (final lang in supportedLanguages)
        if (lang[0] != widget.language) lang[0],
    ];
    _sequence = [...others, widget.language];
    _playingIntro = true;
    _step = 0;
    _shown = _sequence[0];
    _scheduleNext();
  }

  void _scheduleNext() {
    _timer = Timer(_frameHold, () {
      if (!mounted) return;
      _step++;
      if (_step >= _sequence.length) {
        _finishIntro();
        return;
      }
      setState(() => _shown = _sequence[_step]);
      _scheduleNext();
    });
  }

  void _finishIntro() {
    _timer?.cancel();
    _timer = null;
    if (mounted) {
      setState(() {
        _playingIntro = false;
        _shown = widget.language;
      });
    }
    unawaited(widget.store.markGreetingIntroSeen());
  }

  void _skip() {
    if (!_playingIntro) return;
    _finishIntro();
  }

  @override
  void didUpdateWidget(covariant _GreetingIntro old) {
    super.didUpdateWidget(old);
    if (old.language == widget.language) return;
    if (_playingIntro) {
      _finishIntro();
    } else {
      setState(() => _shown = widget.language);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final settled = tr(widget.language, 'Hello.', 'नमस्ते.');
    return Column(
      children: [
        Semantics(
          container: true,
          label: settled,
          child: ExcludeSemantics(
            child: SizedBox(
              width: double.infinity,
              height: widget.style.fontSize! * widget.style.height! * 1.08,
              child: Center(
                child: AnimatedSwitcher(
                  duration: Motion.of(context, Motion.normal),
                  switchInCurve: Motion.enter,
                  switchOutCurve: Motion.exit,
                  transitionBuilder: (child, animation) =>
                      FadeTransition(opacity: animation, child: child),
                  child: FittedBox(
                    key: ValueKey(_shown),
                    fit: BoxFit.scaleDown,
                    child: Text(
                      tr(_shown, 'Hello.', 'नमस्ते.'),
                      maxLines: 1,
                      style: widget.style,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: Motion.of(context, Motion.fast),
          curve: Motion.standard,
          alignment: Alignment.topCenter,
          child: _playingIntro
              ? Padding(
                  padding: const EdgeInsets.only(top: AppSpace.sm),
                  child: AppButton(
                    label: s.t('Skip', 'छोड़ें'),
                    onPressed: _skip,
                    variant: AppButtonVariant.tertiary,
                    size: AppButtonSize.sm,
                    expand: false,
                    haptic: false,
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}
