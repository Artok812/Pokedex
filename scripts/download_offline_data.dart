import 'dart:convert';
import 'dart:io';
import 'dart:async';

const String baseUrl = 'https://pokeapi.co/api/v2';

Future<dynamic> fetch(HttpClient client, String url) async {
  try {
    final request = await client.getUrl(Uri.parse(url)).timeout(const Duration(seconds: 10));
    final response = await request.close().timeout(const Duration(seconds: 10));
    if (response.statusCode == 200) {
      final stringData = await response.transform(utf8.decoder).join();
      return jsonDecode(stringData);
    }
  } catch (e) {
    // Ignore and return null
  }
  return null;
}

Future<void> main() async {
  final client = HttpClient();
  // Allow multiple connections
  client.maxConnectionsPerHost = 40;

  print('Loading existing pokedex.json...');
  final file = File('assets/data/pokedex.json');
  if (!await file.exists()) {
    print('Error: assets/data/pokedex.json not found!');
    return;
  }
  final String content = await file.readAsString();
  final Map<String, dynamic> db = jsonDecode(content);

  // Initialize collections
  db['abilities_list'] ??= [];
  db['abilities'] ??= {};
  db['items_list'] ??= [];
  db['items_detail'] ??= {};
  db['moves_list'] ??= [];
  db['moves_detail'] ??= {};

  // 1. Fetch Pokemon moves for the 386 cached Pokemon
  print('Step 1: Fetching moves for cached Pokémon...');
  final pokemonKeys = (db['pokemon'] as Map).keys.toList();
  int pkmCount = 0;
  
  // We'll fetch Pokemon details in batches to get their moves list
  const pkmBatchSize = 30;
  for (var i = 0; i < pokemonKeys.length; i += pkmBatchSize) {
    final end = (i + pkmBatchSize < pokemonKeys.length) ? i + pkmBatchSize : pokemonKeys.length;
    final batchKeys = pokemonKeys.sublist(i, end);
    
    await Future.wait(batchKeys.map((key) async {
      final pkm = db['pokemon'][key];
      if (pkm != null && (pkm['moves'] == null || (pkm['moves'] as List).isEmpty)) {
        final id = pkm['id'];
        final details = await fetch(client, '$baseUrl/pokemon/$id');
        if (details != null && details['moves'] != null) {
          pkm['moves'] = details['moves'];
          pkmCount++;
        }
      }
    }));
    print('  Processed ${i + batchKeys.length}/${pokemonKeys.length} Pokémon... (Updated $pkmCount)');
  }

  // 2. Fetch all Abilities list and details
  print('\nStep 2: Fetching abilities list and details...');
  final abilitiesData = await fetch(client, '$baseUrl/ability?limit=400');
  if (abilitiesData != null) {
    final results = abilitiesData['results'] as List;
    db['abilities_list'] = results.map((x) => {'name': x['name'], 'url': x['url']}).toList();
    
    int abCount = 0;
    const abBatchSize = 30;
    for (var i = 0; i < results.length; i += abBatchSize) {
      final end = (i + abBatchSize < results.length) ? i + abBatchSize : results.length;
      final batch = results.sublist(i, end);
      
      await Future.wait(batch.map((x) async {
        final name = x['name'] as String;
        if (db['abilities'][name] == null || db['abilities'][name]['pokemon'] == null) {
          final details = await fetch(client, x['url'] as String);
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
            abCount++;
          }
        }
      }));
      print('  Processed ${i + batch.length}/${results.length} Abilities... (Updated $abCount)');
    }
  }

  // 3. Fetch all Items list and details
  print('\nStep 3: Fetching items list and details...');
  final itemsData = await fetch(client, '$baseUrl/item?limit=1000');
  if (itemsData != null) {
    final results = itemsData['results'] as List;
    db['items_list'] = results.map((x) => {'name': x['name'], 'url': x['url']}).toList();
    
    int itemCount = 0;
    const itemBatchSize = 30;
    for (var i = 0; i < results.length; i += itemBatchSize) {
      final end = (i + itemBatchSize < results.length) ? i + itemBatchSize : results.length;
      final batch = results.sublist(i, end);
      
      await Future.wait(batch.map((x) async {
        final name = x['name'] as String;
        if (db['items_detail'][name] == null) {
          final details = await fetch(client, x['url'] as String);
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
            itemCount++;
          }
        }
      }));
      print('  Processed ${i + batch.length}/${results.length} Items... (Updated $itemCount)');
    }
  }

  // 4. Fetch all Moves list and details
  print('\nStep 4: Fetching moves list and details...');
  final movesData = await fetch(client, '$baseUrl/move?limit=950');
  if (movesData != null) {
    final results = movesData['results'] as List;
    db['moves_list'] = results.map((x) => {'name': x['name'], 'url': x['url']}).toList();
    
    int moveCount = 0;
    const moveBatchSize = 30;
    for (var i = 0; i < results.length; i += moveBatchSize) {
      final end = (i + moveBatchSize < results.length) ? i + moveBatchSize : results.length;
      final batch = results.sublist(i, end);
      
      await Future.wait(batch.map((x) async {
        final name = x['name'] as String;
        if (db['moves_detail'][name] == null) {
          final details = await fetch(client, x['url'] as String);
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
            moveCount++;
          }
        }
      }));
      print('  Processed ${i + batch.length}/${results.length} Moves... (Updated $moveCount)');
    }
  }

  print('\nStep 5: Writing updated database to assets/data/pokedex.json...');
  await file.writeAsString(jsonEncode(db));
  client.close();
  print('Done! Rebuilt offline database successfully.');
}
