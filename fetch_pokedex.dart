import 'dart:convert';
import 'dart:io';

const String baseUrl = 'https://pokeapi.co/api/v2';

Future<dynamic> fetch(String url) async {
  final request = await HttpClient().getUrl(Uri.parse(url));
  final response = await request.close();
  if (response.statusCode == 200) {
    final stringData = await response.transform(utf8.decoder).join();
    return jsonDecode(stringData);
  }
  print('Error fetching $url');
  return null;
}

void main() async {
  print('Starting data fetch...');
  final dir = Directory('assets/data');
  if (!await dir.exists()) {
    await dir.create(recursive: true);
  }

  final Map<String, dynamic> db = {
    'pokemon': {},
    'species': {},
    'evolution_chains': {},
    'abilities': {},
    'types_map': {},
    'all_pokemon': null,
  };

  print('Fetching types...');
  final typeFutures = <Future>[];
  for (int i = 1; i <= 18; i++) {
    typeFutures.add(fetch('$baseUrl/type/$i').then((data) {
      if (data != null) {
        final tName = data['name'];
        for (var p in data['pokemon']) {
          final pName = p['pokemon']['name'];
          if (db['types_map'][pName] == null) {
            db['types_map'][pName] = <String>[];
          }
          (db['types_map'][pName] as List).add(tName);
        }
      }
    }));
  }
  await Future.wait(typeFutures);

  // Download up to Gen 3 for the demo to keep it lightweight but usable (386 pokemon)
  const int maxPokemon = 386;
  print('Fetching details for first $maxPokemon Pokemon...');

  final pokemonFutures = <Future>[];
  final speciesFutures = <Future>[];

  // We batch them to avoid running out of sockets or getting rate limited
  for (int i = 1; i <= maxPokemon; i++) {
    pokemonFutures.add(fetch('$baseUrl/pokemon/$i'));
    speciesFutures.add(fetch('$baseUrl/pokemon-species/$i'));
  }

  print('Running pokemon tasks...');
  final pokemons = await Future.wait(pokemonFutures);
  print('Running species tasks...');
  final species = await Future.wait(speciesFutures);

  final chainUrls = <String>{};

  for (var p in pokemons) {
    if (p != null) {
      db['pokemon'][p['id'].toString()] = p;
      db['pokemon'][p['name']] = p;
      for (var a in p['abilities']) {
        db['abilities'][a['ability']['name']] = null;
      }
    }
  }

  for (var s in species) {
    if (s != null) {
      db['species'][s['id'].toString()] = s;
      if (s['evolution_chain'] != null) {
        chainUrls.add(s['evolution_chain']['url']);
      }
    }
  }

  print('Fetching ${chainUrls.length} evolution chains...');
  final chainFutures = <Future>[];
  for (var url in chainUrls) {
    chainFutures.add(fetch(url).then((c) {
      if (c != null) {
        db['evolution_chains'][c['id'].toString()] = c;
      }
    }));
  }
  await Future.wait(chainFutures);

  print('Fetching ${db['abilities'].length} abilities...');
  final abilityFutures = <Future>[];
  for (var a in db['abilities'].keys) {
    abilityFutures.add(fetch('$baseUrl/ability/$a').then((data) {
      if (data != null) {
        String flavorText = 'No description available.';
        final entries = data['flavor_text_entries'] as List? ?? [];
        for (var entry in entries) {
          if (entry['language']['name'] == 'en') {
            flavorText = entry['flavor_text']
                .replaceAll('\n', ' ')
                .replaceAll('\f', ' ')
                .replaceAll('\r', ' ');
            break;
          }
        }
        db['abilities'][a] = {'flavor_text': flavorText};
      }
    }));
  }
  await Future.wait(abilityFutures);

  print('Fetching all pokemon list...');
  final allP = await fetch('$baseUrl/pokemon?limit=1025&offset=0');
  if (allP != null) {
    db['all_pokemon'] = allP;
  }

  print('Saving to pokedex.json...');
  final file = File('assets/data/pokedex.json');
  await file.writeAsString(jsonEncode(db));

  print('Done!');
}
