import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Test _buildMovesToPokemonMap speed and results', () async {
    final stopwatch = Stopwatch()..start();
    final file = File('assets/data/pokedex.json');
    final content = await file.readAsString();
    final db = jsonDecode(content) as Map<String, dynamic>;
    final pokemonMap = db['pokemon'] as Map<String, dynamic>? ?? {};

    final Map<String, List<Map<String, dynamic>>> movesMap = {};

    pokemonMap.forEach((pokemonKey, pData) {
      if (pData is Map) {
        final name = pData['name'] as String? ?? pokemonKey;
        final id = pData['id'] as int? ?? 1;
        final moves = pData['moves'] as List? ?? [];
        for (var m in moves) {
          if (m is Map && m['move'] is Map) {
            final moveName = m['move']['name'] as String? ?? '';
            final cleanMove = moveName.toLowerCase().trim().replaceAll(' ', '-');
            movesMap.putIfAbsent(cleanMove, () => []);
            movesMap[cleanMove]!.add({
              'name': name,
              'url': 'https://pokeapi.co/api/v2/pokemon/$id/',
            });
          }
        }
      }
    });

    stopwatch.stop();
    print('Mapped ${movesMap.length} moves in ${stopwatch.elapsedMilliseconds} ms');
    print('Thunderbolt pokemon count: ${movesMap['thunderbolt']?.length}');
    print('First 3 pokemon for Thunderbolt: ${movesMap['thunderbolt']?.take(3).toList()}');
  });
}
