import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:Pokedex/models/pokemon.dart';
import 'package:Pokedex/providers/pokemon_provider.dart';
import 'package:Pokedex/screens/pokedex_screen.dart';
import 'package:Pokedex/services/poke_api_service.dart';

class MockPokeApiService extends PokeApiService {
  MockPokeApiService() : super.internal();

  @override
  Future<List<PokemonListItem>> fetchPokemonList({int limit = 20, int offset = 0}) async => [
    PokemonListItem(name: 'charmander', url: 'https://pokeapi.co/api/v2/pokemon/4/'),
    PokemonListItem(name: 'charmeleon', url: 'https://pokeapi.co/api/v2/pokemon/5/'),
    PokemonListItem(name: 'charizard', url: 'https://pokeapi.co/api/v2/pokemon/6/'),
  ];

  @override
  Future<List<PokemonListItem>> fetchAllPokemonList() async => [
    PokemonListItem(name: 'charmander', url: 'https://pokeapi.co/api/v2/pokemon/4/'),
    PokemonListItem(name: 'charmeleon', url: 'https://pokeapi.co/api/v2/pokemon/5/'),
    PokemonListItem(name: 'charizard', url: 'https://pokeapi.co/api/v2/pokemon/6/'),
  ];

  @override
  Future<Map<String, List<String>>> fetchAllPokemonTypes() async => {};
}

void main() {
  testWidgets('Search dropdown closes cleanly and remains clickable after returning from detail page', (tester) async {
    final provider = PokemonProvider(MockPokeApiService());
    await provider.loadInitial();

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: const MaterialApp(
          home: Scaffold(body: PokedexScreen()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // Type "char"
    await tester.tap(find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'char');
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Charmander'), findsOneWidget);
    expect(find.text('Charizard'), findsOneWidget);

    // Tap Charmander -> navigates to detail screen
    await tester.tap(find.text('Charmander').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byIcon(Icons.arrow_back_ios_new_rounded), findsOneWidget);

    // Close detail screen -> dropdown should be dismissed cleanly (not stuck open)
    await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();
    expect(find.byIcon(Icons.arrow_back_ios_new_rounded), findsNothing);
    expect(find.text('Charmander'), findsNothing);

    // Re-focusing the search field brings back the searched results, and tapping Charmander again works!
    await tester.tap(find.byType(TextField));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Charmander'), findsOneWidget);
    expect(find.text('Charizard'), findsOneWidget);

    await tester.tap(find.text('Charmander').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byIcon(Icons.arrow_back_ios_new_rounded), findsOneWidget);

    // Close again, re-focus, and tap Charizard too
    await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();
    await tester.tap(find.byType(TextField));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('Charizard').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byIcon(Icons.arrow_back_ios_new_rounded), findsOneWidget);
  });
}
