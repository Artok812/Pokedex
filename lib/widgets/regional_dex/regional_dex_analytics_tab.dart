import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../models/regional_dex.dart';
import '../../utils/app_colors.dart';
import '../../widgets/type_badge.dart';
import 'dex_entry_pills.dart';

class RegionalDexAnalyticsTab extends StatefulWidget {
  final List<CatalogPokemonEntry> sequenceEntries;
  final BstTier? activeBstTier;
  final String? activeTypeFilter;
  final ValueChanged<BstTier> onTapBstTier;
  final ValueChanged<String> onTapType;
  final VoidCallback onViewRegional;
  final VoidCallback onViewMega;

  const RegionalDexAnalyticsTab({
    super.key,
    required this.sequenceEntries,
    required this.activeBstTier,
    required this.activeTypeFilter,
    required this.onTapBstTier,
    required this.onTapType,
    required this.onViewRegional,
    required this.onViewMega,
  });

  @override
  State<RegionalDexAnalyticsTab> createState() =>
      _RegionalDexAnalyticsTabState();
}

class _RegionalDexAnalyticsTabState extends State<RegionalDexAnalyticsTab> {
  bool _primaryTypesOnly = false;

  @override
  Widget build(BuildContext context) {
    final entries = widget.sequenceEntries;
    final total = entries.length;
    final fakeCount = entries.where((e) => e.isCustom).length;
    final offCount = total - fakeCount;
    final regCount = entries.where((e) => e.isRegional).length;
    final megaCount = entries.where((e) => e.isMega).length;

    final bsts = entries.map((e) => e.bst).toList();
    final avgBst = total == 0
        ? 0
        : (bsts.reduce((a, b) => a + b) / total).round();
    final minBst = total == 0 ? 0 : bsts.reduce(math.min);
    final maxBst = total == 0 ? 0 : bsts.reduce(math.max);

    final regPct = total == 0 ? 0 : ((regCount / total) * 100).round();
    final megaPct = total == 0 ? 0 : ((megaCount / total) * 100).round();
    final fakeRatio = total == 0 ? 0.5 : (fakeCount / total);

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
      children: [
        // 1. 2x2 KPI Summary Grid (compact height across portrait & wide viewports)
        Row(
          children: [
            Expanded(
              child: _buildKpiCard(
                title: 'TOTAL ROSTER',
                trailingText:
                    total == 0 ? 'Empty' : '#001–${formatRegionalId(total)}',
                value: '$total',
                valueColor: Colors.white,
                subtitle: '${fakeCount}F / ${offCount}O',
                bottomWidget: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: SizedBox(
                    height: 6,
                    child: Row(
                      children: [
                        Expanded(
                          flex: math.max(1, (fakeRatio * 100).round()),
                          child: Container(color: const Color(0xFFC084FC)),
                        ),
                        Expanded(
                          flex: math.max(1, ((1 - fakeRatio) * 100).round()),
                          child: Container(color: const Color(0xFF60A5FA)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildKpiCard(
                title: 'REGIONAL FORMS',
                trailingActionLabel: 'View',
                onTrailingAction: total > 0 ? widget.onViewRegional : null,
                value: '$regCount',
                valueColor: const Color(0xFFFBBF24),
                subtitle: '$regPct% of roster',
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _buildKpiCard(
                title: 'MEGA EVOS',
                trailingActionLabel: 'View',
                onTrailingAction: total > 0 ? widget.onViewMega : null,
                value: '$megaCount',
                valueColor: const Color(0xFFFB7185),
                subtitle: '$megaPct% of roster',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildKpiCard(
                title: 'AVERAGE BST',
                trailingText: 'Mean',
                value: '$avgBst',
                valueColor: const Color(0xFF34D399),
                subtitle: total == 0 ? '—' : 'Range $minBst–$maxBst',
              ),
            ),
          ],
        ),

        const SizedBox(height: 14),

        // 2. BST Distribution Bar Graph
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'BST DISTRIBUTION',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                    ),
                  ),
                  Text(
                    'Tap bar to filter',
                    style: TextStyle(color: Colors.grey[400], fontSize: 11),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ..._buildBstBars(entries, total),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // 3. 18-Type Breakdown
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      '18-TYPE BREAKDOWN',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                  ToggleButtons(
                    isSelected: [!_primaryTypesOnly, _primaryTypesOnly],
                    onPressed: (index) {
                      setState(() => _primaryTypesOnly = index == 1);
                    },
                    borderRadius: BorderRadius.circular(8),
                    constraints: const BoxConstraints(
                      minHeight: 28,
                      minWidth: 74,
                    ),
                    selectedColor: Colors.black,
                    fillColor: AppColors.accent,
                    color: Colors.grey[400],
                    borderColor: Colors.white.withValues(alpha: 0.14),
                    selectedBorderColor: AppColors.accent,
                    textStyle: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                    children: const [
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: 6),
                        child: Text('All Typings'),
                      ),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: 6),
                        child: Text('Primary Only'),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ..._buildTypeBars(entries, total),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildKpiCard({
    required String title,
    String? trailingText,
    String? trailingActionLabel,
    VoidCallback? onTrailingAction,
    required String value,
    required Color valueColor,
    required String subtitle,
    Widget? bottomWidget,
  }) {
    return Container(
      height: 98,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: Colors.grey[400],
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.4,
                ),
              ),
              if (trailingActionLabel != null)
                GestureDetector(
                  onTap: onTrailingAction,
                  child: Text(
                    trailingActionLabel,
                    style: const TextStyle(
                      color: AppColors.accent,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                )
              else if (trailingText != null)
                Text(
                  trailingText,
                  style: TextStyle(color: Colors.grey[400], fontSize: 10),
                ),
            ],
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                value,
                style: TextStyle(
                  color: valueColor,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Flexible(
                child: Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Colors.grey[400], fontSize: 11),
                ),
              ),
            ],
          ),
          if (bottomWidget != null) bottomWidget else const SizedBox(height: 4),
        ],
      ),
    );
  }

  List<Widget> _buildBstBars(List<CatalogPokemonEntry> entries, int total) {
    final counts = <BstTier, int>{
      for (final t in BstTier.defaults)
        t: entries.where((e) => t.contains(e.bst)).length,
    };
    final maxCount = math.max(1, counts.values.fold(0, math.max));

    const tierColors = {
      'LT_350': Color(0xFF94A3B8),
      '350_449': Color(0xFF60A5FA),
      '450_519': Color(0xFF34D399),
      '520_579': Color(0xFFFFD600),
      '580_PLUS': Color(0xFFFB7185),
    };

    return BstTier.defaults.map((tier) {
      final count = counts[tier] ?? 0;
      final ratio = count / maxCount;
      final pct = total == 0 ? 0 : ((count / total) * 100).round();
      final selected = widget.activeBstTier?.id == tier.id;
      final color = tierColors[tier.id] ?? AppColors.primary;

      return InkWell(
        onTap: () => widget.onTapBstTier(tier),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.accent.withValues(alpha: 0.14)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: selected ? Border.all(color: AppColors.accent) : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    tier.label,
                    style: TextStyle(
                      color: selected ? AppColors.accent : Colors.grey[300],
                      fontSize: 12,
                      fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                    ),
                  ),
                  Text(
                    '$count ($pct%)',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: ratio,
                  minHeight: 7,
                  backgroundColor: AppColors.background,
                  valueColor: AlwaysStoppedAnimation<Color>(color),
                ),
              ),
            ],
          ),
        ),
      );
    }).toList();
  }

  List<Widget> _buildTypeBars(List<CatalogPokemonEntry> entries, int total) {
    final counts = <String, int>{
      for (final t in TypeColors.colors.keys) t: 0,
    };
    for (final entry in entries) {
      if (entry.type1 != null && counts.containsKey(entry.type1)) {
        counts[entry.type1!] = counts[entry.type1!]! + 1;
      }
      if (!_primaryTypesOnly &&
          entry.type2 != null &&
          counts.containsKey(entry.type2)) {
        counts[entry.type2!] = counts[entry.type2!]! + 1;
      }
    }

    final sortedTypes = counts.keys.toList()
      ..sort((a, b) {
        final cmp = counts[b]!.compareTo(counts[a]!);
        return cmp != 0 ? cmp : a.compareTo(b);
      });
    final maxCount = math.max(1, counts.values.fold(0, math.max));

    return sortedTypes.map((type) {
      final count = counts[type]!;
      final ratio = count / maxCount;
      final pct = total == 0 ? 0 : ((count / total) * 100).round();
      final isZero = count == 0;
      final isSelected = widget.activeTypeFilter == type;
      final typeColor = TypeColors.getColor(type);

      return InkWell(
        onTap: () => widget.onTapType(type),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          margin: const EdgeInsets.only(bottom: 4),
          decoration: BoxDecoration(
            color: isSelected
                ? AppColors.primary.withValues(alpha: 0.22)
                : isZero
                    ? Colors.redAccent.withValues(alpha: 0.08)
                    : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: isSelected ? Border.all(color: Colors.lightBlueAccent) : null,
          ),
          child: Row(
            children: [
              SizedBox(
                width: 68,
                child: Text(
                  type[0].toUpperCase() + type.substring(1),
                  style: TextStyle(
                    color: isZero ? Colors.redAccent[100] : Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: ratio,
                    minHeight: 6,
                    backgroundColor: AppColors.background,
                    valueColor: AlwaysStoppedAnimation<Color>(typeColor),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 58,
                child: Text(
                  '$count ($pct%)',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: isZero ? Colors.redAccent[100] : Colors.grey[300],
                    fontSize: 11,
                    fontWeight: isZero ? FontWeight.bold : FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }).toList();
  }
}
