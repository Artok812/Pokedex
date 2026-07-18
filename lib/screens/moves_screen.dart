import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/pokemon_provider.dart';
import '../widgets/move_detail_dialog.dart';
import '../widgets/type_badge.dart';
import '../utils/string_utils.dart';
import 'home_screen.dart';

class MovesScreen extends StatefulWidget {
  const MovesScreen({super.key});

  @override
  State<MovesScreen> createState() => _MovesScreenState();
}

class _MovesScreenState extends State<MovesScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  List<Map<String, dynamic>> _allMoves = [];
  bool _isLoading = true;

  // Filter & Sort State
  final List<String> _selectedTypes = [];
  final List<String> _selectedCategories = []; // 'physical', 'special', 'status'
  String _sortBy = 'name'; // 'name', 'power', 'accuracy', 'pp'
  bool _sortAscending = true;

  @override
  void initState() {
    super.initState();
    _loadMoves();
  }

  Future<void> _loadMoves() async {
    try {
      final list = await context.read<PokemonProvider>().fetchFullMovesList();
      if (mounted) {
        setState(() {
          _allMoves = list;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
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
                      // Handle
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
                            setState(() {}); // trigger rebuild of main list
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
    final filtered = _allMoves.where((m) {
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

    filtered.sort((a, b) {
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

    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.menu, color: Colors.white, size: 28),
                    onPressed: () => HomeScreen.scaffoldKey.currentState?.openDrawer(),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                  const SizedBox(width: 16),
                  const Icon(
                    Icons.bolt_rounded,
                    color: Color(0xFFFFD600),
                    size: 28,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Pokémon Moves',
                    style: TextStyle(
                      color: Colors.grey[100],
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    ),
                  ),
                ],
              ),
            ),

            // Search & Filter Row
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 50,
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E1E2E),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.grey[800]!),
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
                              style: const TextStyle(color: Colors.white),
                              decoration: InputDecoration(
                                hintText: 'Search moves...',
                                hintStyle: TextStyle(color: Colors.grey[600]),
                                border: InputBorder.none,
                                contentPadding: const EdgeInsets.symmetric(vertical: 14),
                              ),
                            ),
                          ),
                          if (_searchQuery.isNotEmpty)
                            IconButton(
                              icon: const Icon(Icons.clear, color: Colors.grey),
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
                    height: 50,
                    width: 50,
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E1E2E),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: hasActiveFilters ? const Color(0xFFFFD600) : Colors.grey[800]!,
                      ),
                    ),
                    child: IconButton(
                      icon: Icon(
                        Icons.tune_rounded,
                        color: hasActiveFilters ? const Color(0xFFFFD600) : Colors.white,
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
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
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
                                style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(width: 4),
                              GestureDetector(
                                onTap: () {
                                  setState(() {
                                    _selectedTypes.remove(type);
                                  });
                                },
                                child: Icon(Icons.close, size: 10, color: color),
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
                                style: const TextStyle(color: Colors.blueAccent, fontSize: 10, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(width: 4),
                              GestureDetector(
                                onTap: () {
                                  setState(() {
                                    _selectedCategories.remove(cat);
                                  });
                                },
                                child: const Icon(Icons.close, size: 10, color: Colors.blueAccent),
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
                                style: const TextStyle(color: Colors.purpleAccent, fontSize: 10, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(width: 4),
                              GestureDetector(
                                onTap: () {
                                  setState(() {
                                    _sortBy = 'name';
                                    _sortAscending = true;
                                  });
                                },
                                child: const Icon(Icons.close, size: 10, color: Colors.purpleAccent),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),

            // Moves List
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator(color: Color(0xFFFFD600)))
                  : filtered.isEmpty
                      ? Center(
                          child: Text(
                            'No moves found',
                            style: TextStyle(color: Colors.grey[500], fontSize: 16),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          itemCount: filtered.length,
                          itemBuilder: (context, index) {
                            final move = filtered[index];
                            final name = move['name'] as String;
                            final displayName = formatGeneralName(name);

                            return Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              decoration: BoxDecoration(
                                color: const Color(0xFF1E1E2E),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: Colors.grey[800]!.withValues(alpha: 0.5),
                                ),
                              ),
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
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
                                        color: TypeColors.getColor(move['type'] as String? ?? 'normal').withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        (move['type'] as String? ?? 'normal').toUpperCase(),
                                        style: TextStyle(
                                          color: TypeColors.getColor(move['type'] as String? ?? 'normal'),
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
                                    '${(move['damage_class'] as String? ?? 'status').toUpperCase()}  •  PWR: ${move['power'] ?? '--'}  •  ACC: ${move['accuracy'] != null ? '${move['accuracy']}%' : '--'}  •  PP: ${move['pp'] ?? '--'}',
                                    style: TextStyle(
                                      color: Colors.grey[500],
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                trailing: Icon(
                                  Icons.chevron_right_rounded,
                                  color: Colors.grey[400],
                                ),
                                onTap: () {
                                  MoveDetailDialog.show(context, name, showLearnedBy: true);
                                },
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}
