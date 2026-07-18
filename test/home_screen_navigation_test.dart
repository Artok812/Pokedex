import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:hive/hive.dart';
import 'package:Pokedex/screens/home_screen.dart';
import 'package:Pokedex/services/update_service.dart';
import 'package:Pokedex/providers/pokemon_provider.dart';
import 'package:Pokedex/providers/team_provider.dart';
import 'package:Pokedex/providers/roster_provider.dart';
import 'package:Pokedex/services/poke_api_service.dart';
import 'package:Pokedex/models/pokemon.dart';

class MockPokeApiService extends PokeApiService {
  MockPokeApiService() : super.internal();

  @override
  Future<List<PokemonListItem>> fetchPokemonList({int limit = 20, int offset = 0}) async {
    return [];
  }

  @override
  Future<List<PokemonListItem>> fetchAllPokemonList() async {
    return [];
  }

  @override
  Future<Map<String, List<String>>> fetchAllPokemonTypes() async {
    return {};
  }
}

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('pokedex_test_hive');
    Hive.init(tempDir.path);
    await Hive.openBox<String>('teams_box');
    await Hive.openBox<String>('roster_box');
    await Hive.openBox('pokedex_metadata');
    await Hive.openBox('pokedex_pokemon_detail');
    await Hive.openBox('pokedex_species_detail');
    await Hive.openBox('pokedex_evolution_chain_detail');
    await Hive.openBox('pokedex_abilities_detail');
    await Hive.openBox('pokedex_moves_detail');
    await Hive.openBox('pokedex_items_detail');
  });

  tearDownAll(() async {
    await Hive.close();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  testWidgets('HomeScreen sets activeState in lifecycle', (WidgetTester tester) async {
    final apiService = MockPokeApiService();
    
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<PokemonProvider>(
            create: (_) => PokemonProvider(apiService),
          ),
          ChangeNotifierProvider<TeamProvider>(
            create: (_) => TeamProvider(),
          ),
          ChangeNotifierProvider<RosterProvider>(
            create: (_) => RosterProvider(),
          ),
          ChangeNotifierProvider<UpdateService>(
            create: (_) => UpdateService(),
          ),
        ],
        child: const MaterialApp(
          home: HomeScreen(),
        ),
      ),
    );

    // After building, HomeScreen.activeState should be set
    expect(HomeScreen.activeState, isNotNull);

    // Let's pump widget with a placeholder to dispose HomeScreen
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Text('Disposed')),
      ),
    );

    // HomeScreen.activeState should be null after dispose
    expect(HomeScreen.activeState, isNull);
  });
}
