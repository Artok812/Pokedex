import 'dart:convert';
import 'package:http/http.dart' as http;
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

  /// Fetches raw encounter data for a Pokémon from PokeAPI, using a local memory cache.
  static Future<List<dynamic>?> fetchEncounters(int id) async {
    if (_encounterCache.containsKey(id)) {
      return _encounterCache[id];
    }
    try {
      final response = await http
          .get(Uri.parse('https://pokeapi.co/api/v2/pokemon/$id/encounters'))
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body) as List;
        _encounterCache[id] = decoded;
        return decoded;
      }
    } catch (e, stackTrace) {
      LoggerService.error(
        'Failed to fetch encounters for pokemon $id',
        e,
        stackTrace,
      );
    }
    return null;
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
    if (rawData == null) return null;

    final parsed = parseEncounters(rawData, pokemonId: id);
    final resolved = await resolveAllPhases(parsed, rawData);
    _resolvedCache[id] = resolved;
    return resolved;
  }

  /// Parses raw encounter JSON list into a Map of game versions to lists of GameEncounters.
  static Map<String, List<GameEncounter>> parseEncounters(
    List<dynamic> jsonList, {
    int? pokemonId,
  }) {
    final Map<String, List<GameEncounter>> gameMap = {};
    final Map<String, int> gameVersionIds = {};

    for (final item in jsonList) {
      final locationArea = item['location_area'];
      final rawLocationName = locationArea['name'] as String;
      final locationName = formatGameName(rawLocationName);

      final versionDetails = item['version_details'] as List;
      for (final versionDetail in versionDetails) {
        final version = versionDetail['version'];
        final gameName = version['name'] as String;
        final versionUrl = version['url'] as String;

        // Extract version ID from URL (e.g., https://pokeapi.co/api/v2/version/1/)
        int versionId = 999;
        try {
          final uriParts =
              versionUrl.split('/').where((s) => s.isNotEmpty).toList();
          if (uriParts.isNotEmpty) {
            versionId = int.tryParse(uriParts.last) ?? 999;
          }
        } catch (_) {}

        gameVersionIds[gameName] = versionId;

        final encounterDetails = versionDetail['encounter_details'] as List;
        for (final detail in encounterDetails) {
          final minLevel = detail['min_level'] as int;
          final maxLevel = detail['max_level'] as int;
          final methodInfo = detail['method'];
          final methodName = formatGameName(methodInfo['name'] as String);

          final list = gameMap.putIfAbsent(gameName, () => []);
          final existingIndex = list.indexWhere(
            (enc) =>
                enc.locationName == locationName && enc.method == methodName,
          );

          if (existingIndex != -1) {
            final existing = list[existingIndex];
            final newMin =
                minLevel < existing.minLevel ? minLevel : existing.minLevel;
            final newMax =
                maxLevel > existing.maxLevel ? maxLevel : existing.maxLevel;

            // Re-classify phase based on the lowest level we can catch it at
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
            // Classification logic based on level:
            // <= 20: Early Game, <= 40: Mid Game, > 40: Late Game
            String phase;
            if (minLevel <= 20) {
              phase = 'Early Game';
            } else if (minLevel <= 40) {
              phase = 'Mid Game';
            } else {
              phase = 'Late Game';
            }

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

  /// Queries the specific PokéAPI location-area endpoint and calculates the progression level based on the walking/surfing encounters.
  static Future<int?> fetchLocationAreaMaxLevel(
    String url,
    String gameVersion,
  ) async {
    try {
      final response = await http
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body) as Map<String, dynamic>;
        final encounters = decoded['pokemon_encounters'] as List?;
        if (encounters == null) return null;

        int maxWalk = 0;
        int maxSurf = 0;

        final walkMethods = {'walk', 'dark-grass', 'seaweed', 'headbutt', 'rock-smash', 'grottos'};

        for (final enc in encounters) {
          final versionDetails = enc['version_details'] as List?;
          if (versionDetails == null) continue;

          for (final vd in versionDetails) {
            final version = vd['version'];
            if (version != null && version['name'] == gameVersion) {
              final encounterDetails = vd['encounter_details'] as List?;
              if (encounterDetails != null) {
                for (final ed in encounterDetails) {
                  final maxL = ed['max_level'] as int?;
                  if (maxL == null) continue;

                  final method = ed['method'];
                  if (method != null) {
                    final methodName = method['name'] as String?;
                    if (methodName != null) {
                      if (walkMethods.contains(methodName)) {
                        if (maxL > maxWalk) maxWalk = maxL;
                      } else if (methodName == 'surf') {
                        if (maxL > maxSurf) maxSurf = maxL;
                      }
                    }
                  }
                }
              }
            }
          }
        }

        if (maxWalk > 0) return maxWalk;
        if (maxSurf > 0) return maxSurf;
        return null;
      }
    } catch (_) {}
    return null;
  }

  /// Resolves true phase levels for all low-level locations across all versions concurrently.
  static Future<Map<String, List<GameEncounter>>> resolveAllPhases(
    Map<String, List<GameEncounter>> parsedMap,
    List<dynamic> rawJsonList,
  ) async {
    final List<Future<void>> futures = [];

    // Cache to prevent duplicate fetches of the same location area URL
    final Map<String, String> locationUrls = {};
    for (final rawItem in rawJsonList) {
      final locArea = rawItem['location_area'];
      if (locArea != null) {
        final formattedName = formatGameName(locArea['name'] as String);
        final url = locArea['url'] as String?;
        if (url != null) {
          locationUrls[formattedName] = url;
        }
      }
    }

    // Map to hold resolved max levels: { locationName: { gameVersion: maxLevel } }
    final Map<String, Map<String, int>> resolvedMaxLevels = {};

    for (final gameVersion in parsedMap.keys) {
      final encounters = parsedMap[gameVersion]!;
      for (final enc in encounters) {
        if (enc.minLevel <= 20) {
          final url = locationUrls[enc.locationName];
          if (url != null) {
            futures.add(
              fetchLocationAreaMaxLevel(url, gameVersion).then((maxL) {
                if (maxL != null) {
                  resolvedMaxLevels.putIfAbsent(
                        enc.locationName,
                        () => {},
                      )[gameVersion] =
                      maxL;
                }
              }),
            );
          }
        }
      }
    }

    if (futures.isNotEmpty) {
      await Future.wait(
        futures,
      ).timeout(const Duration(seconds: 6), onTimeout: () => []);
    }

    // Build the final map with updated phases
    final Map<String, List<GameEncounter>> updatedMap = {};

    for (final gameVersion in parsedMap.keys) {
      final encounters = parsedMap[gameVersion]!;
      final List<GameEncounter> updatedList = [];

      for (final enc in encounters) {
        final locMaxLevel = resolvedMaxLevels[enc.locationName]?[gameVersion];

        // Map location level to a stage
        String locationStage = 'Early Game';
        if (locMaxLevel != null) {
          if (locMaxLevel <= 20) {
            locationStage = 'Early Game';
          } else if (locMaxLevel <= 40) {
            locationStage = 'Mid Game';
          } else {
            locationStage = 'Late Game';
          }
        }

        // Map encounter level to a stage
        String encounterStage = 'Early Game';
        if (enc.minLevel <= 20) {
          encounterStage = 'Early Game';
        } else if (enc.minLevel <= 40) {
          encounterStage = 'Mid Game';
        } else {
          encounterStage = 'Late Game';
        }

        // Final phase is the higher of locationStage and encounterStage
        final phaseOrder = {'Early Game': 1, 'Mid Game': 2, 'Late Game': 3};
        final locationVal = phaseOrder[locationStage] ?? 1;
        final encounterVal = phaseOrder[encounterStage] ?? 1;
        final finalPhase = locationVal > encounterVal ? locationStage : encounterStage;

        updatedList.add(
          GameEncounter(
            locationName: enc.locationName,
            minLevel: enc.minLevel,
            maxLevel: enc.maxLevel,
            method: enc.method,
            phase: finalPhase,
          ),
        );
      }
      updatedMap[gameVersion] = updatedList;
    }

    return updatedMap;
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
