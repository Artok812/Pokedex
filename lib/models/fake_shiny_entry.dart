class FakeShinyEntry {
  static const String officialShinyToken = '__official_shiny__';

  final int pokemonId;
  final String pokemonName;
  final bool hideOfficialShiny;
  final List<String> images;
  final int officialShinyIndex;

  const FakeShinyEntry({
    required this.pokemonId,
    required this.pokemonName,
    this.hideOfficialShiny = false,
    required this.images,
    this.officialShinyIndex = 0,
  });

  Map<String, dynamic> toJson() {
    return {
      'pokemon_id': pokemonId,
      'pokemon_name': pokemonName,
      'hide_official_shiny': hideOfficialShiny,
      'images': images,
      'official_shiny_index': officialShinyIndex,
    };
  }

  factory FakeShinyEntry.fromJson(Map<String, dynamic> json) {
    final rawImages = json['images'];
    final images = rawImages is List
        ? rawImages
            .map((e) => e.toString())
            .where((s) => s.trim().isNotEmpty)
            .toList()
        : <String>[];
    final rawIndex = json['official_shiny_index'];
    final clampedIndex =
        rawIndex is int ? rawIndex.clamp(0, images.length) : 0;
    return FakeShinyEntry(
      pokemonId: json['pokemon_id'] as int,
      pokemonName: (json['pokemon_name'] as String? ?? '').trim(),
      hideOfficialShiny: json['hide_official_shiny'] as bool? ?? false,
      images: images,
      officialShinyIndex: clampedIndex,
    );
  }
}
