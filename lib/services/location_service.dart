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

  /// Fetches all locations in a region, with local memory caching.
  static Future<List<String>> fetchLocationsForRegion(String regionName) async {
    if (_regionLocationsCache.containsKey(regionName)) {
      return _regionLocationsCache[regionName]!;
    }
    try {
      final db = await ObtainabilityService.ensureLoaded();
      final regions = db['regions'] as Map<String, dynamic>?;
      if (regions != null && regions.containsKey(regionName)) {
        final list = (regions[regionName] as List).cast<String>().toList();
        list.sort();
        _regionLocationsCache[regionName] = list;
        return list;
      }
    } catch (e, stackTrace) {
      LoggerService.error('Failed to get offline locations for region $regionName', e, stackTrace);
    }
    return [];
  }

  /// Preloads the search index by pulling the location names of all regions.
  static Future<List<SearchResultLocation>> getOrPreloadSearchIndex() async {
    if (_allSearchLocationsCache != null) {
      return _allSearchLocationsCache!;
    }
    if (_isPreloadingSearchIndex) {
      return [];
    }
    _isPreloadingSearchIndex = true;
    final List<SearchResultLocation> list = [];

    try {
      final db = await ObtainabilityService.ensureLoaded();
      final regions = db['regions'] as Map<String, dynamic>? ?? {};

      for (final region in regionToVersions.keys) {
        final locations = (regions[region] as List?)?.cast<String>() ?? [];
        final versions = regionToVersions[region] ?? [];
        for (final locName in locations) {
          for (final ver in versions) {
            list.add(SearchResultLocation(
              locationName: locName,
              gameVersion: ver,
              region: region,
            ));
          }
        }
      }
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

    try {
      final db = await ObtainabilityService.ensureLoaded();
      final locEncMap = db['location_encounters'] as Map<String, dynamic>?;
      if (locEncMap == null) return [];

      final normKey = locationName.toLowerCase().replaceAll(' ', '-').replaceAll('\'', '');
      final candidateKeys = [
        locationName,
        normKey,
        '$normKey-area',
        if (normKey.endsWith('-area')) normKey.substring(0, normKey.length - 5),
      ];

      Map<String, dynamic>? versionMap;
      for (final k in candidateKeys) {
        if (locEncMap.containsKey(k)) {
          versionMap = locEncMap[k] as Map<String, dynamic>?;
          break;
        }
      }

      if (versionMap == null) {
        for (final entry in locEncMap.entries) {
          if (entry.key.toLowerCase() == normKey || entry.key.toLowerCase().contains(normKey)) {
            versionMap = entry.value as Map<String, dynamic>?;
            break;
          }
        }
      }

      if (versionMap == null) return [];

      final encList = versionMap[gameVersion] as List? ?? [];
      final List<LocationEncounter> encountersList = [];

      for (final enc in encList) {
        encountersList.add(LocationEncounter(
          pokemonId: enc['id'] as int,
          pokemonName: enc['name'] as String,
          minLevel: enc['min'] as int,
          maxLevel: enc['max'] as int,
          method: enc['method'] as String,
          phase: enc['phase'] as String? ?? 'Mid Game',
        ));
      }

      encountersList.sort((a, b) => a.pokemonId.compareTo(b.pokemonId));
      _encounterCache[cacheKey] = encountersList;
      return encountersList;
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
