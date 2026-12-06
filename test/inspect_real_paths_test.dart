import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Inspect backup boxes keys', () async {
    final file = File('D:/desktop/pokedex_backup.json');
    if (!await file.exists()) {
      return;
    }
    final content = await file.readAsString();
    final Map<String, dynamic> decoded = jsonDecode(content);
    
    print('Top-level keys: ${decoded.keys.toList()}');
    if (decoded.containsKey('boxes')) {
      final boxes = decoded['boxes'] as Map;
      print('Boxes keys: ${boxes.keys.toList()}');
      for (final boxName in boxes.keys) {
        final boxData = boxes[boxName] as Map;
        print('  $boxName item count: ${boxData.length}');
        print('  $boxName sample keys: ${boxData.keys.take(5).toList()}');
      }
    } else {
      print('NO "boxes" key found!');
    }
  });
}
