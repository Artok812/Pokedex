import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';
import '../providers/pokemon_provider.dart';
import '../models/pokemon.dart';
import '../widgets/offline_image.dart';
import '../widgets/pokemon_type_effectiveness.dart';
import '../widgets/pokemon_filter_widgets.dart';
import '../utils/app_colors.dart';
import 'home_screen.dart';
import 'pokemon_detail_screen.dart';
import 'comparison_screen.dart';

class PokedexScreen extends StatefulWidget {
  const PokedexScreen({super.key});

  @override
  State<PokedexScreen> createState() => _PokedexScreenState();
}

class _PokedexScreenState extends State<PokedexScreen> {
  final ScrollController _scrollController = ScrollController();
  TextEditingController? _autocompleteController;
  FocusNode? _autocompleteFocusNode;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = context.read<PokemonProvider>();
      provider.loadInitial();
    });
  }

  void _openPokemonFromSearch(PokemonProvider provider, PokemonListItem selection) {
    _autocompleteFocusNode?.unfocus();
    provider.selectPokemon(selection.id, selection.name, FilterScope.pokedex);
    Navigator.push(
      context,
      CupertinoPageRoute(
        builder: (_) => PokemonDetailScreen(initialPokemonId: selection.id),
      ),
    );
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Widget _buildFilterBar(PokemonProvider provider) {
    final t1 = provider.getSelectedType1(FilterScope.pokedex);
    final t2 = provider.getSelectedType2(FilterScope.pokedex);
    final region = provider.getSelectedRegion(FilterScope.pokedex);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => showPokemonTypeSelector(context, provider: provider, scope: FilterScope.pokedex, isType1: true),
                    child: PokemonTypeFilterBadge(type: t1, hint: 'Type 1', height: 50, fontSize: 16),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => showPokemonTypeSelector(context, provider: provider, scope: FilterScope.pokedex, isType1: false),
                    child: PokemonTypeFilterBadge(type: t2, hint: 'Type 2', height: 50, fontSize: 16),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () {
                    provider.setTypeFilter(null, null, FilterScope.pokedex);
                    _autocompleteController?.clear();
                  },
                  child: Container(
                    height: 50,
                    width: 50,
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.grey[800]!),
                    ),
                    child: const Icon(Icons.clear, color: Colors.redAccent),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => showPokemonRegionSelector(context, provider: provider, scope: FilterScope.pokedex),
                    child: PokemonRegionFilterBadge(region: region, height: 50, fontSize: 16),
                  ),
                ),
              ),
              if (region != null && region != 'All') ...[
                const SizedBox(width: 8),
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () {
                      provider.setRegionFilter(null, FilterScope.pokedex);
                    },
                    child: Container(
                      height: 50,
                      width: 50,
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey[800]!),
                      ),
                      child: const Icon(Icons.clear, color: Colors.redAccent),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  void _showMatchingPokemonList(BuildContext context, PokemonProvider provider) {
    final list = provider.getPokemonList(FilterScope.pokedex);
    showDialog(
      context: context,
      builder: (ctx) {
        return Dialog(
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${list.length} Pokémon Found',
                      style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.grey),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: list.length,
                  itemBuilder: (context, index) {
                    final p = list[index];
                    return ListTile(
                      leading: OfflineImage(
                        pokemonId: p.id,
                        width: 40,
                        height: 40,
                      ),
                      title: Text(p.displayName, style: const TextStyle(color: Colors.white)),
                      subtitle: Text(p.pokedexNumber, style: const TextStyle(color: Colors.grey)),
                      onTap: () {
                        Navigator.pop(context);
                        provider.selectPokemon(p.id, p.name, FilterScope.pokedex);
                        Navigator.push(
                          context,
                          CupertinoPageRoute(
                            builder: (_) => PokemonDetailScreen(initialPokemonId: p.id),
                          ),
                        );
                      },
                      onLongPress: () {
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ComparisonScreen(initialPokemonId: p.id),
                          ),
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
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        _autocompleteFocusNode?.unfocus();
        _autocompleteController?.clear();
      },
      child: ColoredBox(
        color: AppColors.background,
        child: SafeArea(
          child: Consumer<PokemonProvider>(
            builder: (context, provider, child) {
              return CustomScrollView(
                controller: _scrollController,
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              IconButton(
                                icon: const Icon(Icons.menu, color: Colors.white, size: 28),
                                onPressed: () => HomeScreen.scaffoldKey.currentState?.openDrawer(),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                              ),
                              const SizedBox(width: 16),
                              Text(
                                'Pokedex',
                                style: TextStyle(
                                  color: Colors.grey[100],
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.5,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          
                          Row(
                            children: [
                              Expanded(
                                child: Container(
                                  height: 50,
                                  decoration: BoxDecoration(
                                    color: AppColors.surface,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: Colors.grey[800]!),
                                  ),
                                  child: Autocomplete<PokemonListItem>(
                                    optionsBuilder: (TextEditingValue textEditingValue) async {
                                      if (textEditingValue.text == '') {
                                        return const Iterable<PokemonListItem>.empty();
                                      }
                                      return await provider.searchPokemon(textEditingValue.text);
                                    },
                                    displayStringForOption: (PokemonListItem option) => option.displayName,
                                    onSelected: (PokemonListItem selection) {
                                      _openPokemonFromSearch(provider, selection);
                                    },
                                    fieldViewBuilder: (context, controller, focusNode, onEditingComplete) {
                                      _autocompleteController = controller;
                                      _autocompleteFocusNode = focusNode;
                                      return TextField(
                                        controller: controller,
                                        focusNode: focusNode,
                                        style: const TextStyle(color: Colors.white),
                                        decoration: InputDecoration(
                                          hintText: 'Search by name...',
                                          hintStyle: TextStyle(color: Colors.grey[600]),
                                          prefixIcon: Icon(Icons.search_rounded, color: Colors.grey[500]),
                                          suffixIcon: ValueListenableBuilder<TextEditingValue>(
                                            valueListenable: controller,
                                            builder: (context, value, _) {
                                              if (value.text.isEmpty) return const SizedBox.shrink();
                                              return IconButton(
                                                icon: const Icon(Icons.clear, color: Colors.grey),
                                                onPressed: () {
                                                  controller.clear();
                                                },
                                              );
                                            },
                                          ),
                                          border: InputBorder.none,
                                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                                        ),
                                        onEditingComplete: onEditingComplete,
                                      );
                                    },
                                    optionsViewBuilder: (context, onSelected, options) {
                                      return Align(
                                        alignment: Alignment.topLeft,
                                        child: Container(
                                          width: MediaQuery.of(context).size.width - 40,
                                          margin: const EdgeInsets.only(top: 8),
                                          constraints: const BoxConstraints(maxHeight: 250),
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(12),
                                            boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 10, offset: Offset(0, 4))],
                                          ),
                                          child: Material(
                                            color: AppColors.surface,
                                            shape: RoundedRectangleBorder(
                                              borderRadius: BorderRadius.circular(12),
                                              side: BorderSide(color: Colors.grey[800]!),
                                            ),
                                            clipBehavior: Clip.antiAlias,
                                            child: ListView.builder(
                                              padding: EdgeInsets.zero,
                                              itemCount: options.length,
                                              itemBuilder: (BuildContext context, int index) {
                                                final option = options.elementAt(index);
                                                return ListTile(
                                                  leading: OfflineImage(
                                                    pokemonId: option.id,
                                                    width: 30,
                                                    height: 30,
                                                  ),
                                                  title: Text(option.displayName, style: const TextStyle(color: Colors.white)),
                                                  subtitle: Text(option.pokedexNumber, style: TextStyle(color: Colors.grey[500], fontSize: 11)),
                                                  onTap: () {
                                                    // Open directly instead of Autocomplete's internal _select so
                                                    // re-selecting any searched Pokemon never gets ignored.
                                                    _openPokemonFromSearch(provider, option);
                                                  },
                                                );
                                              },
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                               Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(8),
                                  onTap: () => _showMatchingPokemonList(context, provider),
                                  child: Container(
                                    height: 50,
                                    width: 50,
                                    decoration: BoxDecoration(
                                      color: AppColors.surface,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: Colors.grey[800]!),
                                    ),
                                    child: Center(
                                      child: Text(
                                        provider.getPokemonList(FilterScope.pokedex).length.toString(),
                                        style: const TextStyle(
                                          color: Color(0xFFF0EAE1),
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
  
                  SliverToBoxAdapter(
                    child: _buildFilterBar(provider),
                  ),
  
                  SliverToBoxAdapter(
                    child: PokemonSortSelector(
                      provider: provider,
                      scope: FilterScope.pokedex,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                    ),
                  ),

                  if (provider.getDerivedTypes(FilterScope.pokedex).isNotEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Type Matchups',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 12),
                            PokemonTypeEffectiveness(types: provider.derivedTypes),
                          ],
                        ),
                      ),
                    ),

  
  
  
                  // Loading indicator
                  if (provider.isBackgroundLoading && provider.selectedPokemonId == null)
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 32),
                        child: Center(
                          child: Column(
                            children: [
                              SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color: Color(0xFFFFD600),
                                ),
                              ),
                              SizedBox(height: 12),
                              Text(
                                'Loading Pokémon data...',
                                style: TextStyle(color: Colors.grey, fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
  
                  // Inline Info Page removed
                    
                  const SliverToBoxAdapter(child: SizedBox(height: 100)),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
