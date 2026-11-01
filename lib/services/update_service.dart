import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'poke_api_service.dart';

// Top-level functions for compute() isolate
Map<String, dynamic> _decodeJsonUpdate(String jsonString) {
  return jsonDecode(jsonString) as Map<String, dynamic>;
}

String _encodeJsonUpdate(Map<String, dynamic> data) {
  return jsonEncode(data);
}

class UpdateService with ChangeNotifier {
  // Singleton pattern
  static final UpdateService _instance = UpdateService._internal();
  factory UpdateService() => _instance;
  UpdateService._internal();

  static Future<Uint8List> _resizeImageBytes(Uint8List bytes, int targetWidth, int targetHeight) async {
    try {
      final ui.Codec codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: targetWidth,
        targetHeight: targetHeight,
      );
      final ui.FrameInfo fi = await codec.getNextFrame();
      final ByteData? data = await fi.image.toByteData(format: ui.ImageByteFormat.png);
      if (data != null) {
        return data.buffer.asUint8List();
      }
    } catch (e) {
      debugPrint('Error resizing image: $e');
    }
    return bytes;
  }

  static const String _baseUrl = 'https://pokeapi.co/api/v2';

  bool _isUpdating = false;
  double _progress = 0.0;
  String _status = '';
  String? _error;

  bool get isUpdating => _isUpdating;
  double get progress => _progress;
  String get status => _status;
  String? get error => _error;

  /// Starts the database update in the background.
  Future<void> startUpdate() async {
    if (_isUpdating) return;
    _isUpdating = true;
    _progress = 0.0;
    _status = 'Initializing...';
    _error = null;
    notifyListeners();

    // Run the actual update asynchronously
    _runUpdateInBackground();
  }

  void resetState() {
    _isUpdating = false;
    _progress = 0.0;
    _status = '';
    _error = null;
    notifyListeners();
  }

  Future<void> _runUpdateInBackground() async {
    try {
      File? dataFile;
      Directory? imagesDir;

      try {
        final docsDir = await getApplicationDocumentsDirectory();
        dataFile = File(p.join(docsDir.path, 'pokedex.json'));
        imagesDir = Directory(p.join(docsDir.path, 'images', 'pokemon'));

        if (!await imagesDir.exists()) {
          await imagesDir.create(recursive: true);
        }
      } catch (e) {
        // Ignore
      }

      // Load existing local DB or fallback to bundled DB
      Map<String, dynamic> db = {};
      
      // First try to load from Hive
      try {
        final box = await Hive.openBox<String>('pokedex_db');
        final jsonString = box.get('pokedex_json');
        if (jsonString != null) {
          db = await compute(_decodeJsonUpdate, jsonString);
        }
      } catch (e) {
        // Ignore
      }

      // Try file system if not in Hive
      if (db.isEmpty && dataFile != null) {
        try {
          if (await dataFile.exists()) {
            final jsonString = await dataFile.readAsString();
            db = await compute(_decodeJsonUpdate, jsonString);
          }
        } catch (e) {
          // Ignore
        }
      }

      // Fallback to bundled DB
      if (db.isEmpty) {
        final jsonString = await rootBundle.loadString('assets/data/pokedex.json');
        db = await compute(_decodeJsonUpdate, jsonString);
      }

      // Ensure sections exist in DB
      if (db['pokemon'] == null) db['pokemon'] = {};
      if (db['species'] == null) db['species'] = {};
      if (db['evolution_chains'] == null) db['evolution_chains'] = {};
      if (db['abilities'] == null) db['abilities'] = {};
      if (db['types_map'] == null) db['types_map'] = {};

      _status = 'Fetching latest list...';
      notifyListeners();

      // Fetch latest list (limit 2000 to ensure we get megas & regional varieties which start at ID 10001+)
      final listRes = await http.get(Uri.parse('$_baseUrl/pokemon?limit=2000'));
      if (listRes.statusCode != 200) throw Exception('Failed to fetch pokemon list from server');
      
      final allPokemonData = jsonDecode(listRes.body);
      final results = allPokemonData['results'] as List;
      db['all_pokemon'] = allPokemonData;
      
      final total = results.length;
      int completedCount = 0;
      int newlyUpdatedCount = 0;

      // Active futures map to prevent redundant concurrent fetches for same species or evolution chain
      final activeSpeciesFetches = <String, Future<void>>{};
      final activeEvoFetches = <String, Future<void>>{};

      // Process in concurrent batches of 20
      const int batchSize = 20;

      Future<void> saveDbProgress() async {
        String encoded;
        try {
          encoded = await compute(_encodeJsonUpdate, Map<String, dynamic>.from(db));
        } catch (e) {
          return;
        }
        try {
          final box = await Hive.openBox<String>('pokedex_db');
          await box.put('pokedex_json', encoded);
        } catch (e) {
          // Ignore
        }
        if (dataFile != null) {
          try {
            await dataFile.writeAsString(encoded);
          } catch (e) {
            // Ignore
          }
        }
      }

      Future<void> processPokemon(dynamic item) async {
        final name = item['name'] as String;
        final urlStr = item['url'] as String;
        final segments = Uri.parse(urlStr).pathSegments;
        final idStr = segments[segments.length - 2];
        final idInt = int.tryParse(idStr);

        // 1. Download image if missing locally
        if (imagesDir != null) {
          final imgFile = File(p.join(imagesDir.path, '$idStr.png'));
          if (!await imgFile.exists()) {
            final imgUrl = 'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/other/official-artwork/$idStr.png';
            try {
              final imgRes = await http.get(Uri.parse(imgUrl)).timeout(const Duration(seconds: 10));
              if (imgRes.statusCode == 200) {
                final resizedBytes = await _resizeImageBytes(imgRes.bodyBytes, 150, 150);
                await imgFile.writeAsBytes(resizedBytes);
                if (idInt != null) markImageAvailable(idInt);
              }
            } catch (e) {
              // Ignore image download errors to avoid blocking the whole update
            }
          } else {
            if (idInt != null) markImageAvailable(idInt);
          }
        }

        // 2. Fetch Pokemon details if missing
        Map<String, dynamic>? pkData;
        if (db['pokemon'][name] == null || db['pokemon'][idStr] == null) {
          try {
            final pkRes = await http.get(Uri.parse('$_baseUrl/pokemon/$idStr')).timeout(const Duration(seconds: 15));
            if (pkRes.statusCode == 200) {
              final Map<String, dynamic> fetchedData = await compute(_decodeJsonUpdate, pkRes.body);
              pkData = fetchedData;
              db['pokemon'][name] = fetchedData;
              db['pokemon'][idStr] = fetchedData; // Key by both name and ID string
              
              // Map types
              final types = (fetchedData['types'] as List).map((t) => t['type']['name'] as String).toList();
              db['types_map'][name] = types;
              db['types_map'][idStr] = types; // Key by both name and ID string
              
              newlyUpdatedCount++;
            }
          } catch (e) {
            // Ignore
          }
        } else {
          pkData = db['pokemon'][name] ?? db['pokemon'][idStr];
        }

        // 3. Fetch Species if missing
        if (pkData != null) {
          final speciesUrl = pkData['species']?['url'] as String? ?? '';
          if (speciesUrl.isNotEmpty) {
            final spSegments = Uri.parse(speciesUrl).pathSegments;
            final speciesIdStr = spSegments[spSegments.length - 2];
            
            if (db['species'][speciesIdStr] == null) {
              // Deduplicate species fetching
              if (!activeSpeciesFetches.containsKey(speciesIdStr)) {
                activeSpeciesFetches[speciesIdStr] = () async {
                  try {
                    final spRes = await http.get(Uri.parse(speciesUrl)).timeout(const Duration(seconds: 15));
                    if (spRes.statusCode == 200) {
                      final spData = await compute(_decodeJsonUpdate, spRes.body);
                      db['species'][speciesIdStr] = spData;
                      newlyUpdatedCount++;
                    }
                  } catch (e) {
                    // Ignore
                  }
                }();
              }
              await activeSpeciesFetches[speciesIdStr];
            }

            // 4. Fetch Evolution Chain if missing
            final speciesData = db['species'][speciesIdStr];
            if (speciesData != null && speciesData['evolution_chain'] != null) {
              final evoUrlStr = speciesData['evolution_chain']['url'] as String;
              final evoSegments = Uri.parse(evoUrlStr).pathSegments;
              final evoId = evoSegments[evoSegments.length - 2];
              
              if (db['evolution_chains'][evoId] == null) {
                // Deduplicate evolution chain fetching
                if (!activeEvoFetches.containsKey(evoId)) {
                  activeEvoFetches[evoId] = () async {
                    try {
                      final evRes = await http.get(Uri.parse(evoUrlStr)).timeout(const Duration(seconds: 15));
                      if (evRes.statusCode == 200) {
                        db['evolution_chains'][evoId] = await compute(_decodeJsonUpdate, evRes.body);
                        newlyUpdatedCount++;
                      }
                    } catch (e) {
                      // Ignore
                    }
                  }();
                }
                await activeEvoFetches[evoId];
              }
            }
          }
        }

        completedCount++;
        _progress = 0.05 + ((completedCount / total) * 0.93);
        _status = 'Updating $name ($completedCount/$total)...';
        notifyListeners();

        // Periodically save to avoid losing data if interrupted
        if (newlyUpdatedCount > 0 && newlyUpdatedCount % 30 == 0) {
          await saveDbProgress();
          newlyUpdatedCount = 0;
        }
      }

      for (int i = 0; i < total; i += batchSize) {
        final end = (i + batchSize < total) ? i + batchSize : total;
        final batch = results.sublist(i, end);
        await Future.wait(batch.map((item) => processPokemon(item)));
      }

      _status = 'Saving database...';
      _progress = 0.98;
      notifyListeners();

      await saveDbProgress();
      await PokeApiService.reloadDb();

      _isUpdating = false;
      _progress = 1.0;
      _status = 'Update complete!';
      notifyListeners();
    } catch (e) {
      _isUpdating = false;
      _error = e.toString();
      _status = 'Update failed';
      notifyListeners();
    }
  }

  /// Updates the database JSON and downloads missing images. (Backward compatible signature)
  Future<void> updateDatabase({required Function(String, double) onProgress}) async {
    await startUpdate();
    while (_isUpdating) {
      onProgress(_status, _progress);
      await Future.delayed(const Duration(milliseconds: 200));
    }
    if (_error != null) {
      onProgress('Update failed: $_error', 0.0);
      throw Exception(_error);
    } else {
      onProgress('Update complete!', 1.0);
    }
  }

  static String? _localImagesPath;
  static final Set<int> _availableImageIds = {};

  static Future<void> initializeLocalImagesPath() async {
    if (kIsWeb) return;
    try {
      final docsDir = await getApplicationDocumentsDirectory();
      _localImagesPath = p.join(docsDir.path, 'images', 'pokemon');
      final dir = Directory(_localImagesPath!);
      if (await dir.exists()) {
        final entities = await dir.list().toList();
        for (final entity in entities) {
          if (entity is File) {
            final filename = p.basename(entity.path);
            if (filename.endsWith('.png')) {
              final idStr = filename.substring(0, filename.length - 4);
              final id = int.tryParse(idStr);
              if (id != null) {
                _availableImageIds.add(id);
              }
            }
          }
        }
      }
    } catch (e) {
      // Ignore
    }
  }

  static void markImageAvailable(int id) {
    _availableImageIds.add(id);
  }

  static File? getLocalImageSync(int id) {
    if (kIsWeb || _localImagesPath == null || !_availableImageIds.contains(id)) return null;
    return File(p.join(_localImagesPath!, '$id.png'));
  }

  /// Helper to get the local image path for a Pokemon ID
  static Future<File?> getLocalImage(int id) async {
    if (kIsWeb) return null;
    if (_availableImageIds.contains(id) && _localImagesPath != null) {
      return File(p.join(_localImagesPath!, '$id.png'));
    }
    if (_localImagesPath != null) {
      final imgFile = File(p.join(_localImagesPath!, '$id.png'));
      if (await imgFile.exists()) {
        _availableImageIds.add(id);
        return imgFile;
      }
      return null;
    }
    try {
      final docsDir = await getApplicationDocumentsDirectory();
      final imgFile = File(p.join(docsDir.path, 'images', 'pokemon', '$id.png'));
      if (await imgFile.exists()) {
        _availableImageIds.add(id);
        return imgFile;
      }
    } catch (e) {
      // Ignore
    }
    return null;
  }
}
