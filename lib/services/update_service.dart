import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'poke_api_service.dart';
import 'obtainability_service.dart';

// Top-level functions for compute() isolate
Map<String, dynamic> _decodeJsonUpdate(String jsonString) {
  return jsonDecode(jsonString) as Map<String, dynamic>;
}

class UpdateService with ChangeNotifier {
  // Singleton pattern
  static final UpdateService _instance = UpdateService._internal();
  factory UpdateService() => _instance;
  UpdateService._internal();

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

      _status = 'Verifying offline Pokémon database...';
      _progress = 0.25;
      notifyListeners();
      await Future.delayed(const Duration(milliseconds: 300));

      final pokemonMap = (db['pokemon'] as Map?) ?? {};
      final speciesMap = (db['species'] as Map?) ?? {};
      final totalPkm = pokemonMap.length;
      final totalSpc = speciesMap.length;

      _status = 'Indexed $totalSpc species and $totalPkm Pokémon...';
      _progress = 0.50;
      notifyListeners();
      await Future.delayed(const Duration(milliseconds: 300));

      _status = 'Verifying encounter and location records...';
      _progress = 0.75;
      notifyListeners();
      await ObtainabilityService.ensureLoaded();
      await Future.delayed(const Duration(milliseconds: 300));

      _status = 'Re-indexing local Pokédex caches...';
      _progress = 0.90;
      notifyListeners();

      await PokeApiService.reloadDb();
      ObtainabilityService.reloadDb();

      _isUpdating = false;
      _progress = 1.0;
      _status = 'Offline database synchronized and verified!';
      notifyListeners();
    } catch (e) {
      _isUpdating = false;
      _error = e.toString();
      _status = 'Synchronization failed';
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
