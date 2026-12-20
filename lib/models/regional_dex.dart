import 'package:uuid/uuid.dart';

/// Represents a user-created Regional Pokédex with an ordered sequence of
/// official Pokémon IDs (positive) and Imagination Island Fakemon IDs (negative),
/// optional notes, and per-entry tag overrides ('regional', 'mega').
class RegionalDex {
  final String id;
  String name;
  final List<int> pokemonIds;
  String notes;
  final Map<int, List<String>> tagOverrides;

  RegionalDex({
    String? id,
    required this.name,
    List<int>? pokemonIds,
    this.notes = '',
    Map<int, List<String>>? tagOverrides,
  }) : id = id ?? const Uuid().v4(),
       pokemonIds = pokemonIds ?? [],
       tagOverrides = tagOverrides ?? {};

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'pokemonIds': pokemonIds,
      if (notes.isNotEmpty) 'notes': notes,
      if (tagOverrides.isNotEmpty)
        'tagOverrides': {
          for (final entry in tagOverrides.entries)
            entry.key.toString(): entry.value,
        },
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

    final parsedOverrides = <int, List<String>>{};
    final rawOverrides = json['tagOverrides'];
    if (rawOverrides is Map) {
      rawOverrides.forEach((k, v) {
        final pid = int.tryParse(k.toString());
        if (pid != null && v is List) {
          parsedOverrides[pid] = v.map((e) => e.toString()).toList();
        }
      });
    }

    return RegionalDex(
      id: json['id'] as String?,
      name: (json['name'] as String?) ?? 'Regional Dex',
      pokemonIds: parsedIds,
      notes: (json['notes'] as String?) ?? '',
      tagOverrides: parsedOverrides,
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
  final bool hasTagOverride;
  final List<String> types;
  final int bst;
  final Map<String, int> baseStats;

  const CatalogPokemonEntry({
    required this.id,
    required this.natId,
    required this.name,
    required this.rawName,
    required this.isCustom,
    required this.isRegional,
    required this.isMega,
    this.hasTagOverride = false,
    required this.types,
    required this.bst,
    this.baseStats = const {},
  });

  int statValue(String statKey) => baseStats[statKey] ?? 0;

  CatalogPokemonEntry withTagOverrides(List<String>? overrideTags) {
    if (overrideTags == null) return this;
    return CatalogPokemonEntry(
      id: id,
      natId: natId,
      name: name,
      rawName: rawName,
      isCustom: isCustom,
      isRegional: overrideTags.contains('regional'),
      isMega: overrideTags.contains('mega'),
      hasTagOverride: true,
      types: types,
      bst: bst,
      baseStats: baseStats,
    );
  }

  static const List<String> coreStatKeys = [
    'hp',
    'attack',
    'defense',
    'special-attack',
    'special-defense',
    'speed',
  ];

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
    BstTier(
      id: '450_519',
      label: '450–519 (Standard Final)',
      min: 450,
      max: 519,
    ),
    BstTier(
      id: '520_579',
      label: '520–579 (Starters / Apex)',
      min: 520,
      max: 579,
    ),
    BstTier(
      id: '580_PLUS',
      label: '580+ (Pseudo / Megas / Legendaries)',
      min: 580,
      max: 9999,
    ),
  ];
}
