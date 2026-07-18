import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../models/pokemon.dart';
import '../../providers/roster_provider.dart';
import '../../providers/pokemon_provider.dart';
import '../../utils/app_colors.dart';
import '../pokemon_filter_widgets.dart';
import '../offline_image.dart';
import '../../services/fakemon_storage_service.dart';

class RosterSearchSection extends StatefulWidget {
  final bool isVisible;
  final VoidCallback onAddComplete;

  const RosterSearchSection({
    super.key,
    required this.isVisible,
    required this.onAddComplete,
  });

  @override
  State<RosterSearchSection> createState() => _RosterSearchSectionState();
}

class _RosterSearchSectionState extends State<RosterSearchSection> {
  final TextEditingController _searchController = TextEditingController();
  bool _showFakemonTab = false;
  int _lastScrollIndex = 0;
  int _lastScrollTimestamp = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final query = context.read<PokemonProvider>().getSearchQuery(
        FilterScope.roster,
      );
      _searchController.text = query;
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _addPokemonToRoster(PokemonListItem item) async {
    final rosterProvider = context.read<RosterProvider>();
    final pokemonProvider = context.read<PokemonProvider>();

    // Fetch full pokemon details
    final pokemon = await pokemonProvider.fetchPokemonDetail(item.id);

    // Add to roster pool
    final added = rosterProvider.addPokemonToRoster(pokemon);

    if (mounted) {
      if (added) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${pokemon.displayName} added to Roster Pool!'),
            backgroundColor: AppColors.primary,
          ),
        );
        widget.onAddComplete();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Roster is full!'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final pokemonProvider = context.watch<PokemonProvider>();

    // Filtered Fakemon creations
    final List<Pokemon> filteredFakemon =
        FakemonStorageService.loadAllFakemon().where((p) {
          final query = _searchController.text.trim().toLowerCase();
          if (query.isEmpty) return true;
          return p.name.toLowerCase().contains(query);
        }).toList();

    return AnimatedSize(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
      child:
          !widget.isVisible
              ? const SizedBox.shrink()
              : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Sliding tab control: Database vs Fakemon
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    height: 38,
                    decoration: BoxDecoration(
                      color: const Color(0xFF131322),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.grey[850]!),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () {
                              setState(() {
                                _showFakemonTab = false;
                                _searchController.clear();
                                pokemonProvider.setSearchQuery(
                                  '',
                                  FilterScope.roster,
                                );
                              });
                            },
                            child: Container(
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color:
                                    !_showFakemonTab
                                        ? AppColors.primary
                                        : Colors.transparent,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'Official Database',
                                style: TextStyle(
                                  color:
                                      !_showFakemonTab
                                          ? Colors.white
                                          : Colors.grey,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: GestureDetector(
                            onTap: () {
                              setState(() {
                                _showFakemonTab = true;
                                _searchController.clear();
                                pokemonProvider.setSearchQuery(
                                  '',
                                  FilterScope.roster,
                                );
                              });
                            },
                            child: Container(
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color:
                                    _showFakemonTab
                                        ? AppColors.primary
                                        : Colors.transparent,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'Custom Pokémon',
                                style: TextStyle(
                                  color:
                                      _showFakemonTab
                                          ? Colors.white
                                          : Colors.grey,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Search box
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.search, color: Colors.grey),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: _searchController,
                            onChanged: (v) {
                              if (_showFakemonTab) {
                                setState(
                                  () {},
                                ); // Rebuild to filter Fakemon list locally
                              } else {
                                pokemonProvider.setSearchQuery(
                                  v,
                                  FilterScope.roster,
                                );
                              }
                            },
                            style: const TextStyle(color: Colors.white),
                            decoration: InputDecoration(
                              border: InputBorder.none,
                              hintText:
                                  _showFakemonTab
                                      ? 'Search custom Pokémon...'
                                      : 'Search database to add to Roster...',
                              hintStyle: const TextStyle(color: Colors.grey),
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.clear, color: Colors.grey),
                          onPressed: () {
                            _searchController.clear();
                            if (_showFakemonTab) {
                              setState(() {});
                            } else {
                              pokemonProvider.setSearchQuery(
                                '',
                                FilterScope.roster,
                              );
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  if (!_showFakemonTab) ...[
                    // Database filters
                    Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap:
                                () => showPokemonTypeSelector(
                                  context,
                                  provider: pokemonProvider,
                                  scope: FilterScope.roster,
                                  isType1: true,
                                ),
                            child: PokemonTypeFilterBadge(
                              type: pokemonProvider.getSelectedType1(
                                FilterScope.roster,
                              ),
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
                                  scope: FilterScope.roster,
                                  isType1: false,
                                ),
                            child: PokemonTypeFilterBadge(
                              type: pokemonProvider.getSelectedType2(
                                FilterScope.roster,
                              ),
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
                              FilterScope.roster,
                            );
                            _searchController.clear();
                            pokemonProvider.setSearchQuery(
                              '',
                              FilterScope.roster,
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
                                  scope: FilterScope.roster,
                                ),
                            child: PokemonRegionFilterBadge(
                              region: pokemonProvider.getSelectedRegion(
                                FilterScope.roster,
                              ),
                            ),
                          ),
                        ),
                        if (pokemonProvider.getSelectedRegion(
                                  FilterScope.roster,
                                ) !=
                                null &&
                            pokemonProvider.getSelectedRegion(
                                  FilterScope.roster,
                                ) !=
                                'All') ...[
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: () {
                              pokemonProvider.setRegionFilter(
                                null,
                                FilterScope.roster,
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
                    PokemonSortSelector(
                      provider: pokemonProvider,
                      scope: FilterScope.roster,
                    ),
                    const SizedBox(height: 16),
                    if (pokemonProvider.isSearchOrFilterActiveForScope(
                      FilterScope.roster,
                    ))
                      SizedBox(
                        height: 120,
                        child:
                            pokemonProvider
                                    .getPokemonList(FilterScope.roster)
                                    .isEmpty
                                ? Center(
                                  child: Text(
                                    'No Pokémon found',
                                    style: TextStyle(color: Colors.grey[600]),
                                  ),
                                )
                                : NotificationListener<ScrollNotification>(
                                  onNotification: (notification) {
                                    final pixels = notification.metrics.pixels;
                                    final int itemIndex =
                                        (pixels / 112.0).round();
                                    if (itemIndex >= 0 &&
                                        itemIndex != _lastScrollIndex) {
                                      _lastScrollIndex = itemIndex;
                                      final now =
                                          DateTime.now().millisecondsSinceEpoch;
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
                                            .getPokemonList(FilterScope.roster)
                                            .length,
                                    itemBuilder: (context, index) {
                                      final p =
                                          pokemonProvider.getPokemonList(
                                            FilterScope.roster,
                                          )[index];
                                      return GestureDetector(
                                        onTap: () => _addPokemonToRoster(p),
                                        child: Container(
                                          width: 100,
                                          margin: const EdgeInsets.only(
                                            right: 12,
                                          ),
                                          padding: const EdgeInsets.all(8),
                                          decoration: BoxDecoration(
                                            color: AppColors.surface,
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                            border: Border.all(
                                              color: Colors.grey[800]!
                                                  .withValues(alpha: 0.5),
                                            ),
                                          ),
                                          child: Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              OfflineImage(
                                                pokemonId: p.id,
                                                width: 60,
                                                height: 60,
                                              ),
                                              const SizedBox(height: 8),
                                              Text(
                                                p.displayName,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                                textAlign: TextAlign.center,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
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
                  ] else ...[
                    // Fakemon results
                    SizedBox(
                      height: 120,
                      child:
                          filteredFakemon.isEmpty
                              ? Center(
                                child: Text(
                                  _searchController.text.isEmpty
                                      ? 'No custom Pokémon created yet.\nCreate one in Imagination Island!'
                                      : 'No custom Pokémon found',
                                  style: TextStyle(color: Colors.grey[600]),
                                  textAlign: TextAlign.center,
                                ),
                              )
                              : NotificationListener<ScrollNotification>(
                                onNotification: (notification) {
                                  final pixels = notification.metrics.pixels;
                                  final int itemIndex =
                                      (pixels / 112.0).round();
                                  if (itemIndex >= 0 &&
                                      itemIndex != _lastScrollIndex) {
                                    _lastScrollIndex = itemIndex;
                                    final now =
                                        DateTime.now().millisecondsSinceEpoch;
                                    if (now - _lastScrollTimestamp > 80) {
                                      HapticFeedback.lightImpact();
                                      _lastScrollTimestamp = now;
                                    }
                                  }
                                  return false;
                                },
                                child: ListView.builder(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: filteredFakemon.length,
                                  itemBuilder: (context, index) {
                                    final p = filteredFakemon[index];
                                    return GestureDetector(
                                      onTap: () {
                                        final rosterProvider =
                                            context.read<RosterProvider>();
                                        if (rosterProvider
                                            .isPokemonOnActiveRoster(p)) {
                                          ScaffoldMessenger.of(
                                            context,
                                          ).showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                '${p.displayName} is already in the Roster!',
                                              ),
                                              backgroundColor:
                                                  Colors.amber[850],
                                            ),
                                          );
                                          return;
                                        }
                                        final added = rosterProvider
                                            .addPokemonToRoster(p);
                                        if (added) {
                                          ScaffoldMessenger.of(
                                            context,
                                          ).showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                '${p.displayName} added to Roster Pool!',
                                              ),
                                              backgroundColor:
                                                  AppColors.primary,
                                            ),
                                          );
                                          widget.onAddComplete();
                                        } else {
                                          ScaffoldMessenger.of(
                                            context,
                                          ).showSnackBar(
                                            const SnackBar(
                                              content: Text('Roster is full!'),
                                              backgroundColor: Colors.redAccent,
                                            ),
                                          );
                                        }
                                      },
                                      child: Container(
                                        width: 100,
                                        margin: const EdgeInsets.only(
                                          right: 12,
                                        ),
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: AppColors.surface,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          border: Border.all(
                                            color: Colors.grey[800]!.withValues(
                                              alpha: 0.5,
                                            ),
                                          ),
                                        ),
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            OfflineImage(
                                              pokemonId: p.id,
                                              width: 60,
                                              height: 60,
                                            ),
                                            const SizedBox(height: 8),
                                            Text(
                                              p.name,
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 12,
                                                fontWeight: FontWeight.bold,
                                              ),
                                              textAlign: TextAlign.center,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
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
                  ],
                ],
              ),
    );
  }
}
