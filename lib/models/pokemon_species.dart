import 'pokemon.dart';

class PokemonSpecies {
  final int id;
  final String name;
  final String flavorText;
  final String color;
  final String generation;
  final String genus;
  final String? evolutionChainUrl;
  final List<PokemonListItem> varieties;
  final List<String> eggGroups;
  final int genderRate;

  PokemonSpecies({
    required this.id,
    required this.name,
    required this.flavorText,
    required this.color,
    required this.generation,
    required this.genus,
    required this.evolutionChainUrl,
    required this.varieties,
    required this.eggGroups,
    required this.genderRate,
  });

  factory PokemonSpecies.fromJson(Map<String, dynamic> json) {
    // Get English flavor text (from the latest game available)
    String flavorText = '';
    final flavorTextEntries = json['flavor_text_entries'] as List? ?? [];
    for (final entry in flavorTextEntries.reversed) {
      if (entry['language']['name'] == 'en') {
        flavorText = (entry['flavor_text'] as String)
            .replaceAll('\n', ' ')
            .replaceAll('\f', ' ')
            .replaceAll('\r', ' ');
        break;
      }
    }

    // Get English genus
    String genus = '';
    final genera = json['genera'] as List? ?? [];
    for (final g in genera) {
      if (g['language']['name'] == 'en') {
        genus = g['genus'] as String;
        break;
      }
    }

    // Color
    final color = json['color']?['name'] as String? ?? 'gray';

    // Generation
    final generation = json['generation']?['name'] as String? ?? 'unknown';

    // Evolution Chain URL
    final evolutionChainUrl = json['evolution_chain']?['url'] as String?;

    // Varieties
    final varietiesJson = json['varieties'] as List? ?? [];
    final varieties = varietiesJson
        .map((v) => PokemonListItem.fromJson(v['pokemon'] as Map<String, dynamic>))
        .where((v) => !v.name.contains('-gmax') && !v.name.contains('-gigantamax'))
        .toList();

    // Egg Groups
    final eggGroupsJson = json['egg_groups'] as List? ?? [];
    final eggGroups = eggGroupsJson.map((e) => e['name'] as String).toList();

    // Gender Rate
    final genderRate = json['gender_rate'] as int? ?? -1;

    return PokemonSpecies(
      id: json['id'] as int,
      name: json['name'] as String,
      flavorText: flavorText,
      color: color,
      generation: generation,
      genus: genus,
      evolutionChainUrl: evolutionChainUrl,
      varieties: varieties,
      eggGroups: eggGroups,
      genderRate: genderRate,
    );
  }
}
