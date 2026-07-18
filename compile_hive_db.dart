import 'dart:convert';
import 'dart:io';
import 'package:hive/hive.dart';

// Copy recursively cast map from PokeApiService to ensure clean json formats
dynamic _recursivelyCastMap(dynamic value) {
  if (value is Map) {
    return value.map((k, v) => MapEntry(k.toString(), _recursivelyCastMap(v)));
  } else if (value is List) {
    return value.map((v) => _recursivelyCastMap(v)).toList();
  }
  return value;
}

void main() async {
  print('--- Pre-Compiling Pokedex Hive Database ---');
  
  final sourceJsonFile = File('assets/data/pokedex.json');
  if (!await sourceJsonFile.exists()) {
    print('Error: assets/data/pokedex.json does not exist. Run fetch_pokedex.dart first!');
    exit(1);
  }

  print('Reading pokedex.json (180MB+)...');
  final jsonString = await sourceJsonFile.readAsString();
  print('Parsing JSON...');
  final db = jsonDecode(jsonString) as Map<String, dynamic>;
  print('JSON parsing complete!');

  final targetDir = Directory('assets/hive');
  if (await targetDir.exists()) {
    print('Cleaning target directory assets/hive...');
    await targetDir.delete(recursive: true);
  }
  await targetDir.create(recursive: true);

  print('Initializing Hive at assets/hive...');
  Hive.init(targetDir.path);

  print('Opening boxes...');
  final pokemonBox = await Hive.openBox('pokedex_pokemon');
  final speciesBox = await Hive.openBox('pokedex_species');
  final evolutionBox = await Hive.openBox('pokedex_evolution_chains');
  final abilitiesBox = await Hive.openBox('pokedex_abilities');
  final movesBox = await Hive.openBox('pokedex_moves_detail');
  final itemsBox = await Hive.openBox('pokedex_items_detail');
  final metadataBox = await Hive.openBox('pokedex_metadata');

  // --- POPULATING METADATA BOX ---
  print('Populating pokedex_metadata...');
  final allPokemon = db['all_pokemon'];
  final typesMap = (db['types_map'] as Map?)?.map((k, v) => MapEntry(k.toString().toLowerCase(), List<String>.from(v as List))) ?? {};
  final abilitiesList = List<Map<String, dynamic>>.from(db['abilities_list'] ?? []);
  final itemsList = List<Map<String, dynamic>>.from(db['items_list'] ?? []);
  final movesList = List<Map<String, dynamic>>.from(db['moves_list'] ?? []);

  await metadataBox.put('all_pokemon', allPokemon);
  await metadataBox.put('types_map', typesMap);
  await metadataBox.put('abilities_list', abilitiesList);
  await metadataBox.put('items_list', itemsList);
  await metadataBox.put('moves_list', movesList);

  // Pre-calculate varietyToSpeciesIdMap
  print('Pre-calculating varietyToSpeciesIdMap...');
  final Map<int, int> varietyToSpeciesIdMap = {};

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
                varietyToSpeciesIdMap[varietyId] = speciesId;
              }
            }
          }
        }
      }
    });
  }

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
              varietyToSpeciesIdMap[id] = speciesId;
            }
          }
        }
      }
    });
  }

  await metadataBox.put(
    'variety_to_species_id_map',
    varietyToSpeciesIdMap.map((k, v) => MapEntry(k.toString(), v)),
  );

  // Pre-calculate statsMap
  print('Pre-calculating statsMap...');
  final Map<String, Map<String, int>> statsMap = {};
  if (pokemonMap != null) {
    pokemonMap.forEach((key, val) {
      if (val is Map && val['stats'] != null) {
        final stats = <String, int>{};
        for (var s in val['stats']) {
          if (s is Map && s['base_stat'] != null && s['stat']?['name'] != null) {
            stats[s['stat']['name'].toString()] = s['base_stat'] as int;
          }
        }
        statsMap[val['id'].toString()] = stats;
        statsMap[val['name'].toString().toLowerCase()] = stats;
      }
    });
  }
  await metadataBox.put('stats_map', statsMap);

  // --- POPULATING REMAINING BOXES ---
  print('Populating pokedex_pokemon_detail...');
  final pokemonEntries = <String, dynamic>{};
  if (pokemonMap != null) {
    pokemonMap.forEach((k, v) {
      pokemonEntries[k.toString().toLowerCase()] = _recursivelyCastMap(v);
    });
  }
  await pokemonBox.putAll(pokemonEntries);

  print('Populating pokedex_species_detail...');
  final speciesEntries = <String, dynamic>{};
  if (speciesMap != null) {
    speciesMap.forEach((k, v) {
      speciesEntries[k.toString().toLowerCase()] = _recursivelyCastMap(v);
    });
  }
  await speciesBox.putAll(speciesEntries);

  print('Populating pokedex_evolution_chain_detail...');
  final evolutionMap = db['evolution_chains'] as Map? ?? {};
  final evolutionEntries = <String, dynamic>{};
  evolutionMap.forEach((k, v) {
    evolutionEntries[k.toString().toLowerCase()] = _recursivelyCastMap(v);
  });
  await evolutionBox.putAll(evolutionEntries);

  print('Populating pokedex_abilities_detail...');
  final abilitiesMap = db['abilities'] as Map? ?? {};
  final abilitiesEntries = <String, dynamic>{};
  abilitiesMap.forEach((k, v) {
    abilitiesEntries[k.toString().toLowerCase()] = _recursivelyCastMap(v);
  });
  await abilitiesBox.putAll(abilitiesEntries);

  print('Populating pokedex_moves_detail...');
  final movesMap = db['moves_detail'] as Map? ?? {};
  final movesEntries = <String, dynamic>{};
  movesMap.forEach((k, v) {
    movesEntries[k.toString().toLowerCase()] = _recursivelyCastMap(v);
  });
  await movesBox.putAll(movesEntries);

  print('Populating pokedex_items_detail...');
  final itemsMap = db['items_detail'] as Map? ?? {};
  final itemsEntries = <String, dynamic>{};
  itemsMap.forEach((k, v) {
    itemsEntries[k.toString().toLowerCase()] = _recursivelyCastMap(v);
  });
  await itemsBox.putAll(itemsEntries);

  // Mark as imported inside pre-compiled database
  await metadataBox.put('db_imported', true);

  print('Closing boxes...');
  await pokemonBox.close();
  await speciesBox.close();
  await evolutionBox.close();
  await abilitiesBox.close();
  await movesBox.close();
  await itemsBox.close();
  await metadataBox.close();

  print('Pre-compilation finished successfully! Binary databases are located in assets/hive/');
}
