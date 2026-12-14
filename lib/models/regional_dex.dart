import 'package:uuid/uuid.dart';

/// Represents a user-created Regional Pokédex with an ordered sequence of
/// official Pokémon IDs (positive) and Imagination Island Fakemon IDs (negative).
class RegionalDex {
  final String id;
  String name;
  final List<int> pokemonIds;

  RegionalDex({
    String? id,
    required this.name,
    List<int>? pokemonIds,
  })  : id = id ?? const Uuid().v4(),
        pokemonIds = pokemonIds ?? [];

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'pokemonIds': pokemonIds,
    };
  }

  factory RegionalDex.fromJson(Map<String, dynamic> json) {
    final rawIds = json['pokemonIds'] as List? ?? [];
    final parsedIds = <int>[];
    final seen = <int>{};
    for (final raw in rawIds) {
      final parsed = raw is int ? raw : int.tryParse(raw.toString());
      if (parsed != null && seen.add(parsed)) {
        parsedIds.add(parsed);
      }
    }
    return RegionalDex(
      id: json['id'] as String?,
      name: (json['name'] as String?) ?? 'Regional Dex',
      pokemonIds: parsedIds,
    );
  }
}

/// Lightweight resolved view model unifying Official Pokédex records and
/// Imagination Island Fakemon records for fast catalog filtering, sequencing,
/// and live composition analytics.
class CatalogPokemonEntry {
  final int id;
  final int? natId;
  final String name;
  final String rawName;
  final bool isCustom;
  final bool isRegional;
  final bool isMega;
  final List<String> types;
  final int bst;

  const CatalogPokemonEntry({
    required this.id,
    required this.natId,
    required this.name,
    required this.rawName,
    required this.isCustom,
    required this.isRegional,
    required this.isMega,
    required this.types,
    required this.bst,
  });

  String? get type1 => types.isNotEmpty ? types.first : null;
  String? get type2 => types.length > 1 ? types[1] : null;
}

/// Power tier bracket for BST Distribution analytics and filtering.
class BstTier {
  final String id;
  final String label;
  final int min;
  final int max;

  const BstTier({
    required this.id,
    required this.label,
    required this.min,
    required this.max,
  });

  bool contains(int bst) => bst >= min && bst <= max;

  static const List<BstTier> defaults = [
    BstTier(id: 'LT_350', label: '< 350 (Early / Base)', min: 0, max: 349),
    BstTier(id: '350_449', label: '350–449 (Mid Stage)', min: 350, max: 449),
    BstTier(id: '450_519', label: '450–519 (Standard Final)', min: 450, max: 519),
    BstTier(id: '520_579', label: '520–579 (Starters / Apex)', min: 520, max: 579),
    BstTier(id: '580_PLUS', label: '580+ (Pseudo / Megas)', min: 580, max: 9999),
  ];
}
