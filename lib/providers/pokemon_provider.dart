import 'dart:async';
import 'package:flutter/material.dart';
import '../models/pokemon.dart';
import '../models/pokemon_species.dart';
import '../models/evolution_chain.dart';
import '../services/poke_api_service.dart';
import '../services/fakemon_storage_service.dart';

enum FilterScope { pokedex, teamBuilder, roster }

class ScopeFilterState {
  String searchQuery = '';
  String? selectedType1;
  String? selectedType2;
  String? selectedRegion;
  List<PokemonListItem> filteredList = [];
  List<PokemonListItem> sortedList = [];
  List<String> derivedTypes = [];
  int? selectedPokemonId;
  String? selectedPokemonName;
  PokemonSortOption currentSortOption = PokemonSortOption.pokedexNumber;
  SortOrder currentSortOrder = SortOrder.ascending;

  ScopeFilterState({
    this.selectedType1,
    this.selectedRegion,
    List<String>? derivedTypes,
  }) : derivedTypes = derivedTypes ?? [];

  bool get isSearchOrFilterActive =>
      searchQuery.isNotEmpty || selectedType1 != null || selectedType2 != null || selectedRegion != null;
}

class PokemonProvider with ChangeNotifier {
  final PokeApiService _apiService;

  PokemonProvider(this._apiService) {
    _scopes = {
      FilterScope.pokedex: ScopeFilterState(
        selectedType1: 'normal',
        derivedTypes: ['normal'],
      ),
      FilterScope.teamBuilder: ScopeFilterState(),
      FilterScope.roster: ScopeFilterState(),
    };
  }

  late final Map<FilterScope, ScopeFilterState> _scopes;

  List<PokemonListItem> _pokemonList = [];
  List<PokemonListItem> _allPokemonList = [];
  Map<String, List<String>> _pokemonTypesMap = {};

  bool _isLoading = false;
  bool _hasMore = true;
  String? _error;
  int _offset = 0;
  static const int _limit = 20;
  bool _isBackgroundLoading = false;
  Timer? _notifyDebounceTimer;

  void _notifyListenersDebounced() {
    if (_notifyDebounceTimer?.isActive ?? false) return;
    _notifyDebounceTimer = Timer(const Duration(milliseconds: 100), () {
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _notifyDebounceTimer?.cancel();
    super.dispose();
  }

  // Scoped Getters
  List<PokemonListItem> getPokemonList(FilterScope scope) => _scopes[scope]!.sortedList;
  bool isSearchOrFilterActiveForScope(FilterScope scope) => _scopes[scope]!.isSearchOrFilterActive;
  String getSearchQuery(FilterScope scope) => _scopes[scope]!.searchQuery;
  String? getSelectedType1(FilterScope scope) => _scopes[scope]!.selectedType1;
  String? getSelectedType2(FilterScope scope) => _scopes[scope]!.selectedType2;
  String? getSelectedRegion(FilterScope scope) => _scopes[scope]!.selectedRegion;
  List<String> getDerivedTypes(FilterScope scope) => _scopes[scope]!.derivedTypes;
  int? getSelectedPokemonId(FilterScope scope) => _scopes[scope]!.selectedPokemonId;
  String? getSelectedPokemonName(FilterScope scope) => _scopes[scope]!.selectedPokemonName;
  PokemonSortOption getCurrentSortOption(FilterScope scope) => _scopes[scope]!.currentSortOption;
  SortOrder getCurrentSortOrder(FilterScope scope) => _scopes[scope]!.currentSortOrder;

  // Backward Compatible Getters (default to pokedex scope)
  List<PokemonListItem> get pokemonList => getPokemonList(FilterScope.pokedex);
  bool get isSearchOrFilterActive => isSearchOrFilterActiveForScope(FilterScope.pokedex);
  String get searchQuery => getSearchQuery(FilterScope.pokedex);
  String? get selectedType1 => getSelectedType1(FilterScope.pokedex);
  String? get selectedType2 => getSelectedType2(FilterScope.pokedex);
  String? get selectedRegion => getSelectedRegion(FilterScope.pokedex);
  List<String> get derivedTypes => getDerivedTypes(FilterScope.pokedex);
  int? get selectedPokemonId => getSelectedPokemonId(FilterScope.pokedex);
  String? get selectedPokemonName => getSelectedPokemonName(FilterScope.pokedex);
  PokemonSortOption get currentSortOption => getCurrentSortOption(FilterScope.pokedex);
  SortOrder get currentSortOrder => getCurrentSortOrder(FilterScope.pokedex);

  bool get isLoading => _isLoading;
  bool get hasMore => !isSearchOrFilterActive && _hasMore;
  String? get error => _error;
  Map<String, List<String>> get pokemonTypesMap => _pokemonTypesMap;
  bool get isBackgroundLoading => _isBackgroundLoading;
  List<PokemonListItem> get allPokemonList => _allPokemonList;

  /// Load the initial batch of Pokemon
  Future<void> loadInitial() async {
    if (_isLoading || _allPokemonList.isNotEmpty) return;
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      _pokemonList = await _apiService.fetchPokemonList(
        limit: _limit,
        offset: 0,
      );
      _offset = _limit;
      _hasMore = _pokemonList.length == _limit;
      _error = null;
      
      // Update sorted lists for all scopes
      for (final scope in FilterScope.values) {
        _updateSortedList(scope);
      }

      // Also trigger a background fetch for all pokemon and types for instant filtering
      _fetchBackgroundData();
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _fetchBackgroundData() async {
    if (_isBackgroundLoading) return; // Prevent concurrent fetches
    _isBackgroundLoading = true;
    notifyListeners();
    try {
      _allPokemonList = await _apiService.fetchAllPokemonList();
      _pokemonTypesMap = await _apiService.fetchAllPokemonTypes();
      
      // Apply filters for all scopes
      for (final scope in FilterScope.values) {
        _applyFilters(scope);
      }
    } catch (e) {
      // Background fetch failed, filtering will be unavailable or limited
      debugPrint('Background data fetch failed in PokemonProvider: $e');
    } finally {
      _isBackgroundLoading = false;
      notifyListeners();
    }
  }

  /// Load more Pokemon for infinite scroll
  Future<void> loadMore() async {
    if (_isLoading || !_hasMore) return;
    _isLoading = true;
    notifyListeners();

    try {
      final newPokemon = await _apiService.fetchPokemonList(
        limit: _limit,
        offset: _offset,
      );
      _pokemonList.addAll(newPokemon);
      _offset += _limit;
      _hasMore = newPokemon.length == _limit;
      _error = null;
      
      // Update sorted lists for all scopes
      for (final scope in FilterScope.values) {
        _updateSortedList(scope);
      }
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Refresh the list
  Future<void> refresh() async {
    _pokemonList.clear();
    _allPokemonList.clear();
    _offset = 0;
    _hasMore = true;
    _error = null;
    
    for (final scope in FilterScope.values) {
      _scopes[scope]!.filteredList.clear();
      _scopes[scope]!.sortedList.clear();
    }
    
    notifyListeners();
    await loadInitial();
  }

  /// Fetch full details for a Pokemon
  Future<Pokemon> fetchPokemonDetail(dynamic idOrName) {
    if (idOrName is int && idOrName < 0) {
      final customMon = FakemonStorageService.getFakemon(idOrName);
      if (customMon != null) {
        return Future.value(customMon);
      }
    } else if (idOrName is String) {
      final parsedId = int.tryParse(idOrName);
      if (parsedId != null && parsedId < 0) {
        final customMon = FakemonStorageService.getFakemon(parsedId);
        if (customMon != null) {
          return Future.value(customMon);
        }
      }
    }
    return _apiService.fetchPokemon(idOrName);
  }

  /// Fetch species data
  Future<PokemonSpecies> fetchPokemonSpecies(int id, {bool localOnly = false}) async {
    if (id < 0) {
      final customMon = FakemonStorageService.getFakemon(id);
      if (customMon != null) {
        return PokemonSpecies(
          id: id,
          name: customMon.name,
          flavorText: customMon.customDescription ?? 'A unique custom Pokémon found on Fakemon.',
          color: customMon.types.isNotEmpty ? customMon.types.first : 'gray',
          generation: 'Custom',
          genus: 'Custom Pokémon',
          evolutionChainUrl: null,
          varieties: [PokemonListItem(name: customMon.name, url: 'https://pokeapi.co/api/v2/pokemon/${customMon.id}/')],
          eggGroups: ['unknown'],
          genderRate: customMon.genderRate,
        );
      }
    }
    return _apiService.fetchPokemonSpecies(id, localOnly: localOnly);
  }

  /// Fetch evolution chain
  Future<EvolutionChain> fetchEvolutionChain(String url) {
    return _apiService.fetchEvolutionChain(url);
  }

  /// Fetch ability description
  Future<String> fetchAbility(String name) async {
    final customAbility = FakemonStorageService.getCustomAbility(name);
    if (customAbility != null) {
      return customAbility['description'] ?? 'A custom ability.';
    }
    try {
      final ability = await _apiService.fetchAbility(name);
      _notifyListenersDebounced();
      return ability;
    } catch (e) {
      return 'A custom or unknown ability.';
    }
  }

  /// Fetch ability details
  Future<Map<String, dynamic>> fetchAbilityDetails(String name) async {
    final customAbility = FakemonStorageService.getCustomAbility(name);
    if (customAbility != null) {
      return customAbility;
    }
    final details = await _apiService.fetchAbilityDetails(name);
    _notifyListenersDebounced();
    return details;
  }

  Map<String, dynamic>? getAbilityDetailsSync(String name) {
    final customAbility = FakemonStorageService.getCustomAbility(name);
    if (customAbility != null) {
      return customAbility;
    }
    return _apiService.getAbilityDetailsSync(name);
  }

  Map<String, dynamic>? getItemDetailsSync(String name) {
    return _apiService.getItemDetailsSync(name);
  }

  /// Fetch list of all moves
  Future<List<Map<String, dynamic>>> fetchMovesList() async {
    final officialMoves = await _apiService.fetchMovesList();
    final customMoves = FakemonStorageService.loadAllCustomMoves();
    final List<Map<String, dynamic>> combined = List.from(officialMoves);
    for (final cm in customMoves) {
      final exists = combined.any((m) => m['name'].toString().toLowerCase() == cm['name'].toString().toLowerCase());
      if (!exists) {
        combined.add({
          'name': cm['name'],
          'url': 'https://pokeapi.co/api/v2/move/custom/',
        });
      }
    }
    return combined;
  }

  /// Fetch list of all moves with full details included
  Future<List<Map<String, dynamic>>> fetchFullMovesList() {
    return _apiService.fetchFullMovesList();
  }

  /// Fetch move details
  Future<Map<String, dynamic>> fetchMoveDetails(String name) async {
    final customMove = FakemonStorageService.getCustomMove(name);
    if (customMove != null) {
      return customMove;
    }
    try {
      final details = await _apiService.fetchMoveDetails(name);
      _notifyListenersDebounced();
      return details;
    } catch (e) {
      return {
        'name': name,
        'type': 'normal',
        'damage_class': 'status',
        'power': null,
        'accuracy': null,
        'pp': 10,
        'effect_entries': [{'effect': 'A custom or unknown move.'}],
      };
    }
  }

  Map<String, dynamic>? getMoveDetailsSync(String name) {
    final customMove = FakemonStorageService.getCustomMove(name);
    if (customMove != null) {
      return customMove;
    }
    return _apiService.getMoveDetailsSync(name);
  }

  /// Update search query and apply filters
  void setSearchQuery(String query, [FilterScope scope = FilterScope.pokedex]) {
    _scopes[scope]!.searchQuery = query;
    _applyFilters(scope);
  }

  /// Update type filters and apply
  void setTypeFilter(String? type1, String? type2, [FilterScope scope = FilterScope.pokedex]) {
    final state = _scopes[scope]!;
    state.selectedType1 = type1;
    state.selectedType2 = type2;
    
    // When manually filtering by type, clear search and selected pokemon
    if (type1 != null || type2 != null) {
      state.searchQuery = '';
      state.selectedPokemonId = null;
      state.selectedPokemonName = null;
    } else {
      // If both are null (Clear button pressed), also clear selected pokemon
      state.selectedPokemonId = null;
      state.selectedPokemonName = null;
    }
    _applyFilters(scope);
  }

  /// Update region filter and apply
  void setRegionFilter(String? region, [FilterScope scope = FilterScope.pokedex]) {
    final state = _scopes[scope]!;
    state.selectedRegion = region;
    
    // Clear selected pokemon when changing region
    state.selectedPokemonId = null;
    state.selectedPokemonName = null;
    
    _applyFilters(scope);
  }

  /// Select a specific pokemon to show inline
  void selectPokemon(int id, String name, [FilterScope scope = FilterScope.pokedex]) {
    final state = _scopes[scope]!;
    state.selectedPokemonId = id;
    state.selectedPokemonName = name;
    
    // Automatically set the derived types based on the selected pokemon
    final types = _pokemonTypesMap[id.toString()] ?? _pokemonTypesMap[name] ?? [];
    state.derivedTypes = types;
    
    if (types.isNotEmpty) {
      state.selectedType1 = types[0];
      state.selectedType2 = types.length > 1 ? types[1] : null;
    } else {
      state.selectedType1 = null;
      state.selectedType2 = null;
    }
    
    state.searchQuery = ''; // Clear search query so type filters take effect
    _applyFilters(scope);
  }

  void setSortOption(PokemonSortOption option, SortOrder order, [FilterScope scope = FilterScope.pokedex]) {
    final state = _scopes[scope]!;
    state.currentSortOption = option;
    state.currentSortOrder = order;
    _updateSortedList(scope);
    notifyListeners();
  }

  void _updateSortedList(FilterScope scope) {
    final state = _scopes[scope]!;
    final list = state.isSearchOrFilterActive
        ? List<PokemonListItem>.from(state.filteredList)
        : List<PokemonListItem>.from(_allPokemonList.isNotEmpty ? _allPokemonList : _pokemonList);
    _sortList(list, state.currentSortOption, state.currentSortOrder);
    state.sortedList = list;
  }

  /// Apply all active filters to the full list for a specific scope
  void _applyFilters(FilterScope scope) {
    final state = _scopes[scope]!;
    if (!state.isSearchOrFilterActive) {
      state.filteredList = [];
      // Keep pokedex default to 'normal'
      state.derivedTypes = scope == FilterScope.pokedex ? ['normal'] : [];
      _updateSortedList(scope);
      notifyListeners();
      return;
    }

    // Filter by name
    final lowerQuery = state.searchQuery.trim().toLowerCase();
    var currentList = _allPokemonList;

    if (lowerQuery.isNotEmpty) {
      final cleanQuery = lowerQuery.replaceAll('#', '').trim();
      currentList = currentList.where((p) {
        final matchesName = p.name.toLowerCase().contains(lowerQuery);
        final matchesId = p.id.toString() == cleanQuery || 
                          PokeApiService.getSpeciesIdForVariety(p.id).toString() == cleanQuery ||
                          PokeApiService.getSpeciesIdForVariety(p.id).toString().padLeft(3, '0') == cleanQuery;
        return matchesName || matchesId;
      }).toList();
      
      // Update derived types based on first search result
      if (currentList.isNotEmpty) {
        state.derivedTypes = _pokemonTypesMap[currentList.first.id.toString()] ?? _pokemonTypesMap[currentList.first.name] ?? [];
      } else {
        state.derivedTypes = [];
      }
    } else {
      // Not searching by name, so we update derived types based on selection
      state.derivedTypes = [];
      if (state.selectedType1 != null) state.derivedTypes.add(state.selectedType1!);
      if (state.selectedType2 != null && state.selectedType2 != state.selectedType1) state.derivedTypes.add(state.selectedType2!);

      // Filter by type
      if (state.selectedType1 != null || state.selectedType2 != null) {
        currentList = currentList.where((p) {
          final types = _pokemonTypesMap[p.id.toString()] ?? _pokemonTypesMap[p.name] ?? [];
          if (types.isEmpty) return false;

          final t1 = state.selectedType1;
          final t2 = state.selectedType2;

          if (t1 != null && t2 != null) {
            if (t1 == t2) {
              // Pure type: strictly single type
              return types.length == 1 && types.contains(t1.toLowerCase());
            } else {
              // Combo type: exactly these two types
              return types.length == 2 && 
                     types.contains(t1.toLowerCase()) && 
                     types.contains(t2.toLowerCase());
            }
          } else if (t1 != null) {
            // A + None: all pokemon containing A
            return types.contains(t1.toLowerCase());
          } else if (t2 != null) {
            // None + B: all pokemon containing B
            return types.contains(t2.toLowerCase());
          }
          return true;
        }).toList();
      }
    }

    // Filter by Region
    final region = state.selectedRegion;
    if (region != null && region != 'All') {
      currentList = currentList.where((p) {
        final reg = PokeApiService.getRegionForPokemon(p.id, p.name);
        return reg.toLowerCase() == region.toLowerCase();
      }).toList();
    }

    state.filteredList = currentList;
    _updateSortedList(scope);
    notifyListeners();
  }

  /// Search Pokemon by name (for the Team Builder search delegate)
  Future<List<PokemonListItem>> searchPokemon(String query) async {
    if (_allPokemonList.isEmpty) {
      await _fetchBackgroundData();
    }
    if (query.isEmpty) {
      return _allPokemonList.isNotEmpty ? _allPokemonList.take(100).toList() : _pokemonList;
    }
    final lowerQuery = query.toLowerCase();
    final cleanQuery = lowerQuery.replaceAll('#', '').trim();
    return _allPokemonList
        .where((p) {
          final matchesName = p.name.toLowerCase().contains(lowerQuery);
          final matchesId = p.id.toString() == cleanQuery || 
                            PokeApiService.getSpeciesIdForVariety(p.id).toString() == cleanQuery ||
                            PokeApiService.getSpeciesIdForVariety(p.id).toString().padLeft(3, '0') == cleanQuery;
          return matchesName || matchesId;
        })
        .take(50)
        .toList();
  }

  void _sortList(List<PokemonListItem> list, PokemonSortOption sortOption, SortOrder sortOrder) {
    list.sort((a, b) {
      int comparison = 0;
      switch (sortOption) {
        case PokemonSortOption.pokedexNumber:
          final aSpId = PokeApiService.getSpeciesIdForVariety(a.id);
          final bSpId = PokeApiService.getSpeciesIdForVariety(b.id);
          comparison = aSpId.compareTo(bSpId);
          break;
        case PokemonSortOption.name:
          comparison = a.displayName.compareTo(b.displayName);
          break;
        case PokemonSortOption.totalStats:
          comparison = _getPokemonStatValue(a, 'total').compareTo(_getPokemonStatValue(b, 'total'));
          break;
        case PokemonSortOption.hp:
          comparison = _getPokemonStatValue(a, 'hp').compareTo(_getPokemonStatValue(b, 'hp'));
          break;
        case PokemonSortOption.attack:
          comparison = _getPokemonStatValue(a, 'attack').compareTo(_getPokemonStatValue(b, 'attack'));
          break;
        case PokemonSortOption.defense:
          comparison = _getPokemonStatValue(a, 'defense').compareTo(_getPokemonStatValue(b, 'defense'));
          break;
        case PokemonSortOption.specialAttack:
          comparison = _getPokemonStatValue(a, 'special-attack').compareTo(_getPokemonStatValue(b, 'special-attack'));
          break;
        case PokemonSortOption.specialDefense:
          comparison = _getPokemonStatValue(a, 'special-defense').compareTo(_getPokemonStatValue(b, 'special-defense'));
          break;
        case PokemonSortOption.speed:
          comparison = _getPokemonStatValue(a, 'speed').compareTo(_getPokemonStatValue(b, 'speed'));
          break;
      }
      
      // Fallback to id to maintain stable sort
      if (comparison == 0) {
        comparison = a.id.compareTo(b.id);
      }
      
      return sortOrder == SortOrder.ascending ? comparison : -comparison;
    });
  }

  int _getPokemonStatValue(PokemonListItem item, String statKey) {
    return PokeApiService.getPokemonStatSync(item.id, statKey);
  }
}

enum PokemonSortOption {
  pokedexNumber,
  name,
  totalStats,
  hp,
  attack,
  defense,
  specialAttack,
  specialDefense,
  speed,
}

enum SortOrder {
  ascending,
  descending,
}
