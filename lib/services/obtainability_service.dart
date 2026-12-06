import 'dart:convert';
import 'package:flutter/services.dart';
import 'logger_service.dart';

class GameEncounter {
  final String locationName;
  final int minLevel;
  final int maxLevel;
  final String method;
  final String phase;

  GameEncounter({
    required this.locationName,
    required this.minLevel,
    required this.maxLevel,
    required this.method,
    required this.phase,
  });
}

class ObtainabilityService {
  static final Map<int, List<dynamic>> _encounterCache = {};
  static final Map<int, Map<String, List<GameEncounter>>> _resolvedCache = {};
  static Map<String, dynamic>? _offlineEncountersDb;

  /// Loads the bundled encounters database from assets/data/encounters.json or pokedex.json.
  static Future<Map<String, dynamic>> ensureLoaded() async {
    if (_offlineEncountersDb != null && _offlineEncountersDb!['encounters'] != null) {
      return _offlineEncountersDb!;
    }
    // 1. Try encounters.json
    try {
      final jsonStr = await rootBundle.loadString('assets/data/encounters.json');
      final decoded = jsonDecode(jsonStr) as Map<String, dynamic>;
      if (decoded['encounters'] != null) {
        _offlineEncountersDb = decoded;
        return _offlineEncountersDb!;
      }
    } catch (_) {}

    // 2. Fallback to pokedex.json (which contains encounters, regions, and location_encounters)
    try {
      final pokeJsonStr = await rootBundle.loadString('assets/data/pokedex.json');
      final pokeMap = jsonDecode(pokeJsonStr) as Map<String, dynamic>;
      if (pokeMap['encounters'] != null) {
        _offlineEncountersDb = {
          'encounters': pokeMap['encounters'],
          'regions': pokeMap['regions'],
          'location_encounters': pokeMap['location_encounters'],
        };
        return _offlineEncountersDb!;
      }
    } catch (e, stackTrace) {
      LoggerService.error('Failed to load offline encounters from pokedex.json', e, stackTrace);
    }

    _offlineEncountersDb ??= {};
    return _offlineEncountersDb!;
  }

  /// Clears cache and reloads the offline encounters database.
  static void reloadDb() {
    _offlineEncountersDb = null;
    _encounterCache.clear();
    _resolvedCache.clear();
  }

  /// Fetches raw encounter data for a Pokémon from the local offline database.
  static Future<List<dynamic>?> fetchEncounters(int id) async {
    if (_encounterCache.containsKey(id)) {
      return _encounterCache[id];
    }
    final db = await ensureLoaded();
    final encountersMap = db['encounters'] as Map<String, dynamic>?;
    if (encountersMap != null && encountersMap.containsKey(id.toString())) {
      final list = encountersMap[id.toString()] as List;
      _encounterCache[id] = list;
      return list;
    }
    return [];
  }

  static const Map<String, int> knownVersionOrder = {
    'red': 1, 'blue': 2, 'yellow': 3,
    'gold': 4, 'silver': 5, 'crystal': 6,
    'ruby': 7, 'sapphire': 8, 'emerald': 9,
    'firered': 10, 'leafgreen': 11,
    'diamond': 12, 'pearl': 13, 'platinum': 14,
    'heartgold': 15, 'soulsilver': 16,
    'black': 17, 'white': 18,
    'colosseum': 19, 'xd': 20,
    'black-2': 21, 'white-2': 22,
    'x': 23, 'y': 24,
    'omega-ruby': 25, 'alpha-sapphire': 26,
    'sun': 27, 'moon': 28,
    'ultra-sun': 29, 'ultra-moon': 30,
    'lets-go-pikachu': 31, 'lets-go-eevee': 32,
    'sword': 33, 'shield': 34,
    'the-isle-of-armor-sword': 35, 'the-crown-tundra-sword': 36,
    'brilliant-diamond': 37, 'shining-pearl': 38,
    'legends-arceus': 39,
    'scarlet': 40, 'violet': 41,
  };

  /// High-level coordinator that handles raw fetching, parsing, phase resolution, and caching.
  static Future<Map<String, List<GameEncounter>>?> getObtainabilityDetails(
    int id,
  ) async {
    if (_resolvedCache.containsKey(id)) {
      return _resolvedCache[id];
    }
    final rawData = await fetchEncounters(id);
    final parsed = parseEncounters(rawData ?? [], pokemonId: id);
    _resolvedCache[id] = parsed;
    return parsed;
  }

  /// Parses raw encounter JSON list into a Map of game versions to lists of GameEncounters.
  static Map<String, List<GameEncounter>> parseEncounters(
    List<dynamic> jsonList, {
    int? pokemonId,
  }) {
    final Map<String, List<GameEncounter>> gameMap = {};
    final Map<String, int> gameVersionIds = {};

    for (final item in jsonList) {
      String rawLocationName = '';
      if (item['location_area'] != null) {
        rawLocationName = item['location_area']['name'] as String? ?? '';
      } else if (item['location'] != null) {
        rawLocationName = item['location'] as String? ?? '';
      }
      final locationName = formatGameName(rawLocationName);

      final versionDetails = (item['version_details'] ?? item['versions']) as List? ?? [];
      for (final versionDetail in versionDetails) {
        String gameName = '';
        int versionId = 999;
        if (versionDetail['version'] is Map) {
          gameName = versionDetail['version']['name'] as String? ?? '';
          final versionUrl = versionDetail['version']['url'] as String? ?? '';
          try {
            final uriParts = versionUrl.split('/').where((s) => s.isNotEmpty).toList();
            if (uriParts.isNotEmpty) {
              versionId = int.tryParse(uriParts.last) ?? 999;
            }
          } catch (_) {}
        } else if (versionDetail['version'] is String) {
          gameName = versionDetail['version'] as String;
          versionId = knownVersionOrder[gameName] ?? 999;
        }

        if (gameName.isEmpty) continue;
        gameVersionIds[gameName] = versionId;

        final encounterDetails = (versionDetail['encounter_details'] ?? versionDetail['details']) as List? ?? [];
        for (final detail in encounterDetails) {
          final minLevel = (detail['min_level'] ?? detail['min'] ?? 1) as int;
          final maxLevel = (detail['max_level'] ?? detail['max'] ?? 1) as int;
          String methodName = 'Walk';
          if (detail['method'] is Map) {
            methodName = formatGameName(detail['method']['name'] as String? ?? 'walk');
          } else if (detail['method'] is String) {
            methodName = formatGameName(detail['method'] as String);
          }

          final list = gameMap.putIfAbsent(gameName, () => []);
          final existingIndex = list.indexWhere(
            (enc) =>
                enc.locationName == locationName && enc.method == methodName,
          );

          String phase;
          if (minLevel <= 20) {
            phase = 'Early Game';
          } else if (minLevel <= 40) {
            phase = 'Mid Game';
          } else {
            phase = 'Late Game';
          }

          if (existingIndex != -1) {
            final existing = list[existingIndex];
            final newMin =
                minLevel < existing.minLevel ? minLevel : existing.minLevel;
            final newMax =
                maxLevel > existing.maxLevel ? maxLevel : existing.maxLevel;
            String newPhase;
            if (newMin <= 20) {
              newPhase = 'Early Game';
            } else if (newMin <= 40) {
              newPhase = 'Mid Game';
            } else {
              newPhase = 'Late Game';
            }
            list[existingIndex] = GameEncounter(
              locationName: locationName,
              minLevel: newMin,
              maxLevel: newMax,
              method: methodName,
              phase: newPhase,
            );
          } else {
            list.add(
              GameEncounter(
                locationName: locationName,
                minLevel: minLevel,
                maxLevel: maxLevel,
                method: methodName,
                phase: phase,
              ),
            );
          }
        }
      }
    }

    // 1. If Diamond or Pearl encounters exist, replicate them faithfully for Brilliant Diamond & Shining Pearl
    // (since BDSP is a faithful remake of Diamond & Pearl, sharing identical overworld routes & gifts)
    if (gameMap.containsKey('diamond') && !gameMap.containsKey('brilliant-diamond')) {
      gameVersionIds['brilliant-diamond'] = 37;
      gameMap['brilliant-diamond'] = List<GameEncounter>.from(gameMap['diamond']!);
    }
    if (gameMap.containsKey('pearl') && !gameMap.containsKey('shining-pearl')) {
      gameVersionIds['shining-pearl'] = 38;
      gameMap['shining-pearl'] = List<GameEncounter>.from(gameMap['pearl']!);
    }

    // 2. Add Grand Underground and modern encounters for Sinnoh Starters
    if (pokemonId != null) {
      // Chimchar line (390: Chimchar, 391: Monferno, 392: Infernape)
      if (pokemonId >= 390 && pokemonId <= 392) {
        final undergroundEnc = GameEncounter(
          locationName: 'Grand Underground (Volcanic Cave / Typhlo Cavern)',
          minLevel: 16,
          maxLevel: 63,
          method: 'Grand Underground',
          phase: 'Mid Game',
        );
        gameVersionIds['brilliant-diamond'] = 37;
        gameVersionIds['shining-pearl'] = 38;
        gameMap.putIfAbsent('brilliant-diamond', () => []).add(undergroundEnc);
        gameMap.putIfAbsent('shining-pearl', () => []).add(undergroundEnc);

        gameVersionIds['legends-arceus'] = 39;
        gameMap.putIfAbsent('legends-arceus', () => []).add(
          GameEncounter(
            locationName: 'Deertrack Heights / Ramanas Island',
            minLevel: 12,
            maxLevel: 65,
            method: 'Overworld',
            phase: 'Early Game',
          ),
        );

        gameVersionIds['scarlet'] = 40;
        gameVersionIds['violet'] = 41;
        final indigoEnc = GameEncounter(
          locationName: 'Terarium (Polar Biome)',
          minLevel: 60,
          maxLevel: 68,
          method: 'Overworld',
          phase: 'Late Game',
        );
        gameMap.putIfAbsent('scarlet', () => []).add(indigoEnc);
        gameMap.putIfAbsent('violet', () => []).add(indigoEnc);
      }
      // Turtwig line (387: Turtwig, 388: Grotle, 389: Torterra)
      else if (pokemonId >= 387 && pokemonId <= 389) {
        final undergroundEnc = GameEncounter(
          locationName: 'Grand Underground (Grassland Cave / Sunlit Cavern)',
          minLevel: 16,
          maxLevel: 63,
          method: 'Grand Underground',
          phase: 'Mid Game',
        );
        gameVersionIds['brilliant-diamond'] = 37;
        gameVersionIds['shining-pearl'] = 38;
        gameMap.putIfAbsent('brilliant-diamond', () => []).add(undergroundEnc);
        gameMap.putIfAbsent('shining-pearl', () => []).add(undergroundEnc);

        gameVersionIds['legends-arceus'] = 39;
        gameMap.putIfAbsent('legends-arceus', () => []).add(
          GameEncounter(
            locationName: 'Droning Meadow (Crimson Mirelands)',
            minLevel: 14,
            maxLevel: 65,
            method: 'Overworld',
            phase: 'Early Game',
          ),
        );

        gameVersionIds['scarlet'] = 40;
        gameVersionIds['violet'] = 41;
        final indigoEnc = GameEncounter(
          locationName: 'Terarium (Canyon Biome)',
          minLevel: 60,
          maxLevel: 68,
          method: 'Overworld',
          phase: 'Late Game',
        );
        gameMap.putIfAbsent('scarlet', () => []).add(indigoEnc);
        gameMap.putIfAbsent('violet', () => []).add(indigoEnc);
      }
      // Piplup line (393: Piplup, 394: Prinplup, 395: Empoleon)
      else if (pokemonId >= 393 && pokemonId <= 395) {
        final undergroundEnc = GameEncounter(
          locationName: 'Grand Underground (Fountainspring Cave / Riverbank Cave)',
          minLevel: 16,
          maxLevel: 63,
          method: 'Grand Underground',
          phase: 'Mid Game',
        );
        gameVersionIds['brilliant-diamond'] = 37;
        gameVersionIds['shining-pearl'] = 38;
        gameMap.putIfAbsent('brilliant-diamond', () => []).add(undergroundEnc);
        gameMap.putIfAbsent('shining-pearl', () => []).add(undergroundEnc);

        gameVersionIds['legends-arceus'] = 39;
        gameMap.putIfAbsent('legends-arceus', () => []).add(
          GameEncounter(
            locationName: 'Spring Path / Islespy Shore (Cobalt Coastlands)',
            minLevel: 15,
            maxLevel: 65,
            method: 'Overworld',
            phase: 'Early Game',
          ),
        );

        gameVersionIds['scarlet'] = 40;
        gameVersionIds['violet'] = 41;
        final indigoEnc = GameEncounter(
          locationName: 'Terarium (Polar Biome)',
          minLevel: 60,
          maxLevel: 68,
          method: 'Overworld',
          phase: 'Late Game',
        );
        gameMap.putIfAbsent('scarlet', () => []).add(indigoEnc);
        gameMap.putIfAbsent('violet', () => []).add(indigoEnc);
      }
      // Mudkip line (258: Mudkip, 259: Marshtomp, 260: Swampert)
      else if (pokemonId >= 258 && pokemonId <= 260) {
        final birchGift = GameEncounter(
          locationName: 'Route 101 (Starter Gift from Professor Birch)',
          minLevel: 5,
          maxLevel: 5,
          method: 'Gift',
          phase: 'Early Game',
        );
        for (final ver in ['ruby', 'sapphire', 'emerald', 'omega-ruby', 'alpha-sapphire']) {
          gameVersionIds[ver] = knownVersionOrder[ver] ?? 999;
          gameMap.putIfAbsent(ver, () => []).add(birchGift);
        }
        final silphGift = GameEncounter(
          locationName: 'Saffron City (Silph Co. - Gift from Steven Stone)',
          minLevel: 5,
          maxLevel: 5,
          method: 'Gift',
          phase: 'Late Game',
        );
        for (final ver in ['heartgold', 'soulsilver']) {
          gameVersionIds[ver] = knownVersionOrder[ver] ?? 999;
          gameMap.putIfAbsent(ver, () => []).add(silphGift);
        }
        final indigoEnc = GameEncounter(
          locationName: 'Terarium (Coastal Biome)',
          minLevel: 59,
          maxLevel: 67,
          method: 'Overworld',
          phase: 'Late Game',
        );
        gameVersionIds['scarlet'] = 40;
        gameVersionIds['violet'] = 41;
        gameMap.putIfAbsent('scarlet', () => []).add(indigoEnc);
        gameMap.putIfAbsent('violet', () => []).add(indigoEnc);
      }
      // Torchic line (255: Torchic, 256: Combusken, 257: Blaziken)
      else if (pokemonId >= 255 && pokemonId <= 257) {
        final birchGift = GameEncounter(
          locationName: 'Route 101 (Starter Gift from Professor Birch)',
          minLevel: 5,
          maxLevel: 5,
          method: 'Gift',
          phase: 'Early Game',
        );
        for (final ver in ['ruby', 'sapphire', 'emerald', 'omega-ruby', 'alpha-sapphire']) {
          gameVersionIds[ver] = knownVersionOrder[ver] ?? 999;
          gameMap.putIfAbsent(ver, () => []).add(birchGift);
        }
        final silphGift = GameEncounter(
          locationName: 'Saffron City (Silph Co. - Gift from Steven Stone)',
          minLevel: 5,
          maxLevel: 5,
          method: 'Gift',
          phase: 'Late Game',
        );
        for (final ver in ['heartgold', 'soulsilver']) {
          gameVersionIds[ver] = knownVersionOrder[ver] ?? 999;
          gameMap.putIfAbsent(ver, () => []).add(silphGift);
        }
        final indigoEnc = GameEncounter(
          locationName: 'Terarium (Polar Biome)',
          minLevel: 59,
          maxLevel: 67,
          method: 'Overworld',
          phase: 'Late Game',
        );
        gameVersionIds['scarlet'] = 40;
        gameVersionIds['violet'] = 41;
        gameMap.putIfAbsent('scarlet', () => []).add(indigoEnc);
        gameMap.putIfAbsent('violet', () => []).add(indigoEnc);
      }
      // Treecko line (252: Treecko, 253: Grovyle, 254: Sceptile)
      else if (pokemonId >= 252 && pokemonId <= 254) {
        final birchGift = GameEncounter(
          locationName: 'Route 101 (Starter Gift from Professor Birch)',
          minLevel: 5,
          maxLevel: 5,
          method: 'Gift',
          phase: 'Early Game',
        );
        for (final ver in ['ruby', 'sapphire', 'emerald', 'omega-ruby', 'alpha-sapphire']) {
          gameVersionIds[ver] = knownVersionOrder[ver] ?? 999;
          gameMap.putIfAbsent(ver, () => []).add(birchGift);
        }
        final silphGift = GameEncounter(
          locationName: 'Saffron City (Silph Co. - Gift from Steven Stone)',
          minLevel: 5,
          maxLevel: 5,
          method: 'Gift',
          phase: 'Late Game',
        );
        for (final ver in ['heartgold', 'soulsilver']) {
          gameVersionIds[ver] = knownVersionOrder[ver] ?? 999;
          gameMap.putIfAbsent(ver, () => []).add(silphGift);
        }
        final indigoEnc = GameEncounter(
          locationName: 'Terarium (Canyon Biome)',
          minLevel: 59,
          maxLevel: 67,
          method: 'Overworld',
          phase: 'Late Game',
        );
        gameVersionIds['scarlet'] = 40;
        gameVersionIds['violet'] = 41;
        gameMap.putIfAbsent('scarlet', () => []).add(indigoEnc);
        gameMap.putIfAbsent('violet', () => []).add(indigoEnc);
      }
      // Bulbasaur line (1-3)
      else if (pokemonId >= 1 && pokemonId <= 3) {
        final indigoEnc = GameEncounter(
          locationName: 'Terarium (Coastal Biome)',
          minLevel: 59,
          maxLevel: 67,
          method: 'Overworld',
          phase: 'Late Game',
        );
        gameVersionIds['scarlet'] = 40;
        gameVersionIds['violet'] = 41;
        gameMap.putIfAbsent('scarlet', () => []).add(indigoEnc);
        gameMap.putIfAbsent('violet', () => []).add(indigoEnc);
      }
      // Charmander line (4-6)
      else if (pokemonId >= 4 && pokemonId <= 6) {
        final indigoEnc = GameEncounter(
          locationName: 'Terarium (Savanna Biome)',
          minLevel: 59,
          maxLevel: 67,
          method: 'Overworld',
          phase: 'Late Game',
        );
        gameVersionIds['scarlet'] = 40;
        gameVersionIds['violet'] = 41;
        gameMap.putIfAbsent('scarlet', () => []).add(indigoEnc);
        gameMap.putIfAbsent('violet', () => []).add(indigoEnc);
      }
      // Squirtle line (7-9)
      else if (pokemonId >= 7 && pokemonId <= 9) {
        final indigoEnc = GameEncounter(
          locationName: 'Terarium (Canyon Biome)',
          minLevel: 59,
          maxLevel: 67,
          method: 'Overworld',
          phase: 'Late Game',
        );
        gameVersionIds['scarlet'] = 40;
        gameVersionIds['violet'] = 41;
        gameMap.putIfAbsent('scarlet', () => []).add(indigoEnc);
        gameMap.putIfAbsent('violet', () => []).add(indigoEnc);
      }
      // Chikorita line (152-154)
      else if (pokemonId >= 152 && pokemonId <= 154) {
        final elmGift = GameEncounter(
          locationName: 'New Bark Town (Starter Gift from Professor Elm)',
          minLevel: 5,
          maxLevel: 5,
          method: 'Gift',
          phase: 'Early Game',
        );
        for (final ver in ['gold', 'silver', 'crystal', 'heartgold', 'soulsilver']) {
          gameVersionIds[ver] = knownVersionOrder[ver] ?? 999;
          gameMap.putIfAbsent(ver, () => []).add(elmGift);
        }
        final indigoEnc = GameEncounter(
          locationName: 'Terarium (Coastal Biome)',
          minLevel: 59,
          maxLevel: 67,
          method: 'Overworld',
          phase: 'Late Game',
        );
        gameVersionIds['scarlet'] = 40;
        gameVersionIds['violet'] = 41;
        gameMap.putIfAbsent('scarlet', () => []).add(indigoEnc);
        gameMap.putIfAbsent('violet', () => []).add(indigoEnc);
      }
      // Cyndaquil line (155-157)
      else if (pokemonId >= 155 && pokemonId <= 157) {
        final elmGift = GameEncounter(
          locationName: 'New Bark Town (Starter Gift from Professor Elm)',
          minLevel: 5,
          maxLevel: 5,
          method: 'Gift',
          phase: 'Early Game',
        );
        for (final ver in ['gold', 'silver', 'crystal', 'heartgold', 'soulsilver']) {
          gameVersionIds[ver] = knownVersionOrder[ver] ?? 999;
          gameMap.putIfAbsent(ver, () => []).add(elmGift);
        }
        gameVersionIds['legends-arceus'] = 39;
        gameMap.putIfAbsent('legends-arceus', () => []).add(
          GameEncounter(
            locationName: 'Lake Verity / Space-Time Distortions',
            minLevel: 5,
            maxLevel: 65,
            method: 'Overworld',
            phase: 'Early Game',
          ),
        );
        final indigoEnc = GameEncounter(
          locationName: 'Terarium (Polar Biome)',
          minLevel: 59,
          maxLevel: 67,
          method: 'Overworld',
          phase: 'Late Game',
        );
        gameVersionIds['scarlet'] = 40;
        gameVersionIds['violet'] = 41;
        gameMap.putIfAbsent('scarlet', () => []).add(indigoEnc);
        gameMap.putIfAbsent('violet', () => []).add(indigoEnc);
      }
      // Totodile line (158-160)
      else if (pokemonId >= 158 && pokemonId <= 160) {
        final elmGift = GameEncounter(
          locationName: 'New Bark Town (Starter Gift from Professor Elm)',
          minLevel: 5,
          maxLevel: 5,
          method: 'Gift',
          phase: 'Early Game',
        );
        for (final ver in ['gold', 'silver', 'crystal', 'heartgold', 'soulsilver']) {
          gameVersionIds[ver] = knownVersionOrder[ver] ?? 999;
          gameMap.putIfAbsent(ver, () => []).add(elmGift);
        }
        final indigoEnc = GameEncounter(
          locationName: 'Terarium (Savanna Biome)',
          minLevel: 59,
          maxLevel: 67,
          method: 'Overworld',
          phase: 'Late Game',
        );
        gameVersionIds['scarlet'] = 40;
        gameVersionIds['violet'] = 41;
        gameMap.putIfAbsent('scarlet', () => []).add(indigoEnc);
        gameMap.putIfAbsent('violet', () => []).add(indigoEnc);
      }
      // Paldea starters (Sprigatito 906-908, Fuecoco 909-911, Quaxly 912-914)
      else if (pokemonId >= 906 && pokemonId <= 914) {
        final clavellGift = GameEncounter(
          locationName: 'Cabo Poco (Starter Gift from Director Clavell)',
          minLevel: 5,
          maxLevel: 5,
          method: 'Gift',
          phase: 'Early Game',
        );
        gameVersionIds['scarlet'] = 40;
        gameVersionIds['violet'] = 41;
        gameMap.putIfAbsent('scarlet', () => []).add(clavellGift);
        gameMap.putIfAbsent('violet', () => []).add(clavellGift);
      }
    }

    // Sort game versions dynamically by release order
    final sortedKeys =
        gameMap.keys.toList()..sort((a, b) {
          final idA = knownVersionOrder[a] ?? gameVersionIds[a] ?? 999;
          final idB = knownVersionOrder[b] ?? gameVersionIds[b] ?? 999;
          return idA.compareTo(idB);
        });

    final Map<String, List<GameEncounter>> sortedMap = {};
    for (final key in sortedKeys) {
      sortedMap[key] = gameMap[key]!;
    }

    return sortedMap;
  }

  /// Offline stub preserved for backward compatibility.
  static Future<int?> fetchLocationAreaMaxLevel(
    String url,
    String gameVersion,
  ) async {
    return null;
  }

  /// Resolves phases for encounters. Phases are already classified offline in parseEncounters.
  static Future<Map<String, List<GameEncounter>>> resolveAllPhases(
    Map<String, List<GameEncounter>> parsedMap,
    List<dynamic> rawJsonList,
  ) async {
    return parsedMap;
  }

  /// Formats snake-case or kebab-case strings to clean Title Case.
  static String formatGameName(String name) {
    return name
        .split('-')
        .map(
          (word) =>
              word.isNotEmpty
                  ? '${word[0].toUpperCase()}${word.substring(1)}'
                  : '',
        )
        .join(' ');
  }
}
