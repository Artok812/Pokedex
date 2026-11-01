import 'dart:convert';
import 'dart:io';
import 'dart:async';

const String baseUrl = 'https://pokeapi.co/api/v2';

Future<dynamic> fetchJson(HttpClient client, String url) async {
  try {
    final request = await client.getUrl(Uri.parse(url)).timeout(const Duration(seconds: 15));
    final response = await request.close().timeout(const Duration(seconds: 15));
    if (response.statusCode == 200) {
      final stringData = await response.transform(utf8.decoder).join();
      return jsonDecode(stringData);
    }
  } catch (e) {
    // Ignore timeout / network hiccup
  }
  return null;
}


Future<void> main() async {
  print('=============================================');
  print('   PokeAPI Database Updater & Re-Fetcher');
  print('=============================================');

  final client = HttpClient()..maxConnectionsPerHost = 30;

  final dataFile = File('assets/data/pokedex.json');
  if (!await dataFile.exists()) {
    print('Error: assets/data/pokedex.json not found!');
    exit(1);
  }

  print('\n[1/7] Reading existing database...');
  final content = await dataFile.readAsString();
  final Map<String, dynamic> db = jsonDecode(content);

  db['pokemon'] ??= {};
  db['species'] ??= {};
  db['evolution_chains'] ??= {};
  db['abilities'] ??= {};
  db['types_map'] ??= {};
  db['abilities_list'] ??= [];
  db['items_list'] ??= [];
  db['items_detail'] ??= {};
  db['moves_list'] ??= [];
  db['moves_detail'] ??= {};

  // 1. Fetch latest Pokemon list
  print('\n[2/7] Fetching latest Pokémon list from PokeAPI...');
  final allPokemonData = await fetchJson(client, '$baseUrl/pokemon?limit=2000');
  if (allPokemonData != null) {
    db['all_pokemon'] = allPokemonData;
    final results = allPokemonData['results'] as List? ?? [];
    print('  Found ${results.length} total Pokémon varieties.');
  }

  // 2. Fetch latest Types map
  print('\n[3/7] Refetching all 18 Pokémon types and mapping Pokémon...');
  final typeFutures = <Future>[];
  for (int i = 1; i <= 18; i++) {
    typeFutures.add(fetchJson(client, '$baseUrl/type/$i').then((data) {
      if (data != null) {
        final tName = data['name'] as String;
        final pList = data['pokemon'] as List? ?? [];
        for (var p in pList) {
          final pName = p['pokemon']['name'] as String;
          final pUrl = p['pokemon']['url'] as String;
          final segs = pUrl.split('/').where((s) => s.isNotEmpty).toList();
          final idStr = segs.last;

          if (db['types_map'][pName] == null) {
            db['types_map'][pName] = <String>[];
          }
          if (!(db['types_map'][pName] as List).contains(tName)) {
            (db['types_map'][pName] as List).add(tName);
          }

          if (db['types_map'][idStr] == null) {
            db['types_map'][idStr] = <String>[];
          }
          if (!(db['types_map'][idStr] as List).contains(tName)) {
            (db['types_map'][idStr] as List).add(tName);
          }
        }
      }
    }));
  }
  await Future.wait(typeFutures);
  print('  Types mapped for ${(db['types_map'] as Map).length} entries.');

  // 3. Fetch latest Abilities list
  print('\n[4/7] Refetching abilities list and details...');
  final abilitiesData = await fetchJson(client, '$baseUrl/ability?limit=500');
  if (abilitiesData != null) {
    final results = abilitiesData['results'] as List? ?? [];
    db['abilities_list'] = results.map((x) => {'name': x['name'], 'url': x['url']}).toList();
    print('  Found ${results.length} abilities.');

    int abUpdated = 0;
    const abBatchSize = 25;
    for (var i = 0; i < results.length; i += abBatchSize) {
      final end = (i + abBatchSize < results.length) ? i + abBatchSize : results.length;
      final batch = results.sublist(i, end);

      await Future.wait(batch.map((x) async {
        final name = x['name'] as String;
        if (db['abilities'][name] == null || db['abilities'][name]['flavor_text'] == null) {
          final details = await fetchJson(client, x['url'] as String);
          if (details != null) {
            String flavorText = 'No description available.';
            final entries = details['flavor_text_entries'] as List? ?? [];
            for (var entry in entries) {
              if (entry['language']?['name'] == 'en') {
                flavorText = entry['flavor_text']
                    .replaceAll('\n', ' ')
                    .replaceAll('\f', ' ')
                    .replaceAll('\r', ' ');
                break;
              }
            }
            final pokemonList = (details['pokemon'] as List? ?? [])
                .map((p) => {
                      'name': p['pokemon']['name'],
                      'url': p['pokemon']['url'],
                      'is_hidden': p['is_hidden'],
                    })
                .toList();

            db['abilities'][name] = {
              'name': details['name'],
              'flavor_text': flavorText,
              'pokemon': pokemonList,
            };
            abUpdated++;
          }
        }
      }));
    }
    print('  Updated $abUpdated abilities.');
  }

  // 4. Fetch latest Moves list
  print('\n[5/7] Refetching moves list and details...');
  final movesData = await fetchJson(client, '$baseUrl/move?limit=1100');
  if (movesData != null) {
    final results = movesData['results'] as List? ?? [];
    db['moves_list'] = results.map((x) => {'name': x['name'], 'url': x['url']}).toList();
    print('  Found ${results.length} moves.');

    int moveUpdated = 0;
    const moveBatchSize = 25;
    for (var i = 0; i < results.length; i += moveBatchSize) {
      final end = (i + moveBatchSize < results.length) ? i + moveBatchSize : results.length;
      final batch = results.sublist(i, end);

      await Future.wait(batch.map((x) async {
        final name = x['name'] as String;
        if (db['moves_detail'][name] == null) {
          final details = await fetchJson(client, x['url'] as String);
          if (details != null) {
            String flavorText = 'No description available.';
            final entries = details['flavor_text_entries'] as List? ?? [];
            for (var entry in entries) {
              if (entry['language']?['name'] == 'en') {
                flavorText = entry['flavor_text']
                    .replaceAll('\n', ' ')
                    .replaceAll('\f', ' ')
                    .replaceAll('\r', ' ');
                break;
              }
            }
            final typeName = details['type']?['name'] as String? ?? 'normal';
            final damageClass = details['damage_class']?['name'] as String? ?? 'status';
            final pokemonList = (details['learned_by_pokemon'] as List? ?? [])
                .map((p) => {
                      'name': p['name'],
                      'url': p['url'],
                    })
                .toList();

            db['moves_detail'][name] = {
              'name': details['name'],
              'flavor_text': flavorText,
              'power': details['power'],
              'accuracy': details['accuracy'],
              'pp': details['pp'],
              'type': typeName,
              'damage_class': damageClass,
              'pokemon': pokemonList,
            };
            moveUpdated++;
          }
        }
      }));
    }
    print('  Updated $moveUpdated moves.');
  }

  // 5. Fetch latest Items list
  print('\n[6/7] Refetching items list and details...');
  final itemsData = await fetchJson(client, '$baseUrl/item?limit=2500');
  if (itemsData != null) {
    final results = itemsData['results'] as List? ?? [];
    db['items_list'] = results.map((x) => {'name': x['name'], 'url': x['url']}).toList();
    print('  Found ${results.length} items.');

    int itemUpdated = 0;
    const itemBatchSize = 25;
    for (var i = 0; i < results.length; i += itemBatchSize) {
      final end = (i + itemBatchSize < results.length) ? i + itemBatchSize : results.length;
      final batch = results.sublist(i, end);

      await Future.wait(batch.map((x) async {
        final name = x['name'] as String;
        if (db['items_detail'][name] == null) {
          final details = await fetchJson(client, x['url'] as String);
          if (details != null) {
            String flavorText = 'No description available.';
            final entries = details['flavor_text_entries'] as List? ?? [];
            for (var entry in entries) {
              if (entry['language']?['name'] == 'en') {
                flavorText = entry['text']
                    .replaceAll('\n', ' ')
                    .replaceAll('\f', ' ')
                    .replaceAll('\r', ' ');
                break;
              }
            }
            String effectText = 'No effect details available.';
            final effects = details['effect_entries'] as List? ?? [];
            for (var entry in effects) {
              if (entry['language']?['name'] == 'en') {
                effectText = entry['effect']
                    .replaceAll('\n', ' ')
                    .replaceAll('\f', ' ')
                    .replaceAll('\r', ' ');
                break;
              }
            }
            final spriteUrl = details['sprites']?['default'] as String? ?? '';

            db['items_detail'][name] = {
              'name': details['name'],
              'flavor_text': flavorText,
              'effect': effectText,
              'sprite_url': spriteUrl,
            };
            itemUpdated++;
          }
        }
      }));
    }
    print('  Updated $itemUpdated items.');
  }

  // 6. Check for any missing Pokemon or Species
  print('\n[7/7] Checking for any missing Pokémon or Species...');
  final allList = db['all_pokemon']?['results'] as List? ?? [];
  final List<dynamic> missingPokemon = [];
  for (var p in allList) {
    final name = p['name'] as String;
    final url = p['url'] as String;
    final segs = url.split('/').where((s) => s.isNotEmpty).toList();
    final id = segs.last;
    if (db['pokemon'][name] == null && db['pokemon'][id] == null) {
      missingPokemon.add(p);
    }
  }

  if (missingPokemon.isNotEmpty) {
    print('  Fetching ${missingPokemon.length} missing Pokémon details...');
    for (var i = 0; i < missingPokemon.length; i += 20) {
      final end = (i + 20 < missingPokemon.length) ? i + 20 : missingPokemon.length;
      final batch = missingPokemon.sublist(i, end);
      await Future.wait(batch.map((p) async {
        final url = p['url'] as String;
        final name = p['name'] as String;
        final segs = url.split('/').where((s) => s.isNotEmpty).toList();
        final id = segs.last;
        final pk = await fetchJson(client, url);
        if (pk != null) {
          db['pokemon'][name] = pk;
          db['pokemon'][id] = pk;
        }
      }));
    }
    print('  Missing Pokémon fetched.');
  } else {
    print('  All ${allList.length} Pokémon details are already present!');
  }

  client.close();

  print('\nSaving updated data to assets/data/pokedex.json...');
  await dataFile.writeAsString(jsonEncode(db));
  print('assets/data/pokedex.json successfully updated!');

  print('\nRe-compiling Hive binary database in assets/hive/ ...');
  final result = await Process.run('dart', ['run', 'compile_hive_db.dart']);
  stdout.write(result.stdout);
  if (result.stderr.toString().isNotEmpty) {
    stderr.write(result.stderr);
  }

  print('\nDatabase update and compilation complete!');
}
