import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:Pokedex/services/poke_api_service.dart';
import 'package:Pokedex/providers/pokemon_provider.dart';
import 'package:Pokedex/models/pokemon.dart';

class MockPokeApiService extends PokeApiService {
  final List<PokemonListItem> items;
  MockPokeApiService(this.items) : super.internal();

  @override
  Future<List<PokemonListItem>> fetchPokemonList({int limit = 20, int offset = 0}) async {
    return items.take(limit).toList();
  }

  @override
  Future<List<PokemonListItem>> fetchAllPokemonList() async {
    return items;
  }

  @override
  Future<Map<String, List<String>>> fetchAllPokemonTypes() async {
    return {};
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() {
    tempDir = Directory.systemTemp.createTempSync('search_speed_test');
    Hive.init(tempDir.path);
  });

  tearDownAll(() async {
    await Hive.close();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  test('Benchmark searchPokemon speed', () async {
    final mockItems = [
      PokemonListItem(name: 'bulbasaur', url: 'https://pokeapi.co/api/v2/pokemon/1/'),
      PokemonListItem(name: 'ivysaur', url: 'https://pokeapi.co/api/v2/pokemon/2/'),
      PokemonListItem(name: 'venusaur', url: 'https://pokeapi.co/api/v2/pokemon/3/'),
      PokemonListItem(name: 'charmander', url: 'https://pokeapi.co/api/v2/pokemon/4/'),
      PokemonListItem(name: 'charmeleon', url: 'https://pokeapi.co/api/v2/pokemon/5/'),
      PokemonListItem(name: 'charizard', url: 'https://pokeapi.co/api/v2/pokemon/6/'),
      PokemonListItem(name: 'pikachu', url: 'https://pokeapi.co/api/v2/pokemon/25/'),
      PokemonListItem(name: 'charizard-mega-x', url: 'https://pokeapi.co/api/v2/pokemon/10034/'),
      PokemonListItem(name: 'charizard-mega-y', url: 'https://pokeapi.co/api/v2/pokemon/10035/'),
    ];

    final apiService = MockPokeApiService(mockItems);
    final provider = PokemonProvider(apiService);

    await provider.loadInitial();

    // Benchmark search for "char"
    final sw = Stopwatch()..start();
    final results = await provider.searchPokemon('char');
    final charTime = sw.elapsedMicroseconds;
    expect(results.length, 5); // charmander, charmeleon, charizard, charizard-mega-x, charizard-mega-y

    // Benchmark search for "25"
    sw.reset();
    final results25 = await provider.searchPokemon('25');
    final numTime = sw.elapsedMicroseconds;
    expect(results25.any((p) => p.id == 25), isTrue);

    // Benchmark search for variety by species id "6"
    sw.reset();
    final results6 = await provider.searchPokemon('6');
    expect(results6.any((p) => p.name.contains('charizard')), isTrue);

    print('Search "char": $charTime us, Search "25": $numTime us');
  });
}
