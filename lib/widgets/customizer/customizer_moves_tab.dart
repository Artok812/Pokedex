import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../models/pokemon.dart';
import '../../models/team_member.dart';
import '../../providers/team_provider.dart';
import '../../providers/pokemon_provider.dart';
import '../../widgets/type_badge.dart';
import '../../widgets/move_detail_dialog.dart';
import '../../utils/string_utils.dart';
import '../../services/fakemon_storage_service.dart';

class CustomizerMovesTab extends StatefulWidget {
  final int slotIndex;
  final TeamMember member;
  final Color themeColor;

  const CustomizerMovesTab({
    super.key,
    required this.slotIndex,
    required this.member,
    required this.themeColor,
  });

  @override
  State<CustomizerMovesTab> createState() => _CustomizerMovesTabState();
}

class _CustomizerMovesTabState extends State<CustomizerMovesTab> {
  void _showMoveSelectionSheet(BuildContext context, TeamMember member, int slotIndex, int moveIndex) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1A1A2E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      isScrollControlled: true,
      builder: (context) {
        return _MoveSelectionBottomSheet(
          pokemon: member.pokemon,
          alreadySelected: member.selectedMoves.whereType<String>().toList(),
          onSelect: (moveName) {
            context.read<TeamProvider>().updateActiveTeamMemberMove(slotIndex, moveIndex, moveName);
            Navigator.pop(context);
          },
        );
      },
    );
  }

  void _showMoveRemovalConfirmation(BuildContext context, int slotIndex, int moveIndex, String moveName) {
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1E1E2E),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: Colors.grey[800]!.withValues(alpha: 0.5),
              width: 1,
            ),
          ),
          title: Text(
            'Remove ${formatGeneralName(moveName)}?',
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          content: const Text(
            'Are you sure you want to remove this move?',
            style: TextStyle(color: Colors.white70),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                'Cancel',
                style: TextStyle(color: Colors.grey[400]),
              ),
            ),
            TextButton(
              onPressed: () {
                context.read<TeamProvider>().updateActiveTeamMemberMove(slotIndex, moveIndex, null);
                Navigator.pop(ctx);
              },
              child: const Text(
                'Remove',
                style: TextStyle(
                  color: Colors.redAccent,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildMoveSlot(BuildContext context, TeamMember member, int moveIndex, int slotIndex, Color themeColor) {
    final moveName = moveIndex < member.selectedMoves.length ? member.selectedMoves[moveIndex] : null;

    if (moveName == null) {
      return Container(
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.02),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.1),
            width: 1.5,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _showMoveSelectionSheet(context, member, slotIndex, moveIndex),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.add_rounded, color: themeColor.withValues(alpha: 0.6), size: 24),
              const SizedBox(height: 4),
              Text(
                'Select Move',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.4),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final details = context.read<PokemonProvider>().getMoveDetailsSync(moveName);
    final type = details?['type'] as String? ?? 'normal';
    final pp = details?['pp']?.toString() ?? '--';
    final typeColor = TypeColors.getColor(type);

    if (details == null) {
      context.read<PokemonProvider>().fetchMoveDetails(moveName);
    }

    return Material(
      color: Colors.transparent,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFF1E1E2E),
              Color.lerp(const Color(0xFF1E1E2E), typeColor, 0.15)!,
            ],
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: typeColor.withValues(alpha: 0.3),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: typeColor.withValues(alpha: 0.08),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => MoveDetailDialog.show(context, moveName),
          onDoubleTap: () {
            HapticFeedback.mediumImpact();
            _showMoveRemovalConfirmation(context, slotIndex, moveIndex, moveName);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  formatGeneralName(moveName),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TypeBadge(type: type),
                    Text(
                      'PP: $pp',
                      style: TextStyle(
                        color: Colors.grey[400],
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Selected Moves',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              'Slots filled: ${widget.member.selectedMoves.where((m) => m != null).length}/4',
              style: TextStyle(
                color: Colors.grey[400],
                fontSize: 12,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 2.0,
          ),
          itemCount: 4,
          itemBuilder: (context, index) {
            return _buildMoveSlot(context, widget.member, index, widget.slotIndex, widget.themeColor);
          },
        ),
        const SizedBox(height: 12),
        Center(
          child: Text(
            'Tap move to view info. Long press to remove.',
            style: TextStyle(
              color: Colors.grey[500],
              fontSize: 11,
              fontStyle: FontStyle.italic,
            ),
          ),
        ),
      ],
    );
  }
}

class _MoveSelectionBottomSheet extends StatefulWidget {
  final Pokemon pokemon;
  final List<String> alreadySelected;
  final Function(String) onSelect;

  const _MoveSelectionBottomSheet({
    required this.pokemon,
    required this.alreadySelected,
    required this.onSelect,
  });

  @override
  State<_MoveSelectionBottomSheet> createState() => _MoveSelectionBottomSheetState();
}

class _MoveSelectionBottomSheetState extends State<_MoveSelectionBottomSheet> {
  String _searchQuery = '';
  late List<String> _distinctSortedMoves;

  // Filter & Sort State
  final List<String> _selectedTypes = [];
  final List<String> _selectedCategories = []; // 'physical', 'special', 'status'
  String _sortBy = 'name'; // 'name', 'power', 'accuracy', 'pp'
  bool _sortAscending = true;

  @override
  void initState() {
    super.initState();
    final customMoves = FakemonStorageService.loadAllCustomMoves().map((m) => m['name'] as String).toList();
    _distinctSortedMoves = {...widget.pokemon.moves, ...customMoves}.toList()..sort();
  }

  void _showFilterBottomSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1E2E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
      ),
      isScrollControlled: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return DraggableScrollableSheet(
              initialChildSize: 0.75,
              maxChildSize: 0.95,
              minChildSize: 0.5,
              expand: false,
              builder: (context, scrollController) {
                return SingleChildScrollView(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 5,
                          decoration: BoxDecoration(
                            color: Colors.white24,
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Filter & Sort Moves',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              setSheetState(() {
                                _selectedTypes.clear();
                                _selectedCategories.clear();
                                _sortBy = 'name';
                                _sortAscending = true;
                              });
                            },
                            child: const Text(
                              'Reset All',
                              style: TextStyle(color: Colors.redAccent, fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Section 1: Pokémon Type
                      const Text(
                        'Select Pokémon Type',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          GestureDetector(
                            onTap: () {
                              setSheetState(() {
                                _selectedTypes.clear();
                              });
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: _selectedTypes.isEmpty
                                    ? Colors.white.withValues(alpha: 0.15)
                                    : Colors.black26,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: _selectedTypes.isEmpty
                                      ? Colors.white30
                                      : Colors.grey[800]!,
                                ),
                              ),
                              child: const Text(
                                'All Types',
                                style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ),
                          ...TypeColors.colors.keys.map((type) {
                            final isSel = _selectedTypes.contains(type);
                            final color = TypeColors.getColor(type);
                            return GestureDetector(
                              onTap: () {
                                setSheetState(() {
                                  if (_selectedTypes.contains(type)) {
                                    _selectedTypes.remove(type);
                                  } else {
                                    _selectedTypes.add(type);
                                  }
                                });
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: isSel ? color.withValues(alpha: 0.8) : color.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: isSel ? color : color.withValues(alpha: 0.4),
                                  ),
                                ),
                                child: Text(
                                  type[0].toUpperCase() + type.substring(1),
                                  style: TextStyle(
                                    color: isSel ? Colors.white : color,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            );
                          }),
                        ],
                      ),
                      const SizedBox(height: 24),

                      // Section 2: Category
                      const Text(
                        'Select Category (Damage Class)',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          _buildCategoryButton(setSheetState, null, 'All'),
                          const SizedBox(width: 8),
                          _buildCategoryButton(setSheetState, 'physical', 'Physical'),
                          const SizedBox(width: 8),
                          _buildCategoryButton(setSheetState, 'special', 'Special'),
                          const SizedBox(width: 8),
                          _buildCategoryButton(setSheetState, 'status', 'Status'),
                        ],
                      ),
                      const SizedBox(height: 24),

                      // Section 3: Sort Criteria
                      const Text(
                        'Sort By',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          _buildSortButton(setSheetState, 'name', 'Name'),
                          const SizedBox(width: 8),
                          _buildSortButton(setSheetState, 'power', 'Power'),
                          const SizedBox(width: 8),
                          _buildSortButton(setSheetState, 'accuracy', 'Accuracy'),
                          const SizedBox(width: 8),
                          _buildSortButton(setSheetState, 'pp', 'PP'),
                        ],
                      ),
                      const SizedBox(height: 24),

                      // Section 4: Sort Order
                      const Text(
                        'Sort Order',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: GestureDetector(
                              onTap: () {
                                setSheetState(() {
                                  _sortAscending = true;
                                });
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                decoration: BoxDecoration(
                                  color: _sortAscending ? const Color(0xFFFFD600).withValues(alpha: 0.15) : Colors.black26,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: _sortAscending ? const Color(0xFFFFD600) : Colors.grey[800]!,
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.arrow_upward_rounded, size: 16, color: _sortAscending ? const Color(0xFFFFD600) : Colors.grey),
                                    const SizedBox(width: 6),
                                    Text(
                                      'Ascending',
                                      style: TextStyle(
                                        color: _sortAscending ? Colors.white : Colors.grey,
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: GestureDetector(
                              onTap: () {
                                setSheetState(() {
                                  _sortAscending = false;
                                });
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                decoration: BoxDecoration(
                                  color: !_sortAscending ? const Color(0xFFFFD600).withValues(alpha: 0.15) : Colors.black26,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: !_sortAscending ? const Color(0xFFFFD600) : Colors.grey[800]!,
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.arrow_downward_rounded, size: 16, color: !_sortAscending ? const Color(0xFFFFD600) : Colors.grey),
                                    const SizedBox(width: 6),
                                    Text(
                                      'Descending',
                                      style: TextStyle(
                                        color: !_sortAscending ? Colors.white : Colors.grey,
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 32),

                      // Apply button
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFFFD600),
                            foregroundColor: Colors.black,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          onPressed: () {
                            setState(() {}); // rebuild bottom sheet
                            Navigator.pop(context);
                          },
                          child: const Text(
                            'Apply Filters',
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildCategoryButton(StateSetter setSheetState, String? value, String label) {
    final isSel = value == null ? _selectedCategories.isEmpty : _selectedCategories.contains(value);
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setSheetState(() {
            if (value == null) {
              _selectedCategories.clear();
            } else {
              if (_selectedCategories.contains(value)) {
                _selectedCategories.remove(value);
              } else {
                _selectedCategories.add(value);
              }
            }
          });
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSel ? const Color(0xFFFFD600).withValues(alpha: 0.15) : Colors.black26,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSel ? const Color(0xFFFFD600) : Colors.grey[800]!,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: isSel ? Colors.white : Colors.grey,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }

  Widget _buildSortButton(StateSetter setSheetState, String value, String label) {
    final isSel = _sortBy == value;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setSheetState(() {
            _sortBy = value;
          });
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSel ? const Color(0xFFFFD600).withValues(alpha: 0.15) : Colors.black26,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSel ? const Color(0xFFFFD600) : Colors.grey[800]!,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: isSel ? Colors.white : Colors.grey,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.read<PokemonProvider>();

    // Load details synchronously for teambuilder sorting/filtering
    final movesWithDetails = _distinctSortedMoves.map((moveName) {
      final details = provider.getMoveDetailsSync(moveName);
      if (details == null) {
        provider.fetchMoveDetails(moveName); // queue cache load
      }
      return {
        'name': moveName,
        'type': details?['type'] as String? ?? 'normal',
        'damage_class': details?['damage_class'] as String? ?? 'status',
        'power': details?['power'] as int?,
        'accuracy': details?['accuracy'] as int?,
        'pp': details?['pp'] as int?,
      };
    }).toList();

    // In-memory Filter
    final filteredMoves = movesWithDetails.where((m) {
      final name = (m['name'] as String).replaceAll('-', ' ');
      if (!name.toLowerCase().contains(_searchQuery.toLowerCase())) {
        return false;
      }
      if (_selectedTypes.isNotEmpty && !_selectedTypes.contains(m['type'])) {
        return false;
      }
      if (_selectedCategories.isNotEmpty && !_selectedCategories.contains(m['damage_class'])) {
        return false;
      }
      return true;
    }).toList();

    // In-memory Sort
    filteredMoves.sort((a, b) {
      if (_sortBy == 'name') {
        final aName = formatGeneralName(a['name'] as String);
        final bName = formatGeneralName(b['name'] as String);
        return _sortAscending ? aName.compareTo(bName) : bName.compareTo(aName);
      }
      dynamic aVal = a[_sortBy];
      dynamic bVal = b[_sortBy];
      if (aVal == null && bVal == null) return 0;
      if (aVal == null) return 1;
      if (bVal == null) return -1;
      final int comp = (aVal as num).compareTo(bVal as num);
      return _sortAscending ? comp : -comp;
    });

    final hasActiveFilters = _selectedTypes.isNotEmpty || _selectedCategories.isNotEmpty || _sortBy != 'name' || !_sortAscending;

    return DraggableScrollableSheet(
      initialChildSize: 0.7,
      maxChildSize: 0.95,
      minChildSize: 0.5,
      expand: false,
      builder: (context, scrollController) {
        return SafeArea(
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Column(
              children: [
                // Bottom sheet handle bar
                Container(
                  width: 40,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Select Move for ${widget.pokemon.displayName}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),

                // Search field & Filter Button Row
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 48,
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E1E2E),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey[850]!),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Row(
                          children: [
                            const Icon(Icons.search_rounded, color: Colors.grey, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                onChanged: (val) {
                                  setState(() {
                                    _searchQuery = val;
                                  });
                                },
                                style: const TextStyle(color: Colors.white, fontSize: 14),
                                decoration: InputDecoration(
                                  hintText: 'Search moves...',
                                  hintStyle: TextStyle(color: Colors.grey[600], fontSize: 14),
                                  border: InputBorder.none,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      height: 48,
                      width: 48,
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E1E2E),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: hasActiveFilters ? const Color(0xFFFFD600) : Colors.grey[850]!,
                        ),
                      ),
                      child: IconButton(
                        icon: Icon(
                          Icons.tune_rounded,
                          color: hasActiveFilters ? const Color(0xFFFFD600) : Colors.white,
                          size: 20,
                        ),
                        onPressed: () => _showFilterBottomSheet(context),
                      ),
                    ),
                  ],
                ),

                // Active filters row
                if (hasActiveFilters) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ..._selectedTypes.map((type) {
                        final color = TypeColors.getColor(type);
                        return GestureDetector(
                          onTap: () {
                            setState(() {
                              _selectedTypes.remove(type);
                            });
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: color.withValues(alpha: 0.5)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  type.toUpperCase(),
                                  style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(width: 4),
                                GestureDetector(
                                  onTap: () {
                                    setState(() {
                                      _selectedTypes.remove(type);
                                    });
                                  },
                                  child: Icon(Icons.close, size: 9, color: color),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                      ..._selectedCategories.map((cat) {
                        return GestureDetector(
                          onTap: () {
                            setState(() {
                              _selectedCategories.remove(cat);
                            });
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.blueAccent.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.blueAccent.withValues(alpha: 0.5)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  cat.toUpperCase(),
                                  style: const TextStyle(color: Colors.blueAccent, fontSize: 9, fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(width: 4),
                                GestureDetector(
                                  onTap: () {
                                    setState(() {
                                      _selectedCategories.remove(cat);
                                    });
                                  },
                                  child: const Icon(Icons.close, size: 9, color: Colors.blueAccent),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                      if (_sortBy != 'name' || !_sortAscending) ...[
                        GestureDetector(
                          onTap: () {
                            setState(() {
                              _sortBy = 'name';
                              _sortAscending = true;
                            });
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.purpleAccent.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.purpleAccent.withValues(alpha: 0.5)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'SORT: ${_sortBy.toUpperCase()} (${_sortAscending ? 'ASC' : 'DESC'})',
                                  style: const TextStyle(color: Colors.purpleAccent, fontSize: 9, fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(width: 4),
                                GestureDetector(
                                  onTap: () {
                                    setState(() {
                                      _sortBy = 'name';
                                      _sortAscending = true;
                                    });
                                  },
                                  child: const Icon(Icons.close, size: 9, color: Colors.purpleAccent),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
                const SizedBox(height: 16),

                // Moves List
                Expanded(
                  child: filteredMoves.isEmpty
                      ? Center(
                          child: Text(
                            'No moves found',
                            style: TextStyle(color: Colors.grey[600], fontSize: 14),
                          ),
                        )
                      : ListView.builder(
                          controller: scrollController,
                          itemCount: filteredMoves.length,
                          itemBuilder: (context, index) {
                            final moveData = filteredMoves[index];
                            final moveName = moveData['name'] as String;
                            final isSelected = widget.alreadySelected.contains(moveName);
                            final type = moveData['type'] as String;

                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? Colors.white.withValues(alpha: 0.01)
                                    : const Color(0xFF1E1E2E),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isSelected
                                      ? Colors.grey[900]!
                                      : Colors.grey[850]!,
                                ),
                              ),
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                                title: Text(
                                  formatGeneralName(moveName),
                                  style: TextStyle(
                                    color: isSelected ? Colors.grey[600] : Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    '${(moveData['damage_class'] as String? ?? 'status').toUpperCase()}  •  PWR: ${moveData['power'] ?? '--'}  •  ACC: ${moveData['accuracy'] != null ? '${moveData['accuracy']}%' : '--'}  •  PP: ${moveData['pp'] ?? '--'}',
                                    style: TextStyle(
                                      color: Colors.grey[500],
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                enabled: !isSelected,
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (isSelected) ...[
                                      const Text(
                                        'Already Learnt',
                                        style: TextStyle(color: Colors.grey, fontSize: 11, fontStyle: FontStyle.italic),
                                      ),
                                      const SizedBox(width: 8),
                                    ],
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: TypeColors.getColor(type).withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        type.toUpperCase(),
                                        style: TextStyle(
                                          color: TypeColors.getColor(type),
                                          fontSize: 9,
                                          fontWeight: FontWeight.bold,
                                          letterSpacing: 0.5,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    IconButton(
                                      icon: const Icon(
                                        Icons.info_outline,
                                        color: Colors.blueAccent,
                                        size: 20,
                                      ),
                                      onPressed: () => MoveDetailDialog.show(context, moveName),
                                    ),
                                  ],
                                ),
                                onTap: () => widget.onSelect(moveName),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
