import 'dart:async';
import 'package:flutter/material.dart';
import '../core/gem_categories.dart';
import '../data/app_store.dart';
import 'onboarding_widgets.dart';
import '../core/tokens.dart';

/// Step 5 of 15: business name.
class FlowBusinessNamePage extends StatefulWidget {
  final AppStore store;
  const FlowBusinessNamePage({super.key, required this.store});
  @override
  State<FlowBusinessNamePage> createState() => _FlowBusinessNamePageState();
}

class _FlowBusinessNamePageState extends State<FlowBusinessNamePage> {
  late final controller = TextEditingController(
    text: widget.store.profile['businessName'] as String? ?? '',
  );

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    return OnboardingStepScaffold(
      store: s,
      onBack: () => Navigator.of(context).pop(),
      headline: s.t(
        'What is your business called?',
        'आपके व्यवसाय का नाम क्या है?',
      ),
      subtitle: s.t(
        'Use the name you know it by. You can update this later.',
        'जिस नाम से आप इसे जानते हैं वह दें। बाद में बदल सकते हैं।',
      ),
      continueLabel: s.t('Continue', 'जारी रखें'),
      onContinue: controller.text.trim().isEmpty
          ? null
          : () {
              s.setProfile('businessName', controller.text.trim());
              Navigator.of(context).pushNamed('/flow-bizform');
            },
      factIndex: 1,
      children: [
        OnboardingTextField(
          label: s.t('Business name', 'व्यवसाय का नाम'),
          controller: controller,
          hint: s.t('e.g. Asha Textiles', 'उदा. आशा टेक्सटाइल्स'),
          onChanged: (_) => setState(() {}),
        ),
        OnboardingTextArt(
          name: 'bizname_box',
          pixelSize: const Size(742, 335),
          textBox: const Rect.fromLTRB(0.317, 0.579, 0.527, 0.690),
          angle: -0.05,
          text: controller.text,
          placeholder: s.t('Asha Textiles', 'आशा टेक्सटाइल्स'),
          style: AppText.bodySmall,
        ),
      ],
    );
  }
}

/// Step 6 of 15: business form.
class FlowBusinessFormPage extends StatefulWidget {
  final AppStore store;
  const FlowBusinessFormPage({super.key, required this.store});
  @override
  State<FlowBusinessFormPage> createState() => _FlowBusinessFormPageState();
}

class _FlowBusinessFormPageState extends State<FlowBusinessFormPage> {
  late String selected = widget.store.profile['businessForm'] as String? ?? '';
  late final otherController = TextEditingController(
    text: widget.store.profile['businessFormOther'] as String? ?? '',
  );

  @override
  void dispose() {
    otherController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    return OnboardingStepScaffold(
      store: s,
      onBack: () => Navigator.of(context).pop(),
      headline: s.t(
        'How is your business formed?',
        'आपका व्यवसाय किस रूप में है?',
      ),
      subtitle: s.t(
        'Choose the closest fit. GeM will confirm the official classification.',
        'सबसे उपयुक्त विकल्प चुनें। आधिकारिक वर्गीकरण GeM पुष्टि करेगा।',
      ),
      continueLabel: s.t('Continue', 'जारी रखें'),
      onContinue: selected.isEmpty
          ? null
          : () {
              s.setProfile('businessForm', selected);
              if (selected == 'other') {
                s.setProfile('businessFormOther', otherController.text.trim());
              }
              Navigator.of(context).pushNamed('/flow-sector');
            },
      factIndex: 2,
      children: [
        OnboardingRadioOption(
          iconAsset: 'form_proprietorship',
          iconSlot: 76,
          label: s.t('Proprietorship', 'एकल स्वामित्व'),
          selected: selected == 'proprietorship',
          onTap: () => setState(() => selected = 'proprietorship'),
        ),
        OnboardingRadioOption(
          iconAsset: 'form_partnership',
          iconSlot: 76,
          label: s.t('Partnership or LLP', 'साझेदारी या LLP'),
          selected: selected == 'partnership',
          onTap: () => setState(() => selected = 'partnership'),
        ),
        OnboardingRadioOption(
          iconAsset: 'form_company',
          iconSlot: 76,
          label: s.t('Company', 'कंपनी'),
          selected: selected == 'company',
          onTap: () => setState(() => selected = 'company'),
        ),
        OnboardingRadioOption(
          iconAsset: 'form_others',
          iconSlot: 76,
          label: s.t('Others', 'अन्य'),
          selected: selected == 'other',
          onTap: () => setState(() => selected = 'other'),
          trailingField: OnboardingTextField(
            label: s.t('Specify your business form', 'अपना व्यवसाय रूप बताएँ'),
            controller: otherController,
          ),
        ),
      ],
    );
  }
}

/// Step 7 of 15: sector.
class FlowSectorPage extends StatefulWidget {
  final AppStore store;
  const FlowSectorPage({super.key, required this.store});
  @override
  State<FlowSectorPage> createState() => _FlowSectorPageState();
}

class _FlowSectorPageState extends State<FlowSectorPage> {
  late String selected = widget.store.profile['sector'] as String? ?? '';
  late final otherController = TextEditingController(
    text: widget.store.profile['sectorOther'] as String? ?? '',
  );

  @override
  void dispose() {
    otherController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    return OnboardingStepScaffold(
      store: s,
      onBack: () => Navigator.of(context).pop(),
      headline: s.t(
        'Which sector best fits your business?',
        'आपके व्यवसाय के लिए कौन सा क्षेत्र सबसे उपयुक्त है?',
      ),
      subtitle: s.t(
        'Choose the main sector where most of your work belongs.',
        'वह मुख्य क्षेत्र चुनें जिसमें आपका अधिकांश काम आता है।',
      ),
      continueLabel: s.t('Continue', 'जारी रखें'),
      onContinue: selected.isEmpty
          ? null
          : () {
              s.setProfile('sector', selected);
              if (selected == 'other') {
                s.setProfile('sectorOther', otherController.text.trim());
              }
              Navigator.of(context).pushNamed('/flow-products');
            },
      factIndex: 3,
      children: [
        OnboardingRadioOption(
          iconAsset: 'sector_manufacturing',
          label: s.t('Manufacturing', 'निर्माण'),
          selected: selected == 'manufacturing',
          onTap: () => setState(() => selected = 'manufacturing'),
        ),
        OnboardingRadioOption(
          iconAsset: 'sector_trading',
          label: s.t('Trading & Distribution', 'व्यापार और वितरण'),
          selected: selected == 'trading',
          onTap: () => setState(() => selected = 'trading'),
        ),
        OnboardingRadioOption(
          iconAsset: 'sector_services',
          label: s.t(
            'Professional & Business Services',
            'व्यावसायिक और व्यवसाय सेवाएँ',
          ),
          selected: selected == 'services',
          onTap: () => setState(() => selected = 'services'),
        ),
        OnboardingRadioOption(
          iconAsset: 'sector_agri',
          label: s.t(
            'Agriculture & Food Processing',
            'कृषि और खाद्य प्रसंस्करण',
          ),
          selected: selected == 'agriculture',
          onTap: () => setState(() => selected = 'agriculture'),
        ),
        OnboardingRadioOption(
          iconAsset: 'sector_construction',
          label: s.t(
            'Construction & Infrastructure',
            'निर्माण कार्य और अवसंरचना',
          ),
          selected: selected == 'construction',
          onTap: () => setState(() => selected = 'construction'),
        ),
        OnboardingRadioOption(
          iconAsset: 'sector_others',
          label: s.t('Others', 'अन्य'),
          selected: selected == 'other',
          onTap: () => setState(() => selected = 'other'),
          trailingField: OnboardingTextField(
            label: s.t('Describe your sector', 'अपना क्षेत्र बताएँ'),
            controller: otherController,
          ),
        ),
      ],
    );
  }
}

// ─── Industry icon helper ─────────────────────────────────────────────────────

IconData _iconForIndustry(String industry) {
  final key = industry.toLowerCase();
  if (key.contains('agri') || key.contains('food') || key.contains('crop')) {
    return Icons.eco_outlined;
  }
  if (key.contains('health') ||
      key.contains('medical') ||
      key.contains('pharma') ||
      key.contains('hospital')) {
    return Icons.local_hospital_outlined;
  }
  if (key.contains('construct') ||
      key.contains('infra') ||
      key.contains('civil')) {
    return Icons.construction_outlined;
  }
  if (key.contains('manufactur') ||
      key.contains('factory') ||
      key.contains('production')) {
    return Icons.factory_outlined;
  }
  if (key.contains('information technology') ||
      key == 'it' ||
      key.startsWith('it ') ||
      key.contains('software') ||
      key.contains('tech')) {
    return Icons.computer_outlined;
  }
  if (key.contains('trade') ||
      key.contains('distribut') ||
      key.contains('retail') ||
      key.contains('wholesale')) {
    return Icons.store_outlined;
  }
  if (key.contains('service') ||
      key.contains('professional') ||
      key.contains('consult')) {
    return Icons.work_outlined;
  }
  if (key.contains('transport') ||
      key.contains('logistic') ||
      key.contains('shipping') ||
      key.contains('vehicle')) {
    return Icons.local_shipping_outlined;
  }
  if (key.contains('energy') ||
      key.contains('power') ||
      key.contains('solar') ||
      key.contains('electric')) {
    return Icons.bolt_outlined;
  }
  if (key.contains('education') ||
      key.contains('training') ||
      key.contains('school')) {
    return Icons.school_outlined;
  }
  if (key.contains('defence') ||
      key.contains('defense') ||
      key.contains('military')) {
    return Icons.shield_outlined;
  }
  if (key.contains('textile') ||
      key.contains('garment') ||
      key.contains('cloth') ||
      key.contains('apparel')) {
    return Icons.checkroom_outlined;
  }
  if (key.contains('chemical') ||
      key.contains('polymer') ||
      key.contains('plastic') ||
      key.contains('rubber')) {
    return Icons.science_outlined;
  }
  if (key.contains('furniture') ||
      key.contains('furnish') ||
      key.contains('interior')) {
    return Icons.chair_outlined;
  }
  if (key.contains('electronic') ||
      key.contains('hardware') ||
      key.contains('component')) {
    return Icons.devices_outlined;
  }
  if (key.contains('mining') ||
      key.contains('mineral') ||
      key.contains('metal') ||
      key.contains('steel')) {
    return Icons.terrain_outlined;
  }
  if (key.contains('sport') ||
      key.contains('fitness') ||
      key.contains('recreation')) {
    return Icons.sports_outlined;
  }
  if (key.contains('paper') ||
      key.contains('print') ||
      key.contains('stationery')) {
    return Icons.description_outlined;
  }
  if (key.contains('animal') ||
      key.contains('dairy') ||
      key.contains('livestock')) {
    return Icons.pets_outlined;
  }
  if (key.contains('tourism') ||
      key.contains('hospitality') ||
      key.contains('hotel')) {
    return Icons.hotel_outlined;
  }
  if (key.contains('security')) return Icons.security_outlined;
  if (key.contains('other')) return Icons.category_outlined;
  return Icons.business_outlined;
}

// ─── FlowProductsPage ─────────────────────────────────────────────────────────

/// Step 8 of 15: what the business supplies — 2-level GeM category picker.
class FlowProductsPage extends StatefulWidget {
  final AppStore store;
  const FlowProductsPage({super.key, required this.store});
  @override
  State<FlowProductsPage> createState() => _FlowProductsPageState();
}

class _FlowProductsPageState extends State<FlowProductsPage> {
  static const int _kSuggestedCount = 5;
  static const int _kInitialListCount = 8;
  static const String _kFilterAll = 'All';

  // Data
  GemCategoryData? _data;
  bool _loading = true;

  // Level tracking: 1 = pick industry, 2 = pick category
  int _level = 1;

  // Level 1
  final _industrySearchCtrl = TextEditingController();
  String _industryQuery = '';
  String? _selectedIndustry;
  bool _industryOtherMode = false;
  final _industryOtherCtrl = TextEditingController();

  // Level 2
  final _catSearchCtrl = TextEditingController();
  String _catQuery = '';
  final List<GemCategory> _selectedCats = [];
  bool _catOtherMode = false;
  final _catOtherCtrl = TextEditingController();
  String _activeFilter = _kFilterAll;
  bool _showAllCats = false;

  // Notification
  bool _notify = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _industrySearchCtrl.addListener(
        () => setState(() => _industryQuery = _industrySearchCtrl.text));
    _catSearchCtrl
        .addListener(() => setState(() => _catQuery = _catSearchCtrl.text));

    final cached = GemCategoryData.cached;
    if (cached != null) {
      _data = cached;
      _loading = false;
    } else {
      GemCategoryData.load().then(
        (d) {
          if (mounted) {
            setState(() {
              _data = d;
              _loading = false;
            });
          }
        },
        onError: (_) {
          if (mounted) {
            setState(() {
              _data = const GemCategoryData(industries: [], categories: []);
              _loading = false;
            });
          }
        },
      );
    }

    // Pre-fill from profile if already answered.
    final s = widget.store;
    final savedIndustry = s.gemIndustry;
    final savedCat = s.gemCategoryName;
    if (savedIndustry != null && savedIndustry.isNotEmpty) {
      _selectedIndustry = savedIndustry;
      _level = 2;
      if (savedIndustry == kOtherIndustry) _industryOtherMode = true;
    }
    if (savedCat != null && savedCat.isNotEmpty) {
      _level = 2;
    }
  }

  @override
  void dispose() {
    _industrySearchCtrl.dispose();
    _industryOtherCtrl.dispose();
    _catSearchCtrl.dispose();
    _catOtherCtrl.dispose();
    super.dispose();
  }

  bool get _canContinue {
    if (_level == 1) {
      if (_industryOtherMode) {
        return _industryOtherCtrl.text.trim().isNotEmpty;
      }
      return _selectedIndustry != null;
    }
    if (_catOtherMode) return _catOtherCtrl.text.trim().isNotEmpty;
    return _selectedCats.isNotEmpty;
  }

  void _selectIndustry(String industry) {
    setState(() {
      _selectedIndustry = industry;
      _industryOtherMode = industry == kOtherIndustry;
      _industryQuery = '';
      _industrySearchCtrl.clear();
      if (!_industryOtherMode) _level = 2;
    });
  }

  void _toggleCategory(GemCategory cat) {
    setState(() {
      _catOtherMode = false;
      if (_selectedCats.contains(cat)) {
        _selectedCats.remove(cat);
      } else {
        _selectedCats.add(cat);
      }
    });
  }

  void _backToLevel1() {
    setState(() {
      _level = 1;
      _selectedCats.clear();
      _catOtherMode = false;
      _catSearchCtrl.clear();
      _catQuery = '';
      _activeFilter = _kFilterAll;
      _showAllCats = false;
    });
  }

  Future<void> _continue() async {
    if (_saving) return;
    if (_level == 1) {
      if (_industryOtherMode && _industryOtherCtrl.text.trim().isNotEmpty) {
        setState(() => _level = 2);
        return;
      }
      return;
    }

    final s = widget.store;
    final industry = _industryOtherMode
        ? _industryOtherCtrl.text.trim()
        : _selectedIndustry ?? '';

    final String catName;
    final String catLink;
    final String? catQuadrant;
    final List<String> allCatNames;

    if (_catOtherMode) {
      catName = _catOtherCtrl.text.trim();
      catLink = '';
      catQuadrant = null;
      allCatNames = [catName];
    } else {
      final primary = _selectedCats.first;
      catName = primary.name;
      catLink = primary.link;
      catQuadrant = primary.quadrant;
      allCatNames = _selectedCats.map((c) => c.name).toList();
    }

    setState(() => _saving = true);
    try {
      await s.saveGemCategory(
        industry: industry,
        categoryName: catName,
        categoryLink: catLink,
        quadrant: catQuadrant,
      );
      await s.saveBidInterests(allCatNames);
      if (_notify && s.pushSupported) await s.push!.enable();
    } catch (_) {}
    if (!mounted) return;
    setState(() => _saving = false);
    unawaited(Navigator.of(context).pushNamed('/flow-role'));
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;

    if (_loading) {
      return OnboardingStepScaffold(
        store: s,
        onBack: () => Navigator.of(context).pop(),
        headline: s.t(
          'What does your business supply?',
          'आपका व्यवसाय क्या सप्लाई करता है?',
        ),
        subtitle: null,
        continueLabel: s.t('Continue', 'जारी रखें'),
        onContinue: null,
        factIndex: 4,
        children: const [
          SizedBox(height: 48),
          Center(child: CircularProgressIndicator()),
        ],
      );
    }

    final data = _data!;
    if (_level == 1) return _buildLevel1(s, data);
    return _buildLevel2(s, data);
  }

  Widget _buildLevel1(AppStore s, GemCategoryData data) {
    final allIndustries = [...data.industries, kOtherIndustry];
    final visibleIndustries = filterItems(allIndustries, _industryQuery);

    return OnboardingStepScaffold(
      store: s,
      onBack: () => Navigator.of(context).pop(),
      headline: s.t(
        'What industry does your business operate in?',
        'आपका व्यवसाय किस उद्योग में है?',
      ),
      subtitle: s.t(
        "Choose your industry. We'll show matching GeM categories next.",
        'अपना उद्योग चुनें। हम अगले चरण में मेल खाती GeM श्रेणियाँ दिखाएँगे।',
      ),
      continueLabel: _industryOtherMode
          ? s.t('Continue', 'जारी रखें')
          : s.t('Select an industry', 'उद्योग चुनें'),
      onContinue: _canContinue ? _continue : null,
      factIndex: 4,
      children: [
        _SearchField(
          controller: _industrySearchCtrl,
          hint: s.t('Search industries…', 'उद्योग खोजें…'),
        ),
        const SizedBox(height: AppSpace.md),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: AppSpace.sm,
            mainAxisSpacing: AppSpace.sm,
            childAspectRatio: 1.4,
          ),
          itemCount: visibleIndustries.length,
          itemBuilder: (_, i) {
            final industry = visibleIndustries[i];
            return _IndustryCard(
              industry: industry,
              label: industry == kOtherIndustry
                  ? s.t('Others', 'अन्य')
                  : industry,
              selected: _selectedIndustry == industry,
              onTap: () => _selectIndustry(industry),
            );
          },
        ),
        if (_industryOtherMode) ...[
          const SizedBox(height: AppSpace.sm),
          TextField(
            controller: _industryOtherCtrl,
            decoration: InputDecoration(
              hintText: s.t('Type your industry…', 'अपना उद्योग लिखें…'),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadius.md)),
              contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.md, vertical: AppSpace.sm),
            ),
            style: AppText.body,
            onChanged: (_) => setState(() {}),
          ),
        ],
      ],
    );
  }

  Widget _buildLevel2(AppStore s, GemCategoryData data) {
    final industryLabel = _industryOtherMode
        ? _industryOtherCtrl.text.trim()
        : _selectedIndustry ?? '';
    final pool = (_selectedIndustry == null || _industryOtherMode)
        ? <GemCategory>[]
        : data.categoriesFor(_selectedIndustry!);

    // Unique non-empty quadrants for filter chips
    final quadrants = pool
        .map((c) => c.quadrant)
        .where((q) => q.isNotEmpty)
        .toSet()
        .toList();

    // Reset active filter if it no longer applies
    final validFilter = _activeFilter == _kFilterAll ||
        quadrants.contains(_activeFilter);
    if (!validFilter) {
      // Schedule reset after build
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _activeFilter = _kFilterAll);
      });
    }

    // Suggested: first kSuggestedCount categories from pool
    final suggested = pool.take(_kSuggestedCount).toList();

    // Apply search + filter chip
    List<GemCategory> filtered;
    if (_catQuery.isNotEmpty) {
      filtered = filterCategories(pool, _catQuery);
    } else if (_activeFilter == _kFilterAll) {
      filtered = pool;
    } else {
      filtered = pool.where((c) => c.quadrant == _activeFilter).toList();
    }

    final showSuggested =
        suggested.isNotEmpty && _catQuery.isEmpty && _activeFilter == _kFilterAll;

    final displayCount = _showAllCats
        ? filtered.length
        : _kInitialListCount.clamp(0, filtered.length);
    final displayList = filtered.take(displayCount).toList();

    return OnboardingStepScaffold(
      store: s,
      onBack: _backToLevel1,
      headline: s.t(
        'Which category best describes what you supply?',
        'आप क्या सप्लाई करते हैं — सही श्रेणी चुनें',
      ),
      subtitle: null,
      continueLabel: s.t('Continue', 'जारी रखें'),
      onContinue: (_canContinue && !_saving) ? _continue : null,
      factIndex: 4,
      children: [
        // Selected industry banner with change action
        _IndustryBanner(
          icon: _iconForIndustry(industryLabel),
          label: industryLabel,
          changeLabel: s.t('Change Industry', 'उद्योग बदलें'),
          onChangeIndustry: _backToLevel1,
        ),
        const SizedBox(height: AppSpace.md),

        // Search bar
        _SearchField(
          controller: _catSearchCtrl,
          hint: s.t('Search categories…', 'श्रेणी खोजें…'),
        ),

        // Selected-category chips with count + Clear All
        if (_selectedCats.isNotEmpty) ...[
          const SizedBox(height: AppSpace.sm),
          _SelectedChipsRow(
            categories: _selectedCats,
            nSelectedLabel: s.t('{n} selected', '{n} चुना गया'),
            clearAllLabel: s.t('Clear All', 'सब हटाएँ'),
            onRemove: (cat) => setState(() => _selectedCats.remove(cat)),
            onClearAll: () => setState(() => _selectedCats.clear()),
          ),
        ],

        // Suggested section — shown only on "All" filter with no search
        if (showSuggested) ...[
          const SizedBox(height: AppSpace.lg),
          Text(
            s.t('Suggested Categories', 'सुझाई गई श्रेणियाँ'),
            style: AppText.h3,
          ),
          const SizedBox(height: AppSpace.sm),
          for (final cat in suggested)
            _CategoryTile(
              label: cat.name,
              selected: _selectedCats.contains(cat),
              onTap: () => _toggleCategory(cat),
            ),
        ],

        // Filter chips — shown when categories exist and no active search
        if (quadrants.isNotEmpty && _catQuery.isEmpty) ...[
          const SizedBox(height: AppSpace.lg),
          _FilterChipsRow(
            chips: [_kFilterAll, ...quadrants],
            allLabel: s.t('All', 'सभी'),
            activeChip: validFilter ? _activeFilter : _kFilterAll,
            onChipTap: (chip) => setState(() {
              _activeFilter = chip;
              _showAllCats = false;
            }),
          ),
          const SizedBox(height: AppSpace.sm),
        ] else if (_catQuery.isEmpty)
          const SizedBox(height: AppSpace.lg),

        // Category list
        if (pool.isEmpty && !_industryOtherMode)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.lg),
            child: Text(
              s.t(
                'No categories found for this industry. Use "Others" below.',
                'इस उद्योग के लिए कोई श्रेणी नहीं मिली। नीचे "अन्य" चुनें।',
              ),
              style: AppText.bodySmall.copyWith(color: AppColors.textSecondary),
              textAlign: TextAlign.center,
            ),
          )
        else if (filtered.isEmpty && _catQuery.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.lg),
            child: Text(
              s.t(
                'No categories match your search.',
                'आपकी खोज से मेल खाती कोई श्रेणी नहीं।',
              ),
              style: AppText.bodySmall.copyWith(color: AppColors.textSecondary),
              textAlign: TextAlign.center,
            ),
          )
        else ...[
          for (final cat in displayList)
            _CategoryTile(
              label: cat.name,
              selected: _selectedCats.contains(cat),
              onTap: () => _toggleCategory(cat),
            ),
          if (!_showAllCats && filtered.length > _kInitialListCount) ...[
            const SizedBox(height: AppSpace.xs),
            _ExpandButton(
              label: s.t(
                'View all {n} categories',
                'सभी {n} श्रेणियाँ देखें',
                vars: {'n': '${filtered.length}'},
              ),
              onTap: () => setState(() => _showAllCats = true),
            ),
          ],
        ],

        // Others option — shown when no active search
        if (_catQuery.isEmpty) ...[
          const SizedBox(height: AppSpace.sm),
          const Divider(),
          const SizedBox(height: AppSpace.xs),
          _CategoryTile(
            label: s.t('Others', 'अन्य'),
            selected: _catOtherMode,
            onTap: () => setState(() {
              _catOtherMode = true;
              _selectedCats.clear();
            }),
          ),
          if (_catOtherMode) ...[
            const SizedBox(height: AppSpace.sm),
            TextField(
              controller: _catOtherCtrl,
              decoration: InputDecoration(
                hintText: s.t('Type your category…', 'अपनी श्रेणी लिखें…'),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.md)),
                contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.md, vertical: AppSpace.sm),
              ),
              style: AppText.body,
              onChanged: (_) => setState(() {}),
            ),
          ],
          const SizedBox(height: AppSpace.sm),
        ],

        // Push notification toggle
        if (_canContinue && s.pushSupported) ...[
          const SizedBox(height: AppSpace.md),
          OnboardingCheckOption(
            icon: Icons.notifications_outlined,
            label: s.t('Notify me on this phone', 'इस फ़ोन पर सूचना दें'),
            sublabel: s.t(
              'When a matching bid is published',
              'मेल खाती बोली प्रकाशित होने पर',
            ),
            checked: _notify,
            onTap: () => setState(() => _notify = !_notify),
          ),
        ],
      ],
    );
  }
}

// ─── Shared helper widgets ─────────────────────────────────────────────────────

class _SearchField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  const _SearchField({required this.controller, required this.hint});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (_, value, _) => TextField(
        controller: controller,
        decoration: InputDecoration(
          hintText: hint,
          prefixIcon:
              const Icon(Icons.search_rounded, color: AppColors.textHint),
          suffixIcon: value.text.isNotEmpty
              ? GestureDetector(
                  onTap: controller.clear,
                  child: const Icon(Icons.close_rounded,
                      color: AppColors.textHint),
                )
              : null,
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.md)),
          contentPadding: const EdgeInsets.symmetric(
              horizontal: AppSpace.md, vertical: AppSpace.sm),
        ),
        style: AppText.body,
      ),
    );
  }
}

class _IndustryCard extends StatelessWidget {
  final String industry;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _IndustryCard({
    required this.industry,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.sm, vertical: AppSpace.md),
        decoration: BoxDecoration(
          color: selected ? AppColors.brandTint : AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(
            color: selected ? AppColors.brand : AppColors.border,
            width: selected ? 1.5 : 1.0,
          ),
          boxShadow: selected ? null : AppShadow.card,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              _iconForIndustry(industry),
              size: 28,
              color: selected ? AppColors.brand : AppColors.textSecondary,
            ),
            const SizedBox(height: AppSpace.xs),
            Text(
              label,
              style: AppText.bodySmall.copyWith(
                color: selected ? AppColors.brand : AppColors.ink,
                fontWeight:
                    selected ? FontWeight.w600 : FontWeight.w400,
              ),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (selected) ...[
              const SizedBox(height: AppSpace.xs),
              Container(
                width: 16,
                height: 16,
                decoration: const BoxDecoration(
                  color: AppColors.brand,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check,
                    size: 11, color: AppColors.surface),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _IndustryBanner extends StatelessWidget {
  final IconData icon;
  final String label;
  final String changeLabel;
  final VoidCallback onChangeIndustry;
  const _IndustryBanner({
    required this.icon,
    required this.label,
    required this.changeLabel,
    required this.onChangeIndustry,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.md, vertical: AppSpace.sm),
      decoration: BoxDecoration(
        color: AppColors.brandTint,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
            color: AppColors.brand.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: AppColors.brand),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Text(
              label,
              style: AppText.bodySmall.copyWith(
                color: AppColors.brand,
                fontWeight: FontWeight.w600,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          GestureDetector(
            onTap: onChangeIndustry,
            child: Text(
              changeLabel,
              style: AppText.bodySmall.copyWith(
                color: AppColors.brand,
                decoration: TextDecoration.underline,
                decorationColor: AppColors.brand,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _CategoryTile({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.xs),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: double.infinity,
          padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.md, vertical: AppSpace.sm + 2),
          decoration: BoxDecoration(
            color: selected ? AppColors.brandTint : AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color: selected ? AppColors.brand : AppColors.border,
              width: selected ? 1.5 : 1.0,
            ),
          ),
          child: Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: 20,
                height: 20,
                margin: const EdgeInsets.only(right: AppSpace.sm),
                decoration: BoxDecoration(
                  color: selected ? AppColors.brand : AppColors.surface,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color:
                        selected ? AppColors.brand : AppColors.borderStrong,
                  ),
                ),
                child: selected
                    ? const Icon(Icons.check,
                        size: 14, color: AppColors.surface)
                    : null,
              ),
              Expanded(
                child: Text(
                  label,
                  style: AppText.body.copyWith(
                    color: selected ? AppColors.brand : AppColors.ink,
                    fontWeight:
                        selected ? FontWeight.w600 : FontWeight.normal,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterChipsRow extends StatelessWidget {
  final List<String> chips;
  final String allLabel;
  final String activeChip;
  final ValueChanged<String> onChipTap;
  const _FilterChipsRow({
    required this.chips,
    required this.allLabel,
    required this.activeChip,
    required this.onChipTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: chips.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpace.xs),
        itemBuilder: (_, i) {
          final chip = chips[i];
          final active = chip == activeChip;
          final displayLabel =
              chip == _FlowProductsPageState._kFilterAll ? allLabel : chip;
          return GestureDetector(
            onTap: () => onChipTap(chip),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.md, vertical: AppSpace.xs),
              decoration: BoxDecoration(
                color: active ? AppColors.brand : AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.pill),
                border: Border.all(
                  color: active ? AppColors.brand : AppColors.border,
                ),
              ),
              child: Text(
                displayLabel,
                style: AppText.bodySmall.copyWith(
                  color: active ? AppColors.surface : AppColors.ink,
                  fontWeight:
                      active ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SelectedChipsRow extends StatelessWidget {
  final List<GemCategory> categories;
  final String nSelectedLabel;
  final String clearAllLabel;
  final ValueChanged<GemCategory> onRemove;
  final VoidCallback onClearAll;
  const _SelectedChipsRow({
    required this.categories,
    required this.nSelectedLabel,
    required this.clearAllLabel,
    required this.onRemove,
    required this.onClearAll,
  });

  @override
  Widget build(BuildContext context) {
    final countLabel =
        nSelectedLabel.replaceAll('{n}', '${categories.length}');
    return Wrap(
      spacing: AppSpace.xs,
      runSpacing: AppSpace.xs,
      children: [
        _Chip(
          label: countLabel,
          filled: true,
          icon: null,
          onTap: null,
        ),
        for (final cat in categories)
          _Chip(
            label: cat.name,
            filled: true,
            icon: Icons.close,
            onTap: () => onRemove(cat),
          ),
        _Chip(
          label: clearAllLabel,
          filled: false,
          icon: null,
          onTap: onClearAll,
        ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final bool filled;
  final IconData? icon;
  final VoidCallback? onTap;
  const _Chip({
    required this.label,
    required this.filled,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.sm, vertical: AppSpace.xs),
        decoration: BoxDecoration(
          color: filled
              ? AppColors.brandTint
              : AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(
            color: filled
                ? AppColors.brand.withValues(alpha: 0.4)
                : AppColors.borderStrong,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                label,
                style: AppText.caption.copyWith(
                  color: filled ? AppColors.brand : AppColors.textSecondary,
                  fontWeight:
                      filled ? FontWeight.w600 : FontWeight.w400,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (icon != null) ...[
              const SizedBox(width: 3),
              Icon(icon, size: 12,
                  color: filled ? AppColors.brand : AppColors.textSecondary),
            ],
          ],
        ),
      ),
    );
  }
}

class _ExpandButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _ExpandButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: AppSpace.sm + 2),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.border),
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                label,
                style: AppText.bodySmall.copyWith(
                  color: AppColors.brand,
                  fontWeight: FontWeight.w600,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: AppSpace.xs),
            const Icon(Icons.expand_more_rounded,
                size: 18, color: AppColors.brand),
          ],
        ),
      ),
    );
  }
}

// ─── FlowRolePage ─────────────────────────────────────────────────────────────

/// Step 8 of 15: role in the business.
class FlowRolePage extends StatefulWidget {
  final AppStore store;
  const FlowRolePage({super.key, required this.store});
  @override
  State<FlowRolePage> createState() => _FlowRolePageState();
}

class _FlowRolePageState extends State<FlowRolePage> {
  late String selected = widget.store.profile['role'] as String? ?? '';
  late final otherController = TextEditingController(
    text: widget.store.profile['roleOther'] as String? ?? '',
  );

  @override
  void dispose() {
    otherController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    return OnboardingStepScaffold(
      store: s,
      onBack: () => Navigator.of(context).pop(),
      headline: s.t(
        'What is your role in the business?',
        'व्यवसाय में आपकी भूमिका क्या है?',
      ),
      subtitle: s.t(
        'Choose the role that best describes you.',
        'वह भूमिका चुनें जो आपको सबसे अच्छी तरह बताती है।',
      ),
      continueLabel: s.t('Continue', 'जारी रखें'),
      onContinue: selected.isEmpty
          ? null
          : () {
              s.setProfile('role', selected);
              if (selected == 'other') {
                s.setProfile('roleOther', otherController.text.trim());
              }
              Navigator.of(context).pushNamed('/flow-authorised');
            },
      factIndex: 0,
      children: [
        OnboardingRadioOption(
          iconAsset: 'role_owner',
          label: s.t('Owner / Proprietor', 'मालिक / स्वामी'),
          selected: selected == 'owner',
          onTap: () => setState(() => selected = 'owner'),
        ),
        OnboardingRadioOption(
          iconAsset: 'role_partner',
          label: s.t('Partner / LLP partner', 'भागीदार / LLP भागीदार'),
          selected: selected == 'partner',
          onTap: () => setState(() => selected = 'partner'),
        ),
        OnboardingRadioOption(
          iconAsset: 'role_director',
          label: s.t('Company Director', 'कंपनी निदेशक'),
          selected: selected == 'director',
          onTap: () => setState(() => selected = 'director'),
        ),
        OnboardingRadioOption(
          iconAsset: 'role_employee',
          label: s.t('Employee / Team member', 'कर्मचारी / टीम सदस्य'),
          selected: selected == 'employee',
          onTap: () => setState(() => selected = 'employee'),
        ),
        OnboardingRadioOption(
          iconAsset: 'role_advisor',
          label: s.t('Advisor / Consultant', 'सलाहकार / परामर्शदाता'),
          selected: selected == 'advisor',
          onTap: () => setState(() => selected = 'advisor'),
        ),
        OnboardingRadioOption(
          iconAsset: 'role_others',
          label: s.t('Others', 'अन्य'),
          selected: selected == 'other',
          onTap: () => setState(() => selected = 'other'),
          trailingField: OnboardingTextField(
            label: s.t('Describe your role', 'अपनी भूमिका बताएँ'),
            controller: otherController,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          s.t(
            "If you're assisting someone else, the authorised person must complete GeM registration.",
            'यदि आप किसी और की मदद कर रहे हैं, तो अधिकृत व्यक्ति को ही GeM पंजीकरण पूरा करना होगा।',
          ),
          style: AppText.caption,
        ),
      ],
    );
  }
}
