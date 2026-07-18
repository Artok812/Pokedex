import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/pokemon.dart';
import '../models/team.dart';
import '../providers/team_provider.dart';
import '../providers/pokemon_provider.dart';
import '../widgets/team_slot.dart';
import '../widgets/team_stats_table.dart';
import '../widgets/dialogs/team_dialogs.dart';
import '../widgets/sheets/team_selector_sheet.dart';
import '../widgets/pokemon_filter_widgets.dart';
import '../widgets/offline_image.dart';
import '../utils/app_colors.dart';
import 'home_screen.dart';
import 'team_member_customizer_screen.dart';
import 'team_type_analysis_screen.dart';

class TeamDetailScreen extends StatefulWidget {
  const TeamDetailScreen({super.key});

  @override
  State<TeamDetailScreen> createState() => _TeamDetailScreenState();
}

class _TeamDetailScreenState extends State<TeamDetailScreen> {
  late TextEditingController _searchController;
  final ScrollController _scrollController = ScrollController();

  bool _isSearchVisible = false;
  int? _selectedTeamIndex;
  int? _targetSlotIndex;
  int? _draggingIndex;
  int? _hoveredIndex;
  int _lastScrollIndex = 0;
  int _lastScrollTimestamp = 0;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: context.read<PokemonProvider>().getSearchQuery(FilterScope.teamBuilder),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }




  void _onSlotTapped(int index, Pokemon? pokemon) {
    if (pokemon == null) {
      // Reset filters so the list starts clean
      final provider = context.read<PokemonProvider>();
      provider.setTypeFilter(null, null, FilterScope.teamBuilder);
      provider.setSearchQuery('', FilterScope.teamBuilder);
      _searchController.clear();
      setState(() {
        _isSearchVisible = true;
        _targetSlotIndex = index;
        _selectedTeamIndex = null;
      });
    } else {
      Navigator.push(
        context,
        CupertinoPageRoute(
          builder: (context) => TeamMemberCustomizerScreen(
            initialIndex: index,
          ),
        ),
      );
    }
  }

  int? _findNextEmptySlot(PokemonTeam team) {
    for (int i = 0; i < team.members.length; i++) {
      if (team.members[i] == null) {
        return i;
      }
    }
    return null;
  }

  void _addPokemonToTeam(PokemonListItem item) async {
    final teamProvider = context.read<TeamProvider>();
    final pokemonProvider = context.read<PokemonProvider>();

    // Fetch full pokemon details to add to team
    final pokemon = await pokemonProvider.fetchPokemonDetail(
      item.id,
    );
    if (!mounted) return;
    final targetIndex = _targetSlotIndex;

    if (targetIndex != null) {
      teamProvider.setMemberInActiveTeam(targetIndex, pokemon);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${pokemon.displayName} added to Slot ${targetIndex + 1}!',
          ),
          backgroundColor: AppColors.primary,
          duration: const Duration(seconds: 1),
        ),
      );
    } else {
      if (teamProvider.isActiveTeamFull()) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Team is full!'),
            backgroundColor: Colors.redAccent,
          ),
        );
        return;
      }
      final added = teamProvider.addToActiveTeam(pokemon);
      if (added) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${pokemon.displayName} added!'),
            backgroundColor: AppColors.primary,
            duration: const Duration(seconds: 1),
          ),
        );
      }
    }

    final team = teamProvider.activeTeam;
    int? nextEmpty;
    if (team != null) {
      nextEmpty = _findNextEmptySlot(team);
    }

    setState(() {
      if (nextEmpty != null) {
        _isSearchVisible = true;
        _targetSlotIndex = nextEmpty;
      } else {
        _isSearchVisible = false;
        _targetSlotIndex = null;
      }
      _selectedTeamIndex = null;
    });
  }

  void _removePokemonFromTeam(int index) {
    context.read<TeamProvider>().removeFromActiveTeam(index);
    setState(() {
      _selectedTeamIndex = null;
      _targetSlotIndex = null;
      _isSearchVisible = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        FocusScope.of(context).unfocus();
        if (_isSearchVisible && _targetSlotIndex != null) {
          final team = context.read<TeamProvider>().activeTeam;
          if (team != null) {
            final hasMon =
                _targetSlotIndex! < team.members.length &&
                team.members[_targetSlotIndex!] != null;
            if (hasMon) {
              _searchController.clear();
              context.read<PokemonProvider>().setSearchQuery('', FilterScope.teamBuilder);
              setState(() {
                _isSearchVisible = false;
                _targetSlotIndex = null;
              });
            }
          }
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: Navigator.canPop(context)
              ? IconButton(
                  icon: const Icon(Icons.arrow_back, color: Colors.white),
                  onPressed: () => Navigator.maybePop(context),
                )
              : IconButton(
                  icon: const Icon(Icons.menu, color: Colors.white),
                  onPressed: () => HomeScreen.scaffoldKey.currentState?.openDrawer(),
                ),
          actions: [
            Builder(
              builder: (context) {
                final team = context.watch<TeamProvider>().activeTeam;
                if (team == null || team.isEmpty) return const SizedBox.shrink();
                return IconButton(
                  icon: const Icon(Icons.analytics_outlined, color: Colors.white),
                  tooltip: 'Type Analysis',
                  onPressed: () {
                    Navigator.push(
                      context,
                      CupertinoPageRoute(
                        builder: (_) => TeamTypeAnalysisScreen(team: team),
                      ),
                    );
                  },
                );
              },
            ),
          ],
        ),
        body: SafeArea(
          bottom: true,
          child: Consumer2<TeamProvider, PokemonProvider>(
            builder: (context, teamProvider, pokemonProvider, _) {
            final team = teamProvider.activeTeam;
            if (team == null) {
              return const Center(
                child: Text(
                  'Team not found',
                  style: TextStyle(color: Colors.white),
                ),
              );
            }

            return SingleChildScrollView(
              controller: _scrollController,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text(
                        'Team: ',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: () => TeamSelectorSheet.show(
                          context,
                          teamProvider: teamProvider,
                          activeTeam: team,
                          onNewTeamCreated: () {
                            setState(() {
                              _selectedTeamIndex = null;
                              _targetSlotIndex = null;
                              _isSearchVisible = false;
                            });
                          },
                        ),
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              padding: const EdgeInsets.only(bottom: 2, right: 14),
                              decoration: const BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(
                                    color: Colors.white54,
                                    width: 1.5,
                                  ),
                                ),
                              ),
                              child: Text(
                                team.name,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 28,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            Positioned(
                              bottom: 0,
                              right: 0,
                              child: CustomPaint(
                                size: const Size(10, 8),
                                painter: TrianglePainter(),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      IconButton(
                        icon: const Icon(Icons.edit_outlined, color: Colors.grey, size: 20),
                        tooltip: 'Rename Team',
                        onPressed: () => TeamDialogs.showRenameTeamDialog(context, team),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
                        tooltip: 'Delete Team',
                        onPressed: () => TeamDialogs.showDeleteTeamConfirmation(
                          context,
                          team,
                          onDeleted: () {
                            setState(() {
                              _selectedTeamIndex = null;
                              _targetSlotIndex = null;
                              _isSearchVisible = false;
                            });
                          },
                        ),
                      ),
                    ],
                  ),

                  AnimatedSize(
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeInOut,
                    child:
                        !_isSearchVisible
                            ? const SizedBox.shrink()
                            : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SizedBox(height: 16),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.surface,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.search,
                                        color: Colors.grey,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: TextField(
                                          controller: _searchController,
                                          onChanged:
                                              (v) => pokemonProvider
                                                  .setSearchQuery(v, FilterScope.teamBuilder),
                                          style: const TextStyle(
                                            color: Colors.white,
                                          ),
                                          decoration: InputDecoration(
                                            border: InputBorder.none,
                                            hintText:
                                                _targetSlotIndex != null &&
                                                        _targetSlotIndex! <
                                                            team
                                                                .members
                                                                .length &&
                                                        team.members[_targetSlotIndex!] !=
                                                            null
                                                    ? 'Search to replace ${team.members[_targetSlotIndex!]!.pokemon.displayName}...'
                                                    : 'Search Pokémon...',
                                            hintStyle: const TextStyle(
                                              color: Colors.grey,
                                            ),
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        icon: const Icon(
                                          Icons.clear,
                                          color: Colors.grey,
                                        ),
                                        onPressed: () {
                                          _searchController.clear();
                                          pokemonProvider.setSearchQuery('', FilterScope.teamBuilder);
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    Expanded(
                                      child: GestureDetector(
                                        onTap:
                                            () => showPokemonTypeSelector(
                                              context,
                                              provider: pokemonProvider,
                                              scope: FilterScope.teamBuilder,
                                              isType1: true,
                                            ),
                                        child: PokemonTypeFilterBadge(
                                          type: pokemonProvider.getSelectedType1(FilterScope.teamBuilder),
                                          hint: 'Type 1',
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: GestureDetector(
                                        onTap:
                                            () => showPokemonTypeSelector(
                                              context,
                                              provider: pokemonProvider,
                                              scope: FilterScope.teamBuilder,
                                              isType1: false,
                                            ),
                                        child: PokemonTypeFilterBadge(
                                          type: pokemonProvider.getSelectedType2(FilterScope.teamBuilder),
                                          hint: 'Type 2',
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    GestureDetector(
                                      onTap: () {
                                        pokemonProvider.setTypeFilter(
                                          null,
                                          null,
                                          FilterScope.teamBuilder,
                                        );
                                        _searchController.clear();
                                        pokemonProvider.setSearchQuery('', FilterScope.teamBuilder);
                                      },
                                      child: Container(
                                        height: 40,
                                        width: 40,
                                        decoration: BoxDecoration(
                                          color: AppColors.surface,
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          border: Border.all(
                                            color: Colors.grey[800]!,
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.clear,
                                          color: Colors.redAccent,
                                          size: 20,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Expanded(
                                      child: GestureDetector(
                                        onTap:
                                            () => showPokemonRegionSelector(
                                              context,
                                              provider: pokemonProvider,
                                              scope: FilterScope.teamBuilder,
                                            ),
                                        child: PokemonRegionFilterBadge(
                                          region: pokemonProvider.getSelectedRegion(FilterScope.teamBuilder),
                                        ),
                                      ),
                                    ),
                                    if (pokemonProvider.getSelectedRegion(FilterScope.teamBuilder) != null &&
                                        pokemonProvider.getSelectedRegion(FilterScope.teamBuilder) != 'All') ...[
                                      const SizedBox(width: 8),
                                      GestureDetector(
                                        onTap: () {
                                          pokemonProvider.setRegionFilter(
                                            null,
                                            FilterScope.teamBuilder,
                                          );
                                        },
                                        child: Container(
                                          height: 40,
                                          width: 40,
                                          decoration: BoxDecoration(
                                            color: AppColors.surface,
                                            borderRadius: BorderRadius.circular(8),
                                            border: Border.all(color: Colors.grey[800]!),
                                          ),
                                          child: const Icon(
                                            Icons.clear,
                                            color: Colors.redAccent,
                                            size: 20,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 12),
                                PokemonSortSelector(provider: pokemonProvider, scope: FilterScope.teamBuilder),
                                const SizedBox(height: 16),
                                if (pokemonProvider.isSearchOrFilterActiveForScope(FilterScope.teamBuilder))
                                  SizedBox(
                                    height: 120,
                                    child:
                                        pokemonProvider.getPokemonList(FilterScope.teamBuilder).isEmpty
                                            ? Center(
                                              child: Text(
                                                'No Pokémon found',
                                                style: TextStyle(
                                                  color: Colors.grey[600],
                                                ),
                                              ),
                                            )
                                            : NotificationListener<ScrollNotification>(
                                                onNotification: (notification) {
                                                  final pixels = notification.metrics.pixels;
                                                  final int itemIndex = (pixels / 112.0).round();
                                                  if (itemIndex >= 0 && itemIndex != _lastScrollIndex) {
                                                    _lastScrollIndex = itemIndex;
                                                    final now = DateTime.now().millisecondsSinceEpoch;
                                                    if (now - _lastScrollTimestamp > 80) {
                                                      HapticFeedback.lightImpact();
                                                      _lastScrollTimestamp = now;
                                                    }
                                                  }
                                                  return false;
                                                },
                                                child: ListView.builder(
                                                  scrollDirection: Axis.horizontal,
                                                  itemCount:
                                                      pokemonProvider
                                                          .getPokemonList(FilterScope.teamBuilder)
                                                          .length,
                                                  itemBuilder: (context, index) {
                                                    final p =
                                                        pokemonProvider
                                                            .getPokemonList(FilterScope.teamBuilder)[index];
                                                    return GestureDetector(
                                                      onTap:
                                                          () =>
                                                              _addPokemonToTeam(p),
                                                      child: Container(
                                                        width: 100,
                                                        margin:
                                                            const EdgeInsets.only(
                                                              right: 12,
                                                            ),
                                                        padding:
                                                            const EdgeInsets.all(8),
                                                        decoration: BoxDecoration(
                                                          color: AppColors.surface,
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                12,
                                                              ),
                                                          border: Border.all(
                                                            color: Colors.grey[800]!
                                                                .withValues(
                                                                  alpha: 0.5,
                                                                ),
                                                          ),
                                                        ),
                                                        child: Column(
                                                          mainAxisAlignment:
                                                              MainAxisAlignment
                                                                  .center,
                                                          children: [
                                                            OfflineImage(
                                                              pokemonId: p.id,
                                                              width: 60,
                                                              height: 60,
                                                            ),
                                                            const SizedBox(
                                                              height: 8,
                                                            ),
                                                            Text(
                                                              p.displayName,
                                                              style:
                                                                  const TextStyle(
                                                                    color:
                                                                        Colors
                                                                            .white,
                                                                    fontSize: 12,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .bold,
                                                                  ),
                                                              textAlign:
                                                                  TextAlign.center,
                                                              maxLines: 1,
                                                              overflow:
                                                                  TextOverflow
                                                                      .ellipsis,
                                                            ),
                                                            const SizedBox(height: 2),
                                                            Text(
                                                              p.pokedexNumber,
                                                              style: TextStyle(
                                                                color: Colors.grey[500],
                                                                fontSize: 10,
                                                                fontWeight: FontWeight.w600,
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                    );
                                                  },
                                                ),
                                              ),
                                  ),
                                const SizedBox(height: 24),
                              ],
                            ),
                  ),

                  const SizedBox(height: 24),

                  // Members grid (3×2)
                  const Text(
                    'Members',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      const crossAxisCount = 3;
                      const spacing = 10.0;
                      final itemWidth =
                          (constraints.maxWidth -
                              spacing * (crossAxisCount - 1)) /
                          crossAxisCount;
                      final itemHeight = itemWidth * 1.35;
                      return GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: crossAxisCount,
                          crossAxisSpacing: spacing,
                          mainAxisSpacing: spacing,
                          childAspectRatio: itemWidth / itemHeight,
                        ),
                        itemCount: 6,
                        itemBuilder: (context, index) {
                          int visualIndex = index;
                          if (_draggingIndex != null && _hoveredIndex != null) {
                            if (index == _draggingIndex) {
                              visualIndex = _hoveredIndex!;
                            } else if (index == _hoveredIndex) {
                              visualIndex = _draggingIndex!;
                            }
                          }
                          final member =
                              visualIndex < team.members.length
                                  ? team.members[visualIndex]
                                  : null;
                          final isSelected =
                              _selectedTeamIndex == index ||
                              _targetSlotIndex == index;
                          return Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color:
                                    isSelected
                                        ? const Color(0xFFFFD600)
                                        : Colors.transparent,
                                width: 2,
                              ),
                            ),
                            child: DragTarget<int>(
                              onWillAcceptWithDetails: (details) {
                                if (details.data != index) {
                                  setState(() {
                                    _hoveredIndex = index;
                                  });
                                  HapticFeedback.lightImpact();
                                  return true;
                                }
                                return false;
                              },
                              onLeave: (data) {
                                if (_hoveredIndex == index) {
                                  setState(() {
                                    _hoveredIndex = null;
                                  });
                                }
                              },
                              onAcceptWithDetails: (details) {
                                context.read<TeamProvider>().swapActiveTeamMembers(details.data, index);
                                HapticFeedback.mediumImpact();
                                setState(() {
                                  _draggingIndex = null;
                                  _hoveredIndex = null;
                                });
                              },
                              builder: (context, candidateData, rejectedData) {
                                final slotWidget = TeamSlot(
                                  index: index,
                                  pokemon: member?.pokemon,
                                  onTap:
                                      () => _onSlotTapped(index, member?.pokemon),
                                  onRemove: member?.pokemon == null
                                      ? null
                                      : () {
                                          HapticFeedback.mediumImpact();
                                          TeamDialogs.showRemoveConfirmation(
                                            context,
                                            member!.pokemon,
                                            onConfirm: () => _removePokemonFromTeam(index),
                                          );
                                        },
                                );

                                return LongPressDraggable<int>(
                                  data: index,
                                  onDragStarted: () {
                                    setState(() {
                                      _draggingIndex = index;
                                    });
                                    HapticFeedback.lightImpact();
                                  },
                                  onDragEnd: (details) {
                                    setState(() {
                                      _draggingIndex = null;
                                      _hoveredIndex = null;
                                    });
                                  },
                                  onDraggableCanceled: (velocity, offset) {
                                    setState(() {
                                      _draggingIndex = null;
                                      _hoveredIndex = null;
                                    });
                                  },
                                  feedback: Material(
                                    color: Colors.transparent,
                                    child: SizedBox(
                                      width: itemWidth,
                                      height: itemHeight,
                                      child: Opacity(
                                        opacity: 0.8,
                                        child: slotWidget,
                                      ),
                                    ),
                                  ),
                                  childWhenDragging: Opacity(
                                    opacity: 0.3,
                                    child: slotWidget,
                                  ),
                                  child: slotWidget,
                                );
                              },
                            ),
                          );
                        },
                      );
                    },
                  ),

                  const SizedBox(height: 32),

                  // Team Stats Summary
                  const Text(
                    'Team Stats',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (team.isEmpty)
                    Text(
                      'Add Pokémon to see stats',
                      style: TextStyle(color: Colors.grey[600]),
                    )
                  else
                    TeamStatsTable(team: team),


                ],
              ),
            );
          },
        ),
      ),),
    );
  }
}

class TrianglePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.grey[600]!
      ..style = PaintingStyle.fill;
    final path = Path();
    path.moveTo(0, size.height);
    path.lineTo(size.width, size.height);
    path.lineTo(size.width, 0);
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
