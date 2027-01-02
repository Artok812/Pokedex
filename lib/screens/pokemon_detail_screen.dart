import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/pokemon_provider.dart';
import '../models/pokemon.dart';
import '../widgets/pokemon_detail_inline.dart';
import '../widgets/pokemon_moves_tab.dart';
import 'comparison_screen.dart';
import '../services/fakemon_storage_service.dart';

class PokemonDetailScreen extends StatefulWidget {
  final int initialPokemonId;
  final Set<int>? regionalDexMemberIds;

  const PokemonDetailScreen({
    super.key,
    required this.initialPokemonId,
    this.regionalDexMemberIds,
  });

  @override
  State<PokemonDetailScreen> createState() => _PokemonDetailScreenState();
}

class _PokemonDetailScreenState extends State<PokemonDetailScreen> {
  late PageController _pageController;
  int _activePage = 0;
  int? _lastPokemonId;
  bool _isSelectionInitialized = false;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: 0);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final provider = context.read<PokemonProvider>();
        String? name;
        PokemonListItem? listItem;
        try {
          listItem = provider.allPokemonList.firstWhere((p) => p.id == widget.initialPokemonId);
        } catch (_) {}
        if (listItem != null) {
          name = listItem.name;
        } else {
          final fakemon = FakemonStorageService.getFakemon(widget.initialPokemonId);
          if (fakemon != null) {
            name = fakemon.name;
          }
        }
        provider.selectPokemon(widget.initialPokemonId, name ?? 'unknown');
        if (mounted) {
          setState(() {
            _isSelectionInitialized = true;
          });
        }
      }
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Consumer<PokemonProvider>(
          builder: (context, provider, child) {
            String name = '';
            if (_isSelectionInitialized && provider.selectedPokemonId != null) {
              name = provider.selectedPokemonName ?? '';
            } else {
              PokemonListItem? listItem;
              try {
                listItem = provider.allPokemonList.firstWhere((p) => p.id == widget.initialPokemonId);
              } catch (_) {}
              if (listItem != null) {
                name = listItem.name;
              } else {
                final fakemon = FakemonStorageService.getFakemon(widget.initialPokemonId);
                if (fakemon != null) {
                  name = fakemon.name;
                }
              }
            }
            return Text(
              name.toUpperCase(),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
              ),
            );
          },
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.compare_arrows_rounded, color: Colors.white),
            tooltip: 'Compare Pokémon',
            onPressed: () {
              final provider = context.read<PokemonProvider>();
              final id = _isSelectionInitialized
                  ? (provider.selectedPokemonId ?? widget.initialPokemonId)
                  : widget.initialPokemonId;
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ComparisonScreen(initialPokemonId: id),
                ),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        bottom: true,
        child: Consumer<PokemonProvider>(
        builder: (context, provider, child) {
          final id = _isSelectionInitialized
              ? (provider.selectedPokemonId ?? widget.initialPokemonId)
              : widget.initialPokemonId;
          
          if (_lastPokemonId != id) {
            _lastPokemonId = id;
            _activePage = 0;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (_pageController.hasClients) {
                _pageController.jumpToPage(0);
              }
            });
          }

          return Column(
            children: [
              // Custom Sliding Segment Selector
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: Container(
                  height: 46,
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E1E2E),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey[850]!),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () {
                            _pageController.animateToPage(
                              0,
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeInOut,
                            );
                          },
                          child: Container(
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: _activePage == 0
                                  ? const Color(0xFF3F51B5)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              'INFO',
                              style: TextStyle(
                                color: _activePage == 0 ? Colors.white : Colors.grey[500],
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: GestureDetector(
                          onTap: () {
                            _pageController.animateToPage(
                              1,
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeInOut,
                            );
                          },
                          child: Container(
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: _activePage == 1
                                  ? const Color(0xFF3F51B5)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              'MOVES',
                              style: TextStyle(
                                color: _activePage == 1 ? Colors.white : Colors.grey[500],
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Page Content
              Expanded(
                child: PageView(
                  controller: _pageController,
                  onPageChanged: (page) {
                    setState(() {
                      _activePage = page;
                    });
                  },
                  children: [
                    SingleChildScrollView(
                      child: PokemonDetailInline(
                        pokemonId: id,
                        regionalDexMemberIds: widget.regionalDexMemberIds,
                      ),
                    ),
                    PokemonMovesTab(pokemonId: id),
                  ],
                ),
              ),
            ],
          );
        },
        ),
      ),
    );
  }
}
