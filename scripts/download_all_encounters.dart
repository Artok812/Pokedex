import 'dart:convert';
import 'dart:io';

const String baseUrl = 'https://pokeapi.co/api/v2';

final regions = [
  'kanto',
  'johto',
  'hoenn',
  'sinnoh',
  'unova',
  'kalos',
  'alola',
  'galar',
  'hisui',
  'paldea',
];

String formatGameName(String raw) {
  return raw
      .replaceAll('-', ' ')
      .split(' ')
      .map((w) => w.isNotEmpty ? '${w[0].toUpperCase()}${w.substring(1)}' : '')
      .join(' ');
}

void main() async {
  final client = HttpClient();
  client.maxConnectionsPerHost = 40;

  print('1. Fetching all region location lists...');
  final Map<String, List<String>> regionLocations = {};
  for (final region in regions) {
    try {
      final req = await client.getUrl(Uri.parse('$baseUrl/region/$region'));
      final res = await req.close();
      if (res.statusCode == 200) {
        final body = await res.transform(utf8.decoder).join();
        final json = jsonDecode(body);
        final locs = (json['locations'] as List)
            .map((e) => e['name'] as String)
            .toList();
        locs.sort();
        regionLocations[region] = locs;
        print('  Region $region: ${locs.length} locations');
      }
    } catch (e) {
      print('  Error fetching region $region: $e');
    }
  }

  // Load pokedex.json to map pokemon ID to name
  final pokedexFile = File('assets/data/pokedex.json');
  final pokedexJson = jsonDecode(await pokedexFile.readAsString());
  final pokemonMap = pokedexJson['pokemon'] as Map<String, dynamic>;

  String getPokemonName(int id) {
    final entry = pokemonMap[id.toString()];
    if (entry != null && entry['name'] != null) {
      return entry['name'] as String;
    }
    return 'pokemon-$id';
  }

  print('\n2. Fetching encounters for all 1025 species...');
  final Map<String, dynamic> allPokemonEncounters = {};
  final Map<String, Map<String, List<Map<String, dynamic>>>> locationEncountersIndex = {};

  const totalSpecies = 1025;
  const batchSize = 35;
  int completed = 0;
  int withEncounters = 0;

  for (int i = 1; i <= totalSpecies; i += batchSize) {
    final end = (i + batchSize - 1 <= totalSpecies) ? i + batchSize - 1 : totalSpecies;
    final batchIds = List.generate(end - i + 1, (idx) => i + idx);

    await Future.wait(batchIds.map((id) async {
      try {
        final req = await client.getUrl(Uri.parse('$baseUrl/pokemon/$id/encounters'));
        final res = await req.close();
        if (res.statusCode == 200) {
          final body = await res.transform(utf8.decoder).join();
          final list = jsonDecode(body) as List;
          if (list.isNotEmpty) {
            allPokemonEncounters[id.toString()] = list;
            withEncounters++;

            // Index into locationEncountersIndex
            final pName = getPokemonName(id);
            for (final areaItem in list) {
              final locArea = areaItem['location_area'];
              final rawLocAreaName = locArea['name'] as String;
              final locFormatted = formatGameName(rawLocAreaName);

              // Derive parent location name: e.g. "kanto-route-1-area" -> "kanto-route-1"
              String parentLoc = rawLocAreaName;
              if (parentLoc.endsWith('-area')) {
                parentLoc = parentLoc.substring(0, parentLoc.length - 5);
              }

              final versionDetails = areaItem['version_details'] as List;
              for (final vd in versionDetails) {
                final vName = vd['version']['name'] as String;
                final encDetails = vd['encounter_details'] as List;

                for (final ed in encDetails) {
                  final minL = ed['min_level'] as int;
                  final maxL = ed['max_level'] as int;
                  final method = formatGameName(ed['method']['name'] as String);

                  String phase = 'Early Game';
                  if (minL <= 20) {
                    phase = 'Early Game';
                  } else if (minL <= 40) {
                    phase = 'Mid Game';
                  } else {
                    phase = 'Late Game';
                  }

                  final encObj = {
                    'pokemonId': id,
                    'pokemonName': pName,
                    'minLevel': minL,
                    'maxLevel': maxL,
                    'method': method,
                    'phase': phase,
                    'area': locFormatted,
                  };

                  // Index under parentLoc, rawLocAreaName, and locFormatted
                  for (final key in [parentLoc, rawLocAreaName, locFormatted]) {
                    locationEncountersIndex
                        .putIfAbsent(key, () => {})
                        .putIfAbsent(vName, () => [])
                        .add(encObj);
                  }
                }
              }
            }
          }
        }
      } catch (e) {
        // Ignore single failure
      }
    }));

    completed += batchIds.length;
    stdout.write('\r  Fetched $completed / $totalSpecies species ($withEncounters with wild encounters)...');
  }

  print('\n\n3. Saving to assets/data/encounters.json...');
  final outputData = {
    'regions': regionLocations,
    'encounters': allPokemonEncounters,
    'location_encounters': locationEncountersIndex,
  };

  final outFile = File('assets/data/encounters.json');
  await outFile.writeAsString(jsonEncode(outputData));
  print('Saved encounters.json! Size: ${(outFile.lengthSync() / (1024 * 1024)).toStringAsFixed(2)} MB');
}
