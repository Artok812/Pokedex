import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:provider/provider.dart';
import 'package:Pokedex/models/pokemon.dart';
import 'package:Pokedex/models/regional_dex.dart';
import 'package:Pokedex/providers/pokemon_provider.dart';
import 'package:Pokedex/providers/regional_dex_provider.dart';
import 'package:Pokedex/screens/build_pokedex_screen.dart';
import 'package:Pokedex/services/backup_service.dart';
import 'package:Pokedex/services/fakemon_storage_service.dart';
import 'package:Pokedex/services/poke_api_service.dart';
import 'package:Pokedex/services/regional_dex_storage_service.dart';

class _FakeDexPokeApiService extends PokeApiService {
  _FakeDexPokeApiService() : super.internal();

  @override
  Future<List<PokemonListItem>> fetchPokemonList({
    int limit = 20,
    int offset = 0,
  }) async => [];

  @override
  Future<List<PokemonListItem>> fetchAllPokemonList() async => [
    PokemonListItem(
      name: 'pikachu',
      url: 'https://pokeapi.co/api/v2/pokemon/25/',
    ),
    PokemonListItem(
      name: 'raichu',
      url: 'https://pokeapi.co/api/v2/pokemon/26/',
    ),
    PokemonListItem(
      name: 'weezing-galar',
      url: 'https://pokeapi.co/api/v2/pokemon/10167/',
    ),
    PokemonListItem(
      name: 'charizard-mega-x',
      url: 'https://pokeapi.co/api/v2/pokemon/10034/',
    ),
  ];

  @override
  Future<Map<String, List<String>>> fetchAllPokemonTypes() async => {
    '25': ['electric'],
    '26': ['electric'],
    '10167': ['poison', 'fairy'],
    '10034': ['fire', 'dragon'],
  };
}

class _InMemoryRegionalDexStorage implements RegionalDexStorage {
  final Map<String, RegionalDex> _store = {};
  List<String> _order = [];

  @override
  List<RegionalDex> loadAllDexes() => [
    for (final id in _order)
      if (_store[id] != null) _store[id]!,
    for (final entry in _store.entries)
      if (!_order.contains(entry.key)) entry.value,
  ];

  @override
  Future<void> saveDex(RegionalDex dex) async {
    _store[dex.id] = dex;
  }

  @override
  Future<void> deleteDex(String id) async {
    _store.remove(id);
  }

  @override
  Future<void> saveDexOrder(List<String> orderedIds) async {
    _order = List<String>.from(orderedIds);
  }
}

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('build_pokedex_test');
    Hive.init(tempDir.path);
    await RegionalDexStorageService.init();
    final backupDir = Directory('${tempDir.path}/backup')..createSync();
    await Hive.openBox<String>('fakemon_box');
    await Hive.openBox<String>('teams_box');
    await Hive.openBox<String>('rosters_box');
    await Hive.openBox<String>('custom_moves_box');
    await Hive.openBox<String>('custom_abilities_box');
    final metaBox = await Hive.openBox<String>('backup_metadata_box');
    await metaBox.put('backup_directory', backupDir.path);

    await FakemonStorageService.saveFakemon(
      Pokemon(
        id: -1,
        speciesId: -1,
        name: 'Conipup',
        types: ['grass'],
        stats: {
          'hp': 55,
          'attack': 60,
          'defense': 50,
          'special-attack': 48,
          'special-defense': 50,
          'speed': 55,
        },
        spriteUrl: '',
        artworkUrl: '',
        shinyArtworkUrl: null,
        homeArtworkUrl: '',
        abilities: ['overgrow'],
        moves: [],
        height: 5,
        weight: 80,
        isCustom: true,
      ),
    );
    await FakemonStorageService.saveFakemon(
      Pokemon(
        id: -2,
        speciesId: -2,
        name: 'Galarian Alpha',
        types: ['steel', 'dark'],
        stats: {
          'hp': 80,
          'attack': 120,
          'defense': 100,
          'special-attack': 90,
          'special-defense': 90,
          'speed': 120,
        },
        spriteUrl: '',
        artworkUrl: '',
        shinyArtworkUrl: null,
        homeArtworkUrl: '',
        abilities: ['clear-body'],
        moves: [],
        height: 15,
        weight: 500,
        isCustom: true,
        customRelationType: 'variant',
        customVariantOf: 'Alpha',
      ),
    );
  });

  tearDownAll(() async {
    await Hive.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  test('RegionalDexProvider sequence operations & instant auto-save', () async {
    final provider = RegionalDexProvider();
    expect(provider.dexes, isNotEmpty);

    provider.createDex('Kanto-North Dex');
    expect(provider.activeDex?.name, 'Kanto-North Dex');

    // Append and prevent duplicate
    expect(provider.appendPokemon(-1), 1);
    expect(provider.appendPokemon(25), 2);
    expect(provider.appendPokemon(26), 3);
    expect(provider.appendPokemon(25), isNull);
    expect(provider.activeDex!.pokemonIds, [-1, 25, 26]);

    // Pin cursor after slot 0 (-1) and insert 10167 at slot #002
    provider.toggleInsertionCursor(0);
    expect(provider.nextInsertIndex, 1);
    expect(provider.insertAtCursor(10167), 2);
    expect(provider.activeDex!.pokemonIds, [-1, 10167, 25, 26]);
    // Cursor advances with sequential inserts
    expect(provider.insertAtCursor(-2), 3);
    expect(provider.activeDex!.pokemonIds, [-1, 10167, -2, 25, 26]);

    // Move to target slot 1-based (#001)
    provider.moveToSlot(4, 1);
    expect(provider.activeDex!.pokemonIds, [26, -1, 10167, -2, 25]);

    // Step move and remove
    expect(provider.moveStep(0, 1), isTrue);
    expect(provider.activeDex!.pokemonIds, [-1, 26, 10167, -2, 25]);
    provider.removeAt(1);
    expect(provider.activeDex!.pokemonIds, [-1, 10167, -2, 25]);

    // Rename & reload persistence check
    provider.renameDex(provider.activeDex!.id, 'Northern Archipelago');
    await Future<void>.delayed(const Duration(milliseconds: 50));

    final reloaded = RegionalDexProvider();
    final saved = reloaded.dexes.firstWhere(
      (d) => d.name == 'Northern Archipelago',
    );
    expect(saved.pokemonIds, [-1, 10167, -2, 25]);
  });

  test('BackupService backs up and restores regional_dexes_box', () async {
    final items = await BackupService.getSyncItems();
    final dexItems =
        items.where((i) => i.category == 'regional_dexes').toList();
    expect(dexItems, isNotEmpty);
    expect(
      dexItems.any((i) => i.name == 'Northern Archipelago'),
      isTrue,
    );

    final ok = await BackupService.saveToBackup(dexItems);
    expect(ok, isTrue);

    await Hive.box<String>(RegionalDexStorageService.boxName).clear();
    expect(RegionalDexStorageService.loadAllDexes(), isEmpty);

    final afterDeleteItems = await BackupService.getSyncItems();
    final toRestore =
        afterDeleteItems.where((i) => i.category == 'regional_dexes').toList();
    final payload = await BackupService.loadBackupPayload();
    expect(payload, isNotNull);

    final restored = await BackupService.loadIntoApp(toRestore, payload!);
    expect(restored, isTrue);

    final restoredDexes = RegionalDexStorageService.loadAllDexes();
    expect(
      restoredDexes.any(
        (d) =>
            d.name == 'Northern Archipelago' &&
            d.pokemonIds.length == 4,
      ),
      isTrue,
    );
  });

  testWidgets('BuildPokedexScreen supports Catalog -> Cursor Insert -> Sequence -> Analytics', (
    tester,
  ) async {
    final pokemonProvider = PokemonProvider(_FakeDexPokeApiService());
    await tester.runAsync(() async {
      await pokemonProvider.loadInitial();
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    final dexProvider = RegionalDexProvider(
      storage: _InMemoryRegionalDexStorage(),
    );

    const officialStats = {
      25: 320,
      26: 485,
      10167: 490,
      10034: 634,
    };

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: pokemonProvider),
          ChangeNotifierProvider.value(value: dexProvider),
        ],
        child: MaterialApp(
          home: BuildPokedexScreen(
            statTotalLookup: (id) => officialStats[id] ?? 0,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // Starts on Sequence tab (empty initially)
    expect(find.text('Your Regional Dex is Empty'), findsOneWidget);
    expect(find.text('Sequence (0)'), findsOneWidget);

    // Switch to Catalog tab and append Conipup (-1) and next entry
    await tester.tap(find.text('Catalog'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('All (6)'), findsOneWidget);
    expect(find.text('Fakemon (2)'), findsOneWidget);
    expect(find.text('Official (4)'), findsOneWidget);

    await tester.tap(find.text('+ Append').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Sequence (1)'), findsOneWidget);
    expect(find.text('In Dex (#001)'), findsOneWidget);

    await tester.tap(find.text('+ Append').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Sequence (2)'), findsOneWidget);

    // Switch to Sequence tab, pin insertion cursor after #001
    await tester.tap(find.text('Sequence (2)'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('#001'), findsOneWidget);
    expect(find.text('#002'), findsOneWidget);
    await tester.tap(find.text('Insert After').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.textContaining('Insert after #001'), findsOneWidget);

    // Return to Catalog and verify Insert #002 places next Pokémon at slot #002
    await tester.tap(find.text('Catalog'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final insertFinder = find.text('Insert #002').first;
    await tester.ensureVisible(insertFinder);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(insertFinder);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Sequence (3)'), findsOneWidget);

    // Switch to Analytics tab and verify KPIs & charts render
    await tester.tap(find.text('Analytics'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('TOTAL ROSTER'), findsOneWidget);
    expect(find.text('REGIONAL FORMS'), findsOneWidget);
    expect(find.text('MEGA EVOS'), findsOneWidget);
    expect(find.text('AVERAGE BST'), findsOneWidget);
    expect(find.text('BST DISTRIBUTION'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('18-TYPE BREAKDOWN'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('18-TYPE BREAKDOWN'), findsOneWidget);
  });
}
