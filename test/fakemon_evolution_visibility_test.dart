import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:provider/provider.dart';
import 'package:Pokedex/models/evolution_chain.dart';
import 'package:Pokedex/models/pokemon.dart';
import 'package:Pokedex/models/pokemon_species.dart';
import 'package:Pokedex/providers/pokemon_provider.dart';
import 'package:Pokedex/services/fakemon_storage_service.dart';
import 'package:Pokedex/services/poke_api_service.dart';
import 'package:Pokedex/widgets/interactive_evolution_graph.dart';
import 'package:Pokedex/widgets/pokemon_detail_inline.dart';

class FakePokeApiService extends PokeApiService {
  FakePokeApiService() : super.internal();

  @override
  Future<List<PokemonListItem>> fetchPokemonList({int limit = 20, int offset = 0}) async => [];

  @override
  Future<List<PokemonListItem>> fetchAllPokemonList() async => [
    PokemonListItem(name: 'charmander', url: 'https://pokeapi.co/api/v2/pokemon/4/'),
    PokemonListItem(name: 'charmeleon', url: 'https://pokeapi.co/api/v2/pokemon/5/'),
    PokemonListItem(name: 'charizard', url: 'https://pokeapi.co/api/v2/pokemon/6/'),
    PokemonListItem(name: 'eevee', url: 'https://pokeapi.co/api/v2/pokemon/133/'),
    PokemonListItem(name: 'vaporeon', url: 'https://pokeapi.co/api/v2/pokemon/134/'),
    PokemonListItem(name: 'koffing', url: 'https://pokeapi.co/api/v2/pokemon/109/'),
    PokemonListItem(name: 'weezing', url: 'https://pokeapi.co/api/v2/pokemon/110/'),
    PokemonListItem(name: 'weezing-galar', url: 'https://pokeapi.co/api/v2/pokemon/10167/'),
    PokemonListItem(name: 'raichu-alola', url: 'https://pokeapi.co/api/v2/pokemon/10100/'),
  ];

  @override
  Future<Map<String, List<String>>> fetchAllPokemonTypes() async => {};

  @override
  Future<Pokemon> fetchPokemon(dynamic idOrName) async {
    return Pokemon(
      id: 133,
      speciesId: 133,
      name: 'eevee',
      types: ['normal'],
      stats: {'hp': 55, 'attack': 55, 'defense': 50, 'special-attack': 45, 'special-defense': 65, 'speed': 55},
      spriteUrl: '',
      artworkUrl: '',
      shinyArtworkUrl: null,
      homeArtworkUrl: '',
      abilities: ['run-away'],
      moves: [],
      height: 3,
      weight: 65,
    );
  }

  @override
  Future<PokemonSpecies> fetchPokemonSpecies(int id, {bool localOnly = false}) async {
    if (id == 109) {
      return PokemonSpecies(
        id: 109,
        name: 'koffing',
        flavorText: 'test',
        color: 'purple',
        generation: 'generation-i',
        genus: 'Test',
        evolutionChainUrl: 'https://pokeapi.co/api/v2/evolution-chain/49/',
        varieties: [
          PokemonListItem(name: 'koffing', url: 'https://pokeapi.co/api/v2/pokemon/109/'),
        ],
        eggGroups: ['indeterminate'],
        genderRate: 4,
      );
    }
    if (id == 110 || id == 10167) {
      return PokemonSpecies(
        id: 110,
        name: 'weezing',
        flavorText: 'test',
        color: 'purple',
        generation: 'generation-i',
        genus: 'Test',
        evolutionChainUrl: 'https://pokeapi.co/api/v2/evolution-chain/49/',
        varieties: [
          PokemonListItem(name: 'weezing', url: 'https://pokeapi.co/api/v2/pokemon/110/'),
          PokemonListItem(name: 'weezing-galar', url: 'https://pokeapi.co/api/v2/pokemon/10167/'),
        ],
        eggGroups: ['indeterminate'],
        genderRate: 4,
      );
    }
    return PokemonSpecies(
      id: id,
      name: id == 133 ? 'eevee' : (id == 134 ? 'vaporeon' : 'pokemon-$id'),
      flavorText: 'test',
      color: 'brown',
      generation: 'generation-i',
      genus: 'Test',
      evolutionChainUrl: 'https://pokeapi.co/api/v2/evolution-chain/67/',
      varieties: [
        PokemonListItem(name: id == 133 ? 'eevee' : 'vaporeon', url: 'https://pokeapi.co/api/v2/pokemon/$id/'),
      ],
      eggGroups: ['field'],
      genderRate: 1,
    );
  }

  @override
  Future<EvolutionChain> fetchEvolutionChain(String url) async {
    if (url.contains('/49/')) {
      return EvolutionChain(
        id: 49,
        root: EvolutionNode(
          pokemon: PokemonListItem(name: 'koffing', url: 'https://pokeapi.co/api/v2/pokemon/109/'),
          evolutionDetails: [],
          evolvesTo: [
            EvolutionNode(
              pokemon: PokemonListItem(name: 'weezing', url: 'https://pokeapi.co/api/v2/pokemon/110/'),
              evolutionDetails: [
                {'min_level': 35, 'trigger': {'name': 'level-up'}, 'region': null},
                {'min_level': 35, 'trigger': {'name': 'level-up'}, 'region': {'name': 'galar'}},
              ],
              evolvesTo: [],
            ),
          ],
        ),
      );
    }
    return EvolutionChain(
      id: 67,
      root: EvolutionNode(
        pokemon: PokemonListItem(name: 'eevee', url: 'https://pokeapi.co/api/v2/pokemon/133/'),
        evolutionDetails: [],
        evolvesTo: [
          EvolutionNode(
            pokemon: PokemonListItem(name: 'vaporeon', url: 'https://pokeapi.co/api/v2/pokemon/134/'),
            evolutionDetails: [{'item': {'name': 'water-stone'}, 'trigger': {'name': 'use-item'}}],
            evolvesTo: [],
          ),
        ],
      ),
    );
  }
}

Pokemon makeCustom({
  required int id,
  required String name,
  String? relType,
  String? relTarget,
  String? variantOf,
  String? evolvesFrom,
  String? evolvesFromMethod,
  String? evolvesTo,
  String? evolvesToMethod,
}) {
  return Pokemon(
    id: id,
    speciesId: id,
    name: name,
    types: ['dragon'],
    stats: {'hp': 80, 'attack': 80, 'defense': 80, 'special-attack': 80, 'special-defense': 80, 'speed': 80},
    spriteUrl: '',
    artworkUrl: '',
    shinyArtworkUrl: null,
    homeArtworkUrl: '',
    abilities: ['levitate'],
    moves: [],
    height: 10,
    weight: 200,
    isCustom: true,
    customRelationType: relType,
    customRelationTarget: relTarget,
    customRelationMethod: evolvesFromMethod,
    customVariantOf: variantOf,
    customEvolvesFrom: evolvesFrom,
    customEvolvesFromMethod: evolvesFromMethod,
    customEvolvesTo: evolvesTo,
    customEvolvesToMethod: evolvesToMethod,
  );
}

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('fakemon_evo_diag');
    Hive.init(tempDir.path);
    await Hive.openBox<String>('fakemon_box');
    await Hive.openBox<String>('custom_moves_box');
    await Hive.openBox<String>('custom_abilities_box');

    // Case 1: New evo line: Alpha (-1) -> Beta (-2) -> Gamma (-3)
    await FakemonStorageService.saveFakemon(makeCustom(id: -1, name: 'Alpha'));
    await FakemonStorageService.saveFakemon(makeCustom(
      id: -2,
      name: 'Beta',
      relType: 'evolution',
      relTarget: 'Alpha',
      evolvesFrom: 'Alpha',
      evolvesFromMethod: 'Lvl 16',
    ));
    await FakemonStorageService.saveFakemon(makeCustom(
      id: -3,
      name: 'Gamma',
      relType: 'evolution',
      relTarget: 'Beta',
      evolvesFrom: 'Beta',
      evolvesFromMethod: 'Lvl 36',
    ));

    // Case 2: Addition to official line: Helixeon (-4) -> Eevee, and child SuperHelixeon (-5) -> Helixeon
    await FakemonStorageService.saveFakemon(makeCustom(
      id: -4,
      name: 'Helixeon',
      relType: 'evolution',
      relTarget: 'Eevee',
      evolvesFrom: 'Eevee',
      evolvesFromMethod: 'Helix Fossil',
    ));
    await FakemonStorageService.saveFakemon(makeCustom(
      id: -5,
      name: 'SuperHelixeon',
      relType: 'evolution',
      relTarget: 'Helixeon',
      evolvesFrom: 'Helixeon',
      evolvesFromMethod: 'Lvl 50',
    ));

    // Case 3: Baby pre-evolution into official Eevee (-6)
    await FakemonStorageService.saveFakemon(makeCustom(
      id: -6,
      name: 'BabyEevee',
      relType: 'evolution',
      evolvesTo: 'Eevee',
      evolvesToMethod: 'Friendship',
    ));

    // Case 4: Koffing -> [Weezing, Galarian Weezing -> GalarWeezingEvo (-7)]
    await FakemonStorageService.saveFakemon(makeCustom(
      id: -7,
      name: 'GalarWeezingEvo',
      relType: 'evolution',
      relTarget: 'Galarian Weezing',
      evolvesFrom: 'Galarian Weezing',
      evolvesFromMethod: 'Factory Coal',
    ));

    // Case 5: Regional Variant of official Eevee (-8) — must NOT be treated as an evolution
    await FakemonStorageService.saveFakemon(makeCustom(
      id: -8,
      name: 'Alolan Eevee',
      relType: 'variant',
      relTarget: 'Eevee',
      variantOf: 'Eevee',
    ));

    // Case 6: Regional Variant of custom Alpha (-9) with its own custom evolution (-10)
    await FakemonStorageService.saveFakemon(makeCustom(
      id: -9,
      name: 'Galarian Alpha',
      relType: 'variant',
      relTarget: 'Alpha',
      variantOf: 'Alpha',
    ));
    await FakemonStorageService.saveFakemon(makeCustom(
      id: -10,
      name: 'Galarian Beta',
      relType: 'evolution',
      relTarget: 'Galarian Alpha',
      evolvesFrom: 'Galarian Alpha',
      evolvesFromMethod: 'Lvl 20',
    ));
  });

  tearDownAll(() async {
    await Hive.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  testWidgets('Check Fakemon evo chart visibility across all cases', (tester) async {
    final provider = PokemonProvider(FakePokeApiService());
    await provider.loadInitial();

    for (final id in [-1, -2, -3, -4, -5, -6, -7]) {
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: provider,
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: PokemonDetailInline(key: ValueKey(id), pokemonId: id),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      final hasGraph = find.byType(InteractiveEvolutionGraph).evaluate().isNotEmpty;
      final hasTitle = find.text('Evolutionary Line').evaluate().isNotEmpty;
      expect(hasGraph, isTrue, reason: 'Fakemon $id must display InteractiveEvolutionGraph');
      expect(hasTitle, isTrue, reason: 'Fakemon $id must display Evolutionary Line header');

      if (id == -4) {
        final graph = tester.widget<InteractiveEvolutionGraph>(find.byType(InteractiveEvolutionGraph));
        bool containsId(EvolutionNode n, int targetId) {
          if (n.pokemon.id == targetId) return true;
          return n.evolvesTo.any((c) => containsId(c, targetId));
        }
        expect(containsId(graph.rootNode, -8), isFalse, reason: 'Regional variant Alolan Eevee must not appear in Eevee evo graph');
      }

      if (id == -1) {
        final graph = tester.widget<InteractiveEvolutionGraph>(find.byType(InteractiveEvolutionGraph));
        expect(graph.rootNode.evolvesTo.any((n) => n.pokemon.id == -9), isFalse, reason: 'Regional variant Galarian Alpha must not appear as evolution of Alpha');
      }

      if (id == -7) {
        final graph = tester.widget<InteractiveEvolutionGraph>(find.byType(InteractiveEvolutionGraph));
        final koffing = graph.rootNode;
        expect(koffing.evolvesTo.length, 2);
        final standardWeezing = koffing.evolvesTo.firstWhere((n) => n.pokemon.id == 110);
        final galarianWeezing = koffing.evolvesTo.firstWhere((n) => n.pokemon.id == 10167);
        expect(standardWeezing.evolvesTo, isEmpty);
        expect(galarianWeezing.evolvesTo.length, 1);
        expect(galarianWeezing.evolvesTo.first.pokemon.id, -7);
      }
    }
  });

  testWidgets('Regional variants appear in Alternate Forms and not as evolutions', (tester) async {
    final provider = PokemonProvider(FakePokeApiService());
    await provider.loadInitial();

    // Standalone regional variant of Eevee (-8): no evo graph, shows Alternate & Related Forms
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: PokemonDetailInline(key: ValueKey(-8), pokemonId: -8),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(InteractiveEvolutionGraph), findsNothing);
    expect(find.text('Evolutionary Line'), findsNothing);
    expect(find.text('Alternate & Related Forms'), findsOneWidget);
    expect(find.text('Eevee'), findsOneWidget);

    // Regional variant with its own evolution (-9 -> -10): root is -9 (not Alpha), shows -10
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: PokemonDetailInline(key: ValueKey(-9), pokemonId: -9),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(InteractiveEvolutionGraph), findsOneWidget);
    final graph = tester.widget<InteractiveEvolutionGraph>(find.byType(InteractiveEvolutionGraph));
    expect(graph.rootNode.pokemon.id, -9);
    expect(graph.rootNode.evolvesTo.length, 1);
    expect(graph.rootNode.evolvesTo.first.pokemon.id, -10);
    expect(find.text('Alternate & Related Forms'), findsOneWidget);
    expect(find.text('Alpha'), findsOneWidget);
  });
}
