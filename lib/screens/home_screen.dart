import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'pokedex_screen.dart';
import 'team_detail_screen.dart';
import 'abilities_screen.dart';
import 'moves_screen.dart';
import 'items_screen.dart';
import 'natures_screen.dart';
import 'roster_screen.dart';
import 'comparison_screen.dart';
import 'fakemon_island_screen.dart';
import 'backup_screen.dart';
import 'location_screen.dart';
import '../services/update_service.dart';
import '../providers/pokemon_provider.dart';
import '../services/poke_api_service.dart';
import '../utils/app_colors.dart';

class HomeScreen extends StatefulWidget {
  static final GlobalKey<ScaffoldState> scaffoldKey =
      GlobalKey<ScaffoldState>();
  static HomeScreenState? activeState;

  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => HomeScreenState();
}

class HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  int _currentIndex = 0;
  late UpdateService _updateService;
  late List<bool> _activated;

  static const List<String> _pokemonTypes = [
    'normal', 'fire', 'water', 'electric', 'grass', 'ice',
    'fighting', 'poison', 'ground', 'flying', 'psychic', 'bug',
    'rock', 'ghost', 'dragon', 'dark', 'steel', 'fairy',
  ];

  List<Widget> get _screens => [
    const PokedexScreen(),
    const TeamDetailScreen(),
    const RosterScreen(),
    const AbilitiesScreen(),
    const MovesScreen(),
    const ItemsScreen(),
    const NaturesScreen(),
    const ComparisonScreen(),
    FakemonIslandScreen(isActive: _currentIndex == 8),
  ];

  void _selectRandomTypes() {
    final random = Random();
    final type1 = _pokemonTypes[random.nextInt(_pokemonTypes.length)];
    final type2 = _pokemonTypes[random.nextInt(_pokemonTypes.length)];
    context.read<PokemonProvider>().setTypeFilter(type1, type2, FilterScope.pokedex);
  }

  void setIndex(int index) {
    final bool returningToHome = index == 0 && _currentIndex != 0;
    setState(() {
      if (_currentIndex == 7 && index != 7) {
        _activated[7] = false;
      }
      _currentIndex = index;
      _activated[index] = true;
    });
    if (returningToHome) {
      _selectRandomTypes();
    }
  }

  @override
  void initState() {
    super.initState();
    HomeScreen.activeState = this;
    _activated = List.generate(_screens.length, (index) => index == 0);
    WidgetsBinding.instance.addObserver(this);
    _updateService = context.read<UpdateService>();
    _updateService.addListener(_onUpdateStatusChanged);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _selectRandomTypes();
    });
  }

  @override
  void dispose() {
    if (HomeScreen.activeState == this) {
      HomeScreen.activeState = null;
    }
    WidgetsBinding.instance.removeObserver(this);
    _updateService.removeListener(_onUpdateStatusChanged);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      PokeApiService.flushDb();
    }
  }

  void _onUpdateStatusChanged() {
    if (!_updateService.isUpdating &&
        _updateService.progress == 1.0 &&
        _updateService.error == null) {
      if (mounted) {
        context.read<PokemonProvider>().refresh();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Database update complete! Pokémon list reloaded.'),
            backgroundColor: AppColors.primary,
            duration: Duration(seconds: 4),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _currentIndex == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_currentIndex != 0) {
          setState(() {
            if (_currentIndex == 7) {
              _activated[7] = false;
            }
            _currentIndex = 0;
          });
          _selectRandomTypes();
        }
      },
      child: Scaffold(
        key: HomeScreen.scaffoldKey,
        drawer: Drawer(
          backgroundColor: AppColors.drawerBackground,
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              Container(
                height: 120,
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                margin: const EdgeInsets.only(bottom: 8.0),
                decoration: const BoxDecoration(color: AppColors.primary),
                child: const SafeArea(
                  bottom: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Pokedex',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Definitive Pokédex app for the most elite trainers',
                        style: TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),
              _buildDrawerItem(
                icon: Icons.catching_pokemon,
                title: 'Pokédex',
                index: 0,
              ),
              _buildDrawerItem(
                icon: Icons.groups_rounded,
                title: 'My Teams',
                index: 1,
              ),
              _buildDrawerItem(
                icon: Icons.grid_view_rounded,
                title: 'Rotating Roster',
                index: 2,
              ),
              _buildDrawerItem(
                icon: Icons.explore_outlined,
                title: 'Imagination Island',
                index: 8,
              ),
              _buildDrawerItem(
                icon: Icons.compare_arrows_rounded,
                title: 'Compare Pokémon',
                index: 7,
              ),
              _buildDrawerItem(
                icon: Icons.star_rounded,
                title: 'Abilities',
                index: 3,
              ),
              _buildDrawerItem(
                icon: Icons.bolt_rounded,
                title: 'Moves',
                index: 4,
              ),
              _buildDrawerItem(
                icon: Icons.backpack_rounded,
                title: 'Items',
                index: 5,
              ),
              _buildDrawerItem(
                icon: Icons.psychology_rounded,
                title: 'Natures',
                index: 6,
              ),
              ListTile(
                leading: Icon(Icons.map_outlined, color: Colors.grey[500]),
                title: const Text(
                  'Locations',
                  style: TextStyle(color: Colors.white),
                ),
                onTap: () async {
                  Navigator.pop(context); // Close drawer
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const LocationScreen(),
                    ),
                  );
                  if (mounted && _currentIndex == 0) {
                    _selectRandomTypes();
                  }
                },
              ),
              ListTile(
                leading: Icon(Icons.backup_rounded, color: Colors.grey[500]),
                title: const Text(
                  'Backup & Restore',
                  style: TextStyle(color: Colors.white),
                ),
                onTap: () async {
                  Navigator.pop(context); // Close drawer
                  final restored = await Navigator.push<bool>(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const BackupScreen(),
                    ),
                  );
                  if (mounted) {
                    if (restored == true) {
                      setState(() {
                        _currentIndex = 0;
                        _activated = List.generate(
                          _screens.length,
                          (index) => index == 0,
                        );
                      });
                    }
                    if (_currentIndex == 0) {
                      _selectRandomTypes();
                    }
                  }
                },
              ),
              const Divider(color: Colors.white24),
              Consumer<UpdateService>(
                builder: (context, updateService, _) {
                  return ListTile(
                    leading: const Icon(
                      Icons.sync_rounded,
                      color: Colors.blueAccent,
                    ),
                    title: const Text(
                      'Update Database',
                      style: TextStyle(color: Colors.white),
                    ),
                    subtitle:
                        updateService.isUpdating
                            ? Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SizedBox(height: 4),
                                LinearProgressIndicator(
                                  value: updateService.progress,
                                  backgroundColor: Colors.grey[800],
                                  valueColor:
                                      const AlwaysStoppedAnimation<Color>(
                                        Colors.blueAccent,
                                      ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${(updateService.progress * 100).toStringAsFixed(0)}% Complete',
                                  style: const TextStyle(
                                    color: Colors.grey,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            )
                            : null,
                    onTap: () {
                      Navigator.pop(context);
                      if (!updateService.isUpdating) {
                        updateService.startUpdate();
                      }
                      _showUpdateDialog();
                    },
                  );
                },
              ),
            ],
          ),
        ),
        body: IndexedStack(
          index: _currentIndex,
          children: List.generate(_screens.length, (index) {
            final isActivated = _currentIndex == index || _activated[index];
            if (isActivated) {
              _activated[index] = true;
              return _screens[index];
            } else {
              return const SizedBox.shrink();
            }
          }),
        ),
      ),
    );
  }

  Widget _buildDrawerItem({
    required IconData icon,
    required String title,
    required int index,
  }) {
    final isSelected = _currentIndex == index;
    return ListTile(
      leading: Icon(
        icon,
        color: isSelected ? AppColors.accent : Colors.grey[500],
      ),
      title: Text(
        title,
        style: TextStyle(
          color: isSelected ? Colors.white : Colors.grey[400],
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        ),
      ),
      selected: isSelected,
      selectedTileColor: AppColors.primary.withValues(alpha: 0.2),
      onTap: () {
        setState(() {
          if (_currentIndex == 7 && index != 7) {
            _activated[7] = false;
          }
          _currentIndex = index;
          _activated[index] = true;
        });
        Navigator.pop(context); // Close the drawer
      },
    );
  }

  void _showUpdateDialog() {
    showDialog(
      context: context,
      barrierDismissible: false, // User cannot tap outside to close it
      builder: (context) {
        return const _UpdateDialog();
      },
    );
  }
}

class _UpdateDialog extends StatelessWidget {
  const _UpdateDialog();

  @override
  Widget build(BuildContext context) {
    final updateService = context.watch<UpdateService>();

    return PopScope(
      canPop:
          !updateService
              .isUpdating, // User cannot use back gesture/back button to close while updating
      child: AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text(
          'Updating Database',
          style: TextStyle(color: Colors.white),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (updateService.error != null)
              Text(
                'Error: ${updateService.error}',
                style: const TextStyle(color: Colors.redAccent),
              )
            else ...[
              Text(
                updateService.status,
                style: const TextStyle(color: Colors.white70),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 16),
              LinearProgressIndicator(
                value: updateService.progress,
                backgroundColor: Colors.grey[800],
                valueColor: const AlwaysStoppedAnimation<Color>(
                  Colors.blueAccent,
                ),
              ),
            ],
          ],
        ),
        actions: [
          if (!updateService.isUpdating)
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                updateService.resetState();
              },
              child: const Text('Close'),
            ),
        ],
      ),
    );
  }
}
