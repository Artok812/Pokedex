import 'dart:convert';
import 'dart:io';

void main() async {
  print('Optimizing encounters.json...');
  final file = File('assets/data/encounters.json');
  if (!await file.exists()) {
    print('File not found!');
    return;
  }

  final data = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
  final rawEncounters = data['encounters'] as Map<String, dynamic>;
  final regions = data['regions'] as Map<String, dynamic>;
  final rawLocationEncounters = data['location_encounters'] as Map<String, dynamic>;

  // 1. Minify pokemon encounters: keep only location_area name, version name, min_level, max_level, method
  final Map<String, dynamic> minifiedEncounters = {};
  for (final entry in rawEncounters.entries) {
    final list = entry.value as List;
    final minList = list.map((item) {
      final locName = item['location_area']?['name'] ?? '';
      final versionDetails = (item['version_details'] as List? ?? []).map((vd) {
        final vName = vd['version']?['name'] ?? '';
        final details = (vd['encounter_details'] as List? ?? []).map((ed) {
          return {
            'min': ed['min_level'] ?? 1,
            'max': ed['max_level'] ?? 1,
            'method': ed['method']?['name'] ?? 'walk',
          };
        }).toList();
        return {
          'version': vName,
          'details': details,
        };
      }).toList();
      return {
        'location': locName,
        'versions': versionDetails,
      };
    }).toList();
    minifiedEncounters[entry.key] = minList;
  }

  // 2. Minify location encounters: deduplicate identical pokemon encounters in the same area/version
  final Map<String, dynamic> minifiedLocationEncounters = {};
  for (final locEntry in rawLocationEncounters.entries) {
    final locKey = locEntry.key;
    final versionMap = locEntry.value as Map<String, dynamic>;
    final Map<String, List<Map<String, dynamic>>> newVersionMap = {};

    for (final verEntry in versionMap.entries) {
      final vKey = verEntry.key;
      final encList = verEntry.value as List;

      // Deduplicate by pokemonId and method
      final Map<String, Map<String, dynamic>> deduped = {};
      for (final rawEnc in encList) {
        final pId = rawEnc['pokemonId'] as int;
        final pName = rawEnc['pokemonName'] as String;
        final minL = rawEnc['minLevel'] as int;
        final maxL = rawEnc['maxLevel'] as int;
        final method = rawEnc['method'] as String;
        final phase = rawEnc['phase'] as String;

        final key = '${pId}_$method';
        if (deduped.containsKey(key)) {
          final existing = deduped[key]!;
          if (minL < (existing['min'] as int)) existing['min'] = minL;
          if (maxL > (existing['max'] as int)) existing['max'] = maxL;
        } else {
          deduped[key] = {
            'id': pId,
            'name': pName,
            'min': minL,
            'max': maxL,
            'method': method,
            'phase': phase,
          };
        }
      }
      newVersionMap[vKey] = deduped.values.toList();
    }
    minifiedLocationEncounters[locKey] = newVersionMap;
  }

  final minifiedData = {
    'regions': regions,
    'encounters': minifiedEncounters,
    'location_encounters': minifiedLocationEncounters,
  };

  final minJson = jsonEncode(minifiedData);
  await file.writeAsString(minJson);
  print('Optimized encounters.json size: ${(file.lengthSync() / (1024 * 1024)).toStringAsFixed(2)} MB');
}
