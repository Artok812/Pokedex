import 'package:flutter/material.dart';
import '../../models/regional_dex.dart';
import '../../utils/app_colors.dart';
import '../../widgets/offline_image.dart';
import '../../widgets/type_badge.dart';
import 'dex_entry_pills.dart';

enum CatalogSourceTab { all, fakemon, official }

enum CatalogTagFilter { regional, mega, notInDex }

class RegionalDexCatalogTab extends StatefulWidget {
  final List<CatalogPokemonEntry> allCatalogEntries;
  final Map<int, int> inDexSlotMap; // pokemonId -> 1-based Regional ID
  final int nextInsertSlotOneBased;
  final bool hasPinnedCursor;
  final ValueChanged<CatalogPokemonEntry> onAppend;
  final ValueChanged<CatalogPokemonEntry> onInsertAtCursor;
  final ValueChanged<CatalogPokemonEntry> onJumpToExisting;
  final ValueChanged<int> onOpenDetail;
  final ValueChanged<CatalogPokemonEntry> onEditTags;

  const RegionalDexCatalogTab({
    super.key,
    required this.allCatalogEntries,
    required this.inDexSlotMap,
    required this.nextInsertSlotOneBased,
    required this.hasPinnedCursor,
    required this.onAppend,
    required this.onInsertAtCursor,
    required this.onJumpToExisting,
    required this.onOpenDetail,
    required this.onEditTags,
  });

  @override
  State<RegionalDexCatalogTab> createState() => _RegionalDexCatalogTabState();
}

class _RegionalDexCatalogTabState extends State<RegionalDexCatalogTab> {
  final TextEditingController _searchController = TextEditingController();
  CatalogSourceTab _sourceTab = CatalogSourceTab.all;
  String _searchQuery = '';
  String? _selectedType;
  final Set<CatalogTagFilter> _activeTags = {};
  bool _hideAlreadyInDex = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<CatalogPokemonEntry> _filterEntries() {
    final q = _searchQuery.trim().toLowerCase();
    return widget.allCatalogEntries.where((entry) {
      if (_sourceTab == CatalogSourceTab.fakemon && !entry.isCustom) {
        return false;
      }
      if (_sourceTab == CatalogSourceTab.official && entry.isCustom) {
        return false;
      }

      final isInDex = widget.inDexSlotMap.containsKey(entry.id);
      if (_hideAlreadyInDex && isInDex) return false;

      if (_selectedType != null && !entry.types.contains(_selectedType)) {
        return false;
      }

      if (_activeTags.contains(CatalogTagFilter.regional) && !entry.isRegional) {
        return false;
      }
      if (_activeTags.contains(CatalogTagFilter.mega) && !entry.isMega) {
        return false;
      }
      if (_activeTags.contains(CatalogTagFilter.notInDex) && isInDex) {
        return false;
      }

      if (q.isNotEmpty) {
        final matchName =
            entry.name.toLowerCase().contains(q) ||
            entry.rawName.toLowerCase().contains(q);
        final matchNat =
            entry.natId != null &&
            (entry.natId.toString().contains(q) ||
                formatNationalId(entry.natId!).contains(q));
        if (!matchName && !matchNat) return false;
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final totalAll = widget.allCatalogEntries.length;
    final totalFake =
        widget.allCatalogEntries.where((e) => e.isCustom).length;
    final totalOfficial = totalAll - totalFake;
    final filtered = _filterEntries();

    return Column(
      children: [
        // Catalog Filters Header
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
              // Source Tabs: All | Fakemon | Official
              Row(
                children: [
                  _buildSourceButton(
                    CatalogSourceTab.all,
                    'All ($totalAll)',
                  ),
                  const SizedBox(width: 6),
                  _buildSourceButton(
                    CatalogSourceTab.fakemon,
                    'Fakemon ($totalFake)',
                  ),
                  const SizedBox(width: 6),
                  _buildSourceButton(
                    CatalogSourceTab.official,
                    'Official ($totalOfficial)',
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // Search & Type Dropdown
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: _searchController,
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                      decoration: InputDecoration(
                        hintText: 'Search name or #Nat...',
                        hintStyle: TextStyle(
                          color: Colors.grey[500],
                          fontSize: 12,
                        ),
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          size: 18,
                          color: Colors.white54,
                        ),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(
                                  Icons.close_rounded,
                                  size: 16,
                                  color: Colors.white54,
                                ),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _searchQuery = '');
                                },
                              )
                            : null,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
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
                      onChanged: (val) => setState(() => _searchQuery = val),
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
                          vertical: 5,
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
                          value: _selectedType,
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
                              child: Text('Type: All'),
                            ),
                            for (final t in TypeColors.colors.keys)
                              DropdownMenuItem<String?>(
                                value: t,
                                child: Text(
                                  t[0].toUpperCase() + t.substring(1),
                                ),
                              ),
                          ],
                          onChanged: (val) =>
                              setState(() => _selectedType = val),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // Tag chips + Hide already in Dex switch
              Row(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final item in const [
                            (CatalogTagFilter.regional, 'Regional Form'),
                            (CatalogTagFilter.mega, 'Mega'),
                            (CatalogTagFilter.notInDex, 'Not In Dex'),
                          ])
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: FilterChip(
                                label: Text(item.$2),
                                labelStyle: TextStyle(
                                  color: _activeTags.contains(item.$1)
                                      ? Colors.black
                                      : Colors.white70,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                                selected: _activeTags.contains(item.$1),
                                selectedColor: AppColors.accent,
                                backgroundColor: AppColors.background,
                                checkmarkColor: Colors.black,
                                side: BorderSide(
                                  color: Colors.white.withValues(alpha: 0.12),
                                ),
                                visualDensity: VisualDensity.compact,
                                materialTapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                                onSelected: (selected) {
                                  setState(() {
                                    if (selected) {
                                      _activeTags.add(item.$1);
                                    } else {
                                      _activeTags.remove(item.$1);
                                    }
                                  });
                                },
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Hide added',
                        style: TextStyle(color: Colors.grey[400], fontSize: 11),
                      ),
                      Switch(
                        value: _hideAlreadyInDex,
                        activeThumbColor: AppColors.accent,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        onChanged: (val) =>
                            setState(() => _hideAlreadyInDex = val),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),

        // Catalog List
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Text(
                    'No catalog records match your filters.',
                    style: TextStyle(color: Colors.grey[400], fontSize: 13),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 20),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) =>
                      _buildCatalogCard(filtered[index]),
                ),
        ),
      ],
    );
  }

  Widget _buildSourceButton(CatalogSourceTab tab, String label) {
    final active = _sourceTab == tab;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _sourceTab = tab),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 7),
          decoration: BoxDecoration(
            color: active ? AppColors.primary : AppColors.background,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: active
                  ? AppColors.primary
                  : Colors.white.withValues(alpha: 0.1),
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: active ? Colors.white : Colors.grey[400],
              fontSize: 11,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCatalogCard(CatalogPokemonEntry entry) {
    final existingRegSlot = widget.inDexSlotMap[entry.id];
    final isInDex = existingRegSlot != null;
    final insertLabel = 'Insert ${formatRegionalId(widget.nextInsertSlotOneBased)}';

    return Card(
      color: isInDex
          ? AppColors.surface.withValues(alpha: 0.72)
          : AppColors.surface,
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: Colors.white.withValues(alpha: isInDex ? 0.05 : 0.1),
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => widget.onOpenDetail(entry.id),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Column(
            children: [
              Row(
                children: [
                  OfflineImage(
                    pokemonId: entry.id,
                    width: 42,
                    height: 42,
                  ),
                  const SizedBox(width: 10),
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
                          onEditTags: () => widget.onEditTags(entry),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${entry.bst}',
                        style: TextStyle(
                          color: bstTierColor(entry.bst),
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                      const Text(
                        'BST',
                        style: TextStyle(color: Colors.white54, fontSize: 9),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (isInDex)
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF34D399),
                        side: const BorderSide(color: Color(0xFF34D399)),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: () => widget.onJumpToExisting(entry),
                      icon: const Icon(Icons.check_circle_rounded, size: 15),
                      label: Text(
                        'In Dex (${formatRegionalId(existingRegSlot)})',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    )
                  else ...[
                    if (widget.hasPinnedCursor) ...[
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.accent,
                          side: const BorderSide(color: AppColors.accent),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () => widget.onInsertAtCursor(entry),
                        child: Text(
                          insertLabel,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: () => widget.onAppend(entry),
                      child: const Text(
                        '+ Append',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
