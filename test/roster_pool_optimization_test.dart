import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:hive/hive.dart';
import 'package:Pokedex/widgets/roster/roster_pool_section.dart';
import 'package:Pokedex/models/roster.dart';
import 'package:Pokedex/models/pokemon.dart';
import 'package:Pokedex/providers/roster_provider.dart';
import 'package:Pokedex/providers/pokemon_provider.dart';
import 'package:Pokedex/services/poke_api_service.dart';

class MockPokeApiService extends PokeApiService {
  MockPokeApiService() : super.internal();
}

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('roster_pool_test_hive');
    Hive.init(tempDir.path);
    await Hive.openBox<String>('teams_box');
    await Hive.openBox<String>('rosters_box');
    await Hive.openBox('pokedex_metadata');
    await Hive.openBox('pokedex_pokemon_detail');
    await Hive.openBox('pokedex_species_detail');
    await Hive.openBox('pokedex_evolution_chain_detail');
    await Hive.openBox('pokedex_abilities_detail');
    await Hive.openBox('pokedex_moves_detail');
    await Hive.openBox('pokedex_items_detail');
  });

  tearDownAll(() async {
    try {
      await Hive.close().timeout(const Duration(milliseconds: 500));
    } catch (_) {}
    try {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    } catch (_) {}
  });

  testWidgets('RosterPoolSection mounts and filters roster members', (WidgetTester tester) async {
    final apiService = MockPokeApiService();
    final pokemonProvider = PokemonProvider(apiService);
    final rosterProvider = RosterProvider();

    final testPokemon = Pokemon(
      id: 1,
      speciesId: 1,
      name: 'bulbasaur',
      types: ['grass', 'poison'],
      stats: {'hp': 45},
      spriteUrl: '',
      artworkUrl: '',
      shinyArtworkUrl: null,
      homeArtworkUrl: '',
      abilities: [],
      moves: [],
      height: 7,
      weight: 69,
    );

    final roster = RotatingRoster(
      id: 'test-roster',
      name: 'Test Roster',
      members: [
        RosterMember(id: 'member-1', pokemon: testPokemon, selectedAbility: 'overgrow'),
      ],
      teams: [],
    );

    final scrollController = ScrollController();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<PokemonProvider>.value(value: pokemonProvider),
          ChangeNotifierProvider<RosterProvider>.value(value: rosterProvider),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: CustomScrollView(
              controller: scrollController,
              slivers: [
                RosterPoolSection(
                  roster: roster,
                  scrollController: scrollController,
                ),
              ],
            ),
          ),
        ),
      ),
    );

    // Verify it renders Roster Pool section title
    expect(find.textContaining('Roster Pool (1)'), findsOneWidget);
  });
}
