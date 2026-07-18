import 'package:flutter_test/flutter_test.dart';
import 'package:Pokedex/providers/pokemon_provider.dart';
import 'package:Pokedex/services/poke_api_service.dart';
import 'package:Pokedex/models/pokemon.dart';

class MockPokeApiService extends PokeApiService {
  final List<PokemonListItem> allPokemon;
  final Map<String, List<String>> pokemonTypes;

  MockPokeApiService({required this.allPokemon, required this.pokemonTypes}) : super.internal();

  @override
  Future<List<PokemonListItem>> fetchPokemonList({int limit = 20, int offset = 0}) async {
    return allPokemon.skip(offset).take(limit).toList();
  }

  @override
  Future<List<PokemonListItem>> fetchAllPokemonList() async {
    return allPokemon;
  }

  @override
  Future<Map<String, List<String>>> fetchAllPokemonTypes() async {
    return pokemonTypes;
  }
}

void main() {
  test('PokemonProvider updates matching list when selecting dual-type Pokemon', () async {
    final bulbasaurItem = PokemonListItem(name: 'bulbasaur', url: 'https://pokeapi.co/api/v2/pokemon/1/');
    final charmanderItem = PokemonListItem(name: 'charmander', url: 'https://pokeapi.co/api/v2/pokemon/4/');
    final oddishItem = PokemonListItem(name: 'oddish', url: 'https://pokeapi.co/api/v2/pokemon/43/');

    final apiService = MockPokeApiService(
      allPokemon: [bulbasaurItem, charmanderItem, oddishItem],
      pokemonTypes: {
        'bulbasaur': ['grass', 'poison'],
        '1': ['grass', 'poison'],
        'charmander': ['fire'],
        '4': ['fire'],
        'oddish': ['grass', 'poison'],
        '43': ['grass', 'poison'],
      },
    );

    final provider = PokemonProvider(apiService);

    // Initial load
    await provider.loadInitial();

    // Wait briefly for background load to complete
    await Future.delayed(const Duration(milliseconds: 10));

    // Initially, set type filter to Grass (only 1 type selected)
    provider.setTypeFilter('grass', null);

    // Filtered list should show bulbasaur and oddish (since both contain grass)
    final names = provider.pokemonList.map((p) => p.name).toList();
    expect(names.length, 2);
    expect(names, contains('bulbasaur'));
    expect(names, contains('oddish'));
    expect(provider.selectedType1, 'grass');
    expect(provider.selectedType2, isNull);

    // Select Bulbasaur (which is grass/poison)
    provider.selectPokemon(1, 'bulbasaur');

    // Both types should now be set: primary 'grass', secondary 'poison'
    expect(provider.selectedType1, 'grass');
    expect(provider.selectedType2, 'poison');

    // Filtered list should update to match both types: bulbasaur and oddish (both are grass/poison)
    final namesAfter = provider.pokemonList.map((p) => p.name).toList();
    expect(namesAfter.length, 2);
    expect(namesAfter, contains('bulbasaur'));
    expect(namesAfter, contains('oddish'));
  });

  group('formatPokemonName tests', () {
    test('formats standard names', () {
      expect(formatPokemonName('pikachu'), 'Pikachu');
      expect(formatPokemonName('mr-mime'), 'Mr Mime');
    });

    test('formats regional forms', () {
      expect(formatPokemonName('marowak-alola'), 'Alolan Marowak');
      expect(formatPokemonName('typhlosion-hisui'), 'Hisuian Typhlosion');
      expect(formatPokemonName('vulpix-alola'), 'Alolan Vulpix');
      expect(formatPokemonName('farfetchd-galar'), 'Galarian Farfetchd');
    });

    test('formats Megas and Primals', () {
      expect(formatPokemonName('charizard-mega-x'), 'Mega Charizard X');
      expect(formatPokemonName('gengar-mega'), 'Mega Gengar');
      expect(formatPokemonName('kyogre-primal'), 'Primal Kyogre');
    });
  });

  group('PokeApiService.getRegionForPokemon tests', () {
    test('maps regional forms based on suffix', () {
      expect(PokeApiService.getRegionForPokemon(10100, 'raichu-alola'), 'Alola');
      expect(PokeApiService.getRegionForPokemon(10190, 'braviary-hisui'), 'Sinnoh');
      expect(PokeApiService.getRegionForPokemon(10160, 'darmanitan-galar'), 'Galar');
      expect(PokeApiService.getRegionForPokemon(10250, 'tauros-paldea-combat'), 'Paldea');
    });

    test('maps base species based on species ID', () {
      // Kanto: 1-151
      expect(PokeApiService.getRegionForPokemon(25, 'pikachu'), 'Kanto');
      // Johto: 152-251
      expect(PokeApiService.getRegionForPokemon(155, 'cyndaquil'), 'Johto');
      // Hoenn: 252-386
      expect(PokeApiService.getRegionForPokemon(252, 'treecko'), 'Hoenn');
      // Sinnoh: 387-493
      expect(PokeApiService.getRegionForPokemon(387, 'turtwig'), 'Sinnoh');
      // Unova: 494-649
      expect(PokeApiService.getRegionForPokemon(494, 'victini'), 'Unova');
      // Kalos: 650-721
      expect(PokeApiService.getRegionForPokemon(650, 'chespin'), 'Kalos');
      // Alola: 722-809
      expect(PokeApiService.getRegionForPokemon(722, 'rowlet'), 'Alola');
      // Galar: 810-898
      expect(PokeApiService.getRegionForPokemon(810, 'grookey'), 'Galar');
      // Hisuian species (899-905) go to Sinnoh
      expect(PokeApiService.getRegionForPokemon(899, 'wyrdeer'), 'Sinnoh');
      expect(PokeApiService.getRegionForPokemon(905, 'enamorus'), 'Sinnoh');
      // Paldea: 906-1025
      expect(PokeApiService.getRegionForPokemon(906, 'sprigatito'), 'Paldea');
    });
  });
}
