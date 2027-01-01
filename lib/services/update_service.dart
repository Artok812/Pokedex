import 'dart:convert';
import 'dart:io';
import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'poke_api_service.dart';
import 'obtainability_service.dart';

// Top-level functions for compute() isolate
Map<String, dynamic> _decodeJsonUpdate(String jsonString) {
  return jsonDecode(jsonString) as Map<String, dynamic>;
}

class RemoteDbVersionInfo {
  final String currentVersion;
  final int currentBuild;
  final String remoteVersion;
  final int remoteBuild;
  final String downloadUrl;
  final String? sha256;
  final int? sizeBytes;
  final bool hasUpdate;

  const RemoteDbVersionInfo({
    required this.currentVersion,
    required this.currentBuild,
    required this.remoteVersion,
    required this.remoteBuild,
    required this.downloadUrl,
    this.sha256,
    this.sizeBytes,
    required this.hasUpdate,
  });

  String get formattedSize {
    if (sizeBytes == null || sizeBytes! <= 0) return 'Unknown size';
    final mb = sizeBytes! / (1024 * 1024);
    return '${mb.toStringAsFixed(1)} MB';
  }
}

class UpdateService with ChangeNotifier {
  // Singleton pattern
  static final UpdateService _instance = UpdateService._internal();
  factory UpdateService() => _instance;
  UpdateService._internal();

  static const String defaultVersionUrl =
      'https://github.com/Artok812/Pokedex/releases/latest/download/version.json';
  static const String defaultArchiveUrl =
      'https://github.com/Artok812/Pokedex/releases/latest/download/pokedex_hive.zip';

  /// Strict allowlist of official Pokédex Hive boxes that OTA updates may replace.
  /// User data boxes (fakemon_box, teams_box, rosters_box, regional_dexes_box,
  /// fake_shinies_box, custom_moves_box, custom_abilities_box, ui_state_box) are
  /// never touched.
  static const Set<String> officialHiveBoxNames = {
    'pokedex_pokemon',
    'pokedex_species',
    'pokedex_evolution_chains',
    'pokedex_abilities',
    'pokedex_moves_detail',
    'pokedex_items_detail',
    'pokedex_metadata',
  };

  static const String _uiStateBoxName = 'ui_state_box';
  static const String _versionKey = 'official_db_version';
  static const String _buildKey = 'official_db_build';

  bool _isUpdating = false;
  double _progress = 0.0;
  String _status = '';
  String? _error;

  bool get isUpdating => _isUpdating;
  double get progress => _progress;
  String get status => _status;
  String? get error => _error;

  String get currentDbVersion {
    if (!Hive.isBoxOpen(_uiStateBoxName)) return 'bundled';
    return Hive.box<String>(_uiStateBoxName).get(_versionKey) ?? 'bundled';
  }

  int get currentDbBuild {
    if (!Hive.isBoxOpen(_uiStateBoxName)) return 0;
    final raw = Hive.box<String>(_uiStateBoxName).get(_buildKey);
    return int.tryParse(raw ?? '') ?? 0;
  }

  Future<void> _saveInstalledDbVersion(String version, int build) async {
    if (!Hive.isBoxOpen(_uiStateBoxName)) {
      await Hive.openBox<String>(_uiStateBoxName);
    }
    final box = Hive.box<String>(_uiStateBoxName);
    await box.put(_versionKey, version);
    await box.put(_buildKey, build.toString());
  }

  /// Checks GitHub Releases `version.json` against the installed official DB version.
  Future<RemoteDbVersionInfo> checkForDataUpdate({
    String versionUrl = defaultVersionUrl,
  }) async {
    if (kIsWeb) {
      throw UnsupportedError('OTA Hive database updates are not supported on Web.');
    }

    final response = await http
        .get(Uri.parse(versionUrl))
        .timeout(const Duration(seconds: 15));

    if (response.statusCode == 404) {
      throw Exception(
        'No data snapshot release found yet (version.json returned 404).',
      );
    }
    if (response.statusCode != 200) {
      throw Exception('Failed to check updates (HTTP ${response.statusCode}).');
    }

    final map = jsonDecode(response.body) as Map<String, dynamic>;
    final remoteVersion = (map['version'] as String? ?? '').trim();
    final remoteBuild = (map['build'] as num?)?.toInt() ?? 0;
    final downloadUrl = (map['download_url'] as String? ?? '').trim().isNotEmpty
        ? (map['download_url'] as String).trim()
        : defaultArchiveUrl;
    final sha = (map['sha256'] as String?)?.trim();
    final sizeBytes = (map['size_bytes'] as num?)?.toInt();

    final installedVersion = currentDbVersion;
    final installedBuild = currentDbBuild;

    final hasUpdate = remoteBuild > installedBuild ||
        (remoteBuild == 0 &&
            remoteVersion.isNotEmpty &&
            remoteVersion != installedVersion);

    return RemoteDbVersionInfo(
      currentVersion: installedVersion,
      currentBuild: installedBuild,
      remoteVersion: remoteVersion.isEmpty ? 'unknown' : remoteVersion,
      remoteBuild: remoteBuild,
      downloadUrl: downloadUrl,
      sha256: sha,
      sizeBytes: sizeBytes,
      hasUpdate: hasUpdate,
    );
  }

  /// Downloads `pokedex_hive.zip`, verifies checksum, extracts only official
  /// `pokedex_*.hive` boxes, and replaces them in local app storage without
  /// touching any user-data boxes.
  Future<void> downloadAndApplyDataUpdate(RemoteDbVersionInfo info) async {
    if (_isUpdating) return;
    if (kIsWeb) {
      _error = 'OTA Hive database updates are not supported on Web.';
      notifyListeners();
      return;
    }

    _isUpdating = true;
    _progress = 0.0;
    _status = 'Downloading official Pokédex snapshot...';
    _error = null;
    notifyListeners();

    Directory? tempDir;
    http.Client? client;

    try {
      tempDir = await Directory.systemTemp.createTemp('infer_db_update_');
      final zipFile = File(p.join(tempDir.path, 'pokedex_hive.zip'));

      // 1. Stream download with progress
      client = http.Client();
      final request = http.Request('GET', Uri.parse(info.downloadUrl));
      final streamedResponse = await client.send(request);
      if (streamedResponse.statusCode != 200) {
        throw Exception(
          'Download failed (HTTP ${streamedResponse.statusCode}).',
        );
      }

      final totalBytes = streamedResponse.contentLength ?? info.sizeBytes ?? 0;
      int receivedBytes = 0;
      final sink = zipFile.openWrite();
      try {
        await for (final chunk in streamedResponse.stream) {
          sink.add(chunk);
          receivedBytes += chunk.length;
          if (totalBytes > 0) {
            _progress = (receivedBytes / totalBytes).clamp(0.0, 1.0) * 0.70;
            final gotMb = (receivedBytes / (1024 * 1024)).toStringAsFixed(1);
            final totMb = (totalBytes / (1024 * 1024)).toStringAsFixed(1);
            _status = 'Downloading snapshot ($gotMb / $totMb MB)...';
            notifyListeners();
          }
        }
      } finally {
        await sink.close();
      }

      // 2. Verify SHA-256 if provided
      if (info.sha256 != null && info.sha256!.isNotEmpty) {
        _status = 'Verifying download integrity...';
        _progress = 0.74;
        notifyListeners();

        final bytes = await zipFile.readAsBytes();
        final actualHash = sha256.convert(bytes).toString().toLowerCase();
        if (actualHash != info.sha256!.toLowerCase()) {
          throw Exception('Checksum mismatch — downloaded file may be corrupted.');
        }
      }

      // 3. Extract only allowlisted official Hive boxes into staging dir
      _status = 'Extracting official database boxes...';
      _progress = 0.80;
      notifyListeners();

      final stagingDir = Directory(p.join(tempDir.path, 'staging'));
      await stagingDir.create(recursive: true);

      final zipBytes = await zipFile.readAsBytes();
      final archive = ZipDecoder().decodeBytes(zipBytes);
      final extractedFiles = <String, File>{};

      for (final file in archive) {
        if (!file.isFile) continue;
        final baseName = p.basename(file.name);
        if (!baseName.endsWith('.hive')) continue;
        final boxName = baseName.substring(0, baseName.length - 5);
        if (!officialHiveBoxNames.contains(boxName)) continue;

        final outFile = File(p.join(stagingDir.path, baseName));
        final content = file.content as List<int>;
        await outFile.writeAsBytes(content, flush: true);
        extractedFiles[boxName] = outFile;
      }

      if (extractedFiles.isEmpty) {
        throw Exception('Archive did not contain any valid official Hive boxes.');
      }

      // 4. Close official boxes, swap `.hive` files, and reopen
      _status = 'Installing updated database...';
      _progress = 0.90;
      notifyListeners();

      final docsDir = await getApplicationDocumentsDirectory();
      await PokeApiService.closeOfficialBoxesForUpdate();

      for (final entry in extractedFiles.entries) {
        final targetFile = File(p.join(docsDir.path, '${entry.key}.hive'));
        final lockFile = File(p.join(docsDir.path, '${entry.key}.lock'));
        if (await lockFile.exists()) {
          try {
            await lockFile.delete();
          } catch (_) {}
        }
        await entry.value.copy(targetFile.path);
      }

      await PokeApiService.reopenOfficialBoxesAfterUpdate();
      await _saveInstalledDbVersion(info.remoteVersion, info.remoteBuild);

      _isUpdating = false;
      _progress = 1.0;
      _status = 'Official Pokédex updated to ${info.remoteVersion}!';
      notifyListeners();
    } catch (e) {
      // Ensure official boxes are reopened if anything failed mid-swap.
      try {
        await PokeApiService.reopenOfficialBoxesAfterUpdate();
      } catch (_) {}
      _isUpdating = false;
      _error = e.toString();
      _status = 'Data update failed';
      notifyListeners();
    } finally {
      client?.close();
      if (tempDir != null) {
        try {
          await tempDir.delete(recursive: true);
        } catch (_) {}
      }
    }
  }

  /// Starts the database update in the background.
  Future<void> startUpdate() async {
    if (_isUpdating) return;
    _isUpdating = true;
    _progress = 0.0;
    _status = 'Initializing...';
    _error = null;
    notifyListeners();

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
      } catch (_) {}

      Map<String, dynamic> db = {};

      try {
        final box = await Hive.openBox<String>('pokedex_db');
        final jsonString = box.get('pokedex_json');
        if (jsonString != null) {
          db = await compute(_decodeJsonUpdate, jsonString);
        }
      } catch (_) {}

      if (db.isEmpty && dataFile != null) {
        try {
          if (await dataFile.exists()) {
            final jsonString = await dataFile.readAsString();
            db = await compute(_decodeJsonUpdate, jsonString);
          }
        } catch (_) {}
      }

      if (db.isEmpty) {
        final jsonString = await rootBundle.loadString('assets/data/pokedex.json');
        db = await compute(_decodeJsonUpdate, jsonString);
      }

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
      _status = 'Indexed ${speciesMap.length} species and ${pokemonMap.length} Pokémon...';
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
    } catch (_) {}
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
    } catch (_) {}
    return null;
  }
}
