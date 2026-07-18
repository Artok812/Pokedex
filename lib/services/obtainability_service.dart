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

  /// High-level coordinator that handles raw fetching, parsing, phase resolution, and caching.
  static Future<Map<String, List<GameEncounter>>?> getObtainabilityDetails(
    int id,
  ) async {
    if (_resolvedCache.containsKey(id)) {
      return _resolvedCache[id];
    }
    final rawData = await fetchEncounters(id);
    if (rawData == null) return null;

    final parsed = parseEncounters(rawData);
    final resolved = await resolveAllPhases(parsed, rawData);
    _resolvedCache[id] = resolved;
    return resolved;
  }

  /// Parses raw encounter JSON list into a Map of game versions to lists of GameEncounters.
  static Map<String, List<GameEncounter>> parseEncounters(
    List<dynamic> jsonList,
  ) {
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

    // Sort game versions dynamically by their PokeAPI version ID (release order)
    final sortedKeys =
        gameMap.keys.toList()..sort((a, b) {
          final idA = gameVersionIds[a] ?? 999;
          final idB = gameVersionIds[b] ?? 999;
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
