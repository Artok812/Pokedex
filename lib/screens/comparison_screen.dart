import 'dart:math' as math;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/pokemon_provider.dart';
import '../models/pokemon.dart';
import '../widgets/offline_image.dart';
import '../widgets/type_badge.dart';
import '../utils/app_colors.dart';
import '../services/poke_api_service.dart';
import '../services/fakemon_storage_service.dart';
import 'pokemon_detail_screen.dart';
import 'home_screen.dart';

class ComparisonScreen extends StatefulWidget {
  final int? initialPokemonId;

  const ComparisonScreen({
    super.key,
    this.initialPokemonId,
  });

  @override
  State<ComparisonScreen> createState() => _ComparisonScreenState();
}

class _ComparisonScreenState extends State<ComparisonScreen> {
  final List<Pokemon?> _selectedPokemon = [null, null];
  final List<bool> _loading = [false, false];

  final List<Color> _slotColors = const [
    Color(0xFFFF1744), // Slot 1: Crimson Red
    Color(0xFF2979FF), // Slot 2: Electric Blue
    Color(0xFF00E676), // Slot 3: Emerald Green
  ];

  @override
  void initState() {
    super.initState();
    if (widget.initialPokemonId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _loadPokemonForSlot(0, widget.initialPokemonId!);
      });
    }
  }

  Future<void> _loadPokemonForSlot(int slotIndex, int pokemonId) async {
    setState(() {
      _loading[slotIndex] = true;
      _selectedPokemon[slotIndex] = null;
    });

    try {
      if (pokemonId < 0) {
        final fakemon = FakemonStorageService.getFakemon(pokemonId);
        if (fakemon != null) {
          setState(() {
            _selectedPokemon[slotIndex] = fakemon;
            _loading[slotIndex] = false;
          });
          return;
        }
      }

      // 1. Try to load from database cache instantly
      final cachedJson = await PokeApiService.getCachedPokemonJson(pokemonId.toString());
      if (cachedJson != null) {
        final mon = Pokemon.fromJson(Map<String, dynamic>.from(cachedJson));
        setState(() {
          _selectedPokemon[slotIndex] = mon;
          _loading[slotIndex] = false;
        });
        return; // Loaded instantly!
      }

      if (!mounted) return;
      // 2. Fallback to API/network fetch via Provider
      final provider = context.read<PokemonProvider>();
      final fullMon = await provider.fetchPokemonDetail(pokemonId);
      if (!mounted) return;
      setState(() {
        _selectedPokemon[slotIndex] = fullMon;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to load Pokémon details: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading[slotIndex] = false;
        });
      }
    }
  }

  void _clearSlot(int slotIndex) {
    setState(() {
      if (slotIndex == 2) {
        if (_selectedPokemon.length > 2) {
          _selectedPokemon.removeAt(2);
          _loading.removeAt(2);
        }
      } else {
        _selectedPokemon[slotIndex] = null;
      }
    });
  }

  void _showSelectorSheet(int slotIndex) {
    final provider = context.read<PokemonProvider>();
    
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        String searchQuery = '';
        return DraggableScrollableSheet(
          initialChildSize: 0.75,
          maxChildSize: 0.95,
          minChildSize: 0.5,
          expand: false,
          builder: (context, scrollController) {
            return StatefulBuilder(
              builder: (context, setModalState) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Column(
                    children: [
                      // Pull handle
                      Container(
                        width: 40,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: Colors.grey[700],
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const Text(
                        'Select Pokémon to Compare',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),
                      // Search box
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.search, color: Colors.grey),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextField(
                                style: const TextStyle(color: Colors.white),
                                decoration: const InputDecoration(
                                  border: InputBorder.none,
                                  hintText: 'Search Pokémon by name or ID...',
                                  hintStyle: TextStyle(color: Colors.grey),
                                ),
                                onChanged: (v) {
                                  setModalState(() {
                                    searchQuery = v;
                                  });
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      // Results List
                      // =========================================================================
                      // ARCHITECTURAL DECISION: Cross-Comparison of Official & Fakemon
                      // -------------------------------------------------------------------------
                      // While user-created Imagination Island creations are kept isolated from
                      // official Pokédex evolution chains and alternate forms, the Comparison
                      // Screen is explicitly designed to support head-to-head stat, typing, and
                      // move comparisons between official Pokémon and custom creations.
                      // Both official and custom Pokémon are queried and displayed in this picker.
                      // =========================================================================
                      Expanded(
                        child: FutureBuilder<List<PokemonListItem>>(
                          future: () async {
                            final official = await provider.searchPokemon(searchQuery);
                            final allFakemon = FakemonStorageService.loadAllFakemon();
                            final filteredFakemon = allFakemon.where((f) {
                              final query = searchQuery.trim().toLowerCase();
                              if (query.isEmpty) return true;
                              return f.name.toLowerCase().contains(query) ||
                                     f.id.toString() == query;
                            }).map((f) => PokemonListItem(
                              name: f.name,
                              url: 'https://pokeapi.co/api/v2/pokemon/${f.id}/',
                            )).toList();
                            return [...filteredFakemon, ...official];
                          }(),
                          builder: (context, snapshot) {
                            if (snapshot.connectionState == ConnectionState.waiting) {
                              return const Center(
                                child: CircularProgressIndicator(color: AppColors.accent),
                              );
                            }
                            
                            final list = snapshot.data ?? [];
                            if (list.isEmpty) {
                              return const Center(
                                child: Text(
                                  'No Pokémon found',
                                  style: TextStyle(color: Colors.grey),
                                ),
                              );
                            }

                            return ListView.builder(
                              controller: scrollController,
                              itemCount: list.length,
                              itemBuilder: (context, index) {
                                final p = list[index];
                                return ListTile(
                                  leading: OfflineImage(
                                    pokemonId: p.id,
                                    width: 40,
                                    height: 40,
                                  ),
                                  title: Text(
                                    p.displayName,
                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                                  ),
                                  subtitle: Text(
                                    p.id < 0 ? 'Custom Fakemon' : p.pokedexNumber,
                                    style: TextStyle(color: Colors.grey[500]),
                                  ),
                                  onTap: () {
                                    Navigator.pop(ctx);
                                    _loadPokemonForSlot(slotIndex, p.id);
                                  },
                                );
                              },
                            );
                          },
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

  int _getHighestStatValue(String statKey) {
    int maxVal = 0;
    for (final mon in _selectedPokemon) {
      if (mon != null) {
        final val = mon.stats[statKey] ?? 0;
        if (val > maxVal) {
          maxVal = val;
        }
      }
    }
    return maxVal;
  }

  int _getHighestTotalStats() {
    int maxVal = 0;
    for (final mon in _selectedPokemon) {
      if (mon != null) {
        final sum = mon.stats.values.fold(0, (a, b) => a + b);
        if (sum > maxVal) {
          maxVal = sum;
        }
      }
    }
    return maxVal;
  }

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.canPop(context);
    final hasSelection = _selectedPokemon.any((p) => p != null);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            canPop ? Icons.arrow_back_ios_new_rounded : Icons.menu,
            color: Colors.white,
            size: canPop ? 20 : 28,
          ),
          onPressed: () {
            if (canPop) {
              Navigator.maybePop(context);
            } else {
              HomeScreen.scaffoldKey.currentState?.openDrawer();
            }
          },
        ),
        title: const Text('Compare Pokémon'),
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top comparison slots (2 or 3 columns)
              Row(
                children: List.generate(_selectedPokemon.length, (index) {
                  double leftPad = 0;
                  double rightPad = 0;
                  if (_selectedPokemon.length == 2) {
                    leftPad = index == 0 ? 0 : 6;
                    rightPad = index == 0 ? 6 : 0;
                  } else {
                    leftPad = index == 0 ? 0 : 4;
                    rightPad = index == 2 ? 0 : 4;
                  }
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(left: leftPad, right: rightPad),
                      child: _buildSlotCard(index),
                    ),
                  );
                }),
              ),
              
              if (_selectedPokemon.length == 2 &&
                  _selectedPokemon[0] != null &&
                  _selectedPokemon[1] != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12.0),
                  child: Center(
                    child: TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.accent,
                        backgroundColor: AppColors.surface,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(color: AppColors.accent.withValues(alpha: 0.3)),
                        ),
                      ),
                      onPressed: () {
                        setState(() {
                          _selectedPokemon.add(null);
                          _loading.add(false);
                        });
                      },
                      icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                      label: const Text(
                        'Compare 3rd Pokémon (Optional)',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 24),
              
              if (!hasSelection)
                Container(
                  height: 300,
                  alignment: Alignment.center,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.compare_arrows_rounded, size: 64, color: Colors.grey[800]),
                      const SizedBox(height: 16),
                      Text(
                        'Select Pokémon to begin comparison',
                        style: TextStyle(color: Colors.grey[500], fontSize: 16, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                )
              else ...[
                // Radar Chart Section (between images/slots and bar graphs)
                _buildRadarChartSection(),
                const SizedBox(height: 24),

                // Stats Comparison Section (bar graphs)
                _buildStatsComparisonSection(),
                const SizedBox(height: 24),

                // General Information Table
                _buildGeneralInfoSection(),
                const SizedBox(height: 32),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSlotCard(int index) {
    final mon = _selectedPokemon[index];
    final color = _slotColors[index];
    final isLoading = _loading[index];

    if (isLoading) {
      return Container(
        height: 140,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.3), width: 1.5),
        ),
        child: const Center(
          child: CircularProgressIndicator(color: AppColors.accent),
        ),
      );
    }

    if (mon == null) {
      final cardWidget = GestureDetector(
        onTap: () => _showSelectorSheet(index),
        child: CustomPaint(
          painter: DashedRectPainter(color: color.withValues(alpha: 0.4), strokeWidth: 1.5, gap: 4.0),
          child: Container(
            height: 140,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.02),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.add_rounded, color: color.withValues(alpha: 0.8), size: 28),
                const SizedBox(height: 8),
                Text(
                  'Add Pokémon',
                  style: TextStyle(
                    color: color.withValues(alpha: 0.8),
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      if (index == 2) {
        return Stack(
          children: [
            cardWidget,
            Positioned(
              top: 6,
              right: 6,
              child: InkWell(
                onTap: () => _clearSlot(index),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.black.withValues(alpha: 0.4),
                  ),
                  child: const Icon(
                    Icons.close_rounded,
                    color: Colors.redAccent,
                    size: 14,
                  ),
                ),
              ),
            ),
          ],
        );
      }
      return cardWidget;
    }

    final typeColor = TypeColors.getColor(mon.primaryType);
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          CupertinoPageRoute(
            builder: (_) => PokemonDetailScreen(initialPokemonId: mon.id),
          ),
        );
      },
      child: Container(
        height: 140,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppColors.surface,
              Color.lerp(AppColors.surface, typeColor, 0.15)!,
            ],
          ),
          border: Border.all(
            color: color.withValues(alpha: 0.6),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.1),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Stack(
          children: [
            Positioned(
              right: -10,
              bottom: -10,
              child: Icon(
                Icons.catching_pokemon,
                size: 64,
                color: Colors.white.withValues(alpha: 0.02),
              ),
            ),
            Positioned(
              top: 6,
              right: 6,
              child: InkWell(
                onTap: () => _clearSlot(index),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.black.withValues(alpha: 0.4),
                  ),
                  child: const Icon(
                    Icons.close_rounded,
                    color: Colors.redAccent,
                    size: 14,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Expanded(
                    child: OfflineImage(
                      pokemonId: mon.id,
                      fit: BoxFit.contain,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    mon.displayName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    mon.id < 0 ? 'Custom Fakemon' : mon.pokedexNumber,
                    style: TextStyle(
                      color: Colors.grey[500],
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRadarChartSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey[850]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Stat Shape (Radar Chart)',
            style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          RadarChart(
            comparedPokemon: _selectedPokemon,
            colors: _slotColors,
          ),
        ],
      ),
    );
  }

  Widget _buildStatsComparisonSection() {
    final statsKeys = [
      {'key': 'hp', 'label': 'HP'},
      {'key': 'attack', 'label': 'ATK'},
      {'key': 'defense', 'label': 'DEF'},
      {'key': 'special-attack', 'label': 'SPA'},
      {'key': 'special-defense', 'label': 'SPD'},
      {'key': 'speed', 'label': 'SPE'},
    ];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey[850]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Base Stats Comparison',
            style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          Column(
            children: statsKeys.map((s) {
              final statKey = s['key']!;
              final statLabel = s['label']!;
              final highestVal = _getHighestStatValue(statKey);

              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 36,
                      child: Text(
                        statLabel,
                        style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        children: List.generate(_selectedPokemon.length, (index) {
                          final mon = _selectedPokemon[index];
                          if (mon == null) return const SizedBox.shrink();
                          
                          final value = mon.stats[statKey] ?? 0;
                          final color = _slotColors[index];

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Row(
                              children: [
                                Expanded(
                                  child: AnimatedStatBar(
                                    value: value.toDouble(),
                                    max: 200,
                                    color: color,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                SizedBox(
                                  width: 28,
                                  child: Text(
                                    '$value',
                                    style: TextStyle(
                                      color: value == highestVal ? Colors.white : Colors.grey[500],
                                      fontSize: 11,
                                      fontWeight: value == highestVal ? FontWeight.bold : FontWeight.normal,
                                    ),
                                    textAlign: TextAlign.end,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildGeneralInfoSection() {
    final highestTotal = _getHighestTotalStats();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey[850]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'General Information',
            style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          _buildInfoRow(
            label: 'Height',
            values: List.generate(_selectedPokemon.length, (index) {
              final mon = _selectedPokemon[index];
              return mon?.heightInMeters ?? '-';
            }),
          ),
          const Divider(color: Colors.white10, height: 16),
          _buildInfoRow(
            label: 'Weight',
            values: List.generate(_selectedPokemon.length, (index) {
              final mon = _selectedPokemon[index];
              return mon?.weightInKg ?? '-';
            }),
          ),
          const Divider(color: Colors.white10, height: 16),
          _buildInfoRowWidget(
            label: 'Types',
            widgets: List.generate(_selectedPokemon.length, (index) {
              final mon = _selectedPokemon[index];
              if (mon == null) return const Text('-', style: TextStyle(color: Colors.grey));
              return Wrap(
                spacing: 4,
                runSpacing: 4,
                alignment: WrapAlignment.center,
                children: mon.types.map((t) => TypeBadge(type: t)).toList(),
              );
            }),
          ),
          const Divider(color: Colors.white10, height: 16),
          _buildInfoRow(
            label: 'Ability',
            values: List.generate(_selectedPokemon.length, (index) {
              final mon = _selectedPokemon[index];
              if (mon == null || mon.abilities.isEmpty) return '-';
              return formatPokemonName(mon.abilities.first);
            }),
          ),
          const Divider(color: Colors.white10, height: 16),
          _buildInfoRowWidget(
            label: 'Total Stats',
            widgets: List.generate(_selectedPokemon.length, (index) {
              final mon = _selectedPokemon[index];
              if (mon == null) return const Text('-', style: TextStyle(color: Colors.grey));
              
              final total = mon.stats.values.fold(0, (a, b) => a + b);
              final isWinner = total == highestTotal;

              return Text(
                '$total',
                style: TextStyle(
                  color: isWinner ? const Color(0xFFFFD600) : Colors.white,
                  fontWeight: isWinner ? FontWeight.bold : FontWeight.normal,
                  fontSize: 14,
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow({required String label, required List<String> values}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 80,
          child: Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Row(
            children: List.generate(_selectedPokemon.length, (index) {
              final mon = _selectedPokemon[index];
              return Expanded(
                child: Center(
                  child: Text(
                    values[index],
                    style: TextStyle(
                      color: mon != null ? Colors.white : Colors.grey[600],
                      fontSize: 13,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              );
            }),
          ),
        ),
      ],
    );
  }

  Widget _buildInfoRowWidget({required String label, required List<Widget> widgets}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 80,
          child: Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Row(
            children: List.generate(_selectedPokemon.length, (index) {
              return Expanded(
                child: Center(
                  child: widgets[index],
                ),
              );
            }),
          ),
        ),
      ],
    );
  }
}

class DashedRectPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  final double gap;

  DashedRectPainter({required this.color, required this.strokeWidth, required this.gap});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(
          Rect.fromLTWH(0, 0, size.width, size.height),
          const Radius.circular(16)));

    final dashedPath = _buildDashedPath(path, gap);
    canvas.drawPath(dashedPath, paint);
  }

  Path _buildDashedPath(Path source, double gap) {
    final dashed = Path();
    for (final metric in source.computeMetrics()) {
      var distance = 0.0;
      var draw = true;
      while (distance < metric.length) {
        final length = draw ? gap * 1.5 : gap;
        if (draw) {
          dashed.addPath(
            metric.extractPath(distance, distance + length),
            Offset.zero,
          );
        }
        distance += length;
        draw = !draw;
      }
    }
    return dashed;
  }

  @override
  bool shouldRepaint(covariant DashedRectPainter oldDelegate) => false;
}

class AnimatedStatBar extends StatelessWidget {
  final double value;
  final double max;
  final Color color;

  const AnimatedStatBar({
    super.key,
    required this.value,
    required this.max,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final widthPercentage = max > 0 ? (value / max).clamp(0.0, 1.0) : 0.0;
    
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: widthPercentage),
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOutCubic,
      builder: (context, val, child) {
        return LayoutBuilder(
          builder: (context, constraints) {
            return Stack(
              children: [
                Container(
                  height: 6,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                Container(
                  height: 6,
                  width: constraints.maxWidth * val,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(3),
                    boxShadow: [
                      BoxShadow(
                        color: color.withValues(alpha: 0.2),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

// Radar Chart visual representation
class RadarChart extends StatelessWidget {
  final List<Pokemon?> comparedPokemon;
  final List<Color> colors;

  const RadarChart({
    super.key,
    required this.comparedPokemon,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final activePokemon = comparedPokemon.where((p) => p != null).toList();

    return Column(
      children: [
        Container(
          height: 200,
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: CustomPaint(
            painter: RadarChartPainter(
              comparedPokemon: comparedPokemon,
              colors: colors,
            ),
          ),
        ),
        if (activePokemon.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: List.generate(comparedPokemon.length, (index) {
              final mon = comparedPokemon[index];
              if (mon == null) return const SizedBox.shrink();
              final color = colors[index];
              
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white24, width: 1),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    mon.displayName.toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              );
            }),
          ),
        ],
      ],
    );
  }
}

class RadarChartPainter extends CustomPainter {
  final List<Pokemon?> comparedPokemon;
  final List<Color> colors;

  RadarChartPainter({required this.comparedPokemon, required this.colors});

  static const List<String> _statKeys = [
    'hp',
    'attack',
    'defense',
    'speed',
    'special-defense',
    'special-attack',
  ];

  static const List<String> _statLabels = [
    'HP',
    'ATK',
    'DEF',
    'SPE',
    'SPD',
    'SPA',
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = math.min(size.width, size.height) / 2 - 32;
    if (maxRadius <= 0) return;

    // Find the maximum stat value among all compared pokemon (up to 18 stats total)
    int maxStatVal = 0;
    for (final mon in comparedPokemon) {
      if (mon != null) {
        for (final statKey in _statKeys) {
          final val = mon.stats[statKey] ?? 0;
          if (val > maxStatVal) {
            maxStatVal = val;
          }
        }
      }
    }
    if (maxStatVal == 0) {
      maxStatVal = 100;
    }

    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    final linePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.12)
      ..strokeWidth = 1.0;

    final textPainter = TextPainter(
      textDirection: TextDirection.ltr,
    );

    const int levels = 4;
    for (int l = 1; l <= levels; l++) {
      final r = maxRadius * (l / levels);
      final path = Path();
      for (int i = 0; i < 6; i++) {
        final angle = i * math.pi / 3 - math.pi / 2;
        final x = center.dx + math.cos(angle) * r;
        final y = center.dy + math.sin(angle) * r;
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      path.close();
      canvas.drawPath(path, gridPaint);

      // Label the level value on the top vertical axis
      final gridVal = (maxStatVal * l / levels).round();
      final labelSpan = TextSpan(
        text: '$gridVal',
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.35),
          fontSize: 8,
          fontWeight: FontWeight.w600,
        ),
      );
      final valPainter = TextPainter(
        text: labelSpan,
        textDirection: TextDirection.ltr,
      )..layout();
      
      valPainter.paint(
        canvas,
        Offset(center.dx + 4, center.dy - r - valPainter.height / 2),
      );
    }

    for (int i = 0; i < 6; i++) {
      final angle = i * math.pi / 3 - math.pi / 2;
      final outerX = center.dx + math.cos(angle) * maxRadius;
      final outerY = center.dy + math.sin(angle) * maxRadius;

      canvas.drawLine(center, Offset(outerX, outerY), linePaint);

      final label = _statLabels[i];
      textPainter.text = TextSpan(
        text: label,
        style: const TextStyle(
          color: Colors.white70,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      );
      textPainter.layout();

      const labelOffsetMultiplier = 1.22;
      final labelX = center.dx + math.cos(angle) * (maxRadius * labelOffsetMultiplier) - textPainter.width / 2;
      final labelY = center.dy + math.sin(angle) * (maxRadius * labelOffsetMultiplier) - textPainter.height / 2;
      
      textPainter.paint(canvas, Offset(labelX, labelY));
    }

    // Pass 1: Draw and blend all filled polygons using an offscreen layer
    canvas.saveLayer(Rect.fromLTWH(0, 0, size.width, size.height), Paint());

    for (int pIndex = 0; pIndex < comparedPokemon.length; pIndex++) {
      final mon = comparedPokemon[pIndex];
      if (mon == null) continue;

      final color = colors[pIndex];
      final points = <Offset>[];

      for (int i = 0; i < 6; i++) {
        final statKey = _statKeys[i];
        final val = mon.stats[statKey] ?? 0;
        final r = (val.toDouble() / maxStatVal.toDouble()).clamp(0.0, 1.0) * maxRadius;
        final angle = i * math.pi / 3 - math.pi / 2;
        final x = center.dx + math.cos(angle) * r;
        final y = center.dy + math.sin(angle) * r;
        points.add(Offset(x, y));
      }

      final polyPath = Path();
      polyPath.moveTo(points[0].dx, points[0].dy);
      for (int i = 1; i < 6; i++) {
        polyPath.lineTo(points[i].dx, points[i].dy);
      }
      polyPath.close();

      final fillPaint = Paint()
        ..color = color.withValues(alpha: 0.35)
        ..style = PaintingStyle.fill
        ..blendMode = BlendMode.plus;
      canvas.drawPath(polyPath, fillPaint);
    }

    canvas.restore();

    // Pass 2: Draw all boundary lines and point indicators
    for (int pIndex = 0; pIndex < comparedPokemon.length; pIndex++) {
      final mon = comparedPokemon[pIndex];
      if (mon == null) continue;

      final color = colors[pIndex];
      final points = <Offset>[];

      for (int i = 0; i < 6; i++) {
        final statKey = _statKeys[i];
        final val = mon.stats[statKey] ?? 0;
        final r = (val.toDouble() / maxStatVal.toDouble()).clamp(0.0, 1.0) * maxRadius;
        final angle = i * math.pi / 3 - math.pi / 2;
        final x = center.dx + math.cos(angle) * r;
        final y = center.dy + math.sin(angle) * r;
        points.add(Offset(x, y));
      }

      final polyPath = Path();
      polyPath.moveTo(points[0].dx, points[0].dy);
      for (int i = 1; i < 6; i++) {
        polyPath.lineTo(points[i].dx, points[i].dy);
      }
      polyPath.close();

      final strokePaint = Paint()
        ..color = color.withValues(alpha: 0.9)
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke;
      canvas.drawPath(polyPath, strokePaint);

      final pointPaint = Paint()
        ..color = color
        ..style = PaintingStyle.fill;

      for (final pt in points) {
        canvas.drawCircle(pt, 3.5, pointPaint);
        canvas.drawCircle(
          pt,
          3.5,
          Paint()
            ..color = Colors.white
            ..strokeWidth = 1.0
            ..style = PaintingStyle.stroke,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant RadarChartPainter oldDelegate) {
    return oldDelegate.comparedPokemon != comparedPokemon || oldDelegate.colors != colors;
  }
}
