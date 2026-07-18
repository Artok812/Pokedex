import 'dart:convert';
import 'dart:io';

void main() async {
  print('Loading huge JSON...');
  final file = File('assets/data/pokedex.json');
  final String content = await file.readAsString();
  final Map<String, dynamic> db = jsonDecode(content);

  print('Slimming down...');
  
  final slimDb = <String, dynamic>{
    'pokemon': {},
    'species': {},
    'evolution_chains': {},
    'abilities': db['abilities'],
    'types_map': db['types_map'],
    'abilities_list': db['abilities_list'] ?? [],
    'items_list': db['items_list'] ?? [],
    'items_detail': db['items_detail'] ?? {},
    'moves_list': db['moves_list'] ?? [],
    'moves_detail': db['moves_detail'] ?? {},
    'all_pokemon': {
      'results': (db['all_pokemon']['results'] as List).map((p) => {
        'name': p['name'],
        'url': p['url']
      }).toList()
    }
  };

  // Slim pokemon
  for (var entry in (db['pokemon'] as Map).entries) {
    var p = entry.value;
    
    var typesList = [];
    for (var t in p['types']) {
      typesList.add({'type': {'name': t['type']['name']}});
    }
    
    var statsList = [];
    for (var s in p['stats']) {
      statsList.add({
        'base_stat': s['base_stat'],
        'stat': {'name': s['stat']['name']}
      });
    }
    
    var abilitiesList = [];
    for (var a in p['abilities']) {
      abilitiesList.add({
        'ability': {'name': a['ability']['name']}
      });
    }
    
    slimDb['pokemon'][entry.key] = {
      'id': p['id'],
      'name': p['name'],
      'height': p['height'],
      'weight': p['weight'],
      'types': typesList,
      'stats': statsList,
      'abilities': abilitiesList,
      'species': {'url': p['species']['url']},
      'sprites': {
        'front_default': p['sprites']['front_default'],
        'other': {
          'official-artwork': {
            'front_default': p['sprites']['other']['official-artwork']['front_default'],
            'front_shiny': p['sprites']['other']['official-artwork']['front_shiny']
          },
          'home': {
            'front_default': p['sprites']['other']['home']['front_default'],
            'front_shiny': p['sprites']['other']['home']['front_shiny']
          }
        }
      }
    };
  }

  // Slim species
  for (var entry in (db['species'] as Map).entries) {
    var s = entry.value;
    
    var eggGroups = [];
    for (var e in s['egg_groups']) {
      eggGroups.add({'name': e['name']});
    }
    
    var varietiesList = [];
    for (var v in s['varieties']) {
      varietiesList.add({
        'is_default': v['is_default'],
        'pokemon': {
          'name': v['pokemon']['name'],
          'url': v['pokemon']['url']
        }
      });
    }
    
    // Find english flavor text
    var flavorTextEntries = [];
    for (var f in s['flavor_text_entries']) {
      if (f['language']['name'] == 'en') {
        flavorTextEntries.add({
          'flavor_text': f['flavor_text'],
          'language': {'name': 'en'}
        });
        break; // just keep the first english one
      }
    }
    
    slimDb['species'][entry.key] = {
      'id': s['id'],
      'name': s['name'],
      'gender_rate': s['gender_rate'],
      'egg_groups': eggGroups,
      'varieties': varietiesList,
      'evolution_chain': s['evolution_chain'],
      'flavor_text_entries': flavorTextEntries
    };
  }

  // Slim evolution chains
  Map<String, dynamic> slimChain(Map<String, dynamic> chain) {
    return {
      'species': {
        'name': chain['species']['name'],
        'url': chain['species']['url']
      },
      'evolution_details': chain['evolution_details'] ?? [],
      'evolves_to': (chain['evolves_to'] as List).map((c) => slimChain(c)).toList()
    };
  }

  for (var entry in (db['evolution_chains'] as Map).entries) {
    var c = entry.value;
    slimDb['evolution_chains'][entry.key] = {
      'id': c['id'],
      'chain': slimChain(c['chain'])
    };
  }

  print('Writing slim JSON...');
  await file.writeAsString(jsonEncode(slimDb));
  print('Done!');
}
