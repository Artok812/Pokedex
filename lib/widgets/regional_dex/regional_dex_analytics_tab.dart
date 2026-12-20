import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../models/evolution_chain.dart';
import '../../models/pokemon_species.dart';
import '../../models/regional_dex.dart';
import '../../services/regional_dex_evolution_analyzer.dart';
import '../../utils/app_colors.dart';
import '../../widgets/offline_image.dart';
import '../../widgets/type_badge.dart';
import 'dex_entry_pills.dart';

class RegionalDexAnalyticsTab extends StatefulWidget {
  final String dexId;
  final List<CatalogPokemonEntry> sequenceEntries;
  final BstTier? activeBstTier;
  final ValueChanged<BstTier> onTapBstTier;
  final ValueChanged<int> onOpenDetail;
  final VoidCallback onViewRegional;
  final VoidCallback onViewMega;
  final ValueChanged<String> onTapStatSort;
  final Future<PokemonSpecies> Function(int speciesId)? fetchSpecies;
  final Future<EvolutionChain> Function(String url)? fetchChain;
  final int Function(int varietyId)? varietyToSpeciesId;

  const RegionalDexAnalyticsTab({
    super.key,
    required this.dexId,
    required this.sequenceEntries,
    required this.activeBstTier,
    required this.onTapBstTier,
    required this.onOpenDetail,
    required this.onViewRegional,
    required this.onViewMega,
    required this.onTapStatSort,
    this.fetchSpecies,
    this.fetchChain,
    this.varietyToSpeciesId,
  });

  @override
  State<RegionalDexAnalyticsTab> createState() =>
      _RegionalDexAnalyticsTabState();
}

class _RegionalDexAnalyticsTabState extends State<RegionalDexAnalyticsTab> {
  bool _primaryTypesOnly = false;
  bool _showAverageStats = false;
  String? _drillType1;
  String? _drillType2;

  EvolutionStageBreakdown? _stageBreakdown;
  bool _isAnalyzingStages = false;
  int? _selectedStageCount;
  String _lastAnalysisSignature = '';

  @override
  void initState() {
    super.initState();
    _triggerStageAnalysisIfNeeded();
  }

  @override
  void didUpdateWidget(covariant RegionalDexAnalyticsTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.dexId != widget.dexId) {
      _drillType1 = null;
      _drillType2 = null;
      _selectedStageCount = null;
    }
    _triggerStageAnalysisIfNeeded();
  }

  String _computeSignature() {
    return '${widget.dexId}:${widget.sequenceEntries.map((e) => '${e.id}:${e.isRegional}:${e.isMega}').join(',')}';
  }

  void _triggerStageAnalysisIfNeeded() {
    final sig = _computeSignature();
    if (sig == _lastAnalysisSignature) return;
    _lastAnalysisSignature = sig;

    if (widget.sequenceEntries.isEmpty) {
      _stageBreakdown = const EvolutionStageBreakdown(linesByStage: {});
      _isAnalyzingStages = false;
      _selectedStageCount = null;
      return;
    }

    _isAnalyzingStages = true;
    RegionalDexEvolutionAnalyzer.analyze(
      dexEntries: widget.sequenceEntries,
      fetchSpecies: widget.fetchSpecies,
      fetchChain: widget.fetchChain,
      varietyToSpeciesId: widget.varietyToSpeciesId,
    ).then((result) {
      if (!mounted || _computeSignature() != sig) return;
      setState(() {
        _stageBreakdown = result;
        _isAnalyzingStages = false;
        if (_selectedStageCount != null &&
            !(result.linesByStage[_selectedStageCount!]?.isNotEmpty ?? false)) {
          _selectedStageCount = null;
        }
      });
    });
  }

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
        // 1. 2x2 KPI Summary Grid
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
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () =>
                    setState(() => _showAverageStats = !_showAverageStats),
                child: _buildKpiCard(
                  title: 'AVERAGE BST',
                  trailingText: _showAverageStats ? 'Hide ▴' : 'Stats ▾',
                  value: '$avgBst',
                  valueColor: const Color(0xFF34D399),
                  subtitle: total == 0 ? '—' : 'Range $minBst–$maxBst',
                  isHighlighted: _showAverageStats,
                ),
              ),
            ),
          ],
        ),

        if (_showAverageStats) ...[
          const SizedBox(height: 12),
          _buildAverageStatsSection(entries, total),
        ],

        const SizedBox(height: 14),

        // 2. Evolution Stage Breakdown (Interactive grouped lines)
        _buildEvolutionStagesSection(),

        const SizedBox(height: 14),

        // 3. 18-Type Breakdown with 2-level Co-Type & Pokémon Drill-Down
        _buildTypeSection(entries, total),

        const SizedBox(height: 14),

        // 4. BST Distribution Bar Graph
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
    bool isHighlighted = false,
  }) {
    return Container(
      height: 98,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isHighlighted
              ? const Color(0xFF34D399).withValues(alpha: 0.7)
              : Colors.white.withValues(alpha: 0.08),
          width: isHighlighted ? 1.4 : 1,
        ),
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

  // ---------------------------------------------------------------------------
  // Average Base Stats Bar Graph (clickable to sort Sequence tab)
  // ---------------------------------------------------------------------------

  Widget _buildAverageStatsSection(
    List<CatalogPokemonEntry> entries,
    int total,
  ) {
    const statDefs = [
      ('hp', 'HP', Color(0xFFFF5959)),
      ('attack', 'Attack', Color(0xFFF5AC78)),
      ('defense', 'Defense', Color(0xFFFAE078)),
      ('special-attack', 'Sp. Atk', Color(0xFF9DB7F5)),
      ('special-defense', 'Sp. Def', Color(0xFFA7DB8D)),
      ('speed', 'Speed', Color(0xFFFA92B2)),
    ];

    final averages = <String, double>{};
    for (final def in statDefs) {
      final key = def.$1;
      final sum = entries.fold<int>(0, (acc, e) => acc + e.statValue(key));
      averages[key] = total == 0 ? 0.0 : sum / total;
    }
    final maxAvg = math.max(
      1.0,
      averages.values.fold<double>(0.0, math.max),
    );

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFF34D399).withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'AVERAGE BASE STATS',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                ),
              ),
              Text(
                'Tap stat to sort sequence',
                style: TextStyle(color: Colors.grey[400], fontSize: 11),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (total == 0)
            Text(
              'Add Pokémon to see average base stats.',
              style: TextStyle(color: Colors.grey[500], fontSize: 12),
            )
          else
            for (final def in statDefs)
              Builder(
                builder: (context) {
                  final key = def.$1;
                  final label = def.$2;
                  final color = def.$3;
                  final avg = averages[key] ?? 0.0;
                  final ratio = (avg / maxAvg).clamp(0.0, 1.0);
                  final formatted = avg % 1 == 0
                      ? avg.toInt().toString()
                      : avg.toStringAsFixed(1);

                  return InkWell(
                    onTap: () => widget.onTapStatSort(key),
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 6,
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 60,
                            child: Text(
                              label,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: ratio,
                                minHeight: 8,
                                backgroundColor: AppColors.background,
                                valueColor: AlwaysStoppedAnimation<Color>(color),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          SizedBox(
                            width: 38,
                            child: Text(
                              formatted,
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                color: color,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 2),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 16,
                            color: Colors.grey[500],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Evolution Stages Analytic
  // ---------------------------------------------------------------------------

  Widget _buildEvolutionStagesSection() {
    final breakdown = _stageBreakdown;
    final stageCounts = breakdown?.stageCounts ?? const <int>[];

    return Container(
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
                  'EVOLUTION STAGES',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
              if (_selectedStageCount != null)
                TextButton.icon(
                  onPressed: () => setState(() => _selectedStageCount = null),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: const Icon(
                    Icons.arrow_back_rounded,
                    size: 14,
                    color: AppColors.accent,
                  ),
                  label: const Text(
                    'All Stages',
                    style: TextStyle(
                      color: AppColors.accent,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                )
              else
                Text(
                  'Tap stage to inspect lines',
                  style: TextStyle(color: Colors.grey[400], fontSize: 11),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (widget.sequenceEntries.isEmpty)
            Text(
              'Add Pokémon to inspect evolution line stages.',
              style: TextStyle(color: Colors.grey[500], fontSize: 12),
            )
          else if (_isAnalyzingStages && breakdown == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          else if (_selectedStageCount != null)
            _buildStageLinesList(
              _selectedStageCount!,
              breakdown?.linesByStage[_selectedStageCount!] ?? const [],
            )
          else
            _buildStageSummaryList(stageCounts, breakdown!),
        ],
      ),
    );
  }

  Widget _buildStageSummaryList(
    List<int> stageCounts,
    EvolutionStageBreakdown breakdown,
  ) {
    final totalLines = breakdown.linesByStage.values.fold<int>(
      0,
      (sum, list) => sum + list.length,
    );
    final maxLines = math.max(
      1,
      breakdown.linesByStage.values.fold<int>(
        0,
        (m, list) => math.max(m, list.length),
      ),
    );

    const stageColors = {
      1: Color(0xFF94A3B8),
      2: Color(0xFF60A5FA),
      3: Color(0xFF34D399),
      4: Color(0xFFFFD600),
    };

    return Column(
      children: [
        for (final stage in stageCounts)
          Builder(
            builder: (context) {
              final lines = breakdown.linesByStage[stage] ?? const [];
              final count = lines.length;
              final ratio = count / maxLines;
              final pct = totalLines == 0
                  ? 0
                  : ((count / totalLines) * 100).round();
              final color = stageColors[stage] ?? const Color(0xFFFB7185);
              final label = stage == 1 ? '1 Stage' : '$stage Stages';
              final lineWord = count == 1 ? 'line' : 'lines';

              return InkWell(
                onTap: () => setState(() => _selectedStageCount = stage),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 6,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            label,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Row(
                            children: [
                              Text(
                                '$count $lineWord ($pct%)',
                                style: TextStyle(
                                  color: Colors.grey[300],
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                Icons.chevron_right_rounded,
                                size: 16,
                                color: Colors.grey[500],
                              ),
                            ],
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
            },
          ),
      ],
    );
  }

  Widget _buildStageLinesList(int stageCount, List<EvolutionLineGroup> lines) {
    final stageTitle = stageCount == 1 ? '1-Stage' : '$stageCount-Stage';
    final lineWord = lines.length == 1 ? 'line' : 'lines';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$stageTitle (${lines.length} $lineWord)',
          style: const TextStyle(
            color: AppColors.accent,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        for (final group in lines)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.08),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    for (final entry in group.entries)
                      InkWell(
                        onTap: () => widget.onOpenDetail(entry.id),
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.08),
                            ),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              OfflineImage(
                                pokemonId: entry.id,
                                width: 42,
                                height: 42,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                entry.name,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Interactive 18-Type Breakdown + Co-Type & Pokémon List Drill-Down
  // ---------------------------------------------------------------------------

  Widget _buildTypeSection(List<CatalogPokemonEntry> entries, int total) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildTypeSectionHeader(),
          const SizedBox(height: 10),
          if (_drillType1 == null)
            ..._buildPrimaryTypeBars(entries, total)
          else if (_drillType2 == null)
            ..._buildCoTypeBars(entries, _drillType1!)
          else
            ..._buildMatchedTypePokemonList(entries, _drillType1!, _drillType2!),
        ],
      ),
    );
  }

  Widget _buildTypeSectionHeader() {
    if (_drillType1 == null) {
      return Row(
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
      );
    }

    final t1Upper = _drillType1!.toUpperCase();
    if (_drillType2 == null) {
      return Row(
        children: [
          Expanded(
            child: Text(
              '$t1Upper TYPE PAIRINGS',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6,
              ),
            ),
          ),
          TextButton.icon(
            onPressed: () => setState(() => _drillType1 = null),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            icon: const Icon(
              Icons.arrow_back_rounded,
              size: 14,
              color: AppColors.accent,
            ),
            label: const Text(
              'All Types',
              style: TextStyle(
                color: AppColors.accent,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      );
    }

    final t2Upper = _drillType2!.toUpperCase();
    final comboLabel =
        _drillType1 == _drillType2 ? 'PURE $t1Upper' : '$t1Upper / $t2Upper';

    return Row(
      children: [
        Expanded(
          child: Text(
            comboLabel,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
            ),
          ),
        ),
        TextButton.icon(
          onPressed: () => setState(() => _drillType2 = null),
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          icon: const Icon(
            Icons.arrow_back_rounded,
            size: 14,
            color: AppColors.accent,
          ),
          label: Text(
            t1Upper,
            style: const TextStyle(
              color: AppColors.accent,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _buildPrimaryTypeBars(
    List<CatalogPokemonEntry> entries,
    int total,
  ) {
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
      final typeColor = TypeColors.getColor(type);

      return InkWell(
        onTap: count == 0
            ? null
            : () => setState(() {
                _drillType1 = type;
                _drillType2 = null;
              }),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          margin: const EdgeInsets.only(bottom: 4),
          decoration: BoxDecoration(
            color: isZero
                ? Colors.redAccent.withValues(alpha: 0.08)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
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

  List<Widget> _buildCoTypeBars(
    List<CatalogPokemonEntry> entries,
    String targetType,
  ) {
    final matching =
        entries.where((e) => e.types.contains(targetType)).toList();
    final coCounts = <String, int>{
      for (final t in TypeColors.colors.keys) t: 0,
    };

    for (final entry in matching) {
      if (entry.types.length == 1) {
        coCounts[targetType] = (coCounts[targetType] ?? 0) + 1;
      } else {
        final other =
            entry.types.first == targetType ? entry.types[1] : entry.types.first;
        coCounts[other] = (coCounts[other] ?? 0) + 1;
      }
    }

    final nonZero = coCounts.entries.where((e) => e.value > 0).toList()
      ..sort((a, b) {
        final cmp = b.value.compareTo(a.value);
        return cmp != 0 ? cmp : a.key.compareTo(b.key);
      });
    final zeroCount = coCounts.values.where((v) => v == 0).length;
    final maxCount = math.max(
      1,
      nonZero.fold<int>(0, (m, e) => math.max(m, e.value)),
    );

    if (matching.isEmpty) {
      return [
        Text(
          'No Pokémon with ${targetType[0].toUpperCase()}${targetType.substring(1)} type in this Pokédex.',
          style: TextStyle(color: Colors.grey[400], fontSize: 12),
        ),
      ];
    }

    return [
      for (final item in nonZero)
        Builder(
          builder: (context) {
            final coType = item.key;
            final count = item.value;
            final ratio = count / maxCount;
            final typeColor = TypeColors.getColor(coType);
            final displayLabel =
                coType[0].toUpperCase() +
                coType.substring(1) +
                (coType == targetType ? ' (Pure)' : '');

            return InkWell(
              onTap: () => setState(() => _drillType2 = coType),
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 6,
                ),
                margin: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    SizedBox(
                      width: 92,
                      child: Text(
                        displayLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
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
                      width: 34,
                      child: Text(
                        '$count',
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      if (zeroCount > 0)
        Padding(
          padding: const EdgeInsets.only(top: 6, left: 8),
          child: Text(
            '($zeroCount other types: 0)',
            style: TextStyle(color: Colors.grey[500], fontSize: 11),
          ),
        ),
    ];
  }

  List<Widget> _buildMatchedTypePokemonList(
    List<CatalogPokemonEntry> entries,
    String t1,
    String t2,
  ) {
    final bool pureMode = t1 == t2;
    final matched = <({CatalogPokemonEntry entry, int regSlot})>[];
    for (int i = 0; i < entries.length; i++) {
      final e = entries[i];
      if (pureMode) {
        if (e.types.length == 1 && e.types.first == t1) {
          matched.add((entry: e, regSlot: i + 1));
        }
      } else {
        if (e.types.contains(t1) && e.types.contains(t2)) {
          matched.add((entry: e, regSlot: i + 1));
        }
      }
    }

    if (matched.isEmpty) {
      return [
        Text(
          'No matching Pokémon found.',
          style: TextStyle(color: Colors.grey[400], fontSize: 12),
        ),
      ];
    }

    return [
      for (final item in matched)
        InkWell(
          onTap: () => widget.onOpenDetail(item.entry.id),
          borderRadius: BorderRadius.circular(10),
          child: Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.08),
              ),
            ),
            child: Row(
              children: [
                Text(
                  formatRegionalId(item.regSlot),
                  style: const TextStyle(
                    color: Colors.lightBlueAccent,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(width: 8),
                OfflineImage(
                  pokemonId: item.entry.id,
                  width: 36,
                  height: 36,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.entry.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Wrap(
                        spacing: 4,
                        children: [
                          for (final t in item.entry.types) DexTypePill(type: t),
                        ],
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: Colors.grey[500],
                  size: 18,
                ),
              ],
            ),
          ),
        ),
    ];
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
}
