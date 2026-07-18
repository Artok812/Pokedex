import 'dart:convert';
import 'package:http/http.dart' as http;
import 'logger_service.dart';
import 'obtainability_service.dart';

class LocationEncounter {
  final int pokemonId;
  final String pokemonName;
  final int minLevel;
  final int maxLevel;
  final String method;
  final String phase;

  LocationEncounter({
    required this.pokemonId,
    required this.pokemonName,
    required this.minLevel,
    required this.maxLevel,
    required this.method,
    required this.phase,
  });
}

class SearchResultLocation {
  final String locationName;
  final String gameVersion;
  final String region;

  SearchResultLocation({
    required this.locationName,
    required this.gameVersion,
    required this.region,
  });
}

class LocationService {
  static final Map<String, List<String>> regionToVersions = {
    'kanto': ['red', 'blue', 'yellow', 'firered', 'leafgreen', 'lets-go-pikachu', 'lets-go-eevee'],
    'johto': ['gold', 'silver', 'crystal', 'heartgold', 'soulsilver'],
    'hoenn': ['ruby', 'sapphire', 'emerald', 'omega-ruby', 'alpha-sapphire'],
    'sinnoh': ['diamond', 'pearl', 'platinum', 'brilliant-diamond', 'shining-pearl'],
    'unova': ['black', 'white', 'black-2', 'white-2'],
    'kalos': ['x', 'y'],
    'alola': ['sun', 'moon', 'ultra-sun', 'ultra-moon'],
    'galar': ['sword', 'shield'],
    'hisui': ['legends-arceus'],
    'paldea': ['scarlet', 'violet'],
  };

  static final List<String> allVersions = [
    'red', 'blue', 'yellow',
    'gold', 'silver', 'crystal',
    'ruby', 'sapphire', 'emerald',
    'firered', 'leafgreen',
    'diamond', 'pearl', 'platinum',
    'heartgold', 'soulsilver',
    'black', 'white', 'black-2', 'white-2',
    'x', 'y', 'omega-ruby', 'alpha-sapphire',
    'sun', 'moon', 'ultra-sun', 'ultra-moon',
    'lets-go-pikachu', 'lets-go-eevee',
    'sword', 'shield',
    'brilliant-diamond', 'shining-pearl',
    'legends-arceus',
    'scarlet', 'violet'
  ];

  static final Map<String, List<String>> _regionLocationsCache = {};
  static final Map<String, List<LocationEncounter>> _encounterCache = {};
  static List<SearchResultLocation>? _allSearchLocationsCache;
  static bool _isPreloadingSearchIndex = false;

  /// Gets the region associated with a game version.
  static String? getRegionForVersion(String version) {
    final lower = version.toLowerCase();
    for (final entry in regionToVersions.entries) {
      if (entry.value.contains(lower)) {
        return entry.key;
      }
    }
    return null;
  }

  /// Fetches all locations in a region from PokéAPI, with local memory caching.
  static Future<List<String>> fetchLocationsForRegion(String regionName) async {
    if (_regionLocationsCache.containsKey(regionName)) {
      return _regionLocationsCache[regionName]!;
    }
    try {
      final response = await http
          .get(Uri.parse('https://pokeapi.co/api/v2/region/$regionName'))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body) as Map<String, dynamic>;
        final locations = decoded['locations'] as List?;
        if (locations != null) {
          final list = locations.map((loc) => loc['name'] as String).toList();
          list.sort();
          _regionLocationsCache[regionName] = list;
          return list;
        }
      }
    } catch (e, stackTrace) {
      LoggerService.error('Failed to fetch locations for region $regionName', e, stackTrace);
    }
    return [];
  }

  /// Preloads the search index by pulling the location names of all regions.
  static Future<List<SearchResultLocation>> getOrPreloadSearchIndex() async {
    if (_allSearchLocationsCache != null) {
      return _allSearchLocationsCache!;
    }
    if (_isPreloadingSearchIndex) {
      // Return empty or wait briefly, but usually safe to let parallel callers trigger concurrently
    }
    _isPreloadingSearchIndex = true;
    final List<SearchResultLocation> list = [];
    final List<Future<void>> futures = [];

    for (final region in regionToVersions.keys) {
      futures.add(
        fetchLocationsForRegion(region).then((locations) {
          for (final locName in locations) {
            final versions = regionToVersions[region] ?? [];
            for (final ver in versions) {
              list.add(SearchResultLocation(
                locationName: locName,
                gameVersion: ver,
                region: region,
              ));
            }
          }
        }),
      );
    }

    try {
      await Future.wait(futures).timeout(const Duration(seconds: 12));
      _allSearchLocationsCache = list;
    } catch (e, stackTrace) {
      LoggerService.error('Failed to preload search index', e, stackTrace);
    } finally {
      _isPreloadingSearchIndex = false;
    }

    return _allSearchLocationsCache ?? [];
  }

  /// Fetches all encounters for a location in a specific game version.
  static Future<List<LocationEncounter>> fetchEncountersForLocation(
    String locationName,
    String gameVersion,
  ) async {
    final cacheKey = '${locationName}_$gameVersion';
    if (_encounterCache.containsKey(cacheKey)) {
      return _encounterCache[cacheKey]!;
    }

    final List<LocationEncounter> encountersList = [];
    try {
      // 1. Fetch location details to get areas
      final response = await http
          .get(Uri.parse('https://pokeapi.co/api/v2/location/$locationName'))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return [];

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final areas = decoded['areas'] as List?;
      if (areas == null || areas.isEmpty) return [];

      // 2. Fetch all location-areas in parallel
      final List<Future<void>> futures = [];
      for (final area in areas) {
        final url = area['url'] as String;
        futures.add(
          http.get(Uri.parse(url)).timeout(const Duration(seconds: 10)).then((res) {
            if (res.statusCode == 200) {
              final areaDecoded = jsonDecode(res.body) as Map<String, dynamic>;
              final pokeEncounters = areaDecoded['pokemon_encounters'] as List?;
              if (pokeEncounters == null) return;

              // Calculate walking/surfing max levels for this area to define the location's stage
              int maxWalk = 0;
              int maxSurf = 0;
              final walkMethods = {'walk', 'dark-grass', 'seaweed', 'headbutt', 'rock-smash', 'grottos'};

              for (final enc in pokeEncounters) {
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

              // Determine locationStage based on walking or surfing levels
              String locationStage = 'Early Game';
              final effectiveLocLevel = maxWalk > 0 ? maxWalk : maxSurf;
              if (effectiveLocLevel > 0) {
                if (effectiveLocLevel <= 20) {
                  locationStage = 'Early Game';
                } else if (effectiveLocLevel <= 40) {
                  locationStage = 'Mid Game';
                } else {
                  locationStage = 'Late Game';
                }
              }

              // Map to group encounters: { "${pokemonId}_${methodName}": LocationEncounter }
              final Map<String, LocationEncounter> grouped = {};

              // Extract matching Pokémon details
              for (final enc in pokeEncounters) {
                final pokemon = enc['pokemon'];
                final pokemonName = pokemon['name'] as String;
                final pokemonUrl = pokemon['url'] as String;
                
                final urlSegments = pokemonUrl.split('/').where((s) => s.isNotEmpty).toList();
                final pokemonId = int.tryParse(urlSegments.last) ?? 0;
                if (pokemonId == 0) continue;

                final versionDetails = enc['version_details'] as List?;
                if (versionDetails == null) continue;

                for (final vd in versionDetails) {
                  final version = vd['version'];
                  if (version != null && version['name'] == gameVersion) {
                    final encounterDetails = vd['encounter_details'] as List?;
                    if (encounterDetails != null) {
                      for (final ed in encounterDetails) {
                        final minLevel = ed['min_level'] as int;
                        final maxLevel = ed['max_level'] as int;
                        final methodInfo = ed['method'];
                        final methodName = ObtainabilityService.formatGameName(methodInfo['name'] as String);

                        // Determine encounter's own stage based on its level
                        String encounterStage = 'Early Game';
                        if (minLevel <= 20) {
                          encounterStage = 'Early Game';
                        } else if (minLevel <= 40) {
                          encounterStage = 'Mid Game';
                        } else {
                          encounterStage = 'Late Game';
                        }

                        // Final phase is the higher of locationStage and encounterStage
                        final phaseOrder = {'Early Game': 1, 'Mid Game': 2, 'Late Game': 3};
                        final locationVal = phaseOrder[locationStage] ?? 1;
                        final encounterVal = phaseOrder[encounterStage] ?? 1;
                        final finalPhase = locationVal > encounterVal ? locationStage : encounterStage;

                        final groupKey = '${pokemonId}_$methodName';
                        if (grouped.containsKey(groupKey)) {
                          final existing = grouped[groupKey]!;
                          final newMin = minLevel < existing.minLevel ? minLevel : existing.minLevel;
                          final newMax = maxLevel > existing.maxLevel ? maxLevel : existing.maxLevel;
                          
                          // Merge phase (take the higher stage)
                          final existingVal = phaseOrder[existing.phase] ?? 1;
                          final newVal = phaseOrder[finalPhase] ?? 1;
                          final mergedPhase = existingVal > newVal ? existing.phase : finalPhase;

                          grouped[groupKey] = LocationEncounter(
                            pokemonId: pokemonId,
                            pokemonName: pokemonName,
                            minLevel: newMin,
                            maxLevel: newMax,
                            method: methodName,
                            phase: mergedPhase,
                          );
                        } else {
                          grouped[groupKey] = LocationEncounter(
                            pokemonId: pokemonId,
                            pokemonName: pokemonName,
                            minLevel: minLevel,
                            maxLevel: maxLevel,
                            method: methodName,
                            phase: finalPhase,
                          );
                        }
                      }
                    }
                  }
                }
              }

              // Add grouped encounters of this area to the main list
              encountersList.addAll(grouped.values);
            }
          })
        );
      }

      await Future.wait(futures);
      
      // Since same Pokémon and method might exist in multiple areas of the same location,
      // we do a final merge on the entire encountersList as well!
      final Map<String, LocationEncounter> finalGrouped = {};
      final phaseOrder = {'Early Game': 1, 'Mid Game': 2, 'Late Game': 3};
      for (final enc in encountersList) {
        final key = '${enc.pokemonId}_${enc.method}';
        if (finalGrouped.containsKey(key)) {
          final existing = finalGrouped[key]!;
          final newMin = enc.minLevel < existing.minLevel ? enc.minLevel : existing.minLevel;
          final newMax = enc.maxLevel > existing.maxLevel ? enc.maxLevel : existing.maxLevel;
          final existingVal = phaseOrder[existing.phase] ?? 1;
          final newVal = phaseOrder[enc.phase] ?? 1;
          final mergedPhase = existingVal > newVal ? existing.phase : enc.phase;

          finalGrouped[key] = LocationEncounter(
            pokemonId: enc.pokemonId,
            pokemonName: enc.pokemonName,
            minLevel: newMin,
            maxLevel: newMax,
            method: enc.method,
            phase: mergedPhase,
          );
        } else {
          finalGrouped[key] = enc;
        }
      }

      final mergedList = finalGrouped.values.toList();

      // Sort Pokémon by ID
      mergedList.sort((a, b) => a.pokemonId.compareTo(b.pokemonId));

      _encounterCache[cacheKey] = mergedList;
      return mergedList;
    } catch (e, stackTrace) {
      LoggerService.error('Failed to fetch encounters for location $locationName', e, stackTrace);
    }
    return [];
  }

  /// Formats version string to a display name.
  static String formatVersionName(String version) {
    switch (version.toLowerCase()) {
      case 'red': return 'Red';
      case 'blue': return 'Blue';
      case 'yellow': return 'Yellow';
      case 'gold': return 'Gold';
      case 'silver': return 'Silver';
      case 'crystal': return 'Crystal';
      case 'ruby': return 'Ruby';
      case 'sapphire': return 'Sapphire';
      case 'emerald': return 'Emerald';
      case 'firered': return 'FireRed';
      case 'leafgreen': return 'LeafGreen';
      case 'colosseum': return 'Colosseum';
      case 'xd': return 'XD: Gale of Darkness';
      case 'diamond': return 'Diamond';
      case 'pearl': return 'Pearl';
      case 'platinum': return 'Platinum';
      case 'heartgold': return 'HeartGold';
      case 'soulsilver': return 'SoulSilver';
      case 'black': return 'Black';
      case 'white': return 'White';
      case 'black-2': return 'Black 2';
      case 'white-2': return 'White 2';
      case 'x': return 'X';
      case 'y': return 'Y';
      case 'omega-ruby': return 'Omega Ruby';
      case 'alpha-sapphire': return 'Alpha Sapphire';
      case 'sun': return 'Sun';
      case 'moon': return 'Moon';
      case 'ultra-sun': return 'Ultra Sun';
      case 'ultra-moon': return 'Ultra Moon';
      case 'lets-go-pikachu': return 'Let\'s Go Pikachu';
      case 'lets-go-eevee': return 'Let\'s Go Eevee';
      case 'sword': return 'Sword';
      case 'shield': return 'Shield';
      case 'brilliant-diamond': return 'Brilliant Diamond';
      case 'shining-pearl': return 'Shining Pearl';
      case 'legends-arceus': return 'Legends: Arceus';
      case 'scarlet': return 'Scarlet';
      case 'violet': return 'Violet';
      default:
        return version
            .split('-')
            .map((word) => word.isNotEmpty ? '${word[0].toUpperCase()}${word.substring(1)}' : '')
            .join(' ');
    }
  }
}
