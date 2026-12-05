import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/motion.dart';
import '../core/tokens.dart';
import '../data/app_store.dart';

/// Shows a one-time bottom sheet on the first visit to the Financial tab.
/// Collects a typical Selling Price and Cost Price, then pre-fills all
/// bid cards that have no data yet. Dismissed permanently once seen.
Future<void> showFinancialQuickInputIfNeeded(
  BuildContext context,
  AppStore store,
) async {
  if (store.savedBids.isEmpty) return;
  if (store.seenFinancialQuickInput) return;

  await store.markFinancialQuickInputSeen(); // mark before show prevents re-show
  if (!context.mounted) return;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _QuickInputSheet(store: store),
  );
}

class _QuickInputSheet extends StatefulWidget {
  final AppStore store;
  const _QuickInputSheet({required this.store});
  @override
  State<_QuickInputSheet> createState() => _QuickInputSheetState();
}

class _QuickInputSheetState extends State<_QuickInputSheet> {
  final _spCtrl = TextEditingController();
  final _cpCtrl = TextEditingController();

  num get _sp => num.tryParse(_spCtrl.text) ?? 0;
  num get _cp => num.tryParse(_cpCtrl.text) ?? 0;
  num get _profit => _sp - _cp;
  String? get _margin =>
      _sp > 0 ? ((_profit / _sp) * 100).toStringAsFixed(1) : null;
  bool get _hasValues => _sp > 0 || _cp > 0;

  @override
  void initState() {
    super.initState();
    _spCtrl.addListener(() => setState(() {}));
    _cpCtrl.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _spCtrl.dispose();
    _cpCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final s = widget.store;
    await s.setQuickDefaults(_sp.toDouble(), _cp.toDouble());
    // Persist to analytics rows for all saved bids that have no data yet.
    for (final r in s.savedBids) {
      final sid = (r['source_id'] as String? ?? '').trim();
      if (sid.isEmpty) continue;
      final existing = s.getAnalyticsDatum(sid);
      final alreadyHasData =
          ((existing['selling_price'] as num?) ?? 0) > 0 ||
          ((existing['quick_total_cost'] as num?) ?? 0) > 0;
      if (alreadyHasData) continue;
      await s.saveAnalyticsDatum(sid, {
        'selling_price': _sp,
        'quick_total_cost': _cp,
      });
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final isProfit = _profit >= 0;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        margin: const EdgeInsets.fromLTRB(
          AppSpace.sm,
          0,
          AppSpace.sm,
          AppSpace.sm,
        ),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: AppRadius.card,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.gutter,
            AppSpace.xl,
            AppSpace.gutter,
            AppSpace.xl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(AppSpace.sm),
                    decoration: BoxDecoration(
                      color: AppColors.brandTint,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: const Icon(
                      Icons.calculate_outlined,
                      color: AppColors.brand,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: AppSpace.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.t('Quick Cost Estimate', 'त्वरित लागत अनुमान'),
                          style: AppText.h3,
                        ),
                        Text(
                          s.t(
                            'Pre-fill your saved bids with typical figures',
                            'अपनी सहेजी बोलियों को सामान्य आँकड़ों से भरें',
                          ),
                          style: AppText.caption.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.xl),

              // SP field
              Text(
                s.t('Expected Selling Price', 'अपेक्षित बिक्री मूल्य'),
                style: AppText.label,
              ),
              const SizedBox(height: AppSpace.xs),
              TextField(
                controller: _spCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
                ],
                decoration: InputDecoration(
                  prefixText: '₹ ',
                  hintText: '0',
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.md,
                    vertical: AppSpace.md,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    borderSide: const BorderSide(
                      color: AppColors.brand,
                      width: 1.5,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpace.md),

              // CP field
              Text(
                s.t('Total Cost', 'कुल लागत'),
                style: AppText.label,
              ),
              const SizedBox(height: AppSpace.xs),
              TextField(
                controller: _cpCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
                ],
                decoration: InputDecoration(
                  prefixText: '₹ ',
                  hintText: '0',
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.md,
                    vertical: AppSpace.md,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    borderSide: const BorderSide(
                      color: AppColors.brand,
                      width: 1.5,
                    ),
                  ),
                ),
              ),

              // Live profit/margin result
              AnimatedSize(
                duration: Motion.of(context, Motion.fast),
                curve: Motion.enter,
                child: _hasValues
                    ? Padding(
                        padding: const EdgeInsets.only(top: AppSpace.lg),
                        child: Container(
                          padding: const EdgeInsets.all(AppSpace.md),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceMuted,
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: _ResultTile(
                                  label: s.t('Profit', 'लाभ'),
                                  value:
                                      '₹${_profit.toStringAsFixed(0)}',
                                  color: isProfit
                                      ? AppColors.brand
                                      : AppColors.danger,
                                ),
                              ),
                              if (_margin != null) ...[
                                const SizedBox(width: AppSpace.sm),
                                Expanded(
                                  child: _ResultTile(
                                    label: s.t('Margin', 'मार्जिन'),
                                    value: '$_margin%',
                                    color: double.parse(_margin!) >= 0
                                        ? AppColors.brand
                                        : AppColors.danger,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),

              const SizedBox(height: AppSpace.xl),

              // Buttons
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: _hasValues ? _save : null,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.brand,
                        foregroundColor: AppColors.surface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                        ),
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpace.md,
                        ),
                      ),
                      child: Text(
                        s.t('Save & Continue', 'सहेजें और जारी रखें'),
                        style: AppText.label.copyWith(
                          color: AppColors.surface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpace.md),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(
                      s.t('Skip', 'छोड़ें'),
                      style: AppText.label.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ResultTile extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _ResultTile({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(
        label,
        style: AppText.caption.copyWith(color: AppColors.textSecondary),
      ),
      const SizedBox(height: 2),
      Text(
        value,
        style: AppText.bodyStrong.copyWith(color: color),
      ),
    ],
  );
}
