import 'dart:convert';
import 'dart:io';

void main() async {
  final file = File('assets/data/pokedex.json');
  if (!await file.exists()) {
    print('pokedex.json does not exist');
    return;
  }
  
  final content = await file.readAsString();
  final data = jsonDecode(content) as Map;
  
  final pokemon = data['pokemon'] as Map?;
  final species = data['species'] as Map?;
  final evolutionChains = data['evolution_chains'] as Map?;
  
  print('Root keys: ${data.keys.toList()}');
  print('all_pokemon: ${data['all_pokemon'] != null ? (data['all_pokemon'] as Map).keys.toList() : 'null'}');
  if (data['all_pokemon'] != null && data['all_pokemon']['results'] != null) {
    print('all_pokemon results count: ${(data['all_pokemon']['results'] as List).length}');
  }
  print('Total pokemon key-value pairs: ${pokemon?.length}');
  print('Total species key-value pairs: ${species?.length}');
  print('Total evolution chains: ${evolutionChains?.length}');
  
  final allList = data['all_pokemon']?['results'] as List? ?? [];
  print('Total all_pokemon items: ${allList.length}');
  print('Total types_map items: ${(data['types_map'] as Map?)?.length}');
  print('Total abilities_list items: ${(data['abilities_list'] as List?)?.length}');
  print('Total moves_list items: ${(data['moves_list'] as List?)?.length}');
  print('Total items_list items: ${(data['items_list'] as List?)?.length}');
}
