import 'pokemon.dart';

class EvolutionNode {
  final PokemonListItem pokemon;
  final List<EvolutionNode> evolvesTo;
  final List<dynamic> evolutionDetails;

  EvolutionNode({
    required this.pokemon,
    required this.evolvesTo,
    required this.evolutionDetails,
  });

  factory EvolutionNode.fromJson(Map<String, dynamic> json) {
    final species = json['species'] as Map<String, dynamic>;
    final pokemon = PokemonListItem.fromJson(species);
    
    final evolvesToList = json['evolves_to'] as List? ?? [];
    final evolvesTo = evolvesToList
        .map((e) => EvolutionNode.fromJson(e as Map<String, dynamic>))
        .toList();
        
    final details = json['evolution_details'] as List? ?? [];
        
    return EvolutionNode(
      pokemon: pokemon,
      evolvesTo: evolvesTo,
      evolutionDetails: details,
    );
  }
}

class EvolutionChain {
  final int id;
  final EvolutionNode root;

  EvolutionChain({
    required this.id,
    required this.root,
  });

  factory EvolutionChain.fromJson(Map<String, dynamic> json) {
    return EvolutionChain(
      id: json['id'] as int,
      root: EvolutionNode.fromJson(json['chain'] as Map<String, dynamic>),
    );
  }
}
