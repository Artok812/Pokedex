import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:provider/provider.dart';
import 'package:Pokedex/models/evolution_chain.dart';
import 'package:Pokedex/models/pokemon.dart';
import 'package:Pokedex/models/pokemon_species.dart';
import 'package:Pokedex/models/regional_dex.dart';
import 'package:Pokedex/providers/pokemon_provider.dart';
import 'package:Pokedex/providers/regional_dex_provider.dart';
import 'package:Pokedex/screens/build_pokedex_screen.dart';
import 'package:Pokedex/screens/pokemon_detail_screen.dart';
import 'package:Pokedex/services/backup_service.dart';
import 'package:Pokedex/services/fakemon_storage_service.dart';
import 'package:Pokedex/services/poke_api_service.dart';
import 'package:Pokedex/services/regional_dex_evolution_analyzer.dart';
import 'package:Pokedex/services/regional_dex_storage_service.dart';
import 'package:Pokedex/widgets/regional_dex/regional_dex_analytics_tab.dart';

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
    expect(provider.dexes, isEmpty);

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

    // Rename, notes, tag overrides & reload persistence check
    provider.renameDex(provider.activeDex!.id, 'Northern Archipelago');
    provider.updateNotes('Route 1 starters + regional steel line');
    provider.setPokemonTags(-1, isRegional: true, isMega: true);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    final reloaded = RegionalDexProvider();
    final saved = reloaded.dexes.firstWhere(
      (d) => d.name == 'Northern Archipelago',
    );
    expect(saved.pokemonIds, [-1, 10167, -2, 25]);
    expect(saved.notes, 'Route 1 starters + regional steel line');
    expect(saved.tagOverrides[-1], ['regional', 'mega']);

    provider.resetPokemonTags(-1);
    expect(provider.activeDex!.tagOverrides.containsKey(-1), isFalse);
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
    dexProvider.createDex('Test Dex');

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

    // Starts on Sequence tab (empty initially), verify new title & no top-right '+'
    expect(find.text('Build Your Own Pokédex'), findsOneWidget);
    expect(find.byIcon(Icons.add_circle_outline_rounded), findsNothing);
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

    // Switch to Sequence tab: verify cards omit BST & types, pin cursor, edit tags
    await tester.tap(find.text('Sequence (2)'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('#001'), findsOneWidget);
    expect(find.text('#002'), findsOneWidget);
    expect(find.text('BST'), findsNothing);
    expect(find.text('GRASS'), findsNothing);

    // Edit tags on first card to mark Mega Evolution
    await tester.tap(find.text('Tags').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('Mega Evolution'));
    await tester.pump();
    await tester.tap(find.text('Apply'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('MEGA'), findsOneWidget);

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
    expect(find.text('EVOLUTION STAGES'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('18-TYPE BREAKDOWN'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('18-TYPE BREAKDOWN'), findsOneWidget);

    // Switch to Notes tab and verify persistent notes editing
    await tester.tap(find.text('Notes'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(find.byType(TextField), 'Starter plan notes');
    await tester.pump();
    expect(dexProvider.activeDex!.notes, 'Starter plan notes');
  });

  test('RegionalDexEvolutionAnalyzer groups stages cleanly including partial lines and Megas', () async {
    CatalogPokemonEntry mk(
      int id,
      String name,
      String rawName, {
      bool isRegional = false,
      bool isMega = false,
      bool isCustom = false,
    }) =>
        CatalogPokemonEntry(
          id: id,
          natId: isCustom ? null : id,
          name: name,
          rawName: rawName,
          isCustom: isCustom,
          isRegional: isRegional,
          isMega: isMega,
          types: const ['normal'],
          bst: 400,
        );

    final varietyToSp = <int, int>{
      131: 131, // Lapras
      302: 302, 10066: 302, // Sableye + Mega Sableye
      501: 501, 502: 502, 503: 503, 10236: 503, // Oshawott -> Dewott -> Samurott / Hisuian Samurott
      228: 228, 229: 229, 10048: 229, // Houndour -> Houndoom -> Mega Houndoom
      4: 4, 5: 5, 6: 6, 10034: 6, 10078: 6, // Charmander line + 2 Megas
    };

    PokemonSpecies sp(int id, String name, int chainId, List<(int, String)> vars) =>
        PokemonSpecies(
          id: id,
          name: name,
          flavorText: '',
          color: 'blue',
          generation: 'gen',
          genus: '',
          evolutionChainUrl: 'https://pokeapi.co/api/v2/evolution-chain/$chainId/',
          varieties: [
            for (final v in vars)
              PokemonListItem(
                name: v.$2,
                url: 'https://pokeapi.co/api/v2/pokemon/${v.$1}/',
              ),
          ],
          eggGroups: const ['monster'],
          genderRate: 4,
        );

    final speciesMap = <int, PokemonSpecies>{
      131: sp(131, 'lapras', 1, [(131, 'lapras')]),
      302: sp(302, 'sableye', 2, [(302, 'sableye'), (10066, 'sableye-mega')]),
      502: sp(502, 'dewott', 3, [(502, 'dewott')]),
      503: sp(503, 'samurott', 3, [(503, 'samurott'), (10236, 'samurott-hisui')]),
      228: sp(228, 'houndour', 4, [(228, 'houndour')]),
      229: sp(229, 'houndoom', 4, [(229, 'houndoom'), (10048, 'houndoom-mega')]),
      4: sp(4, 'charmander', 5, [(4, 'charmander')]),
      5: sp(5, 'charmeleon', 5, [(5, 'charmeleon')]),
      6: sp(6, 'charizard', 5, [(6, 'charizard'), (10034, 'charizard-mega-x'), (10078, 'charizard-mega-y')]),
    };

    EvolutionNode node(int spId, String name, List<EvolutionNode> next, [List<dynamic> details = const []]) =>
        EvolutionNode(
          pokemon: PokemonListItem(
            name: name,
            url: 'https://pokeapi.co/api/v2/pokemon-species/$spId/',
          ),
          evolvesTo: next,
          evolutionDetails: details,
        );

    final chains = <int, EvolutionChain>{
      1: EvolutionChain(id: 1, root: node(131, 'lapras', [])),
      2: EvolutionChain(id: 2, root: node(302, 'sableye', [])),
      3: EvolutionChain(
        id: 3,
        root: node(501, 'oshawott', [
          node(502, 'dewott', [
            node(503, 'samurott', [], [
              {'region': null},
              {'region': {'name': 'hisui'}},
            ]),
          ]),
        ]),
      ),
      4: EvolutionChain(
        id: 4,
        root: node(228, 'houndour', [
          node(229, 'houndoom', []),
        ]),
      ),
      5: EvolutionChain(
        id: 5,
        root: node(4, 'charmander', [
          node(5, 'charmeleon', [
            node(6, 'charizard', []),
          ]),
        ]),
      ),
    };

    final dexEntries = [
      mk(131, 'Lapras', 'lapras'), // 1 stage
      mk(302, 'Sableye', 'sableye'),
      mk(10066, 'Mega Sableye', 'sableye-mega', isMega: true), // 2 stage
      mk(502, 'Dewott', 'dewott'),
      mk(503, 'Samurott', 'samurott'),
      mk(10236, 'Hisuian Samurott', 'samurott-hisui', isRegional: true), // 2 stage
      mk(228, 'Houndour', 'houndour'), // 1 stage (Houndoom missing)
      mk(10048, 'Mega Houndoom', 'houndoom-mega', isMega: true), // separate 1 stage
      mk(4, 'Charmander', 'charmander'),
      mk(5, 'Charmeleon', 'charmeleon'),
      mk(6, 'Charizard', 'charizard'),
      mk(10034, 'Mega Charizard X', 'charizard-mega-x', isMega: true),
      mk(10078, 'Mega Charizard Y', 'charizard-mega-y', isMega: true), // 4 stage
    ];

    final breakdown = await RegionalDexEvolutionAnalyzer.analyze(
      dexEntries: dexEntries,
      fetchSpecies: (id) async => speciesMap[id]!,
      fetchChain: (url) async {
        final segs = Uri.parse(url).pathSegments.where((s) => s.isNotEmpty).toList();
        return chains[int.parse(segs.last)]!;
      },
      loadFakemon: () => [],
      varietyToSpeciesId: (id) => varietyToSp[id] ?? id,
    );

    expect(breakdown.linesByStage[1]!.length, 3); // Lapras, Houndour, Mega Houndoom
    expect(breakdown.linesByStage[2]!.length, 2); // Sableye line, Dewott->Samurott/Hisuian
    expect(breakdown.linesByStage[4]!.length, 1); // Charmander line with 2 megas
    expect(
      breakdown.linesByStage[2]!.any(
        (g) => g.entries.map((e) => e.id).toSet().containsAll([502, 503, 10236]),
      ),
      isTrue,
    );

    // Related Battle Bond Fakemon attaches to its target species line
    final infernapeBond = Pokemon(
      id: -99,
      speciesId: -99,
      name: 'Infernape Battle Bond',
      types: const ['fire', 'fighting'],
      stats: const {
        'hp': 76,
        'attack': 124,
        'defense': 71,
        'special-attack': 124,
        'special-defense': 71,
        'speed': 138,
      },
      spriteUrl: '',
      artworkUrl: '',
      shinyArtworkUrl: null,
      homeArtworkUrl: '',
      abilities: const ['battle-bond'],
      moves: const [],
      height: 12,
      weight: 550,
      isCustom: true,
      customRelationType: 'related',
      customRelationTarget: 'Infernape',
    );
    final infernapeLine = [
      mk(390, 'Chimchar', 'chimchar'),
      mk(391, 'Monferno', 'monferno'),
      mk(392, 'Infernape', 'infernape'),
      mk(-99, 'Infernape Battle Bond', 'infernape-battle-bond', isCustom: true),
    ];
    final bondBreakdown = await RegionalDexEvolutionAnalyzer.analyze(
      dexEntries: infernapeLine,
      fetchSpecies: (id) async => sp(id, 'sp-$id', 390, [(id, id == 390 ? 'chimchar' : (id == 391 ? 'monferno' : 'infernape'))]),
      fetchChain: (_) async => EvolutionChain(
        id: 390,
        root: node(390, 'chimchar', [
          node(391, 'monferno', [
            node(392, 'infernape', []),
          ]),
        ]),
      ),
      loadFakemon: () => [infernapeBond],
      varietyToSpeciesId: (id) => id,
    );
    expect(bondBreakdown.linesByStage[1], isNull);
    expect(bondBreakdown.linesByStage[4]!.length, 1);
    expect(
      bondBreakdown.linesByStage[4]!.first.entries.map((e) => e.id).toList(),
      [390, 391, 392, -99],
    );
  });

  testWidgets('Analytics supports 2-level Type drill-down and Evolution Stage line drill-down', (
    tester,
  ) async {
    final entries = [
      // Water/Ghost & Ghost/Water (3 Pokémon) + Pure Water (1) + Water/Flying (1)
      const CatalogPokemonEntry(id: 592, natId: 592, name: 'Frillish', rawName: 'frillish', isCustom: false, isRegional: false, isMega: false, types: ['water', 'ghost'], bst: 335),
      const CatalogPokemonEntry(id: 593, natId: 593, name: 'Jellicent', rawName: 'jellicent', isCustom: false, isRegional: false, isMega: false, types: ['water', 'ghost'], bst: 480),
      const CatalogPokemonEntry(id: 902, natId: 902, name: 'Basculegion', rawName: 'basculegion', isCustom: false, isRegional: false, isMega: false, types: ['water', 'ghost'], bst: 530),
      const CatalogPokemonEntry(id: 7, natId: 7, name: 'Squirtle', rawName: 'squirtle', isCustom: false, isRegional: false, isMega: false, types: ['water'], bst: 314),
      const CatalogPokemonEntry(id: 130, natId: 130, name: 'Gyarados', rawName: 'gyarados', isCustom: false, isRegional: false, isMega: false, types: ['water', 'flying'], bst: 540),
      // Sableye + Mega Sableye (2 stage)
      const CatalogPokemonEntry(id: 302, natId: 302, name: 'Sableye', rawName: 'sableye', isCustom: false, isRegional: false, isMega: false, types: ['dark', 'ghost'], bst: 380),
      const CatalogPokemonEntry(id: 10066, natId: 302, name: 'Mega Sableye', rawName: 'sableye-mega', isCustom: false, isRegional: false, isMega: true, types: ['dark', 'ghost'], bst: 480),
    ];

    final dexStorage = _InMemoryRegionalDexStorage();
    final dexProvider = RegionalDexProvider(storage: dexStorage);
    dexProvider.createDex('Analytics Dex');
    for (final e in entries) {
      dexProvider.appendPokemon(e.id);
    }

    final fakeApi = _FakeDexPokeApiService();
    final pokemonProvider = PokemonProvider(fakeApi);
    final openedIds = <int>[];

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: pokemonProvider),
          ChangeNotifierProvider.value(value: dexProvider),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => RegionalDexAnalyticsTab(
                dexId: dexProvider.activeDex!.id,
                sequenceEntries: entries,
                activeBstTier: null,
                onTapBstTier: (_) {},
                onOpenDetail: openedIds.add,
                onViewRegional: () {},
                onViewMega: () {},
                onTapStatSort: (_) {},
                fetchSpecies: (id) async => PokemonSpecies(
                  id: id,
                  name: id == 302 ? 'sableye' : 'water-sp-$id',
                  flavorText: '',
                  color: 'blue',
                  generation: 'gen',
                  genus: '',
                  evolutionChainUrl:
                      'https://pokeapi.co/api/v2/evolution-chain/${id == 302 ? 2 : id}/',
                  varieties: const [],
                  eggGroups: const ['water1'],
                  genderRate: 4,
                ),
                fetchChain: (url) async {
                  final segs = Uri.parse(url).pathSegments.where((s) => s.isNotEmpty).toList();
                  final cid = int.parse(segs.last);
                  return EvolutionChain(
                    id: cid,
                    root: EvolutionNode(
                      pokemon: PokemonListItem(
                        name: 'sp-$cid',
                        url: 'https://pokeapi.co/api/v2/pokemon-species/$cid/',
                      ),
                      evolvesTo: const [],
                      evolutionDetails: const [],
                    ),
                  );
                },
                varietyToSpeciesId: (id) => id == 10066 ? 302 : id,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Drill into 2 Stages -> shows Sableye, Mega Sableye, tap image -> opens detail
    expect(find.text('2 Stages'), findsOneWidget);
    await tester.tap(find.text('2 Stages'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Sableye'), findsOneWidget);
    expect(find.text('Mega Sableye'), findsOneWidget);
    await tester.tap(find.text('Mega Sableye'));
    expect(openedIds, [10066]);

    // Scroll to 18-Type Breakdown -> tap Water -> shows Water/Ghost (3), Water (Pure) (1), Flying (1)
    await tester.scrollUntilVisible(
      find.text('Water'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Water'));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('WATER TYPE PAIRINGS'), findsOneWidget);
    expect(find.text('Water (Pure)'), findsOneWidget);
    expect(find.text('Ghost'), findsOneWidget);

    // Tap Ghost -> shows 3 Water/Ghost Pokémon, tap Jellicent -> opens detail
    await tester.ensureVisible(find.text('Ghost'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Ghost'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('WATER / GHOST'), findsOneWidget);
    expect(find.text('Frillish'), findsOneWidget);
    expect(find.text('Jellicent'), findsOneWidget);
    expect(find.text('Basculegion'), findsOneWidget);

    await tester.ensureVisible(find.text('Jellicent'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Jellicent'));
    expect(openedIds, [10066, 593]);

    // Also ensure PokemonDetailScreen symbol is imported cleanly
    expect(PokemonDetailScreen, isNotNull);
  });

  testWidgets('Average BST expands 6-stat graph and sorts Sequence desc/asc', (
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
    dexProvider.createDex('Speed Dex');
    dexProvider.appendPokemon(25); // Pikachu: speed 90
    dexProvider.appendPokemon(26); // Raichu: speed 110
    dexProvider.appendPokemon(10167); // Galarian Weezing: speed 60

    const officialStats = {
      25: 320,
      26: 485,
      10167: 490,
      10034: 634,
    };
    const officialStatMaps = {
      25: {
        'hp': 35,
        'attack': 55,
        'defense': 40,
        'special-attack': 50,
        'special-defense': 50,
        'speed': 90,
      },
      26: {
        'hp': 60,
        'attack': 90,
        'defense': 55,
        'special-attack': 90,
        'special-defense': 80,
        'speed': 110,
      },
      10167: {
        'hp': 65,
        'attack': 90,
        'defense': 120,
        'special-attack': 85,
        'special-defense': 70,
        'speed': 60,
      },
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
            statMapLookup: (id) => officialStatMaps[id] ?? const {},
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // Switch to Analytics and tap AVERAGE BST to reveal 6-stat bar graph
    await tester.tap(find.text('Analytics'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('AVERAGE BASE STATS'), findsNothing);
    await tester.tap(find.text('AVERAGE BST'));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('AVERAGE BASE STATS'), findsOneWidget);
    expect(find.text('HP'), findsOneWidget);
    expect(find.text('Attack'), findsOneWidget);
    expect(find.text('Defense'), findsOneWidget);
    expect(find.text('Sp. Atk'), findsOneWidget);
    expect(find.text('Sp. Def'), findsOneWidget);
    expect(find.text('Speed'), findsOneWidget);

    // Tap Speed -> switches to Sequence sorted by Speed DESC (Raichu 110, Pikachu 90, Weezing 60)
    await tester.ensureVisible(find.text('Speed'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Speed'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.textContaining('Sorted by Speed (High→Low)'), findsOneWidget);
    expect(find.text('Desc'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Raichu')).dy <
          tester.getTopLeft(find.text('Pikachu')).dy,
      isTrue,
    );
    expect(
      tester.getTopLeft(find.text('Pikachu')).dy <
          tester.getTopLeft(find.text('Galarian Weezing')).dy,
      isTrue,
    );

    // Toggle Desc -> Asc (Galarian Weezing 60, Pikachu 90, Raichu 110)
    await tester.tap(find.text('Desc'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.textContaining('Sorted by Speed (Low→High)'), findsOneWidget);
    expect(find.text('Asc'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Pikachu')).dy <
          tester.getTopLeft(find.text('Raichu')).dy,
      isTrue,
    );
  });
}
