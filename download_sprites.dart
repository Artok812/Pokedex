import 'dart:io';

void main() async {
  final targetDir = Directory('assets/images/pokemon');
  if (!await targetDir.exists()) {
    await targetDir.create(recursive: true);
  }

  final client = HttpClient();
  client.connectionTimeout = const Duration(seconds: 10);

  final List<int> ids = List.generate(1025 - 152 + 1, (i) => i + 152);
  print('Starting sprite download for ${ids.length} Pokemon...');

  // Download in batches of 40 for speed
  const int batchSize = 40;
  for (int i = 0; i < ids.length; i += batchSize) {
    final end = (i + batchSize < ids.length) ? i + batchSize : ids.length;
    final batch = ids.sublist(i, end);
    print('Downloading batch ${i ~/ batchSize + 1} / ${(ids.length / batchSize).ceil()}...');
    await Future.wait(batch.map((id) => downloadSprite(client, id)));
  }

  client.close();
  print('Sprite download complete!');
}

Future<void> downloadSprite(HttpClient client, int id) async {
  final file = File('assets/images/pokemon/$id.png');
  if (await file.exists()) {
    return;
  }

  final url = 'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/$id.png';
  try {
    final request = await client.getUrl(Uri.parse(url));
    final response = await request.close();
    if (response.statusCode == 200) {
      final bytes = await response.fold<List<int>>([], (list, element) => list..addAll(element));
      await file.writeAsBytes(bytes);
    } else {
      print('Failed to download sprite for $id (status code ${response.statusCode})');
    }
  } catch (e) {
    print('Error downloading sprite for $id: $e');
  }
}
