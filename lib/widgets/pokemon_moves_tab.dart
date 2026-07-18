import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/pokemon_provider.dart';
import '../models/pokemon.dart';
import 'move_detail_dialog.dart';
import 'type_badge.dart';
import '../utils/string_utils.dart';

class PokemonMovesTab extends StatefulWidget {
  final int pokemonId;

  const PokemonMovesTab({
    super.key,
    required this.pokemonId,
  });

  @override
  State<PokemonMovesTab> createState() => _PokemonMovesTabState();
}

class _PokemonMovesTabState extends State<PokemonMovesTab> {
  Pokemon? _pokemon;
  bool _isLoading = true;
  String? _error;
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  // Filter & Sort State
  final List<String> _selectedTypes = [];
  final List<String> _selectedCategories = []; // 'physical', 'special', 'status'
  String _sortBy = 'name'; // 'name', 'power', 'accuracy', 'pp'
  bool _sortAscending = true;

  @override
  void initState() {
    super.initState();
    _loadPokemon();
  }

  @override
  void didUpdateWidget(covariant PokemonMovesTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pokemonId != widget.pokemonId) {
      _loadPokemon();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadPokemon() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final pkm = await context.read<PokemonProvider>().fetchPokemonDetail(widget.pokemonId);
      if (mounted) {
        setState(() {
          _pokemon = pkm;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _isLoading = false;
        });
      }
    }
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
                            setState(() {}); // rebuild parent tab widget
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
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFFFFD600)),
      );
    }

    if (_error != null || _pokemon == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Error loading moves data.',
              style: TextStyle(color: Colors.grey[400], fontSize: 16),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: _loadPokemon,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF3F51B5),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: const Text('Retry', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      );
    }

    // Get unique/distinct moves
    final distinctMoves = _pokemon!.moves.toSet().toList();
    final provider = context.watch<PokemonProvider>();

    // Load details synchronously
    final movesWithDetails = distinctMoves.map((moveName) {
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

    return Column(
      children: [
        // Search & Filter Row
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: Container(
                  height: 48,
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E1E2E),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.grey[850]!),
                  ),
                  child: Row(
                    children: [
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 12),
                        child: Icon(Icons.search_rounded, color: Colors.grey),
                      ),
                      Expanded(
                        child: TextField(
                          controller: _searchController,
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
                            contentPadding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                        ),
                      ),
                      if (_searchQuery.isNotEmpty)
                        IconButton(
                          icon: const Icon(Icons.clear, color: Colors.grey, size: 20),
                          onPressed: () {
                            _searchController.clear();
                            setState(() {
                              _searchQuery = '';
                            });
                          },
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
                  borderRadius: BorderRadius.circular(14),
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
        ),

        // Active filters indicators row
        if (hasActiveFilters)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Wrap(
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
          ),

        // List
        Expanded(
          child: filteredMoves.isEmpty
              ? Center(
                  child: Text(
                    'No moves found',
                    style: TextStyle(color: Colors.grey[600], fontSize: 15),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  itemCount: filteredMoves.length,
                  itemBuilder: (context, index) {
                    final moveData = filteredMoves[index];
                    final rawName = moveData['name'] as String;
                    final displayName = formatGeneralName(rawName);

                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E1E2E),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: Colors.grey[850]!,
                        ),
                      ),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                displayName,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: TypeColors.getColor(moveData['type'] as String? ?? 'normal').withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                (moveData['type'] as String? ?? 'normal').toUpperCase(),
                                style: TextStyle(
                                  color: TypeColors.getColor(moveData['type'] as String? ?? 'normal'),
                                  fontSize: 8,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                          ],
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
                        trailing: Icon(
                          Icons.arrow_forward_ios_rounded,
                          color: Colors.grey[600],
                          size: 14,
                        ),
                        onTap: () {
                          MoveDetailDialog.show(context, rawName, showLearnedBy: false);
                        },
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
