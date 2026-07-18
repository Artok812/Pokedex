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
  
  print('Total pokemon key-value pairs: ${pokemon?.length}');
  print('Total species key-value pairs: ${species?.length}');
  print('Total evolution chains: ${evolutionChains?.length}');
  
  if (pokemon != null) {
    // Print a few keys
    final keys = pokemon.keys.take(20).toList();
    print('Sample pokemon keys: $keys');
    
    // Check if gen 4 pokemon (like turtwig id 387) is present
    print('Is turtwig (387) present in pokemon? ${pokemon.containsKey("387") || pokemon.containsKey("turtwig")}');
    print('Is piplup (393) present in pokemon? ${pokemon.containsKey("393") || pokemon.containsKey("piplup")}');
  }
}
