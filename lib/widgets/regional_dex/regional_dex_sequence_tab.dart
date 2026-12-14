import 'package:flutter/material.dart';
import '../../models/regional_dex.dart';
import '../../utils/app_colors.dart';
import '../../widgets/offline_image.dart';
import '../../widgets/type_badge.dart';
import 'dex_entry_pills.dart';

enum SequenceSortMode {
  sequenceOrder,
  bstDesc,
  bstAsc,
  natIdAsc,
  nameAsc,
}

enum SequenceQuickFilter {
  all,
  fakemon,
  official,
  regional,
  mega,
}

class SequenceRowItem {
  final CatalogPokemonEntry entry;
  final int zeroIndex;
  final int regId;

  const SequenceRowItem({
    required this.entry,
    required this.zeroIndex,
    required this.regId,
  });
}

class RegionalDexSequenceTab extends StatelessWidget {
  final List<int> sequenceIds;
  final Map<int, CatalogPokemonEntry> entryMap;
  final SequenceSortMode sortMode;
  final SequenceQuickFilter quickFilter;
  final String? selectedType;
  final BstTier? selectedBstTier;
  final int? insertAfterSlotIndex;
  final int? highlightedPokemonId;
  final ScrollController scrollController;
  final ValueChanged<SequenceSortMode> onSortModeChanged;
  final ValueChanged<SequenceQuickFilter> onQuickFilterChanged;
  final ValueChanged<String?> onTypeFilterChanged;
  final VoidCallback onResetView;
  final void Function(int oldIndex, int newIndex) onReorder;
  final void Function(int zeroIndex, int delta) onMoveStep;
  final void Function(int zeroIndex, int oneBasedTarget) onJumpSlot;
  final ValueChanged<int> onToggleCursor;
  final ValueChanged<int> onRemoveAt;
  final ValueChanged<int> onOpenDetail;
  final VoidCallback onGoToCatalog;

  const RegionalDexSequenceTab({
    super.key,
    required this.sequenceIds,
    required this.entryMap,
    required this.sortMode,
    required this.quickFilter,
    required this.selectedType,
    required this.selectedBstTier,
    required this.insertAfterSlotIndex,
    required this.highlightedPokemonId,
    required this.scrollController,
    required this.onSortModeChanged,
    required this.onQuickFilterChanged,
    required this.onTypeFilterChanged,
    required this.onResetView,
    required this.onReorder,
    required this.onMoveStep,
    required this.onJumpSlot,
    required this.onToggleCursor,
    required this.onRemoveAt,
    required this.onOpenDetail,
    required this.onGoToCatalog,
  });

  bool get _hasActiveFilter =>
      quickFilter != SequenceQuickFilter.all ||
      selectedType != null ||
      selectedBstTier != null;

  bool get _canReorder =>
      sortMode == SequenceSortMode.sequenceOrder && !_hasActiveFilter;

  List<SequenceRowItem> _buildFilteredRows() {
    final rows = <SequenceRowItem>[];
    for (int i = 0; i < sequenceIds.length; i++) {
      final id = sequenceIds[i];
      final entry = entryMap[id];
      if (entry == null) continue;

      if (quickFilter == SequenceQuickFilter.fakemon && !entry.isCustom) {
        continue;
      }
      if (quickFilter == SequenceQuickFilter.official && entry.isCustom) {
        continue;
      }
      if (quickFilter == SequenceQuickFilter.regional && !entry.isRegional) {
        continue;
      }
      if (quickFilter == SequenceQuickFilter.mega && !entry.isMega) {
        continue;
      }
      if (selectedType != null && !entry.types.contains(selectedType)) {
        continue;
      }
      if (selectedBstTier != null && !selectedBstTier!.contains(entry.bst)) {
        continue;
      }

      rows.add(SequenceRowItem(entry: entry, zeroIndex: i, regId: i + 1));
    }

    switch (sortMode) {
      case SequenceSortMode.sequenceOrder:
        break;
      case SequenceSortMode.bstDesc:
        rows.sort((a, b) {
          final cmp = b.entry.bst.compareTo(a.entry.bst);
          return cmp != 0 ? cmp : a.regId.compareTo(b.regId);
        });
        break;
      case SequenceSortMode.bstAsc:
        rows.sort((a, b) {
          final cmp = a.entry.bst.compareTo(b.entry.bst);
          return cmp != 0 ? cmp : a.regId.compareTo(b.regId);
        });
        break;
      case SequenceSortMode.natIdAsc:
        rows.sort((a, b) {
          final natA = a.entry.natId ?? 999999;
          final natB = b.entry.natId ?? 999999;
          final cmp = natA.compareTo(natB);
          return cmp != 0 ? cmp : a.regId.compareTo(b.regId);
        });
        break;
      case SequenceSortMode.nameAsc:
        rows.sort((a, b) => a.entry.name.compareTo(b.entry.name));
        break;
    }

    return rows;
  }

  Future<void> _showJumpSlotDialog(
    BuildContext context,
    SequenceRowItem item,
  ) async {
    final controller = TextEditingController(text: item.regId.toString());
    final maxSlot = sequenceIds.length;
    final result = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(
          'Move ${item.entry.name}',
          style: const TextStyle(color: Colors.white, fontSize: 17),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Enter target Regional ID (1–$maxSlot). Surrounding entries will shift automatically.',
              style: TextStyle(color: Colors.grey[400], fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              autofocus: true,
              keyboardType: TextInputType.number,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
              decoration: InputDecoration(
                prefixText: '# ',
                prefixStyle: const TextStyle(color: AppColors.accent),
                filled: true,
                fillColor: AppColors.background,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onSubmitted: (value) {
                final parsed = int.tryParse(value.trim());
                Navigator.pop(ctx, parsed);
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: () {
              final parsed = int.tryParse(controller.text.trim());
              Navigator.pop(ctx, parsed);
            },
            child: const Text('Move'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result != null) {
      onJumpSlot(item.zeroIndex, result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = _buildFilteredRows();

    return Column(
      children: [
        // Toolbar
        Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
          decoration: BoxDecoration(
            color: AppColors.surface.withValues(alpha: 0.65),
            border: Border(
              bottom: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // View mode + Type dropdown row
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: InputDecorator(
                      decoration: InputDecoration(
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        filled: true,
                        fillColor: AppColors.background,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(
                            color: Colors.white.withValues(alpha: 0.12),
                          ),
                        ),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<SequenceSortMode>(
                          value: sortMode,
                          isExpanded: true,
                          isDense: true,
                          dropdownColor: AppColors.surface,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: SequenceSortMode.sequenceOrder,
                              child: Text('Sequence Order (#001→#N)'),
                            ),
                            DropdownMenuItem(
                              value: SequenceSortMode.bstDesc,
                              child: Text('Inspect: BST High→Low'),
                            ),
                            DropdownMenuItem(
                              value: SequenceSortMode.bstAsc,
                              child: Text('Inspect: BST Low→High'),
                            ),
                            DropdownMenuItem(
                              value: SequenceSortMode.natIdAsc,
                              child: Text('Inspect: Nat. ID'),
                            ),
                            DropdownMenuItem(
                              value: SequenceSortMode.nameAsc,
                              child: Text('Inspect: Name A→Z'),
                            ),
                          ],
                          onChanged: (mode) {
                            if (mode != null) onSortModeChanged(mode);
                          },
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: InputDecorator(
                      decoration: InputDecoration(
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        filled: true,
                        fillColor: AppColors.background,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(
                            color: Colors.white.withValues(alpha: 0.12),
                          ),
                        ),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String?>(
                          value: selectedType,
                          isExpanded: true,
                          isDense: true,
                          dropdownColor: AppColors.surface,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                          ),
                          items: [
                            const DropdownMenuItem<String?>(
                              value: null,
                              child: Text('Type: All 18'),
                            ),
                            for (final t in TypeColors.colors.keys)
                              DropdownMenuItem<String?>(
                                value: t,
                                child: Text(
                                  t[0].toUpperCase() + t.substring(1),
                                ),
                              ),
                          ],
                          onChanged: onTypeFilterChanged,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // Quick origin/form chips
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final entry in const [
                      (SequenceQuickFilter.all, 'All'),
                      (SequenceQuickFilter.fakemon, 'Fakemon'),
                      (SequenceQuickFilter.official, 'Official'),
                      (SequenceQuickFilter.regional, 'Regional'),
                      (SequenceQuickFilter.mega, 'Mega'),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(entry.$2),
                          labelStyle: TextStyle(
                            color: quickFilter == entry.$1
                                ? Colors.black
                                : Colors.white70,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                          selected: quickFilter == entry.$1,
                          selectedColor: AppColors.accent,
                          backgroundColor: AppColors.background,
                          side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.12),
                          ),
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          onSelected: (_) => onQuickFilterChanged(entry.$1),
                        ),
                      ),
                  ],
                ),
              ),
              if (!_canReorder) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: AppColors.accent.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.info_outline_rounded,
                        size: 16,
                        color: AppColors.accent,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          selectedBstTier != null
                              ? 'BST Tier: ${selectedBstTier!.label} (reordering paused)'
                              : 'Filter or inspect sort active — drag & step reordering paused.',
                          style: const TextStyle(
                            color: AppColors.accent,
                            fontSize: 11,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: onResetView,
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: const Text(
                          'Reset',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),

        // Sequence List
        Expanded(
          child: sequenceIds.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.auto_stories_outlined,
                          size: 56,
                          color: Colors.grey[600],
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Your Regional Dex is Empty',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Pull Official Pokémon or Imagination Island Fakemon from the Catalog tab to build your sequence.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.grey[400],
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: onGoToCatalog,
                          icon: const Icon(Icons.add_rounded),
                          label: const Text('Browse Master Catalog'),
                        ),
                      ],
                    ),
                  ),
                )
              : rows.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'No entries match the active filters.',
                            style: TextStyle(color: Colors.grey[400]),
                          ),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: onResetView,
                            child: const Text('Reset Filters'),
                          ),
                        ],
                      ),
                    )
                  : _canReorder
                      ? ReorderableListView.builder(
                          scrollController: scrollController,
                          buildDefaultDragHandles: false,
                          padding: const EdgeInsets.fromLTRB(10, 8, 10, 20),
                          itemCount: rows.length,
                          onReorderItem: onReorder,
                          itemBuilder: (context, index) => _buildRowCard(
                            context,
                            rows[index],
                            allowReorder: true,
                          ),
                        )
                      : ListView.builder(
                          controller: scrollController,
                          padding: const EdgeInsets.fromLTRB(10, 8, 10, 20),
                          itemCount: rows.length,
                          itemBuilder: (context, index) => _buildRowCard(
                            context,
                            rows[index],
                            allowReorder: false,
                          ),
                        ),
        ),
      ],
    );
  }

  Widget _buildRowCard(
    BuildContext context,
    SequenceRowItem item, {
    required bool allowReorder,
  }) {
    final entry = item.entry;
    final isCursorRow = insertAfterSlotIndex == item.zeroIndex;
    final isHighlighted = highlightedPokemonId == entry.id;
    final bstColor = bstTierColor(entry.bst);
    final bstRatio = (entry.bst / 720).clamp(0.0, 1.0);

    return Card(
      key: ValueKey('seq_${entry.id}'),
      color: isHighlighted
          ? AppColors.primary.withValues(alpha: 0.25)
          : isCursorRow
              ? AppColors.accent.withValues(alpha: 0.1)
              : AppColors.surface,
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isCursorRow
              ? AppColors.accent
              : isHighlighted
                  ? AppColors.primary
                  : Colors.white.withValues(alpha: 0.08),
          width: (isCursorRow || isHighlighted) ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => onOpenDetail(entry.id),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Column(
            children: [
              Row(
                children: [
                  if (allowReorder)
                    ReorderableDragStartListener(
                      index: item.zeroIndex,
                      child: Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: Icon(
                          Icons.drag_indicator_rounded,
                          color: Colors.grey[500],
                          size: 20,
                        ),
                      ),
                    ),
                  // Tappable Regional ID badge -> jump to slot #
                  InkWell(
                    onTap: () => _showJumpSlotDialog(context, item),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.6),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            formatRegionalId(item.regId),
                            style: const TextStyle(
                              color: Colors.lightBlueAccent,
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(width: 2),
                          Icon(
                            Icons.edit_rounded,
                            size: 10,
                            color: Colors.grey[500],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OfflineImage(
                    pokemonId: entry.id,
                    width: 40,
                    height: 40,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                entry.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              entry.natId != null
                                  ? formatNationalId(entry.natId!)
                                  : 'Custom',
                              style: TextStyle(
                                color: entry.natId != null
                                    ? Colors.grey[400]
                                    : const Color(0xFFC084FC),
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        DexEntryBadgesRow(
                          entry: entry,
                          highlightedType: selectedType,
                          onTapType: (t) {
                            onTypeFilterChanged(
                              selectedType == t ? null : t,
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${entry.bst}',
                        style: TextStyle(
                          color: bstColor,
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                      const Text(
                        'BST',
                        style: TextStyle(color: Colors.white54, fontSize: 9),
                      ),
                      const SizedBox(height: 3),
                      SizedBox(
                        width: 42,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: bstRatio,
                            minHeight: 4,
                            backgroundColor: AppColors.background,
                            valueColor: AlwaysStoppedAnimation<Color>(bstColor),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 6),
              // Compact Slot Controls Bar
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (allowReorder) ...[
                    _SlotControlButton(
                      icon: Icons.keyboard_arrow_up_rounded,
                      tooltip: 'Move Up',
                      enabled: item.zeroIndex > 0,
                      onPressed: () => onMoveStep(item.zeroIndex, -1),
                    ),
                    const SizedBox(width: 6),
                    _SlotControlButton(
                      icon: Icons.keyboard_arrow_down_rounded,
                      tooltip: 'Move Down',
                      enabled: item.zeroIndex < sequenceIds.length - 1,
                      onPressed: () => onMoveStep(item.zeroIndex, 1),
                    ),
                    const SizedBox(width: 6),
                  ],
                  _SlotControlButton(
                    icon: Icons.my_location_rounded,
                    tooltip: 'Insert after #${item.regId}',
                    label: isCursorRow ? 'Cursor Set' : 'Insert After',
                    active: isCursorRow,
                    activeColor: AppColors.accent,
                    onPressed: () => onToggleCursor(item.zeroIndex),
                  ),
                  const SizedBox(width: 6),
                  _SlotControlButton(
                    icon: Icons.close_rounded,
                    tooltip: 'Remove from Regional Dex',
                    activeColor: Colors.redAccent,
                    onPressed: () => onRemoveAt(item.zeroIndex),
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

class _SlotControlButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final String? label;
  final bool enabled;
  final bool active;
  final Color activeColor;
  final VoidCallback onPressed;

  const _SlotControlButton({
    required this.icon,
    required this.tooltip,
    this.label,
    this.enabled = true,
    this.active = false,
    this.activeColor = Colors.white,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final fg = !enabled
        ? Colors.grey[700]!
        : active
            ? activeColor
            : Colors.grey[300]!;

    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: enabled ? onPressed : null,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: label != null ? 8 : 6,
            vertical: 4,
          ),
          decoration: BoxDecoration(
            color: active
                ? activeColor.withValues(alpha: 0.16)
                : AppColors.background,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: active
                  ? activeColor
                  : Colors.white.withValues(alpha: 0.1),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: fg),
              if (label != null) ...[
                const SizedBox(width: 4),
                Text(
                  label!,
                  style: TextStyle(
                    color: fg,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
