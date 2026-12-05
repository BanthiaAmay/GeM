import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../core/models.dart' show money;
import '../core/motion.dart';
import '../core/theme.dart';
import '../data/app_store.dart';
import 'components.dart';
import 'financial_quick_input.dart';
import 'glass.dart';

// ── File-level helpers ──────────────────────────────────────────────────────

String _money(num v) => money(v);

bool _isActive(Map<String, dynamic> row) {
  final bid = Map<String, dynamic>.from(row['bid_data'] as Map? ?? row);
  final closesAt = DateTime.tryParse(bid['closes_at'] as String? ?? '');
  if (closesAt == null) return true;
  return closesAt.isAfter(DateTime.now());
}

num _totalCost(Map<String, dynamic> ad) {
  num sum = 0;
  for (final k in [
    'procurement_cost',
    'labour_cost',
    'manufacturing_cost', // backward compat with older data
    'packaging_cost',
    'logistics_cost',
    'installation_cost',
    'taxes_cost',
    'compliance_cost',
    'warranty_cost',
    'financing_cost',
    'other_cost',
  ]) {
    sum += (ad[k] as num?) ?? 0;
  }
  final extraJson = ad['extra_costs_json'] as String? ?? '[]';
  try {
    final extras = jsonDecode(extraJson) as List;
    for (final e in extras) {
      sum += (e['amount'] as num?) ?? 0;
    }
  } catch (_) {}
  // Fall back to quick_total_cost (from the Quick Cost Estimate popup) when
  // no detailed breakdown has been entered yet.
  if (sum == 0) sum += (ad['quick_total_cost'] as num?) ?? 0;
  return sum;
}

String _fmt(DateTime d) => DateFormat('d MMM').format(d.toLocal());

Map<String, dynamic> _bid(Map<String, dynamic> row) =>
    Map<String, dynamic>.from(row['bid_data'] as Map? ?? row);

String _title(Map<String, dynamic> row) {
  final b = _bid(row);
  return (b['title'] as String? ?? '').trim();
}

String _sourceId(Map<String, dynamic> row) =>
    (row['source_id'] as String? ?? '').trim();

// ── Entry point ─────────────────────────────────────────────────────────────

class TenderAnalyticsPage extends StatefulWidget {
  final AppStore store;
  const TenderAnalyticsPage({super.key, required this.store});
  @override
  State<TenderAnalyticsPage> createState() => _TenderAnalyticsPageState();
}

class _TenderAnalyticsPageState extends State<TenderAnalyticsPage> {
  int _tab = 0;
  static const _tabKeys = ['Overview', 'Financial', 'Deadlines'];

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        child: Column(
          children: [
            GlassBar.top(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpace.sm,
                vertical: AppSpace.sm,
              ),
              child: Row(
                children: [
                  AppIconButton(
                    icon: Icons.arrow_back_ios_new,
                    tooltip: s.t('Back', 'वापस'),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  Expanded(
                    child: Text(
                      s.t('Tender Analytics', 'टेंडर एनालिटिक्स'),
                      textAlign: TextAlign.center,
                      style: AppText.title,
                    ),
                  ),
                  const SizedBox(width: AppSize.tap),
                ],
              ),
            ),
            SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.gutter,
                  vertical: AppSpace.xs,
                ),
                itemCount: _tabKeys.length,
                separatorBuilder: (_, i) => const SizedBox(width: AppSpace.sm),
                itemBuilder: (context, i) {
                  final active = _tab == i;
                  final label = switch (i) {
                    0 => s.t('Overview', 'अवलोकन'),
                    1 => s.t('Financial', 'वित्तीय'),
                    _ => s.t('Deadlines', 'समय-सीमाएँ'),
                  };
                  return GestureDetector(
                    onTap: () => setState(() => _tab = i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpace.md,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: active
                            ? AppColors.brand
                            : AppColors.surfaceMuted,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: Text(
                        label,
                        style: AppText.label.copyWith(
                          color: active
                              ? AppColors.surface
                              : AppColors.textSecondary,
                          fontWeight: active
                              ? FontWeight.w600
                              : FontWeight.normal,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 2),
            Expanded(
              child: ListenableBuilder(
                listenable: s,
                builder: (context, _) {
                  final body = s.savedBids.isEmpty
                      ? KeyedSubtree(
                          key: const ValueKey('empty'),
                          child: _emptyState(context, s),
                        )
                      : RepaintBoundary(
                          key: ValueKey(_tab),
                          child: switch (_tab) {
                            0 => _OverviewTab(
                              store: s,
                              onTabChange: (t) => setState(() => _tab = t),
                            ),
                            1 => _FinancialTab(store: s),
                            2 => _UrgencyTab(
                              store: s,
                              onTabChange: (t) => setState(() => _tab = t),
                            ),
                            _ => const SizedBox(),
                          },
                        );
                  return AnimatedSwitcher(
                    duration: Motion.of(context, Motion.normal),
                    switchInCurve: Motion.enter,
                    switchOutCurve: Motion.exit,
                    transitionBuilder: (child, animation) =>
                        FadeTransition(opacity: animation, child: child),
                    child: body,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyState(BuildContext context, AppStore s) => StateView(
    kind: StateKind.empty,
    title: s.t(
      'Start analysing your opportunities',
      'अपने अवसरों का विश्लेषण शुरू करें',
    ),
    message: s.t(
      'Save bids from Find Bids to understand their financial requirements, estimated costs and potential returns.',
      'Find Bids से बोलियाँ सहेजें ताकि उनकी वित्तीय आवश्यकताओं को समझ सकें।',
    ),
    actionLabel: s.t('Explore Find Bids', 'बोलियाँ खोजें'),
    onAction: () => Navigator.of(context).pushReplacementNamed('/bids'),
  );
}

// ── Shared _MetricCard ───────────────────────────────────────────────────────

class _MetricCard extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final String? tooltip;
  final String? sub;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _MetricCard({
    required this.label,
    required this.value,
    this.color = AppColors.ink,
    this.tooltip,
    this.sub,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(AppSpace.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(label, style: AppText.caption)),
              if (tooltip != null)
                GestureDetector(
                  onTap: () => showModalBottomSheet<void>(
                    context: context,
                    backgroundColor: AppColors.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: AppRadius.sheet,
                    ),
                    builder: (_) => Padding(
                      padding: const EdgeInsets.all(AppSpace.gutter),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(label, style: AppText.h3),
                          const SizedBox(height: AppSpace.md),
                          Text(tooltip!, style: AppText.body),
                          const SizedBox(height: AppSpace.gutter),
                        ],
                      ),
                    ),
                  ),
                  child: Icon(
                    Icons.info_outline,
                    size: 15,
                    color: AppColors.textHint,
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpace.xs),
          Text(value, style: AppText.h2.copyWith(color: color)),
          if (sub != null) ...[
            const SizedBox(height: 2),
            Text(
              sub!,
              style: AppText.caption.copyWith(color: AppColors.textHint),
            ),
          ],
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: AppSpace.sm),
            GestureDetector(
              onTap: onAction,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    actionLabel!,
                    style: AppText.label.copyWith(color: AppColors.brand),
                  ),
                  const SizedBox(width: 2),
                  Icon(Icons.arrow_forward, size: 14, color: AppColors.brand),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ── Tab 0 — Overview ─────────────────────────────────────────────────────────

class _OverviewTab extends StatelessWidget {
  final AppStore store;
  final void Function(int) onTabChange;
  const _OverviewTab({required this.store, required this.onTabChange});

  @override
  Widget build(BuildContext context) {
    final s = store;
    final bids = s.savedBids;
    final active = bids.where(_isActive).toList();

    final allBidIds = {for (final r in bids) _sourceId(r)};
    final adActive = s.analyticsData.where(
      (d) => allBidIds.contains(d['source_id'] as String? ?? ''),
    );

    // EMD: sum across active bids, respecting nil/unavailable per-bid
    num emdTotal = 0;
    bool emdInfoFound = false;
    for (final r in active) {
      final d = Map<String, dynamic>.from(_bid(r)['details'] as Map? ?? {});
      final req = (d['emd_required'] ?? '').toString().toLowerCase();
      if (req.isEmpty) continue;
      emdInfoFound = true;
      if (req != 'no' && req != 'nil' && req != 'none' && req != '0') {
        final raw = (d['emd_amount'] ?? '').toString().replaceAll(',', '');
        emdTotal += num.tryParse(raw) ?? 0;
      }
    }
    final emdDisplay = !emdInfoFound && active.isNotEmpty
        ? s.t('Not Available', 'उपलब्ध नहीं')
        : emdTotal == 0
        ? '₹0'
        : _money(emdTotal);
    final emdColor = !emdInfoFound && active.isNotEmpty
        ? AppColors.textHint
        : emdTotal > 0
        ? AppColors.warning
        : AppColors.ink;

    // Financial metrics — require user input in Financial tab
    num? execCost;
    num? revenue;
    for (final d in adActive) {
      final c = _totalCost(d);
      final sp = (d['selling_price'] as num?) ?? 0;
      if (c > 0) execCost = (execCost ?? 0) + c;
      if (sp > 0) revenue = (revenue ?? 0) + sp;
    }
    final netProfit = (revenue != null && execCost != null)
        ? revenue - execCost
        : null;

    final halfWidth =
        (MediaQuery.of(context).size.width -
            AppSpace.gutter * 2 -
            AppSpace.sm) /
        2;
    final fullWidth = MediaQuery.of(context).size.width - AppSpace.gutter * 2;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.gutter,
        AppSpace.md,
        AppSpace.gutter,
        80,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            s.t(
              'Financial overview of your saved bids',
              'सहेजी बोलियों का वित्तीय अवलोकन',
            ),
            style: AppText.caption.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: AppSpace.lg),
          Wrap(
            spacing: AppSpace.sm,
            runSpacing: AppSpace.sm,
            children: [
              SizedBox(
                width: halfWidth,
                child: _MetricCard(
                  label: s.t('Active Saved Bids', 'सक्रिय सहेजी बोलियाँ'),
                  value: '${active.length}',
                  color: AppColors.brand,
                  actionLabel: s.t('View Saved Bids', 'सहेजी बोलियाँ देखें'),
                  onAction: () => Navigator.pushNamed(context, '/saved-bids'),
                  tooltip: s.t(
                    'Saved bids whose submission deadline has not yet passed.',
                    'सहेजी बोलियाँ जिनकी समय-सीमा नहीं गुज़री।',
                  ),
                ),
              ),
              SizedBox(
                width: halfWidth,
                child: _MetricCard(
                  label: s.t('Total EMD Requirement', 'कुल EMD आवश्यकता'),
                  value: emdDisplay,
                  color: emdColor,
                  sub: s.t(
                    'May be nil for MSME',
                    'MSME के लिए शून्य हो सकता है',
                  ),
                  tooltip: s.t(
                    'Combined EMD across active saved bids. MSME-registered sellers may be exempt.',
                    'सक्रिय बोलियों पर कुल EMD। MSME विक्रेता छूट के पात्र हो सकते हैं।',
                  ),
                ),
              ),
              SizedBox(
                width: halfWidth,
                child: _MetricCard(
                  label: s.t('Est. Execution Cost', 'अनु. निष्पादन लागत'),
                  value: execCost != null
                      ? _money(execCost)
                      : s.t('Not entered', 'दर्ज नहीं'),
                  color: execCost != null ? AppColors.ink : AppColors.textHint,
                  sub: s.t('per unit', 'प्रति इकाई'),
                  actionLabel: s.t('Calculate Costs', 'लागत दर्ज करें'),
                  onAction: () => onTabChange(1),
                  tooltip: s.t(
                    'Sum of costs entered in the Financial tab for active bids.',
                    'Financial टैब में दर्ज लागत का योग।',
                  ),
                ),
              ),
              SizedBox(
                width: halfWidth,
                child: _MetricCard(
                  label: s.t('Potential Revenue', 'संभावित राजस्व'),
                  value: revenue != null
                      ? _money(revenue)
                      : s.t('Not entered', 'दर्ज नहीं'),
                  color: revenue != null ? AppColors.brand : AppColors.textHint,
                  sub: s.t('per unit', 'प्रति इकाई'),
                  tooltip: s.t(
                    'Sum of expected bid amounts entered in the Financial tab. Not guaranteed revenue.',
                    'Financial टैब में दर्ज अपेक्षित बिक्री मूल्यों का योग।',
                  ),
                ),
              ),
              SizedBox(
                width: fullWidth,
                child: _MetricCard(
                  label: s.t('Est. Net Profit', 'अनु. शुद्ध लाभ'),
                  value: netProfit != null
                      ? _money(netProfit)
                      : s.t(
                          'Enter costs and revenue in Financial tab',
                          'Financial टैब में लागत और राजस्व दर्ज करें',
                        ),
                  color: netProfit != null
                      ? (netProfit >= 0 ? AppColors.brand : AppColors.danger)
                      : AppColors.textHint,
                  sub: s.t('per unit', 'प्रति इकाई'),
                  tooltip: s.t(
                    'Potential revenue minus estimated execution costs. Enter data in Financial tab.',
                    'संभावित राजस्व घटाएं अनुमानित निष्पादन लागत।',
                  ),
                ),
              ),
            ],
          ),
          if (execCost == null || revenue == null) ...[
            const SizedBox(height: AppSpace.xl),
            AppCard(
              tone: AppCardTone.muted,
              padding: const EdgeInsets.all(AppSpace.lg),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.lightbulb_outline,
                    size: 16,
                    color: AppColors.info,
                  ),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: Text(
                      s.t(
                        'Open the Financial tab to enter costs and expected revenue for each bid. This will show your execution cost, potential revenue and estimated net profit here.',
                        'प्रत्येक बोली के लिए लागत और अपेक्षित राजस्व दर्ज करने के लिए Financial टैब खोलें। इससे यहाँ निष्पादन लागत, संभावित राजस्व और अनुमानित शुद्ध लाभ दिखेगा।',
                      ),
                      style: AppText.body.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ── Tab 1 — Financial ────────────────────────────────────────────────────────

class _FinancialTab extends StatefulWidget {
  final AppStore store;
  const _FinancialTab({required this.store});
  @override
  State<_FinancialTab> createState() => _FinancialTabState();
}

class _FinancialTabState extends State<_FinancialTab> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) showFinancialQuickInputIfNeeded(context, widget.store);
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final bids = s.savedBids;

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.gutter,
        AppSpace.md,
        AppSpace.gutter,
        80,
      ),
      itemCount: bids.length,
      separatorBuilder: (_, i) => const SizedBox(height: AppSpace.md),
      itemBuilder: (context, i) =>
          _BidFinancialCard(store: s, row: bids[i], startExpanded: true),
    );
  }
}

class _BidFinancialCard extends StatefulWidget {
  final AppStore store;
  final Map<String, dynamic> row;
  final bool startExpanded;
  const _BidFinancialCard({
    required this.store,
    required this.row,
    this.startExpanded = false,
  });
  @override
  State<_BidFinancialCard> createState() => _BidFinancialCardState();
}

class _BidFinancialCardState extends State<_BidFinancialCard>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  late bool _expanded;
  bool _saved = false; // true once explicitly saved this session
  bool _saving = false; // true while a save is in flight
  bool _syncFailed =
      false; // signed in, but the last save never reached Supabase
  bool _loadedFromStore = false; // guards one-time reload when store arrives

  // All cost field controllers owned by this state
  final Map<String, TextEditingController> _costCtrls = {};
  late TextEditingController _sellingCtrl;
  final List<TextEditingController> _extraLabels = [];
  final List<TextEditingController> _extraAmounts = [];

  static const _costFields = [
    ('procurement_cost', 'Procurement Costs', 'खरीद लागत'),
    ('labour_cost', 'Labour & Manufacturing Costs', 'श्रम एवं निर्माण लागत'),
    ('packaging_cost', 'Packaging Costs', 'पैकेजिंग लागत'),
    ('logistics_cost', 'Logistics Costs', 'रसद लागत'),
    ('installation_cost', 'Installation Costs', 'स्थापना लागत'),
    ('taxes_cost', 'Taxes (non-recoverable)', 'कर (अपूरणीय)'),
    ('compliance_cost', 'Compliance Costs', 'अनुपालन लागत'),
    ('warranty_cost', 'Warranty Costs', 'वारंटी लागत'),
    ('financing_cost', 'Financing Costs', 'वित्तपोषण लागत'),
    ('other_cost', 'Other Costs', 'अन्य लागत'),
  ];

  // Live totals computed from controllers (update on every keystroke)
  num get _liveCost {
    num sum = 0;
    for (final (key, _, _) in _costFields) {
      sum += num.tryParse(_costCtrls[key]?.text ?? '') ?? 0;
    }
    for (final c in _extraAmounts) {
      sum += num.tryParse(c.text) ?? 0;
    }
    return sum;
  }

  num get _liveRevenue => num.tryParse(_sellingCtrl.text) ?? 0;

  void _onAnyField() => setState(() {});

  @override
  void initState() {
    super.initState();
    _expanded = widget.startExpanded;
    // Create controllers (possibly empty if store hasn't loaded from DB yet)
    for (final (key, _, _) in _costFields) {
      final ctrl = TextEditingController();
      ctrl.addListener(_onAnyField);
      _costCtrls[key] = ctrl;
    }
    _sellingCtrl = TextEditingController();
    _sellingCtrl.addListener(_onAnyField);
    // Fill from store now (may already have data if load completed before build)
    _fillControllersFromStore();
    // Also listen for future store updates (e.g. loadAnalyticsData completing)
    widget.store.addListener(_onStoreUpdate);
  }

  void _fillControllersFromStore() {
    final ad = widget.store.getAnalyticsDatum(_sourceId(widget.row));
    final hasData =
        _totalCost(ad) > 0 || (ad['selling_price'] as num? ?? 0) > 0;
    if (!hasData) {
      // Pre-fill from quick-input defaults if available, without marking
      // _loadedFromStore — real data has not been entered yet.
      final sp = widget.store.defaultQuickSP;
      final cp = widget.store.defaultQuickCP;
      if (sp > 0) _sellingCtrl.text = sp.toStringAsFixed(0);
      if (cp > 0) _costCtrls['other_cost']!.text = cp.toStringAsFixed(0);
      return;
    }
    for (final (key, _, _) in _costFields) {
      _costCtrls[key]!.text = (ad[key] as num?)?.toString() ?? '';
    }
    _sellingCtrl.text = (ad['selling_price'] as num?)?.toString() ?? '';
    // Reload extra cost rows
    for (final c in _extraLabels) {
      c.dispose();
    }
    for (final c in _extraAmounts) {
      c.removeListener(_onAnyField);
      c.dispose();
    }
    _extraLabels.clear();
    _extraAmounts.clear();
    _loadExtraControllers(ad);
    _saved = true;
    _loadedFromStore = true;
  }

  void _onStoreUpdate() {
    if (_loadedFromStore) return; // already filled, don't overwrite user edits
    _fillControllersFromStore();
    if (_loadedFromStore) setState(() {}); // trigger rebuild once data arrives
  }

  void _loadExtraControllers(Map<String, dynamic> ad) {
    final raw = ad['extra_costs_json'] as String? ?? '[]';
    try {
      final list = jsonDecode(raw) as List;
      for (final item in list) {
        _extraLabels.add(
          TextEditingController(text: item['label'] as String? ?? ''),
        );
        final amountCtrl = TextEditingController(
          text: (item['amount'] as num?)?.toString() ?? '',
        );
        amountCtrl.addListener(_onAnyField);
        _extraAmounts.add(amountCtrl);
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    widget.store.removeListener(_onStoreUpdate);
    for (final c in _costCtrls.values) {
      c.removeListener(_onAnyField);
      c.dispose();
    }
    _sellingCtrl.removeListener(_onAnyField);
    _sellingCtrl.dispose();
    for (final c in _extraLabels) {
      c.dispose();
    }
    for (final c in _extraAmounts) {
      c.removeListener(_onAnyField);
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _saveAll() async {
    final sourceId = _sourceId(widget.row);
    final data = <String, dynamic>{};
    for (final (key, _, _) in _costFields) {
      data[key] = (num.tryParse(_costCtrls[key]!.text) ?? 0).clamp(
        0,
        double.infinity,
      );
    }
    data['selling_price'] = (num.tryParse(_sellingCtrl.text) ?? 0).clamp(
      0,
      double.infinity,
    );
    final extras = <Map<String, dynamic>>[];
    for (var i = 0; i < _extraLabels.length; i++) {
      final label = _extraLabels[i].text.trim();
      final amount = num.tryParse(_extraAmounts[i].text);
      if (label.isNotEmpty || (amount != null && amount > 0)) {
        extras.add({'label': label, 'amount': amount});
      }
    }
    data['extra_costs_json'] = jsonEncode(extras);
    _loadedFromStore = true; // prevent store listener from overwriting edits
    setState(() {
      _saving = true;
      _syncFailed = false;
    });
    final synced = await widget.store.saveAnalyticsDatum(sourceId, data);
    if (!mounted) return;
    final failedWhileSignedIn = !synced && widget.store.signedIn;
    setState(() {
      _saving = false;
      _saved = true;
      _syncFailed = failedWhileSignedIn;
    });
    _showMarginSummary();
    if (failedWhileSignedIn) _showSyncFailedSnackBar();
  }

  void _showSyncFailedSnackBar() {
    final s = widget.store;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          s.t(
            'Saved on this device. Cloud sync failed.',
            'इस डिवाइस पर सहेजा गया। क्लाउड सिंक विफल रहा।',
          ),
        ),
        action: SnackBarAction(
          label: s.t('Retry', 'फिर कोशिश करें'),
          onPressed: _saveAll,
        ),
      ),
    );
  }

  void _showMarginSummary() {
    final s = widget.store;
    final cost = _liveCost;
    final rev = _liveRevenue;
    if (cost == 0 && rev == 0) return;
    final profit = rev - cost;
    final margin = rev > 0 ? ((profit / rev) * 100).toStringAsFixed(1) : null;
    final isProfit = profit >= 0;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: AppRadius.sheet),
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.gutter,
          AppSpace.lg,
          AppSpace.gutter,
          AppSpace.xl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  isProfit ? Icons.trending_up : Icons.trending_down,
                  color: isProfit ? AppColors.brand : AppColors.danger,
                ),
                const SizedBox(width: AppSpace.sm),
                Text(
                  s.t('Profit Margin Summary', 'लाभ मार्जिन सारांश'),
                  style: AppText.h3,
                ),
              ],
            ),
            const SizedBox(height: AppSpace.lg),
            _SummaryRow(
              label: s.t('Total Cost', 'कुल लागत'),
              value: _money(cost),
              color: AppColors.textSecondary,
            ),
            const SizedBox(height: AppSpace.sm),
            _SummaryRow(
              label: s.t('Revenue (Bid Price)', 'राजस्व (बोली मूल्य)'),
              value: _money(rev),
              color: AppColors.textSecondary,
            ),
            const Divider(height: AppSpace.lg),
            _SummaryRow(
              label: s.t('Net Profit', 'शुद्ध लाभ'),
              value: _money(profit),
              color: isProfit ? AppColors.brand : AppColors.danger,
              bold: true,
            ),
            if (margin != null) ...[
              const SizedBox(height: AppSpace.sm),
              _SummaryRow(
                label: s.t('Profit Margin', 'लाभ मार्जिन'),
                value: '$margin%',
                color: isProfit ? AppColors.brand : AppColors.danger,
                bold: true,
              ),
            ],
            const SizedBox(height: AppSpace.xl),
            AppButton(
              label: s.t('Got it', 'ठीक है'),
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDelete(BuildContext context) {
    final s = widget.store;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: AppRadius.sheet),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(AppSpace.gutter),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              s.t('Delete financial data?', 'वित्तीय डेटा हटाएँ?'),
              style: AppText.h3,
            ),
            const SizedBox(height: AppSpace.sm),
            Text(
              s.t(
                'All costs and revenue data for this bid will be cleared. This cannot be undone.',
                'इस बोली की सभी लागत और राजस्व जानकारी हट जाएगी। यह क्रिया वापस नहीं की जा सकती।',
              ),
              style: AppText.body.copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: AppSpace.xl),
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: s.t('Cancel', 'रद्द करें'),
                    variant: AppButtonVariant.secondary,
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: AppButton(
                    label: s.t('Delete', 'हटाएँ'),
                    danger: true,
                    onPressed: () {
                      Navigator.pop(context);
                      _deleteAll();
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.md),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteAll() async {
    final sourceId = _sourceId(widget.row);
    final empty = <String, dynamic>{};
    for (final (key, _, _) in _costFields) {
      empty[key] = null;
    }
    empty['selling_price'] = null;
    empty['extra_costs_json'] = '[]';
    setState(() => _saving = true);
    final synced = await widget.store.saveAnalyticsDatum(sourceId, empty);
    if (!mounted) return;
    final failedWhileSignedIn = !synced && widget.store.signedIn;
    // Reset all controllers
    for (final (key, _, _) in _costFields) {
      _costCtrls[key]!.text = '';
    }
    _sellingCtrl.text = '';
    for (final c in _extraLabels) {
      c.dispose();
    }
    for (final c in _extraAmounts) {
      c.removeListener(_onAnyField);
      c.dispose();
    }
    _extraLabels.clear();
    _extraAmounts.clear();
    setState(() {
      _saving = false;
      _saved = false;
      _syncFailed = false;
    });
    if (failedWhileSignedIn) {
      final s = widget.store;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            s.t(
              'Deleted on this device. Cloud sync failed.',
              'इस डिवाइस पर हटाया गया। क्लाउड सिंक विफल रहा।',
            ),
          ),
          action: SnackBarAction(
            label: s.t('Retry', 'फिर कोशिश करें'),
            onPressed: _deleteAll,
          ),
        ),
      );
    }
  }

  void _addExtraCost() {
    final amountCtrl = TextEditingController();
    amountCtrl.addListener(_onAnyField);
    setState(() {
      _extraLabels.add(TextEditingController());
      _extraAmounts.add(amountCtrl);
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context); // required by AutomaticKeepAliveClientMixin
    final s = widget.store;

    // Live totals from controllers (updates on every keystroke)
    final cost = _liveCost;
    final sp = _liveRevenue;
    final profit = sp > 0 || cost > 0 ? sp - cost : null;
    final margin = sp > 0 ? ((profit! / sp) * 100).toStringAsFixed(1) : null;
    final b = _bid(widget.row);
    final ca = DateTime.tryParse(b['closes_at'] as String? ?? '');

    return AppCard(
      padding: const EdgeInsets.all(AppSpace.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _title(widget.row),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.bodyStrong,
                ),
              ),
              if (_saving)
                const Padding(
                  padding: EdgeInsets.only(left: AppSpace.sm),
                  child: SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              else if (_syncFailed)
                Padding(
                  padding: const EdgeInsets.only(left: AppSpace.sm),
                  child: GestureDetector(
                    onTap: _saveAll,
                    child: Tooltip(
                      message: s.t(
                        'Not synced — tap to retry',
                        'सिंक नहीं हुआ — फिर कोशिश करने के लिए टैप करें',
                      ),
                      child: const Icon(
                        Icons.cloud_off_outlined,
                        size: 16,
                        color: AppColors.warning,
                      ),
                    ),
                  ),
                )
              else if (_saved)
                Padding(
                  padding: const EdgeInsets.only(left: AppSpace.sm),
                  child: Icon(
                    s.signedIn
                        ? Icons.check_circle
                        : Icons.check_circle_outline,
                    size: 16,
                    color: s.signedIn ? AppColors.brand : AppColors.textHint,
                  ),
                ),
            ],
          ),
          if (ca != null) ...[
            const SizedBox(height: AppSpace.xs),
            Text(
              '${s.t('Closes', 'बंद होता है')}: ${_fmt(ca)}',
              style: AppText.caption.copyWith(color: AppColors.textHint),
            ),
          ],
          const SizedBox(height: AppSpace.md),
          Row(
            children: [
              Expanded(
                child: _SummaryChip(
                  s.t('Cost', 'लागत'),
                  cost > 0 ? _money(cost) : '—',
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: _SummaryChip(
                  s.t('Revenue', 'राजस्व'),
                  sp > 0 ? _money(sp) : '—',
                  color: sp > 0 ? AppColors.brand : null,
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: _SummaryChip(
                  s.t('Profit', 'लाभ'),
                  profit != null ? _money(profit) : '—',
                  color: profit != null
                      ? (profit >= 0 ? AppColors.brand : AppColors.danger)
                      : null,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          GestureDetector(
            onTap: () => setState(() => _expanded = !_expanded),
            child: Row(
              children: [
                Text(
                  _expanded
                      ? s.t('Hide details', 'विवरण छुपाएँ')
                      : _saved
                      ? s.t('Edit Costs', 'लागत संपादित करें')
                      : s.t('Enter Costs', 'लागत दर्ज करें'),
                  style: AppText.label.copyWith(color: AppColors.brand),
                ),
                Icon(
                  _expanded ? Icons.expand_less : Icons.expand_more,
                  size: 18,
                  color: AppColors.brand,
                ),
              ],
            ),
          ),
          if (_expanded) ...[
            const SizedBox(height: AppSpace.lg),
            Text(
              s.t('Execution Costs', 'निष्पादन लागत'),
              style: AppText.caption.copyWith(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpace.sm),
            for (final (key, en, hi) in _costFields)
              _CostField(label: s.t(en, hi), controller: _costCtrls[key]!),
            for (var i = 0; i < _extraLabels.length; i++)
              _ExtraCostRow(
                labelCtrl: _extraLabels[i],
                amountCtrl: _extraAmounts[i],
                index: i + 1,
                onChanged: () {},
              ),
            GestureDetector(
              onTap: _addExtraCost,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.add_circle_outline,
                      size: 16,
                      color: AppColors.brand,
                    ),
                    const SizedBox(width: AppSpace.xs),
                    Text(
                      s.t('Add Other Cost', 'अन्य लागत जोड़ें'),
                      style: AppText.label.copyWith(color: AppColors.brand),
                    ),
                  ],
                ),
              ),
            ),
            const Divider(height: AppSpace.xl),
            Text(
              s.t('Expected Revenue', 'अपेक्षित राजस्व'),
              style: AppText.caption.copyWith(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpace.sm),
            _CostField(
              label: s.t(
                'Expected Bid / Selling Amount',
                'अपेक्षित बोली / बिक्री राशि',
              ),
              controller: _sellingCtrl,
            ),
            if (margin != null) ...[
              const SizedBox(height: AppSpace.sm),
              Row(
                children: [
                  Icon(
                    double.parse(margin) >= 0
                        ? Icons.trending_up
                        : Icons.trending_down,
                    size: 15,
                    color: double.parse(margin) >= 0
                        ? AppColors.brand
                        : AppColors.danger,
                  ),
                  const SizedBox(width: AppSpace.xs),
                  Text(
                    s.t('Profit Margin: $margin%', 'लाभ मार्जिन: $margin%'),
                    style: AppText.bodyStrong.copyWith(
                      color: double.parse(margin) >= 0
                          ? AppColors.brand
                          : AppColors.danger,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: AppSpace.md),
            ReassuranceNote(
              s.t(
                'Enter only non-recoverable costs. Recoverable GST (input tax credit) should not be included as an expense.',
                'केवल अप्रतिदेय लागत दर्ज करें। वसूली योग्य GST (इनपुट टैक्स क्रेडिट) को खर्च में शामिल न करें।',
              ),
            ),
            const SizedBox(height: AppSpace.lg),
            // ── Save / Delete action row ──────────────────────────────
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: s.t('Save', 'सहेजें'),
                    icon: Icons.save_outlined,
                    loading: _saving,
                    onPressed: _saving ? null : _saveAll,
                  ),
                ),
                const SizedBox(width: AppSpace.sm),
                AppButton(
                  label: s.t('Delete', 'हटाएँ'),
                  icon: Icons.delete_outline,
                  variant: AppButtonVariant.secondary,
                  danger: true,
                  expand: false,
                  onPressed: () => _confirmDelete(context),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ExtraCostRow extends StatelessWidget {
  final TextEditingController labelCtrl;
  final TextEditingController amountCtrl;
  final int index;
  final VoidCallback onChanged;
  const _ExtraCostRow({
    required this.labelCtrl,
    required this.amountCtrl,
    required this.index,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            flex: 3,
            child: TextField(
              controller: labelCtrl,
              decoration: InputDecoration(
                hintText: 'Cost $index name',
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.sm,
                  vertical: AppSpace.sm,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
                isDense: true,
              ),
              onSubmitted: (_) => onChanged(),
              onEditingComplete: onChanged,
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            flex: 3,
            child: TextField(
              controller: amountCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
              ],
              decoration: InputDecoration(
                prefixText: '₹ ',
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.sm,
                  vertical: AppSpace.sm,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
                isDense: true,
              ),
              onSubmitted: (_) => onChanged(),
              onEditingComplete: onChanged,
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryChip extends StatelessWidget {
  final String label;
  final String value;
  final Color? color;
  const _SummaryChip(this.label, this.value, {this.color});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpace.sm,
      vertical: AppSpace.sm,
    ),
    decoration: BoxDecoration(
      color: AppColors.surfaceMuted,
      borderRadius: BorderRadius.circular(AppRadius.sm),
    ),
    child: Column(
      children: [
        Text(label, style: AppText.caption),
        const SizedBox(height: 2),
        Text(
          value,
          style: AppText.label.copyWith(
            color: color ?? AppColors.ink,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final bool bold;

  const _SummaryRow({
    required this.label,
    required this.value,
    required this.color,
    this.bold = false,
  });

  @override
  Widget build(BuildContext context) {
    final style = bold ? AppText.bodyStrong : AppText.body;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: style.copyWith(color: AppColors.textSecondary)),
        Text(value, style: style.copyWith(color: color)),
      ],
    );
  }
}

class _CostField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  const _CostField({required this.label, required this.controller});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpace.sm),
    child: Row(
      children: [
        SizedBox(
          width: 120,
          child: Text(
            label,
            style: AppText.caption,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: TextField(
            controller: controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
            ],
            decoration: InputDecoration(
              prefixText: '₹ ',
              suffixText: '/unit',
              contentPadding: const EdgeInsets.symmetric(
                horizontal: AppSpace.sm,
                vertical: AppSpace.sm,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.sm),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.sm),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              isDense: true,
            ),
          ),
        ),
      ],
    ),
  );
}

// ── Tab 2 — Deadlines / Urgency Board ────────────────────────────────────────

class _UrgencyTab extends StatelessWidget {
  final AppStore store;
  final void Function(int) onTabChange;
  const _UrgencyTab({required this.store, required this.onTabChange});

  static const _groups = [
    (3, 'Closing soon', 'जल्द बंद', AppColors.danger),
    (7, 'This week', 'इस सप्ताह', AppColors.warning),
    (30, 'This month', 'इस माह', AppColors.brand),
    (999999, 'Later', 'बाद में', AppColors.textHint),
  ];

  @override
  Widget build(BuildContext context) {
    final s = store;
    final now = DateTime.now();

    // Bucket bids by days-to-close
    final grouped = <int, List<Map<String, dynamic>>>{
      0: [],
      1: [],
      2: [],
      3: [],
    };
    for (final r in s.savedBids) {
      final b = _bid(r);
      final ca = DateTime.tryParse(b['closes_at'] as String? ?? '');
      final days = ca == null ? 999999 : ca.difference(now).inDays;
      if (days <= 3) {
        grouped[0]!.add(r);
      } else if (days <= 7) {
        grouped[1]!.add(r);
      } else if (days <= 30) {
        grouped[2]!.add(r);
      } else {
        grouped[3]!.add(r);
      }
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.gutter,
        AppSpace.md,
        AppSpace.gutter,
        80,
      ),
      itemCount: _groups.length,
      itemBuilder: (context, gi) {
        final (maxDays, enLabel, hiLabel, headerColor) = _groups[gi];
        final bids = grouped[gi]!;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(
                top: AppSpace.lg,
                bottom: AppSpace.sm,
              ),
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: headerColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: AppSpace.xs),
                  Text(
                    s.t(enLabel, hiLabel),
                    style: AppText.label.copyWith(
                      color: headerColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: AppSpace.xs),
                  Text(
                    '(${bids.length})',
                    style: AppText.caption.copyWith(
                      color: AppColors.textHint,
                    ),
                  ),
                ],
              ),
            ),
            if (bids.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.md),
                child: Text(
                  s.t('No bids in this group', 'इस समूह में कोई बोली नहीं'),
                  style: AppText.caption.copyWith(color: AppColors.textHint),
                ),
              )
            else
              for (final r in bids) ...[
                _UrgencyBidCard(
                  store: s,
                  row: r,
                  onEnterCosts: () => onTabChange(1),
                ),
                const SizedBox(height: AppSpace.sm),
              ],
          ],
        );
      },
    );
  }
}

class _UrgencyBidCard extends StatelessWidget {
  final AppStore store;
  final Map<String, dynamic> row;
  final VoidCallback onEnterCosts;
  const _UrgencyBidCard({
    required this.store,
    required this.row,
    required this.onEnterCosts,
  });

  @override
  Widget build(BuildContext context) {
    final s = store;
    final b = _bid(row);
    final ca = DateTime.tryParse(b['closes_at'] as String? ?? '');
    final days = ca?.difference(DateTime.now()).inDays;
    final ad = s.getAnalyticsDatum(_sourceId(row));
    final cost = _totalCost(ad);
    final sp = (ad['selling_price'] as num?) ?? 0;
    final hasData = cost > 0 || sp > 0;
    final profit = hasData ? sp - cost : null;

    final dayLabel = days == null
        ? null
        : days <= 0
        ? s.t('Closing today', 'आज बंद')
        : '$days ${s.t('days left', 'दिन बचे')}';

    final dayColor = days == null
        ? AppColors.textHint
        : days <= 3
        ? AppColors.danger
        : days <= 7
        ? AppColors.warning
        : AppColors.brand;

    return AppCard(
      padding: const EdgeInsets.all(AppSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  _title(row),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.bodyStrong,
                ),
              ),
              if (dayLabel != null) ...[
                const SizedBox(width: AppSpace.sm),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.sm,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: dayColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Text(
                    dayLabel,
                    style: AppText.caption.copyWith(
                      color: dayColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          Row(
            children: [
              Expanded(
                child: _SummaryChip(
                  s.t('Cost', 'लागत'),
                  cost > 0 ? _money(cost) : '—',
                ),
              ),
              const SizedBox(width: AppSpace.xs),
              Expanded(
                child: _SummaryChip(
                  s.t('Revenue', 'राजस्व'),
                  sp > 0 ? _money(sp) : '—',
                  color: sp > 0 ? AppColors.brand : null,
                ),
              ),
              const SizedBox(width: AppSpace.xs),
              Expanded(
                child: _SummaryChip(
                  s.t('Profit', 'लाभ'),
                  profit != null ? _money(profit) : '—',
                  color: profit != null
                      ? (profit >= 0 ? AppColors.brand : AppColors.danger)
                      : null,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          GestureDetector(
            onTap: hasData ? null : onEnterCosts,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  hasData ? Icons.check_circle_outline : Icons.edit_outlined,
                  size: 14,
                  color: hasData ? AppColors.brand : AppColors.textSecondary,
                ),
                const SizedBox(width: 4),
                Text(
                  hasData
                      ? s.t('Ready', 'तैयार')
                      : s.t('Enter costs', 'लागत दर्ज करें'),
                  style: AppText.caption.copyWith(
                    color: hasData
                        ? AppColors.brand
                        : AppColors.textSecondary,
                    fontWeight: hasData ? FontWeight.w600 : FontWeight.normal,
                    decoration: hasData ? null : TextDecoration.underline,
                  ),
                ),
                if (!hasData) ...[
                  const SizedBox(width: 2),
                  Icon(
                    Icons.arrow_forward,
                    size: 12,
                    color: AppColors.textSecondary,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
