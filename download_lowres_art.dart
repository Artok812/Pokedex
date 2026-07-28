import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:image/image.dart' as img;

void main() async {
  final targetDir = Directory('assets/images/pokemon');
  if (!await targetDir.exists()) {
    await targetDir.create(recursive: true);
  }

  final client = HttpClient();
  client.connectionTimeout = const Duration(seconds: 15);

  final dbFile = File('assets/data/pokedex.json');
  final Set<int> idSet = {};

  if (await dbFile.exists()) {
    final Map<String, dynamic> db = jsonDecode(await dbFile.readAsString());
    final results = (db['all_pokemon']?['results'] ?? db['results']) as List? ?? [];
    for (var item in results) {
      if (item is Map && item['url'] != null) {
        final url = item['url'] as String;
        final segments = url.split('/').where((s) => s.isNotEmpty).toList();
        if (segments.isNotEmpty) {
          final id = int.tryParse(segments.last);
          if (id != null) idSet.add(id);
        }
      }
    }
  }

  for (int i = 1; i <= 1025; i++) {
    idSet.add(i);
  }

  final List<int> ids = idSet.toList()..sort();
  print('Starting low-res official artwork downloader and resizer for ${ids.length} Pokemon...');

  // Download and resize in batches of 20 to avoid socket/memory exhaustion
  const int batchSize = 20;
  for (int i = 0; i < ids.length; i += batchSize) {
    final end = (i + batchSize < ids.length) ? i + batchSize : ids.length;
    final batch = ids.sublist(i, end);
    print('Processing batch ${i ~/ batchSize + 1} / ${(ids.length / batchSize).ceil()}...');
    await Future.wait(batch.map((id) => processPokemonArt(client, id)));
  }

  client.close();
  print('Low-res official artwork prepackaging complete!');
}

Future<void> processPokemonArt(HttpClient client, int id) async {
  final file = File('assets/images/pokemon/$id.png');
  
  // Overwrite existing if it's not a low-res resized artwork.
  // Resized low-res artworks are usually between 5KB and 35KB.
  // Sprites are ~2KB, original artwork are >100KB.
  if (await file.exists()) {
    final length = await file.length();
    if (length > 5000 && length < 35000) {
      // Already a low-res official artwork, skip
      return;
    }
  }

  final url = 'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/other/official-artwork/$id.png';
  try {
    final request = await client.getUrl(Uri.parse(url));
    final response = await request.close();
    if (response.statusCode == 200) {
      final bytes = await response.fold<List<int>>([], (list, element) => list..addAll(element));
      
      final image = img.decodeImage(Uint8List.fromList(bytes));
      if (image != null) {
        final thumbnail = img.copyResize(image, width: 150, height: 150);
        final pngBytes = img.encodePng(thumbnail);
        await file.writeAsBytes(pngBytes);
      } else {
        print('Failed to decode image for $id');
      }
    } else {
      print('Failed to download artwork for $id (status code ${response.statusCode})');
    }
  } catch (e) {
    print('Error processing artwork for $id: $e');
  }
}
