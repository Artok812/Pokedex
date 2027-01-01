import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import '../models/pokemon.dart';
import '../models/pokemon_species.dart';
import '../models/evolution_chain.dart';

// Top-level functions for compute() isolate — must not be closures or instance methods
Map<String, dynamic> _decodeJson(String jsonString) {
  return jsonDecode(jsonString) as Map<String, dynamic>;
}

Map<String, dynamic> _recursivelyCastMap(Map map) {
  return map.map((key, value) {
    if (value is Map) {
      return MapEntry(key.toString(), _recursivelyCastMap(value));
    } else if (value is List) {
      return MapEntry(key.toString(), _recursivelyCastList(value));
    } else {
      return MapEntry(key.toString(), value);
    }
  });
}

List _recursivelyCastList(List list) {
  return list.map((value) {
    if (value is Map) {
      return _recursivelyCastMap(value);
    } else if (value is List) {
      return _recursivelyCastList(value);
    } else {
      return value;
    }
  }).toList();
}


class PokeApiService {
  static final PokeApiService _instance = PokeApiService.internal();
  factory PokeApiService() => _instance;
  
  @visibleForTesting
  PokeApiService.internal();

  
  // Caches for metadata and lookup tables
  static Map<String, dynamic>? _allPokemon;
  static Map<String, List<String>> _typesMap = {};
  static List<Map<String, dynamic>> _abilitiesList = [];
  static List<Map<String, dynamic>> _itemsList = [];
  static List<Map<String, dynamic>> _movesList = [];
  static Map<String, Map<String, int>> _statsMap = {};
  static final Map<String, int> _nameToIdMap = {};

  static bool _isDbLoaded = false;
  static Completer<void>? _dbLoadCompleter;
  static final Map<int, int> _varietyToSpeciesIdMap = {};
  static int _baseIdBoundary = 10000;
  

  // Hive Box Instances
  static Box? _metadataBox;
  static LazyBox? _pokemonBox;
  static LazyBox? _speciesBox;
  static LazyBox? _evolutionBox;
  static Box? _abilitiesBox;
  static Box? _movesBox;
  static Box? _itemsBox;

  // In-memory web caches (Flutter Web cannot do multi-MB IndexedDB bulk writes reliably)
  static Map<String, dynamic>? _webPokemonMap;
  static Map<String, dynamic>? _webSpeciesMap;
  static Map<String, dynamic>? _webEvolutionMap;
  static Map<String, dynamic>? _webAbilitiesMap;
  static Map<String, dynamic>? _webMovesMap;
  static Map<String, dynamic>? _webItemsMap;

  static Future<Box> _getMetadataBox() async {
    _metadataBox ??= await Hive.openBox('pokedex_metadata');
    return _metadataBox!;
  }

  static Future<LazyBox> _getPokemonBox() async {
    _pokemonBox ??= await Hive.openLazyBox('pokedex_pokemon');
    return _pokemonBox!;
  }

  static Future<LazyBox> _getSpeciesBox() async {
    _speciesBox ??= await Hive.openLazyBox('pokedex_species');
    return _speciesBox!;
  }

  static Future<LazyBox> _getEvolutionBox() async {
    _evolutionBox ??= await Hive.openLazyBox('pokedex_evolution_chains');
    return _evolutionBox!;
  }

  static Future<Box> _getAbilitiesBox() async {
    _abilitiesBox ??= await Hive.openBox('pokedex_abilities');
    return _abilitiesBox!;
  }

  static Future<Box> _getMovesBox() async {
    _movesBox ??= await Hive.openBox('pokedex_moves_detail');
    return _movesBox!;
  }

  static Future<Box> _getItemsBox() async {
    _itemsBox ??= await Hive.openBox('pokedex_items_detail');
    return _itemsBox!;
  }

  static int getSpeciesIdForVariety(int varietyId) {
    if (varietyId < _baseIdBoundary) return varietyId;
    return _varietyToSpeciesIdMap[varietyId] ?? varietyId;
  }

  static String getRegionForPokemon(int varietyId, String name) {
    final lowerName = name.toLowerCase();
    
    // Check regional suffixes first
    if (lowerName.endsWith('-alola') || lowerName.contains('-alola-')) {
      return 'Alola';
    }
    if (lowerName.endsWith('-galar') || lowerName.contains('-galar-')) {
      return 'Galar';
    }
    if (lowerName.endsWith('-hisui') || lowerName.contains('-hisui-')) {
      return 'Sinnoh'; // Hisuian forms belong in Sinnoh (ancient Sinnoh)
    }
    if (lowerName.endsWith('-paldea') || lowerName.contains('-paldea-')) {
      return 'Paldea';
    }
    
    // Fallback to species ID generation/region
    final speciesId = getSpeciesIdForVariety(varietyId);
    if (speciesId <= 151) return 'Kanto';
    if (speciesId <= 251) return 'Johto';
    if (speciesId <= 386) return 'Hoenn';
    if (speciesId <= 493) return 'Sinnoh';
    if (speciesId <= 649) return 'Unova';
    if (speciesId <= 721) return 'Kalos';
    if (speciesId <= 809) return 'Alola';
    if (speciesId <= 898) return 'Galar';
    if (speciesId <= 905) return 'Sinnoh'; // Hisuian species (e.g. Wyrdeer, Kleavor, Basculegion) belong to Sinnoh
    return 'Paldea'; // Species IDs 906-1025 are Paldea base forms
  }

  static Future<Map<String, dynamic>?> getCachedPokemonJson(String key) async {
    if (kIsWeb && _webPokemonMap != null) {
      final data = _webPokemonMap![key.toLowerCase()];
      if (data == null) return null;
      return _recursivelyCastMap(data as Map);
    }
    final box = await _getPokemonBox();
    final data = await box.get(key.toLowerCase());
    if (data == null) return null;
    return _recursivelyCastMap(data as Map);
  }

  static int? getPokemonIdByNameSync(String name) {
    return _nameToIdMap[name.toLowerCase().trim().replaceAll(' ', '-')];
  }

  static int getPokemonStatSync(int id, String statKey) {
    final stats = _statsMap[id.toString()];
    if (stats == null) return 0;
    if (statKey == 'total') {
      return stats.values.fold(0, (sum, val) => sum + val);
    }
    return stats[statKey] ?? 0;
  }

  static Future<void> reloadDb() async {
    _isDbLoaded = false;
    _webPokemonMap = null;
    _webSpeciesMap = null;
    _webEvolutionMap = null;
    _webAbilitiesMap = null;
    _webMovesMap = null;
    _webItemsMap = null;
    
    if (!kIsWeb) {
      final metadataBox = await _getMetadataBox();
      await metadataBox.put('db_imported', false);
      
      // Clear other boxes so we don't have leftover data
      final pokemonBox = await _getPokemonBox();
      await pokemonBox.clear();
      final speciesBox = await _getSpeciesBox();
      await speciesBox.clear();
      final evolutionBox = await _getEvolutionBox();
      await evolutionBox.clear();
      
      final abilitiesBox = await _getAbilitiesBox();
      await abilitiesBox.clear();
      final movesBox = await _getMovesBox();
      await movesBox.clear();
      final itemsBox = await _getItemsBox();
      await itemsBox.clear();
    }

    await _ensureDbLoaded();
  }

  /// Safely closes only the official read-only Pokédex Hive boxes so an OTA
  /// snapshot update can replace their `.hive` files without touching user data.
  static Future<void> closeOfficialBoxesForUpdate() async {
    _isDbLoaded = false;
    _dbLoadCompleter = null;

    Future<void> closeIfOpen(String name) async {
      if (Hive.isBoxOpen(name)) {
        await Hive.box(name).close();
      }
    }

    Future<void> closeLazyIfOpen(String name) async {
      if (Hive.isBoxOpen(name)) {
        await Hive.lazyBox(name).close();
      }
    }

    await closeLazyIfOpen('pokedex_pokemon');
    await closeLazyIfOpen('pokedex_species');
    await closeLazyIfOpen('pokedex_evolution_chains');
    await closeIfOpen('pokedex_abilities');
    await closeIfOpen('pokedex_moves_detail');
    await closeIfOpen('pokedex_items_detail');
    await closeIfOpen('pokedex_metadata');

    _pokemonBox = null;
    _speciesBox = null;
    _evolutionBox = null;
    _abilitiesBox = null;
    _movesBox = null;
    _itemsBox = null;
    _metadataBox = null;
    _allPokemon = null;
    _typesMap = {};
    _abilitiesList = [];
    _itemsList = [];
    _movesList = [];
    _statsMap = {};
    _varietyToSpeciesIdMap.clear();
    _nameToIdMap.clear();
  }

  /// Reopens the official Pokédex Hive boxes after an OTA snapshot update.
  static Future<void> reopenOfficialBoxesAfterUpdate() async {
    _isDbLoaded = false;
    _dbLoadCompleter = null;
    await _ensureDbLoaded();
  }

  static Future<void> _ensureDbLoaded() async {
    if (_isDbLoaded) return;
    if (_dbLoadCompleter != null) {
      return _dbLoadCompleter!.future;
    }
    _dbLoadCompleter = Completer<void>();

    try {
      if (kIsWeb) {
        final jsonString = await rootBundle.loadString('assets/data/pokedex.json');
        final db = jsonDecode(jsonString) as Map<String, dynamic>;

        final allPokemonData = db['all_pokemon'];
        _allPokemon = allPokemonData is Map ? _recursivelyCastMap(allPokemonData) : null;

        _typesMap = (db['types_map'] as Map?)?.map(
          (k, v) => MapEntry(k.toString().toLowerCase(), List<String>.from(v as List)),
        ) ?? {};

        _abilitiesList = (db['abilities_list'] as List?)?.map(
          (e) => _recursivelyCastMap(e as Map),
        ).toList() ?? [];

        _itemsList = (db['items_list'] as List?)?.map(
          (e) => _recursivelyCastMap(e as Map),
        ).toList() ?? [];

        _movesList = (db['moves_list'] as List?)?.map(
          (e) => _recursivelyCastMap(e as Map),
        ).toList() ?? [];

        _webPokemonMap = (db['pokemon'] as Map?) != null ? Map<String, dynamic>.from(db['pokemon']) : {};
        _webSpeciesMap = (db['species'] as Map?) != null ? Map<String, dynamic>.from(db['species']) : {};
        _webEvolutionMap = (db['evolution_chains'] as Map?) != null ? Map<String, dynamic>.from(db['evolution_chains']) : {};
        _webAbilitiesMap = (db['abilities'] as Map?) != null ? Map<String, dynamic>.from(db['abilities']) : {};
        _webMovesMap = (db['moves_detail'] as Map?) != null ? Map<String, dynamic>.from(db['moves_detail']) : {};
        _webItemsMap = (db['items_detail'] as Map?) != null ? Map<String, dynamic>.from(db['items_detail']) : {};

        _statsMap = {};
        _webPokemonMap!.forEach((key, val) {
          if (val is Map && val['stats'] != null) {
            final stats = <String, int>{};
            for (var s in val['stats']) {
              if (s is Map && s['base_stat'] != null && s['stat']?['name'] != null) {
                stats[s['stat']['name'].toString()] = s['base_stat'] as int;
              }
            }
            _statsMap[val['id'].toString()] = stats;
            _statsMap[val['name'].toString().toLowerCase()] = stats;
          }
        });

        _populateVarietyToSpeciesIdMap();

        final speciesMap = _webSpeciesMap;
        if (speciesMap != null) {
          speciesMap.forEach((speciesIdStr, speciesData) {
            final speciesId = int.tryParse(speciesIdStr) ?? 0;
            if (speciesId > 0 && speciesData is Map && speciesData['varieties'] != null) {
              final varieties = speciesData['varieties'] as List;
              for (var v in varieties) {
                final pokemon = v['pokemon'];
                if (pokemon != null && pokemon['url'] != null) {
                  final url = pokemon['url'] as String;
                  final segments = url.split('/').where((s) => s.isNotEmpty).toList();
                  if (segments.isNotEmpty) {
                    final varietyId = int.tryParse(segments.last);
                    if (varietyId != null) {
                      _varietyToSpeciesIdMap[varietyId] = speciesId;
                    }
                  }
                }
              }
            }
          });
        }

        final pokemonMap = _webPokemonMap;
        if (pokemonMap != null) {
          pokemonMap.forEach((pokemonIdStr, pokemonData) {
            if (pokemonData is Map && pokemonData['id'] != null && pokemonData['species'] != null) {
              final id = pokemonData['id'] as int;
              final speciesUrl = pokemonData['species']['url'] as String? ?? '';
              if (id > 0 && speciesUrl.isNotEmpty) {
                final segments = speciesUrl.split('/').where((s) => s.isNotEmpty).toList();
                if (segments.isNotEmpty) {
                  final speciesId = int.tryParse(segments.last);
                  if (speciesId != null) {
                    _varietyToSpeciesIdMap[id] = speciesId;
                  }
                }
              }
            }
          });
        }

        _isDbLoaded = true;
        _dbLoadCompleter?.complete();
        return;
      }

      final docsDir = await getApplicationDocumentsDirectory();
      final metadataFile = File(p.join(docsDir.path, 'pokedex_metadata.hive'));
      if (!await metadataFile.exists()) {
        await _copyPrecompiledDatabase(docsDir.path);
      }

      final metadataBox = await _getMetadataBox();
      final pokemonBox = await _getPokemonBox();
      
      bool dbImported = metadataBox.get('db_imported', defaultValue: false) as bool;
      
      // Self-healing database check: if metadata says imported but pokemon details are missing, force re-import.
      if (dbImported && pokemonBox.isEmpty) {
        dbImported = false;
        await metadataBox.put('db_imported', false);
      }

      if (!dbImported) {
        await _importDatabase(metadataBox);
      } else {
        // Load metadata
        final allPokemonData = metadataBox.get('all_pokemon');
        _allPokemon = allPokemonData is Map ? _recursivelyCastMap(allPokemonData) : null;
        
        _typesMap = (metadataBox.get('types_map') as Map?)?.map(
          (k, v) => MapEntry(k.toString().toLowerCase(), List<String>.from(v as List)),
        ) ?? {};
        
        _abilitiesList = (metadataBox.get('abilities_list') as List?)?.map(
          (e) => _recursivelyCastMap(e as Map),
        ).toList() ?? [];

        _itemsList = (metadataBox.get('items_list') as List?)?.map(
          (e) => _recursivelyCastMap(e as Map),
        ).toList() ?? [];

        _movesList = (metadataBox.get('moves_list') as List?)?.map(
          (e) => _recursivelyCastMap(e as Map),
        ).toList() ?? [];
        
        _statsMap = (metadataBox.get('stats_map') as Map?)?.map(
          (k, v) => MapEntry(k.toString(), Map<String, int>.from(v as Map)),
        ) ?? {};
        
        // Open standard boxes
        await _getAbilitiesBox();
        await _getMovesBox();
        await _getItemsBox();

        _populateVarietyToSpeciesIdMap();
        
        final savedMap = metadataBox.get('variety_to_species_id_map');
        if (savedMap is Map) {
          _varietyToSpeciesIdMap.clear();
          savedMap.forEach((k, v) {
            _varietyToSpeciesIdMap[int.parse(k.toString())] = v as int;
          });
        }

        // One-time repair for dual-type order corrupted by parallel /type fetches.
        if (metadataBox.get('types_order_fixed_v1') != true) {
          await _repairTypesMapOrder(metadataBox);
        }
      }
      _isDbLoaded = true;
      _dbLoadCompleter?.complete();
    } catch (e, stack) {
      debugPrint('Error in _ensureDbLoaded: $e');
      debugPrint(stack.toString());
      _dbLoadCompleter?.completeError(e, stack);
    } finally {
      _dbLoadCompleter = null;
    }
  }

  static Future<void> _repairTypesMapOrder(Box metadataBox) async {
    try {
      final pokemonBox = await _getPokemonBox();
      int updated = 0;
      for (final key in pokemonBox.keys) {
        final raw = await pokemonBox.get(key);
        if (raw is! Map) continue;
        final rawTypes = raw['types'];
        if (rawTypes is! List || rawTypes.isEmpty) continue;
        final canonical = <String>[];
        for (final entry in rawTypes) {
          if (entry is Map && entry['type'] is Map) {
            final tName = entry['type']['name']?.toString().toLowerCase() ?? '';
            if (tName.isNotEmpty) canonical.add(tName);
          }
        }
        if (canonical.isEmpty) continue;
        final idKey = key.toString().toLowerCase();
        final nameKey = raw['name']?.toString().toLowerCase();
        final existingId = _typesMap[idKey];
        if (existingId == null || !listEquals(existingId, canonical)) {
          _typesMap[idKey] = canonical;
          updated++;
        }
        if (nameKey != null && nameKey.isNotEmpty) {
          final existingName = _typesMap[nameKey];
          if (existingName == null || !listEquals(existingName, canonical)) {
            _typesMap[nameKey] = canonical;
            updated++;
          }
        }
      }
      if (updated > 0) {
        await metadataBox.put('types_map', _typesMap);
        debugPrint('Repaired canonical type order for $updated types_map entries.');
      }
      await metadataBox.put('types_order_fixed_v1', true);
    } catch (e) {
      debugPrint('Error repairing types_map order: $e');
    }
  }

  static void _populateVarietyToSpeciesIdMap() {
    _varietyToSpeciesIdMap.clear();
    _nameToIdMap.clear();

    if (_allPokemon == null) return;

    final allList = _allPokemon!['results'] as List?;
    if (allList != null) {
      final List<int> allIds = [];
      for (var item in allList) {
        if (item is Map) {
          final url = item['url'] as String? ?? '';
          final segments = url.split('/').where((s) => s.isNotEmpty).toList();
          if (segments.isNotEmpty) {
            final id = int.tryParse(segments.last);
            if (id != null) {
              allIds.add(id);
              // Build name to id map
              final name = item['name'] as String? ?? '';
              _nameToIdMap[name.toLowerCase().trim().replaceAll(' ', '-')] = id;
            }
          }
        }
      }

      if (allIds.isNotEmpty) {
        allIds.sort();
        int maxGap = 0;
        int maxGapIndex = -1;
        for (int i = 0; i < allIds.length - 1; i++) {
          final gap = allIds[i + 1] - allIds[i];
          if (gap > maxGap) {
            maxGap = gap;
            maxGapIndex = i;
          }
        }
        if (maxGapIndex != -1) {
          _baseIdBoundary = allIds[maxGapIndex] + 1;
        }
      }

      final Map<String, int> baseSpeciesNameToIdMap = {};
      final Map<int, String> varieties = {};

      for (var item in allList) {
        if (item is Map) {
          final name = item['name'] as String? ?? '';
          final url = item['url'] as String? ?? '';
          final segments = url.split('/').where((s) => s.isNotEmpty).toList();
          if (segments.isNotEmpty) {
            final id = int.tryParse(segments.last);
            if (id != null) {
              final lowerName = name.toLowerCase();
              if (id < _baseIdBoundary) {
                baseSpeciesNameToIdMap[lowerName] = id;
              } else {
                varieties[id] = lowerName;
              }
            }
          }
        }
      }

      varieties.forEach((id, name) {
        final vTokens = name.split('-');
        
        // Find the longest prefix of tokens that forms a valid base species name
        for (int i = vTokens.length; i > 0; i--) {
          final prefix = vTokens.sublist(0, i).join('-');
          final baseId = baseSpeciesNameToIdMap[prefix];
          if (baseId != null) {
            _varietyToSpeciesIdMap[id] = baseId;
            break;
          }
        }
      });
    }
  }

  static Future<void> _copyPrecompiledDatabase(String docsPath) async {
    debugPrint('First-time launch: Copying pre-compiled Hive database files from assets...');
    
    final boxes = [
      'pokedex_pokemon',
      'pokedex_species',
      'pokedex_evolution_chains',
      'pokedex_abilities',
      'pokedex_moves_detail',
      'pokedex_items_detail',
      'pokedex_metadata',
    ];
    
    for (final boxName in boxes) {
      try {
        final byteData = await rootBundle.load('assets/hive/$boxName.hive');
        final file = File(p.join(docsPath, '$boxName.hive'));
        await file.writeAsBytes(byteData.buffer.asUint8List(
          byteData.offsetInBytes,
          byteData.lengthInBytes,
        ));
      } catch (e) {
        debugPrint('Error copying Hive box $boxName: $e');
      }
    }
    debugPrint('Pre-compiled database files copied successfully!');
  }

  static Future<void> _importDatabase(Box metadataBox) async {
    debugPrint('First-time launch: Importing database from storage/assets...');
    
    // Open all boxes
    final pokemonBox = await _getPokemonBox();
    final speciesBox = await _getSpeciesBox();
    final evolutionBox = await _getEvolutionBox();
    final abilitiesBox = await _getAbilitiesBox();
    final movesBox = await _getMovesBox();
    final itemsBox = await _getItemsBox();

    // 1. Try to load from Hive
    String? jsonString;
    try {
      final box = await Hive.openBox<String>('pokedex_db');
      jsonString = box.get('pokedex_json');
    } catch (e) {
      // Ignore
    }

    // 2. Try to load from local file
    if (jsonString == null && !kIsWeb) {
      try {
        final docsDir = await getApplicationDocumentsDirectory();
        final dataFile = File(p.join(docsDir.path, 'pokedex.json'));
        if (await dataFile.exists()) {
          jsonString = await dataFile.readAsString();
        }
      } catch (e) {
        // Ignore
      }
    }

    // 3. Fallback to assets
    jsonString ??= await rootBundle.loadString('assets/data/pokedex.json');

    final db = kIsWeb
        ? (jsonDecode(jsonString) as Map<String, dynamic>)
        : await compute(_decodeJson, jsonString);

    // Save metadata variables in memory
    _allPokemon = db['all_pokemon'];
    _typesMap = (db['types_map'] as Map?)?.map((k, v) => MapEntry(k.toString().toLowerCase(), List<String>.from(v as List))) ?? {};
    _abilitiesList = List<Map<String, dynamic>>.from(db['abilities_list'] ?? []);
    _itemsList = List<Map<String, dynamic>>.from(db['items_list'] ?? []);
    _movesList = List<Map<String, dynamic>>.from(db['moves_list'] ?? []);

    await metadataBox.put('all_pokemon', _allPokemon);
    await metadataBox.put('types_map', _typesMap);
    await metadataBox.put('abilities_list', _abilitiesList);
    await metadataBox.put('items_list', _itemsList);
    await metadataBox.put('moves_list', _movesList);

    // Populate variety map using fast lookup
    _populateVarietyToSpeciesIdMap();

    // Supplement from species map (like original code did)
    final speciesMap = db['species'] as Map?;
    if (speciesMap != null) {
      speciesMap.forEach((speciesIdStr, speciesData) {
        final speciesId = int.tryParse(speciesIdStr) ?? 0;
        if (speciesId > 0 && speciesData is Map && speciesData['varieties'] != null) {
          final varieties = speciesData['varieties'] as List;
          for (var v in varieties) {
            final pokemon = v['pokemon'];
            if (pokemon != null && pokemon['url'] != null) {
              final url = pokemon['url'] as String;
              final segments = url.split('/').where((s) => s.isNotEmpty).toList();
              if (segments.isNotEmpty) {
                final varietyId = int.tryParse(segments.last);
                if (varietyId != null) {
                  _varietyToSpeciesIdMap[varietyId] = speciesId;
                }
              }
            }
          }
        }
      });
    }

    // Supplement from pokemon map (like original code did)
    final pokemonMap = db['pokemon'] as Map?;
    if (pokemonMap != null) {
      pokemonMap.forEach((pokemonIdStr, pokemonData) {
        if (pokemonData is Map && pokemonData['id'] != null && pokemonData['species'] != null) {
          final id = pokemonData['id'] as int;
          final speciesUrl = pokemonData['species']['url'] as String? ?? '';
          if (id > 0 && speciesUrl.isNotEmpty) {
            final segments = speciesUrl.split('/').where((s) => s.isNotEmpty).toList();
            if (segments.isNotEmpty) {
              final speciesId = int.tryParse(segments.last);
              if (speciesId != null) {
                _varietyToSpeciesIdMap[id] = speciesId;
              }
            }
          }
        }
      });
    }

    // Save pre-calculated variety map
    await metadataBox.put(
      'variety_to_species_id_map',
      _varietyToSpeciesIdMap.map((k, v) => MapEntry(k.toString(), v)),
    );

    // Extract stats map
    _statsMap = {};
    if (pokemonMap != null) {
      pokemonMap.forEach((key, val) {
        if (val is Map && val['stats'] != null) {
          final stats = <String, int>{};
          for (var s in val['stats']) {
            if (s is Map && s['base_stat'] != null && s['stat']?['name'] != null) {
              stats[s['stat']['name'].toString()] = s['base_stat'] as int;
            }
          }
          _statsMap[val['id'].toString()] = stats;
          _statsMap[val['name'].toString().toLowerCase()] = stats;
        }
      });
    }
    await metadataBox.put('stats_map', _statsMap);

    // Write all individual details to boxes in batch
    // 1. Pokemon details
    final pokemonEntries = <String, dynamic>{};
    if (pokemonMap != null) {
      pokemonMap.forEach((k, v) {
        pokemonEntries[k.toString().toLowerCase()] = v;
      });
    }
    await pokemonBox.putAll(pokemonEntries);

    // 2. Species details
    final speciesEntries = <String, dynamic>{};
    if (speciesMap != null) {
      speciesMap.forEach((k, v) {
        speciesEntries[k.toString().toLowerCase()] = v;
      });
    }
    await speciesBox.putAll(speciesEntries);

    // 3. Evolution chains details
    final evolutionMap = db['evolution_chains'] as Map? ?? {};
    final evolutionEntries = <String, dynamic>{};
    evolutionMap.forEach((k, v) {
      evolutionEntries[k.toString().toLowerCase()] = v;
    });
    await evolutionBox.putAll(evolutionEntries);

    // 4. Abilities details
    final abilitiesMap = db['abilities'] as Map? ?? {};
    final abilitiesEntries = <String, dynamic>{};
    abilitiesMap.forEach((k, v) {
      abilitiesEntries[k.toString().toLowerCase()] = v;
    });
    await abilitiesBox.putAll(abilitiesEntries);

    // 5. Moves details
    final movesMap = db['moves_detail'] as Map? ?? {};
    final movesEntries = <String, dynamic>{};
    movesMap.forEach((k, v) {
      movesEntries[k.toString().toLowerCase()] = v;
    });
    await movesBox.putAll(movesEntries);

    // 6. Items details
    final itemsMap = db['items_detail'] as Map? ?? {};
    final itemsEntries = <String, dynamic>{};
    itemsMap.forEach((k, v) {
      itemsEntries[k.toString().toLowerCase()] = v;
    });
    await itemsBox.putAll(itemsEntries);

    // Mark as imported
    await metadataBox.put('db_imported', true);
    debugPrint('Database import complete!');
  }

  static Future<void> saveDb() async {
    // No-op. Data is already written to individual Hive boxes immediately.
  }
  
  static Future<void> flushDb() async {
    // No-op.
  }

  /// Fetch a paginated list of Pokemon
  Future<List<PokemonListItem>> fetchPokemonList({
    int limit = 20,
    int offset = 0,
  }) async {
    await _ensureDbLoaded();

    if (_allPokemon == null) return [];
    final all = _allPokemon!['all_pokemon']?['results'] as List? ?? _allPokemon!['results'] as List? ?? [];
    final end = (offset + limit < all.length) ? offset + limit : all.length;

    if (offset >= all.length) return [];

    final subset = all.sublist(offset, end);
    return subset.map((item) => PokemonListItem.fromJson(_recursivelyCastMap(item as Map))).toList();
  }

  /// Fetch full details for a single Pokemon by ID or name
  Future<Pokemon> fetchPokemon(dynamic idOrName) async {
    await _ensureDbLoaded();

    final key = idOrName.toString().toLowerCase();

    if (kIsWeb && _webPokemonMap != null) {
      var data = _webPokemonMap![key];
      if (data == null) {
        final intId = int.tryParse(key);
        if (intId != null) {
          data = _webPokemonMap![intId.toString()];
        }
      }
      if (data == null) {
        throw Exception('Pokemon not found in offline database: $idOrName');
      }
      return Pokemon.fromJson(_recursivelyCastMap(data as Map));
    }

    final box = await _getPokemonBox();
    var data = await box.get(key);

    // Fallback: If not found by key, search by checking val['id']
    if (data == null) {
      final intId = int.tryParse(key);
      if (intId != null) {
        // Look up by ID
        data = await box.get(intId.toString());
      }
    }

    if (data == null) {
      throw Exception('Pokemon not found in offline database: $idOrName');
    }

    return Pokemon.fromJson(_recursivelyCastMap(data as Map));
  }

  /// Fetch species data (flavor text, color, etc.)
  Future<PokemonSpecies> fetchPokemonSpecies(int id, {bool localOnly = false}) async {
    await _ensureDbLoaded();

    final key = id.toString();

    if (kIsWeb && _webSpeciesMap != null) {
      final data = _webSpeciesMap![key];
      if (data == null) {
        throw Exception('Species not found in offline database: $id');
      }
      return PokemonSpecies.fromJson(_recursivelyCastMap(data as Map));
    }

    final box = await _getSpeciesBox();
    var data = await box.get(key);

    if (data == null) {
      throw Exception('Species not found in offline database: $id');
    }

    return PokemonSpecies.fromJson(_recursivelyCastMap(data as Map));
  }

  /// Fetch evolution chain
  Future<EvolutionChain> fetchEvolutionChain(String url) async {
    await _ensureDbLoaded();

    // Extract ID from URL like "https://pokeapi.co/api/v2/evolution-chain/1/"
    final uri = Uri.parse(url);
    final segments = uri.pathSegments;
    final idStr = segments[segments.length - 2];

    if (kIsWeb && _webEvolutionMap != null) {
      final data = _webEvolutionMap![idStr];
      if (data == null) {
        throw Exception('Evolution chain not found in offline database: $url');
      }
      return EvolutionChain.fromJson(_recursivelyCastMap(data as Map));
    }

    final box = await _getEvolutionBox();
    var data = await box.get(idStr);

    if (data == null) {
      throw Exception('Evolution chain not found in offline database: $url');
    }

    return EvolutionChain.fromJson(_recursivelyCastMap(data as Map));
  }

  /// Fetch ability description
  Future<String> fetchAbility(String name) async {
    await _ensureDbLoaded();

    final key = name.toLowerCase().trim().replaceAll(' ', '-');

    if (kIsWeb && _webAbilitiesMap != null) {
      final data = _webAbilitiesMap![key];
      if (data != null && data['flavor_text'] != null) {
        return data['flavor_text'] as String;
      }
      if (data != null) {
        return data['short_effect'] ?? data['effect'] ?? 'No description available.';
      }
      return 'No description available in offline database.';
    }

    final box = await _getAbilitiesBox();
    final data = box.get(key);

    if (data != null && data['flavor_text'] != null) {
      return data['flavor_text'] as String;
    }

    if (data != null) {
      return data['short_effect'] ?? data['effect'] ?? 'No description available.';
    }
    return 'No description available in offline database.';
  }

  /// Fetch all Pokemon names and urls for local searching and filtering
  Future<List<PokemonListItem>> fetchAllPokemonList() async {
    await _ensureDbLoaded();

    if (_allPokemon == null) return [];
    var all = _allPokemon!['all_pokemon']?['results'] as List? ?? _allPokemon!['results'] as List? ?? [];

    final baseList = all.map((item) => PokemonListItem.fromJson(_recursivelyCastMap(item as Map))).toList();

    // Dynamically inject all alternate forms/varieties found in species data
    final listNames = baseList.map((p) => p.name.toLowerCase()).toSet();
    final varieties = <PokemonListItem>[];

    if (kIsWeb && _webSpeciesMap != null) {
      for (var spRaw in _webSpeciesMap!.values) {
        if (spRaw != null) {
          final sp = _recursivelyCastMap(spRaw as Map);
          if (sp['varieties'] != null) {
            for (var v in sp['varieties']) {
              final pokemon = v['pokemon'];
              if (pokemon != null) {
                final name = pokemon['name'] as String;
                final url = pokemon['url'] as String;

                // Skip gmax / gigantamax forms
                if (!name.contains('-gmax') && !name.contains('-gigantamax')) {
                  final lowerName = name.toLowerCase();
                  if (!listNames.contains(lowerName)) {
                    listNames.add(lowerName);
                    varieties.add(PokemonListItem(name: name, url: url));
                  }
                }
              }
            }
          }
        }
      }
      return [...baseList, ...varieties];
    }

    final speciesBox = await _getSpeciesBox();
    for (var key in speciesBox.keys) {
      final spRaw = await speciesBox.get(key);
      if (spRaw != null) {
        final sp = _recursivelyCastMap(spRaw as Map);
        if (sp['varieties'] != null) {
          for (var v in sp['varieties']) {
            final pokemon = v['pokemon'];
            if (pokemon != null) {
              final name = pokemon['name'] as String;
              final url = pokemon['url'] as String;

              // Skip gmax / gigantamax forms
              if (!name.contains('-gmax') && !name.contains('-gigantamax')) {
                final lowerName = name.toLowerCase();
                if (!listNames.contains(lowerName)) {
                  listNames.add(lowerName);
                  varieties.add(PokemonListItem(name: name, url: url));
                }
              }
            }
          }
        }
      }
    }

    return [...baseList, ...varieties];
  }

  /// Fetches types for ALL pokemon. Returns a map: { 'bulbasaur': ['grass', 'poison'], ... }
  Future<Map<String, List<String>>> fetchAllPokemonTypes() async {
    await _ensureDbLoaded();
    return _typesMap;
  }

  /// Fetch list of all abilities
  Future<List<Map<String, dynamic>>> fetchAbilitiesList() async {
    await _ensureDbLoaded();
    return _abilitiesList;
  }

  /// Fetch full details of an ability (flavor text + pokemon having it)
  Future<Map<String, dynamic>> fetchAbilityDetails(String name) async {
    await _ensureDbLoaded();
    final key = name.toLowerCase().trim().replaceAll(' ', '-');

    if (kIsWeb && _webAbilitiesMap != null) {
      final data = _webAbilitiesMap![key];
      if (data != null && data is Map) {
        return {
          'name': name,
          'flavor_text': data['flavor_text'] ?? data['effect'] ?? data['short_effect'] ?? 'No description available.',
          'pokemon': data['pokemon'] ?? [],
        };
      }
      return {
        'name': name,
        'flavor_text': 'No details available in offline database.',
        'pokemon': [],
      };
    }

    final box = await _getAbilitiesBox();
    final data = box.get(key);

    if (data != null && data is Map) {
      return {
        'name': name,
        'flavor_text': data['flavor_text'] ?? data['effect'] ?? data['short_effect'] ?? 'No description available.',
        'pokemon': data['pokemon'] ?? [],
      };
    }

    return {
      'name': name,
      'flavor_text': 'No details available in offline database.',
      'pokemon': [],
    };
  }

  /// Fetch list of all items
  Future<List<Map<String, dynamic>>> fetchItemsList() async {
    await _ensureDbLoaded();
    return _itemsList;
  }

  /// Fetch item details (flavor text, effect description, sprite)
  Future<Map<String, dynamic>> fetchItemDetails(String name) async {
    await _ensureDbLoaded();
    final key = name.toLowerCase().trim().replaceAll(' ', '-');

    if (kIsWeb && _webItemsMap != null) {
      final data = _webItemsMap![key];
      if (data != null) {
        return _recursivelyCastMap(data as Map);
      }
      return {
        'name': name,
        'flavor_text': 'No details available in offline database.',
        'effect': 'No effect details available.',
        'sprite_url': '',
      };
    }

    final box = await _getItemsBox();
    final data = box.get(key);

    if (data != null) {
      return _recursivelyCastMap(data as Map);
    }

    return {
      'name': name,
      'flavor_text': 'No details available in offline database.',
      'effect': 'No effect details available.',
      'sprite_url': '',
    };
  }

  /// Fetch list of all moves
  Future<List<Map<String, dynamic>>> fetchMovesList() async {
    await _ensureDbLoaded();
    return _movesList;
  }

  /// Fetch list of all moves with full details included
  Future<List<Map<String, dynamic>>> fetchFullMovesList() async {
    await _ensureDbLoaded();

    final list = await fetchMovesList();

    if (kIsWeb && _webMovesMap != null) {
      final List<Map<String, dynamic>> result = [];
      for (var m in list) {
        final name = m['name'] as String? ?? '';
        final key = name.toLowerCase().trim().replaceAll(' ', '-');
        final detailsRaw = _webMovesMap![key];
        final details = detailsRaw != null ? _recursivelyCastMap(detailsRaw as Map) : null;
        result.add({
          'name': name,
          'url': m['url'] ?? '',
          'type': details?['type'] as String? ?? 'normal',
          'damage_class': details?['damage_class'] as String? ?? 'status',
          'power': details?['power'] as int?,
          'accuracy': details?['accuracy'] as int?,
          'pp': details?['pp'] as int?,
        });
      }
      return result;
    }

    final movesBox = await _getMovesBox();
    final List<Map<String, dynamic>> result = [];
    for (var m in list) {
      final name = m['name'] as String? ?? '';
      final key = name.toLowerCase().trim().replaceAll(' ', '-');
      final detailsRaw = movesBox.get(key);
      final details = detailsRaw != null ? _recursivelyCastMap(detailsRaw as Map) : null;
      result.add({
        'name': name,
        'url': m['url'] ?? '',
        'type': details?['type'] as String? ?? 'normal',
        'damage_class': details?['damage_class'] as String? ?? 'status',
        'power': details?['power'] as int?,
        'accuracy': details?['accuracy'] as int?,
        'pp': details?['pp'] as int?,
      });
    }
    return result;
  }

  /// Fetch move details (flavor text, type, power, accuracy, pp, damage_class, learned_by_pokemon)
  Future<Map<String, dynamic>> fetchMoveDetails(String name) async {
    await _ensureDbLoaded();
    final key = name.toLowerCase().trim().replaceAll(' ', '-');

    if (kIsWeb && _webMovesMap != null) {
      final data = _webMovesMap![key];
      if (data != null) {
        return _recursivelyCastMap(data as Map);
      }
      return {
        'name': name,
        'flavor_text': 'No details available in offline database.',
        'power': null,
        'accuracy': null,
        'pp': null,
        'type': 'normal',
        'damage_class': 'status',
        'pokemon': [],
      };
    }

    final box = await _getMovesBox();
    final data = box.get(key);

    if (data != null) {
      return _recursivelyCastMap(data as Map);
    }
    return {
      'name': name,
      'flavor_text': 'No details available in offline database.',
      'power': null,
      'accuracy': null,
      'pp': null,
      'type': 'normal',
      'damage_class': 'status',
      'pokemon': [],
    };
  }

  Map<String, dynamic>? getMoveDetailsSync(String name) {
    if (kIsWeb && _webMovesMap != null) {
      final data = _webMovesMap![name.toLowerCase().trim().replaceAll(' ', '-')];
      if (data == null) return null;
      return _recursivelyCastMap(data as Map);
    }
    if (_movesBox == null || !_movesBox!.isOpen) return null;
    final data = _movesBox!.get(name.toLowerCase().trim().replaceAll(' ', '-'));
    if (data == null) return null;
    return _recursivelyCastMap(data as Map);
  }

  Map<String, dynamic>? getAbilityDetailsSync(String name) {
    if (kIsWeb && _webAbilitiesMap != null) {
      final data = _webAbilitiesMap![name.toLowerCase().trim().replaceAll(' ', '-')];
      if (data == null) return null;
      return _recursivelyCastMap(data as Map);
    }
    if (_abilitiesBox == null || !_abilitiesBox!.isOpen) return null;
    final data = _abilitiesBox!.get(name.toLowerCase().trim().replaceAll(' ', '-'));
    if (data == null) return null;
    return _recursivelyCastMap(data as Map);
  }

  Map<String, dynamic>? getItemDetailsSync(String name) {
    if (kIsWeb && _webItemsMap != null) {
      final data = _webItemsMap![name.toLowerCase().trim().replaceAll(' ', '-')];
      if (data == null) return null;
      return _recursivelyCastMap(data as Map);
    }
    if (_itemsBox == null || !_itemsBox!.isOpen) return null;
    final data = _itemsBox!.get(name.toLowerCase().trim().replaceAll(' ', '-'));
    if (data == null) return null;
    return _recursivelyCastMap(data as Map);
  }

  static Future<bool> doesPokemonNaturallyLearnMove(dynamic idOrName, String moveName) async {
    try {
      final pk = await _instance.fetchPokemon(idOrName);
      final moveKey = moveName.toLowerCase().trim().replaceAll(' ', '-');
      return pk.moves.any((m) => m.toLowerCase().trim().replaceAll(' ', '-') == moveKey);
    } catch (_) {
      return false;
    }
  }

  static Future<bool> doesPokemonNaturallyHaveAbility(dynamic idOrName, String abilityName) async {
    try {
      final pk = await _instance.fetchPokemon(idOrName);
      final abilityKey = abilityName.toLowerCase().trim().replaceAll(' ', '-');
      return pk.abilities.any((a) => a.toLowerCase().trim().replaceAll(' ', '-') == abilityKey);
    } catch (_) {
      return false;
    }
  }
}
