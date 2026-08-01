import '../services/poke_api_service.dart';

class Pokemon {
  final int id;
  final int speciesId;
  final String name;
  final List<String> types;
  final Map<String, int> stats;
  final String spriteUrl;
  final String artworkUrl;
  final String? shinyArtworkUrl;
  final String homeArtworkUrl;
  final List<String> abilities;
  final List<String> moves;
  final int height;
  final int weight;

  // Custom Pokemon fields
  final bool isCustom;
  final String? customRelationType;
  final String? customRelationTarget;
  final String? customRelationMethod;
  final String? customVariantOf;
  final String? customEvolvesFrom;
  final String? customEvolvesFromMethod;
  final String? customEvolvesTo;
  final String? customEvolvesToMethod;
  final String? customDescription;
  final int genderRate;
  final List<String> customImages;

  Pokemon({
    required this.id,
    required this.speciesId,
    required this.name,
    required this.types,
    required this.stats,
    required this.spriteUrl,
    required this.artworkUrl,
    required this.shinyArtworkUrl,
    required this.homeArtworkUrl,
    required this.abilities,
    required this.moves,
    required this.height,
    required this.weight,
    this.isCustom = false,
    this.customRelationType,
    this.customRelationTarget,
    this.customRelationMethod,
    this.customVariantOf,
    this.customEvolvesFrom,
    this.customEvolvesFromMethod,
    this.customEvolvesTo,
    this.customEvolvesToMethod,
    this.customDescription,
    this.genderRate = -1,
    this.customImages = const [],
  });

  factory Pokemon.fromJson(Map<String, dynamic> json) {
    final types = (json['types'] as List? ?? [])
        .map((t) => (t['type']?['name']?.toString() ?? '').toLowerCase())
        .where((t) => t.isNotEmpty)
        .toList();

    final statsMap = <String, int>{};
    final statsList = json['stats'] as List? ?? [];
    for (final s in statsList) {
      final statName = s['stat']?['name'] as String?;
      final baseStat = s['base_stat'] as int?;
      if (statName != null && baseStat != null) {
        statsMap[statName] = baseStat;
      }
    }

    final abilities = (json['abilities'] as List? ?? [])
        .map((a) => a['ability']?['name']?.toString() ?? '')
        .where((a) => a.isNotEmpty)
        .toList();

    final moves = (json['moves'] as List? ?? [])
        .map((m) => m['move']?['name']?.toString() ?? '')
        .where((m) => m.isNotEmpty)
        .toList();

    final id = json['id'] as int;
    final sprites = json['sprites'] as Map<String, dynamic>? ?? {};
    final spriteUrl = sprites['front_default'] as String? ?? '';
    final otherSprites = sprites['other'] as Map<String, dynamic>? ?? {};
    
    // Artwork
    final officialArtwork = otherSprites['official-artwork'] as Map<String, dynamic>? ?? {};
    final artworkUrl = officialArtwork['front_default'] as String? ?? '';
    final shinyArtworkUrl = officialArtwork['front_shiny'] as String?;
    
    // Home Artwork
    final home = otherSprites['home'] as Map<String, dynamic>? ?? {};
    final homeArtworkUrl = home['front_default'] as String? ?? '';

    // Species ID
    final speciesUrl = json['species']?['url'] as String? ?? '';
    int speciesId = json['speciesId'] as int? ?? id;
    if (speciesUrl.isNotEmpty) {
      final segments = speciesUrl.split('/').where((s) => s.isNotEmpty).toList();
      if (segments.isNotEmpty) {
        speciesId = int.tryParse(segments.last) ?? speciesId;
      }
    }

    return Pokemon(
      id: id,
      speciesId: speciesId,
      name: json['name'] as String,
      types: types,
      stats: statsMap,
      spriteUrl: spriteUrl,
      artworkUrl: artworkUrl,
      shinyArtworkUrl: shinyArtworkUrl,
      homeArtworkUrl: homeArtworkUrl,
      abilities: abilities,
      moves: moves,
      height: json['height'] as int,
      weight: json['weight'] as int,
      isCustom: json['isCustom'] as bool? ?? false,
      customRelationType: json['customRelationType'] as String?,
      customRelationTarget: json['customRelationTarget'] as String?,
      customRelationMethod: json['customRelationMethod'] as String?,
      customVariantOf: json['customVariantOf'] as String?,
      customEvolvesFrom: json['customEvolvesFrom'] as String?,
      customEvolvesFromMethod: json['customEvolvesFromMethod'] as String?,
      customEvolvesTo: json['customEvolvesTo'] as String?,
      customEvolvesToMethod: json['customEvolvesToMethod'] as String?,
      customDescription: json['customDescription'] as String?,
      genderRate: json['genderRate'] as int? ?? -1,
      customImages: (json['customImages'] as List?)?.map((e) => e as String).toList() ?? const [],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'speciesId': speciesId,
      'name': name,
      'species': {
        'name': name,
        'url': 'https://pokeapi.co/api/v2/pokemon-species/$speciesId/',
      },
      'types': types.map((t) => {'type': {'name': t}}).toList(),
      'stats': stats.entries.map((e) => {'stat': {'name': e.key}, 'base_stat': e.value}).toList(),
      'abilities': abilities.map((a) => {'ability': {'name': a}}).toList(),
      'sprites': {
        'front_default': spriteUrl,
        'other': {
          'official-artwork': {
            'front_default': artworkUrl,
            'front_shiny': shinyArtworkUrl,
          },
          'home': {
            'front_default': homeArtworkUrl,
          }
        }
      },
      'height': height,
      'weight': weight,
      'moves': moves.map((m) => {'move': {'name': m}}).toList(),
      'isCustom': isCustom,
      'customRelationType': customRelationType,
      'customRelationTarget': customRelationTarget,
      'customRelationMethod': customRelationMethod,
      'customVariantOf': customVariantOf,
      'customEvolvesFrom': customEvolvesFrom,
      'customEvolvesFromMethod': customEvolvesFromMethod,
      'customEvolvesTo': customEvolvesTo,
      'customEvolvesToMethod': customEvolvesToMethod,
      'customDescription': customDescription,
      'genderRate': genderRate,
      'customImages': customImages,
    };
  }

  String? get effectiveVariantOf {
    if (customVariantOf != null && customVariantOf!.trim().isNotEmpty) {
      return customVariantOf;
    }
    if (customRelationType == 'variant') {
      return customRelationTarget;
    }
    return null;
  }

  String? get effectiveEvolvesFrom {
    if (customEvolvesFrom != null && customEvolvesFrom!.trim().isNotEmpty) {
      return customEvolvesFrom;
    }
    if (customRelationType == 'evolution' || customRelationType == 'mega') {
      return customRelationTarget;
    }
    return null;
  }

  String? get effectiveEvolvesFromMethod {
    if (customEvolvesFromMethod != null && customEvolvesFromMethod!.trim().isNotEmpty) {
      return customEvolvesFromMethod;
    }
    if (customRelationType == 'evolution' || customRelationType == 'mega') {
      return customRelationMethod;
    }
    return null;
  }

  String? get effectiveEvolvesTo {
    if (customEvolvesTo != null && customEvolvesTo!.trim().isNotEmpty) {
      return customEvolvesTo;
    }
    return null;
  }

  String? get effectiveEvolvesToMethod {
    if (customEvolvesToMethod != null && customEvolvesToMethod!.trim().isNotEmpty) {
      return customEvolvesToMethod;
    }
    return null;
  }

  /// Display name with hyphens replaced by spaces, each word capitalized
  String get displayName {
    return formatPokemonName(name);
  }

  /// Pokédex number formatted as #001, #025, etc.
  String get pokedexNumber => '#${speciesId.toString().padLeft(3, '0')}';

  /// Primary type (first type)
  String get primaryType => types.isNotEmpty ? types.first : 'normal';

  /// Height in meters
  String get heightInMeters => '${(height / 10).toStringAsFixed(1)} m';

  /// Weight in kilograms
  String get weightInKg => '${(weight / 10).toStringAsFixed(1)} kg';
}

/// Lightweight reference used in lists before full data is loaded
class PokemonListItem {
  final String name;
  final String url;

  PokemonListItem({required this.name, required this.url});

  factory PokemonListItem.fromJson(Map<String, dynamic> json) {
    return PokemonListItem(
      name: json['name'] as String,
      url: json['url'] as String,
    );
  }

  /// Extract ID from the URL
  int get id {
    final segments = url.split('/').where((s) => s.isNotEmpty).toList();
    return int.parse(segments.last);
  }

  String get artworkUrl =>
      'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/other/official-artwork/$id.png';

  String get displayName {
    return formatPokemonName(name);
  }

  String get pokedexNumber {
    final spId = PokeApiService.getSpeciesIdForVariety(id);
    return '#${spId.toString().padLeft(3, '0')}';
  }
}

String formatPokemonName(String name) {
  if (name.isEmpty) return name;
  String lower = name.toLowerCase();
  
  // Handle Mega and Primal
  String megaPrimalPrefix = '';
  String megaPrimalSuffix = '';
  if (lower.contains('-mega-')) {
    megaPrimalPrefix = 'Mega';
    final parts = lower.split('-mega-');
    lower = parts[0];
    if (parts.length > 1) {
      megaPrimalSuffix = parts[1];
    }
  } else if (lower.endsWith('-mega')) {
    megaPrimalPrefix = 'Mega';
    lower = lower.substring(0, lower.length - 5);
  } else if (lower.endsWith('-primal')) {
    megaPrimalPrefix = 'Primal';
    lower = lower.substring(0, lower.length - 7);
  }
  
  String region = '';
  String baseName = lower;
  
  if (lower.endsWith('-alola')) {
    region = 'Alolan';
    baseName = lower.substring(0, lower.length - 6);
  } else if (lower.endsWith('-galar')) {
    region = 'Galarian';
    baseName = lower.substring(0, lower.length - 6);
  } else if (lower.endsWith('-hisui')) {
    region = 'Hisuian';
    baseName = lower.substring(0, lower.length - 6);
  } else if (lower.endsWith('-paldea')) {
    region = 'Paldean';
    baseName = lower.substring(0, lower.length - 7);
  } else if (lower.endsWith('-origin')) {
    region = 'Origin';
    baseName = lower.substring(0, lower.length - 7);
  }
  
  final formattedBase = baseName.split('-').map((w) {
    if (w.isEmpty) return '';
    return w[0].toUpperCase() + w.substring(1);
  }).join(' ');
  
  String result = formattedBase;
  if (region.isNotEmpty) {
    result = '$region $result';
  }
  
  if (megaPrimalPrefix.isNotEmpty) {
    if (megaPrimalSuffix.isNotEmpty) {
      result = '$megaPrimalPrefix $result ${megaPrimalSuffix.toUpperCase()}';
    } else {
      result = '$megaPrimalPrefix $result';
    }
  }
  
  return result;
}
