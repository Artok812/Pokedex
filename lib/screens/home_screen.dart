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
import 'maps_screen.dart';
import 'build_pokedex_screen.dart';
import 'games_screen.dart';
import '../widgets/dialogs/data_update_dialog.dart';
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
    const MapsScreen(),
    const BuildPokedexScreen(),
    const GamesScreen(),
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
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      PokeApiService.flushDb();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _currentIndex == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_currentIndex == 10 &&
            (BuildPokedexScreen.activeState?.handleBack() ?? false)) {
          return;
        }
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
                icon: Icons.auto_stories_rounded,
                title: 'Build Your Own Pokédex',
                index: 10,
              ),
              _buildDrawerItem(
                icon: Icons.sports_esports_rounded,
                title: 'Games',
                index: 11,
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
              _buildDrawerItem(
                icon: Icons.compare_arrows_rounded,
                title: 'Compare Pokémon',
                index: 7,
              ),
              _buildDrawerItem(
                icon: Icons.map_rounded,
                title: 'Region Maps',
                index: 9,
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
              ListTile(
                leading: Icon(Icons.cloud_download_rounded, color: Colors.grey[500]),
                title: const Text(
                  'Check for Data Update',
                  style: TextStyle(color: Colors.white),
                ),
                onTap: () {
                  Navigator.pop(context); // Close drawer
                  showDialog<void>(
                    context: context,
                    barrierDismissible: false,
                    builder: (_) => const DataUpdateDialog(),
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
}
