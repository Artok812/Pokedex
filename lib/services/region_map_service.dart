import '../data/region_map_data.dart';
import 'location_service.dart';

class RegionMapService {
  /// Fetch region map data for a given region key (e.g. 'kanto', 'johto', etc.).
  static RegionMapData? getRegionMap(String regionId) {
    final key = regionId.toLowerCase().trim();
    return RegionMapData.allRegions[key];
  }

  /// Get appropriate region map key for a specific game version string.
  static String getRegionIdForGame(String gameVersion) {
    final region = LocationService.getRegionForVersion(gameVersion);
    return region ?? 'kanto';
  }

  /// Find a specific pin in a region map by PokéAPI location name or pin ID.
  static LocationPin? findPinForLocation(String regionId, String locationName) {
    final mapData = getRegionMap(regionId);
    if (mapData == null) return null;

    final normalized = locationName.toLowerCase().replaceAll(' ', '-').replaceAll('\'', '');
    for (final pin in mapData.pins) {
      if (pin.id.toLowerCase() == normalized) return pin;
      for (final key in pin.pokeApiKeys) {
        final keyNorm = key.toLowerCase();
        if (normalized == keyNorm || normalized.contains(keyNorm) || keyNorm.contains(normalized)) {
          return pin;
        }
      }
    }
    return null;
  }

  /// Find pins in a region map that match any of the given location name keys.
  static Set<String> getMatchingPinIds({
    required String regionId,
    required List<String> locationNames,
  }) {
    final mapData = getRegionMap(regionId);
    if (mapData == null) return {};

    final Set<String> matchedPinIds = {};
    for (final locName in locationNames) {
      final normalizedLoc = locName.toLowerCase().replaceAll(' ', '-').replaceAll('\'', '');
      for (final pin in mapData.pins) {
        for (final key in pin.pokeApiKeys) {
          final normalizedKey = key.toLowerCase();
          if (normalizedLoc.contains(normalizedKey) || normalizedKey.contains(normalizedLoc)) {
            matchedPinIds.add(pin.id);
            break;
          }
        }
      }
    }
    return matchedPinIds;
  }
}
