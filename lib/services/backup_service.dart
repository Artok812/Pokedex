import 'dart:convert';
import 'dart:io';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:crypto/crypto.dart';
import 'logger_service.dart';

enum SyncState {
  appOnly,      // Item exists in local Hive box but not in backup JSON
  backupOnly,   // Item exists in backup JSON but not in local Hive box
  mismatch,     // Item exists in both but contents are different
  synced        // Item exists in both and contents are identical
}

class SyncItem {
  final String id;
  final String name;
  final String boxName;      // 'teams_box', 'rosters_box', 'regional_dexes_box', 'fakemon_box', 'custom_moves_box', 'custom_abilities_box'
  final String category;     // 'teams', 'rosters', 'regional_dexes', 'fakemon', 'moves', 'abilities'
  final String? localVal;    // Serialized JSON string in App Hive box (null if not in App)
  final String? remoteVal;   // Serialized JSON string in Backup JSON file (null if not in Backup)
  final List<int> pokemonIds; // Optional list of pokemon ids associated with this item
  final Map<String, dynamic>? extraData; // Any extra parameters or data
  
  SyncItem({
    required this.id,
    required this.name,
    required this.boxName,
    required this.category,
    this.localVal,
    this.remoteVal,
    this.pokemonIds = const [],
    this.extraData,
  });

  static bool _deepEquals(dynamic a, dynamic b) {
    if (identical(a, b)) return true;
    if (a is Map && b is Map) {
      if (a.length != b.length) return false;
      for (final key in a.keys) {
        if (!b.containsKey(key)) return false;
        if (!_deepEquals(a[key], b[key])) return false;
      }
      return true;
    }
    if (a is List && b is List) {
      if (a.length != b.length) return false;
      for (int i = 0; i < a.length; i++) {
        if (!_deepEquals(a[i], b[i])) return false;
      }
      return true;
    }
    return a == b;
  }

  SyncState get state {
    if (localVal != null && remoteVal == null) return SyncState.appOnly;
    if (localVal == null && remoteVal != null) return SyncState.backupOnly;
    if (localVal != null && remoteVal != null) {
      if (localVal == remoteVal) return SyncState.synced;
      try {
        final decodedLocal = jsonDecode(localVal!);
        final decodedRemote = jsonDecode(remoteVal!);
        
        if (decodedLocal is Map) {
          _normalizeItemForComparison(decodedLocal);
        }
        if (decodedRemote is Map) {
          _normalizeItemForComparison(decodedRemote);
        }
        
        return _deepEquals(decodedLocal, decodedRemote) ? SyncState.synced : SyncState.mismatch;
      } catch (_) {
        return SyncState.mismatch;
      }
    }
    throw StateError('Invalid sync state: both localVal and remoteVal are null');
  }

  static void _normalizeItemForComparison(Map map) {
    map.remove('custom_image_base64');
    map.remove('custom_image_filename');
    map.remove('additional_images_backup');

    if (map['sprites'] is Map) {
      final sprites = map['sprites'] as Map;
      if (sprites['other'] is Map) {
        final other = sprites['other'] as Map;
        if (other['official-artwork'] is Map) {
          final official = other['official-artwork'] as Map;
          final frontDefault = official['front_default']?.toString() ?? '';
          if (frontDefault.isNotEmpty) {
            official['front_default'] = Uri.parse(frontDefault).pathSegments.where((s) => s.isNotEmpty).last;
          }
        }
      }
    }
    if (map['customImages'] is List) {
      final list = map['customImages'] as List;
      final normalized = list.map((item) {
        final str = item.toString();
        if (str.isEmpty) return str;
        final segments = Uri.parse(str).pathSegments.where((s) => s.isNotEmpty).toList();
        return segments.isNotEmpty ? segments.last : str;
      }).toList();
      map['customImages'] = normalized;
    }
  }
}

class BackupItem {
  final String id;
  final String name;
  final String category; // 'teams', 'rosters', 'fakemon', 'moves', 'abilities'
  final List<int> pokemonIds;
  final Map<String, dynamic>? extraData;
  
  BackupItem({
    required this.id,
    required this.name,
    required this.category,
    this.pokemonIds = const [],
    this.extraData,
  });
}

class BackupService {
  // Secret key used for signing backup payloads to prevent manual tampering.
  static const String _hmacSecret = 'pokedex_secure_backup_pepper_987654321';

  /// Generates the HMAC-SHA256 signature for the given string content.
  static String _generateSignature(dynamic payload) {
    final canonicalString = _canonicalJsonString(payload);
    final keyBytes = utf8.encode(_hmacSecret);
    final contentBytes = utf8.encode(canonicalString);
    final hmac = Hmac(sha256, keyBytes);
    final digest = hmac.convert(contentBytes);
    return digest.toString();
  }

  /// Recursively serializes any value into a canonical, key-sorted JSON string.
  static String _canonicalJsonString(dynamic val) {
    if (val is Map) {
      final sortedKeys = val.keys.map((k) => k.toString()).toList()..sort();
      final buffer = StringBuffer('{');
      for (int i = 0; i < sortedKeys.length; i++) {
        final k = sortedKeys[i];
        if (i > 0) buffer.write(',');
        buffer.write('${jsonEncode(k)}:${_canonicalJsonString(val[k])}');
      }
      buffer.write('}');
      return buffer.toString();
    } else if (val is List) {
      final buffer = StringBuffer('[');
      for (int i = 0; i < val.length; i++) {
        if (i > 0) buffer.write(',');
        buffer.write(_canonicalJsonString(val[i]));
      }
      buffer.write(']');
      return buffer.toString();
    } else {
      return jsonEncode(val);
    }
  }

  static const List<String> boxesToBackup = [
    'teams_box',
    'rosters_box',
    'regional_dexes_box',
    'fakemon_box',
    'custom_moves_box',
    'custom_abilities_box',
  ];

  static const List<String> _orderedBoxNames = [
    'teams_box',
    'rosters_box',
    'regional_dexes_box',
    'fakemon_box',
  ];

  static String? _orderKeyForBox(String boxName) {
    switch (boxName) {
      case 'teams_box':
        return 'team_order';
      case 'rosters_box':
        return 'roster_order';
      case 'regional_dexes_box':
        return 'regional_dex_order';
      case 'fakemon_box':
        return '__order__';
      default:
        return null;
    }
  }

  static const String _metadataBoxName = 'backup_metadata_box';

  /// Cleans up any hidden Android MediaStore trash files (.trashed-*-pokedex_backup.json) created when overwriting files.
  static Future<void> cleanTrashedBackupFiles(Directory parentDir) async {
    try {
      if (await parentDir.exists()) {
        final entities = parentDir.listSync();
        for (final entity in entities) {
          final name = entity.uri.pathSegments.where((s) => s.isNotEmpty).last;
          if (name.startsWith('.trashed') && name.contains('pokedex_backup')) {
            try {
              entity.deleteSync();
            } catch (_) {}
          }
        }
      }
    } catch (_) {}
  }

  static Future<void> _ensureInit() async {
    if (!Hive.isBoxOpen(_metadataBoxName)) {
      await Hive.openBox<String>(_metadataBoxName);
    }
  }

  /// Resolves the absolute path to the backup JSON file.
  static Future<String> getSyncFilePath() async {
    final chosenPath = await getChosenBackupJsonPath();
    if (chosenPath != null && chosenPath.isNotEmpty) {
      return chosenPath;
    }
    final customDir = await getCustomBackupDirectory();
    if (customDir != null && customDir.isNotEmpty) {
      return '$customDir/pokedex_backup.json';
    }
    final appDir = await getApplicationDocumentsDirectory();
    return '${appDir.path}/pokedex_backup.json';
  }

  /// Parses the backup JSON string content, verifies its signature, and returns the payload if valid.
  static Map<String, dynamic>? verifyAndParseBackupContent(String content) {
    try {
      final Map<String, dynamic> decoded = jsonDecode(content);
      if (decoded['boxes'] == null) {
        return null;
      }
      
      // Verify signature to prevent manual tampering
      final signature = decoded['signature'] as String?;
      if (signature == null) {
        LoggerService.error('Backup load rejected: Signature missing.');
        return null;
      }
      
      final dataToVerify = Map<String, dynamic>.from(decoded)..remove('signature');
      final expectedSignature = _generateSignature(dataToVerify);
      if (signature != expectedSignature) {
        LoggerService.error('Backup load rejected: Signature verification failed (tampering detected).');
        return null;
      }
      
      return decoded;
    } catch (e, stackTrace) {
      LoggerService.error('BackupService.verifyAndParseBackupContent error', e, stackTrace);
      return null;
    }
  }

  /// Loads and parses the backup JSON file. Returns null if it doesn't exist or is invalid.
  static Future<Map<String, dynamic>?> loadBackupPayload() async {
    try {
      final path = await getSyncFilePath();
      final file = File(path);
      if (!await file.exists()) {
        return null;
      }
      final content = await file.readAsString();
      return verifyAndParseBackupContent(content);
    } catch (e, stackTrace) {
      if (e is FileSystemException && (e.osError?.errorCode == 13 || e.toString().contains('Permission denied'))) {
        LoggerService.warning('BackupService: Access to backup file denied (Permission Denied). Path: ${e.path}');
      } else {
        LoggerService.error('BackupService.loadBackupPayload error', e, stackTrace);
      }
      return null;
    }
  }

  /// Retrieves the sync list containing item states across Hive boxes and the backup JSON file.
  static Future<List<SyncItem>> getSyncItems() async {
    await _ensureInit();
    final List<SyncItem> items = [];
    
    final Map<String, dynamic>? backupPayload = await loadBackupPayload();
    final Map<String, dynamic> backupBoxes = backupPayload != null ? (backupPayload['boxes'] as Map<String, dynamic>? ?? {}) : {};

    for (final boxName in boxesToBackup) {
      if (!Hive.isBoxOpen(boxName)) {
        await Hive.openBox<String>(boxName);
      }
      final box = Hive.box<String>(boxName);
      
      String category = 'fakemon';
      if (boxName == 'teams_box') {
        category = 'teams';
      } else if (boxName == 'rosters_box') {
        category = 'rosters';
      } else if (boxName == 'regional_dexes_box') {
        category = 'regional_dexes';
      } else if (boxName == 'custom_moves_box') {
        category = 'moves';
      } else if (boxName == 'custom_abilities_box') {
        category = 'abilities';
      }

      final Set<String> allKeys = {};
      
      for (final key in box.keys) {
        final keyStr = key.toString();
        if (keyStr == 'team_order' || keyStr == 'roster_order' || keyStr == 'regional_dex_order' || keyStr == '__order__') continue;
        allKeys.add(keyStr);
      }
      
      final Map<String, dynamic>? backupBoxData = backupBoxes[boxName] != null ? Map<String, dynamic>.from(backupBoxes[boxName]) : null;
      if (backupBoxData != null) {
        for (final key in backupBoxData.keys) {
          if (key == 'team_order' || key == 'roster_order' || key == 'regional_dex_order' || key == '__order__') continue;
          allKeys.add(key);
        }
      }

      for (final id in allKeys) {
        final String? localVal = box.get(id);
        
        String? remoteVal;
        final rawRemote = backupBoxData?[id];
        if (rawRemote != null) {
          if (rawRemote is String) {
            remoteVal = rawRemote;
          } else {
            remoteVal = jsonEncode(rawRemote);
          }
        }
        
        final valToParse = localVal ?? remoteVal;
        if (valToParse == null) continue;

        String name = 'Unnamed';
        List<int> pokemonIds = [];
        Map<String, dynamic>? extraData;

        try {
          final data = jsonDecode(valToParse);
          
          if (category == 'teams') {
            final members = data['members'] as List? ?? [];
            bool hasMembers = false;
            for (final m in members) {
              if (m != null) {
                hasMembers = true;
                break;
              }
            }
            if (!hasMembers) continue;
          } else if (category == 'rosters') {
            final members = data['members'] as List? ?? [];
            if (members.isEmpty) continue;
          }

          name = data['name'] ?? 'Unnamed';
          
          if (category == 'teams' || category == 'rosters') {
            final List<int> pIds = [];
            final members = data['members'] as List? ?? [];
            for (final m in members) {
              if (m != null) {
                final pokemon = m['pokemon'];
                if (pokemon != null && pokemon['id'] != null) {
                  pIds.add(pokemon['id'] as int);
                }
              }
            }
            pokemonIds = pIds;
          } else if (category == 'regional_dexes') {
            final rawIds = data['pokemonIds'] as List? ?? [];
            pokemonIds = rawIds
                .map((e) => e is int ? e : int.tryParse(e.toString()))
                .whereType<int>()
                .toList();
          } else if (category == 'fakemon') {
            if (data['id'] != null) {
              pokemonIds = [data['id'] as int];
            }
          } else if (category == 'moves' || category == 'abilities') {
            extraData = Map<String, dynamic>.from(data);
          }
        } catch (_) {}

        items.add(SyncItem(
          id: id,
          name: name,
          boxName: boxName,
          category: category,
          localVal: localVal,
          remoteVal: remoteVal,
          pokemonIds: pokemonIds,
          extraData: extraData,
        ));
      }
    }
    return items;
  }

  /// Saves selected items from the App into the backup JSON file.
  static Future<bool> saveToBackup(List<SyncItem> items) async {
    await _ensureInit();
    try {
      final path = await getSyncFilePath();
      final file = File(path);
      
      // Ensure the parent directory exists
      if (!await file.parent.exists()) {
        await file.parent.create(recursive: true);
      }
      
      Map<String, dynamic> payload;
      if (await file.exists()) {
        final content = await file.readAsString();
        payload = jsonDecode(content) as Map<String, dynamic>;
      } else {
        payload = {
          'version': 1,
          'timestamp': DateTime.now().toIso8601String(),
          'boxes': {
            'teams_box': {},
            'rosters_box': {},
            'regional_dexes_box': {},
            'fakemon_box': {},
            'custom_moves_box': {},
            'custom_abilities_box': {},
          },
        };
      }

      final boxesData = payload['boxes'] as Map<String, dynamic>? ?? {};
      payload['boxes'] = boxesData;

      for (final item in items) {
        if (!Hive.isBoxOpen(item.boxName)) {
          await Hive.openBox<String>(item.boxName);
        }
        final box = Hive.box<String>(item.boxName);
        var localVal = box.get(item.id);
        if (localVal != null) {
          if (item.boxName == 'fakemon_box') {
            try {
              final Map<String, dynamic> data = jsonDecode(localVal);
              final sprites = data['sprites'] as Map<String, dynamic>? ?? {};
              final other = sprites['other'] as Map<String, dynamic>? ?? {};
              final official = other['official-artwork'] as Map<String, dynamic>? ?? {};
              final artworkUrl = official['front_default'] as String?;
              if (artworkUrl != null &&
                  artworkUrl.isNotEmpty &&
                  !artworkUrl.startsWith('http://') &&
                  !artworkUrl.startsWith('https://')) {
                final file = File(artworkUrl);
                if (await file.exists()) {
                  final bytes = await file.readAsBytes();
                  data['custom_image_base64'] = base64Encode(bytes);
                  data['custom_image_filename'] = file.uri.pathSegments.last;
                }
              }

              // Backup additional images
              final customImages = data['customImages'] as List?;
              if (customImages != null && customImages.isNotEmpty) {
                final List<Map<String, dynamic>> additionalImagesBackup = [];
                for (final path in customImages) {
                  if (path is String && path.isNotEmpty && !path.startsWith('http://') && !path.startsWith('https://')) {
                    final file = File(path);
                    if (await file.exists()) {
                      final bytes = await file.readAsBytes();
                      additionalImagesBackup.add({
                        'base64': base64Encode(bytes),
                        'filename': file.uri.pathSegments.last,
                      });
                    }
                  }
                }
                if (additionalImagesBackup.isNotEmpty) {
                  data['additional_images_backup'] = additionalImagesBackup;
                }
              }

              localVal = jsonEncode(data);
            } catch (e, stackTrace) {
              LoggerService.error('Failed to embed base64 image in backup', e, stackTrace);
            }
          }
          final boxMap = Map<String, dynamic>.from(boxesData[item.boxName] as Map? ?? {});
          boxMap[item.id] = localVal;
          boxesData[item.boxName] = boxMap;
        }
      }

      for (final boxName in _orderedBoxNames) {
        if (!Hive.isBoxOpen(boxName)) {
          await Hive.openBox<String>(boxName);
        }
        final box = Hive.box<String>(boxName);
        final orderKey = _orderKeyForBox(boxName)!;
        final existingOrderStr = box.get(orderKey);
        
        List<dynamic> orderList = [];
        if (existingOrderStr != null) {
          try {
            orderList = jsonDecode(existingOrderStr) as List;
          } catch (_) {}
        }
        
        final boxMap = Map<String, dynamic>.from(boxesData[boxName] as Map? ?? {});
        final filteredOrder = orderList.where((id) => boxMap.containsKey(id.toString())).toList();
        
        for (final key in boxMap.keys) {
          if (key == orderKey) continue;
          final keyInt = int.tryParse(key);
          final idToCheck = keyInt ?? key;
          if (!filteredOrder.contains(idToCheck)) {
            filteredOrder.add(idToCheck);
          }
        }

        if (filteredOrder.isNotEmpty) {
          boxMap[orderKey] = jsonEncode(filteredOrder);
        } else {
          boxMap.remove(orderKey);
        }
        boxesData[boxName] = boxMap;
      }

      payload['timestamp'] = DateTime.now().toIso8601String();
      payload.remove('signature');
      
      final signature = _generateSignature(payload);
      payload['signature'] = signature;
      
      await file.writeAsString(jsonEncode(payload));
      await cleanTrashedBackupFiles(file.parent);

      final metaBox = Hive.box<String>(_metadataBoxName);
      await metaBox.put('last_backup_time', payload['timestamp']);
      await metaBox.put('last_saved_path', path);
      
      for (final boxName in boxesToBackup) {
        final boxMap = Map<String, dynamic>.from(boxesData[boxName] as Map? ?? {});
        final Map<String, String> stringMap = boxMap.map((k, v) => MapEntry(k.toString(), v.toString()));
        final hash = _generateExportedHash(stringMap);
        await metaBox.put('${boxName}_hash', hash);
      }

      return true;
    } catch (e, stackTrace) {
      if (e is FileSystemException && (e.osError?.errorCode == 13 || e.toString().contains('Permission denied'))) {
        LoggerService.warning('BackupService: Failed to save to backup due to Permission Denied. Path: ${e.path}');
      } else {
        LoggerService.error('BackupService.saveToBackup error', e, stackTrace);
      }
      return false;
    }
  }

  /// Imports selected items from the backup JSON payload into local Hive boxes.
  static Future<bool> loadIntoApp(List<SyncItem> items, Map<String, dynamic> payload) async {
    await _ensureInit();
    try {
      final boxesData = payload['boxes'] as Map<String, dynamic>? ?? {};

      for (final item in items) {
        final boxMap = boxesData[item.boxName] as Map? ?? {};
        if (boxMap.containsKey(item.id)) {
          final rawRemote = boxMap[item.id];
          String? remoteVal;
          if (rawRemote is String) {
            remoteVal = rawRemote;
          } else if (rawRemote != null) {
            remoteVal = jsonEncode(rawRemote);
          }
          
          if (remoteVal != null) {
            if (item.boxName == 'fakemon_box') {
              try {
                final Map<String, dynamic> data = jsonDecode(remoteVal);
                
                // Restore primary image
                final base64String = data['custom_image_base64'] as String?;
                if (base64String != null && base64String.isNotEmpty) {
                  final bytes = base64Decode(base64String);
                  final appDir = await getApplicationDocumentsDirectory();
                  final filename = data['custom_image_filename'] ?? 'fakemon_${item.id}.png';
                  final localPath = '${appDir.path}/custom_sprites/$filename';
                  final file = File(localPath);
                  if (!await file.parent.exists()) {
                    await file.parent.create(recursive: true);
                  }
                  await file.writeAsBytes(bytes);
                  
                  final sprites = Map<String, dynamic>.from(data['sprites'] as Map? ?? {});
                  final other = Map<String, dynamic>.from(sprites['other'] as Map? ?? {});
                  final official = Map<String, dynamic>.from(other['official-artwork'] as Map? ?? {});
                  official['front_default'] = localPath;
                  other['official-artwork'] = official;
                  sprites['other'] = other;
                  data['sprites'] = sprites;
                  
                  data.remove('custom_image_base64');
                  data.remove('custom_image_filename');
                }

                // Restore additional images
                final additionalImagesBackup = data['additional_images_backup'] as List?;
                if (additionalImagesBackup != null && additionalImagesBackup.isNotEmpty) {
                  final List<String> restoredPaths = [];
                  final appDir = await getApplicationDocumentsDirectory();
                  for (final imgData in additionalImagesBackup) {
                    if (imgData is Map) {
                      final base64Str = imgData['base64'] as String?;
                      final filename = imgData['filename'] as String?;
                      if (base64Str != null && base64Str.isNotEmpty && filename != null) {
                        final bytes = base64Decode(base64Str);
                        final localPath = '${appDir.path}/custom_sprites/$filename';
                        final file = File(localPath);
                        if (!await file.parent.exists()) {
                          await file.parent.create(recursive: true);
                        }
                        await file.writeAsBytes(bytes);
                        restoredPaths.add(localPath);
                      }
                    }
                  }
                  if (restoredPaths.isNotEmpty) {
                    data['customImages'] = restoredPaths;
                  }
                  data.remove('additional_images_backup');
                }

                remoteVal = jsonEncode(data);
              } catch (e, stackTrace) {
                LoggerService.error('Failed to restore base64 image from backup', e, stackTrace);
              }
            }

            if (!Hive.isBoxOpen(item.boxName)) {
              await Hive.openBox<String>(item.boxName);
            }
            final box = Hive.box<String>(item.boxName);
            await box.put(item.id, remoteVal!);
          }
        }
      }

      for (final boxName in _orderedBoxNames) {
        if (!Hive.isBoxOpen(boxName)) {
          await Hive.openBox<String>(boxName);
        }
        final box = Hive.box<String>(boxName);
        final orderKey = _orderKeyForBox(boxName)!;
        final orderStr = box.get(orderKey);
        
        List<dynamic> currentOrder = [];
        if (orderStr != null) {
          try {
            currentOrder = jsonDecode(orderStr) as List;
          } catch (_) {}
        }

        final boxMap = boxesData[boxName] as Map? ?? {};
        final pulledIdsInBox = items.where((i) => i.boxName == boxName).map((i) {
          if (boxName == 'fakemon_box') {
            return int.tryParse(i.id) ?? i.id;
          }
          return i.id;
        }).toList();

        List<dynamic> remoteOrder = [];
        final remoteOrderStr = boxMap[orderKey] as String?;
        if (remoteOrderStr != null) {
          try {
            remoteOrder = jsonDecode(remoteOrderStr) as List;
          } catch (_) {}
        }

        final toAdd = pulledIdsInBox.where((id) => !currentOrder.contains(id)).toList();
        if (remoteOrder.isNotEmpty) {
          toAdd.sort((a, b) {
            final idxA = remoteOrder.indexOf(a);
            final idxB = remoteOrder.indexOf(b);
            if (idxA != -1 && idxB != -1) return idxA.compareTo(idxB);
            if (idxA != -1) return -1;
            if (idxB != -1) return 1;
            return 0;
          });
        }
        currentOrder.addAll(toAdd);

        currentOrder = currentOrder.where((id) => box.containsKey(id.toString())).toList();

        await box.put(orderKey, jsonEncode(currentOrder));
      }

      final metaBox = Hive.box<String>(_metadataBoxName);
      await metaBox.put('last_backup_time', payload['timestamp'] ?? DateTime.now().toIso8601String());
      for (final boxName in boxesToBackup) {
        final hash = _generateBoxHash(boxName);
        await metaBox.put('${boxName}_hash', hash);
      }

      return true;
    } catch (e, stackTrace) {
      LoggerService.error('BackupService.loadIntoApp error', e, stackTrace);
      return false;
    }
  }

  /// Deletes selected items from local Hive boxes.
  static Future<bool> deleteFromApp(List<SyncItem> items) async {
    await _ensureInit();
    try {
      for (final item in items) {
        if (!Hive.isBoxOpen(item.boxName)) {
          await Hive.openBox<String>(item.boxName);
        }
        final box = Hive.box<String>(item.boxName);
        await box.delete(item.id);

        final orderKey = _orderKeyForBox(item.boxName);
        if (orderKey != null) {
          final orderStr = box.get(orderKey);
          if (orderStr != null) {
            try {
              final List<dynamic> currentOrder = jsonDecode(orderStr) as List;
              if (item.boxName == 'fakemon_box') {
                final idInt = int.tryParse(item.id);
                if (idInt != null) currentOrder.remove(idInt);
              } else {
                currentOrder.remove(item.id);
              }
              await box.put(orderKey, jsonEncode(currentOrder));
            } catch (_) {}
          }
        }
      }

      final metaBox = Hive.box<String>(_metadataBoxName);
      for (final boxName in boxesToBackup) {
        final hash = _generateBoxHash(boxName);
        await metaBox.put('${boxName}_hash', hash);
      }
      return true;
    } catch (e, stackTrace) {
      LoggerService.error('BackupService.deleteFromApp error', e, stackTrace);
      return false;
    }
  }

  /// Deletes selected items from the backup JSON file.
  static Future<bool> deleteFromBackup(List<SyncItem> items) async {
    await _ensureInit();
    try {
      final path = await getSyncFilePath();
      final file = File(path);
      if (!await file.exists()) return false;

      final content = await file.readAsString();
      final Map<String, dynamic> payload = jsonDecode(content);
      final boxesData = payload['boxes'] as Map<String, dynamic>? ?? {};

      for (final item in items) {
        final boxMap = boxesData[item.boxName] as Map? ?? {};
        boxMap.remove(item.id);
      }

      for (final boxName in _orderedBoxNames) {
        final boxMap = boxesData[boxName] as Map? ?? {};
        final orderKey = _orderKeyForBox(boxName)!;
        final orderStr = boxMap[orderKey] as String?;
        if (orderStr != null) {
          try {
            List<dynamic> orderList = jsonDecode(orderStr) as List;
            orderList = orderList.where((id) => boxMap.containsKey(id.toString())).toList();
            if (orderList.isNotEmpty) {
              boxMap[orderKey] = jsonEncode(orderList);
            } else {
              boxMap.remove(orderKey);
            }
          } catch (_) {}
        }
      }

      payload['timestamp'] = DateTime.now().toIso8601String();
      payload.remove('signature');
      
      final signature = _generateSignature(payload);
      payload['signature'] = signature;
      
      await file.writeAsString(jsonEncode(payload));

      final metaBox = Hive.box<String>(_metadataBoxName);
      await metaBox.put('last_backup_time', payload['timestamp']);
      for (final boxName in boxesToBackup) {
        final boxMap = boxesData[boxName] as Map? ?? {};
        final Map<String, String> stringMap = boxMap.map((k, v) => MapEntry(k.toString(), v.toString()));
        final hash = _generateExportedHash(stringMap);
        await metaBox.put('${boxName}_hash', hash);
      }

      return true;
    } catch (e, stackTrace) {
      if (e is FileSystemException && (e.osError?.errorCode == 13 || e.toString().contains('Permission denied'))) {
        LoggerService.warning('BackupService: Failed to delete from backup due to Permission Denied. Path: ${e.path}');
      } else {
        LoggerService.error('BackupService.deleteFromBackup error', e, stackTrace);
      }
      return false;
    }
  }

  /// Deprecated. Legacy support. Retrieves the last successful backup timestamp.
  static Future<String?> getLastBackupTime() async {
    await _ensureInit();
    final payload = await loadBackupPayload();
    if (payload != null && payload['timestamp'] != null) {
      return payload['timestamp'].toString();
    }
    final metaBox = Hive.box<String>(_metadataBoxName);
    return metaBox.get('last_backup_time');
  }

  /// Deprecated. Legacy support. Calculates content hashes.
  static Future<Map<String, String>> getBackupStatuses() async {
    await _ensureInit();
    final metaBox = Hive.box<String>(_metadataBoxName);
    
    final customDir = metaBox.get('backup_directory');
    if (customDir != null) {
      final file = File('$customDir/pokedex_backup.json');
      if (!await file.exists()) {
        await metaBox.delete('last_backup_time');
        await metaBox.delete('last_saved_path');
        for (final b in boxesToBackup) {
          await metaBox.delete('${b}_hash');
        }
      }
    }

    final Map<String, String> statuses = {};

    for (final boxName in boxesToBackup) {
      if (!Hive.isBoxOpen(boxName)) {
        await Hive.openBox<String>(boxName);
      }
      final box = Hive.box<String>(boxName);
      
      int itemCount = box.length;
      final orderKey = _orderKeyForBox(boxName);
      if (orderKey != null && box.containsKey(orderKey)) itemCount--;

      if (itemCount == 0) {
        statuses[boxName] = 'empty';
        continue;
      }

      final savedHash = metaBox.get('${boxName}_hash');
      final currentHash = _generateBoxHash(boxName);

      if (savedHash == currentHash) {
        statuses[boxName] = 'synced';
      } else {
        statuses[boxName] = 'pending';
      }
    }
    return statuses;
  }

  static String _generateBoxHash(String boxName) {
    final box = Hive.box<String>(boxName);
    final sortedKeys = box.keys.map((k) => k.toString()).toList()..sort();
    final Map<String, String> data = {};
    for (final k in sortedKeys) {
      final val = box.get(k);
      if (val != null) {
        data[k] = val;
      }
    }
    return jsonEncode(data).hashCode.toString();
  }

  static String _generateExportedHash(Map<String, String> exportedData) {
    final sortedKeys = exportedData.keys.toList()..sort();
    final Map<String, String> data = {};
    for (final k in sortedKeys) {
      data[k] = exportedData[k]!;
    }
    return jsonEncode(data).hashCode.toString();
  }

  /// Legacy support. Retrieves a list of all backup items currently stored in Hive.
  static Future<List<BackupItem>> getLocalBackupItems() async {
    await _ensureInit();
    final List<BackupItem> items = [];
    
    // Teams
    if (!Hive.isBoxOpen('teams_box')) await Hive.openBox<String>('teams_box');
    final teamsBox = Hive.box<String>('teams_box');
    for (final key in teamsBox.keys) {
      if (key == 'team_order') continue;
      final val = teamsBox.get(key);
      if (val != null) {
        try {
          final data = jsonDecode(val);
          final members = data['members'] as List? ?? [];
          bool hasMembers = false;
          for (final m in members) {
            if (m != null) {
              hasMembers = true;
              break;
            }
          }
          if (!hasMembers) continue;

          final List<int> pIds = [];
          for (final m in members) {
            if (m != null) {
              final pokemon = m['pokemon'];
              if (pokemon != null && pokemon['id'] != null) {
                pIds.add(pokemon['id'] as int);
              }
            }
          }

          items.add(BackupItem(
            id: key.toString(),
            name: data['name'] ?? 'Unnamed Team',
            category: 'teams',
            pokemonIds: pIds,
          ));
        } catch (_) {}
      }
    }

    // Rosters
    if (!Hive.isBoxOpen('rosters_box')) await Hive.openBox<String>('rosters_box');
    final rostersBox = Hive.box<String>('rosters_box');
    for (final key in rostersBox.keys) {
      if (key == 'roster_order') continue;
      final val = rostersBox.get(key);
      if (val != null) {
        try {
          final data = jsonDecode(val);
          final members = data['members'] as List? ?? [];
          if (members.isEmpty) continue;

          final List<int> pIds = [];
          for (final m in members) {
            if (m != null) {
              final pokemon = m['pokemon'];
              if (pokemon != null && pokemon['id'] != null) {
                pIds.add(pokemon['id'] as int);
              }
            }
          }

          items.add(BackupItem(
            id: key.toString(),
            name: data['name'] ?? 'Unnamed Roster',
            category: 'rosters',
            pokemonIds: pIds,
          ));
        } catch (_) {}
      }
    }

    // Regional Dexes
    if (!Hive.isBoxOpen('regional_dexes_box')) await Hive.openBox<String>('regional_dexes_box');
    final dexBox = Hive.box<String>('regional_dexes_box');
    for (final key in dexBox.keys) {
      if (key == 'regional_dex_order') continue;
      final val = dexBox.get(key);
      if (val != null) {
        try {
          final data = jsonDecode(val);
          final rawIds = data['pokemonIds'] as List? ?? [];
          final pIds = rawIds
              .map((e) => e is int ? e : int.tryParse(e.toString()))
              .whereType<int>()
              .toList();
          items.add(BackupItem(
            id: key.toString(),
            name: data['name'] ?? 'Unnamed Regional Dex',
            category: 'regional_dexes',
            pokemonIds: pIds,
          ));
        } catch (_) {}
      }
    }

    // Fakemon
    if (!Hive.isBoxOpen('fakemon_box')) await Hive.openBox<String>('fakemon_box');
    final fakemonBox = Hive.box<String>('fakemon_box');
    for (final key in fakemonBox.keys) {
      final val = fakemonBox.get(key);
      if (val != null) {
        try {
          final data = jsonDecode(val);
          final List<int> pIds = [];
          if (data['id'] != null) {
            pIds.add(data['id'] as int);
          }

          items.add(BackupItem(
            id: key.toString(),
            name: data['name'] ?? 'Unnamed Fakemon',
            category: 'fakemon',
            pokemonIds: pIds,
          ));
        } catch (_) {}
      }
    }

    // Custom Moves
    if (!Hive.isBoxOpen('custom_moves_box')) await Hive.openBox<String>('custom_moves_box');
    final movesBox = Hive.box<String>('custom_moves_box');
    for (final key in movesBox.keys) {
      final val = movesBox.get(key);
      if (val != null) {
        try {
          final data = jsonDecode(val);
          items.add(BackupItem(
            id: key.toString(),
            name: data['name'] ?? 'Unnamed Move',
            category: 'moves',
            extraData: data,
          ));
        } catch (_) {}
      }
    }

    // Custom Abilities
    if (!Hive.isBoxOpen('custom_abilities_box')) await Hive.openBox<String>('custom_abilities_box');
    final abBox = Hive.box<String>('custom_abilities_box');
    for (final key in abBox.keys) {
      final val = abBox.get(key);
      if (val != null) {
        try {
          final data = jsonDecode(val);
          items.add(BackupItem(
            id: key.toString(),
            name: data['name'] ?? 'Unnamed Ability',
            category: 'abilities',
            extraData: data,
          ));
        } catch (_) {}
      }
    }

    return items;
  }

  /// Legacy support.
  static Future<bool> backupData(Set<String> selectedItemIds) async {
    final syncItems = await getSyncItems();
    final toSync = syncItems.where((i) => selectedItemIds.contains(i.id)).toList();
    return saveToBackup(toSync);
  }

  /// Legacy support.
  static Future<Map<String, dynamic>?> parseBackupFile() async {
    try {
      final payload = await loadBackupPayload();
      if (payload == null) return null;
      
      final boxesData = payload['boxes'] as Map<String, dynamic>;
      final List<Map<String, String>> items = [];

      void parseBoxItems(String boxName, String category) {
        if (boxesData.containsKey(boxName)) {
          final boxData = boxesData[boxName] as Map<String, dynamic>;
          for (final key in boxData.keys) {
            if (key == 'team_order' || key == 'roster_order') continue;
            final val = boxData[key] as String?;
            if (val != null) {
              try {
                final data = jsonDecode(val);
                items.add({
                  'id': key,
                  'name': data['name'] ?? 'Unnamed',
                  'category': category,
                });
              } catch (_) {}
            }
          }
        }
      }

      parseBoxItems('teams_box', 'teams');
      parseBoxItems('rosters_box', 'rosters');
      parseBoxItems('regional_dexes_box', 'regional_dexes');
      parseBoxItems('fakemon_box', 'fakemon');
      parseBoxItems('custom_moves_box', 'moves');
      parseBoxItems('custom_abilities_box', 'abilities');

      return {
        'timestamp': payload['timestamp'],
        'version': payload['version'],
        'items': items,
        'payload': payload,
      };
    } catch (e) {
      throw e.toString();
    }
  }

  /// Legacy support.
  static Future<String?> restoreData(Map<String, dynamic> payload, Set<String> selectedItemIds) async {
    final syncItems = await getSyncItems();
    final toRestore = syncItems.where((i) => selectedItemIds.contains(i.id)).toList();
    final success = await loadIntoApp(toRestore, payload);
    return success ? null : 'Failed to restore';
  }

  /// Legacy support. Gets item count inside a box excluding layout/ordering keys.
  static int getBoxItemCount(String boxName) {
    if (!Hive.isBoxOpen(boxName)) return 0;
    final box = Hive.box<String>(boxName);
    final orderKey = _orderKeyForBox(boxName);
    if (orderKey != null) {
      return box.keys.where((k) => k != orderKey).length;
    }
    return box.length;
  }

  /// Gets the custom backup directory path, if set.
  static Future<String?> getCustomBackupDirectory() async {
    await _ensureInit();
    final metaBox = Hive.box<String>(_metadataBoxName);
    return metaBox.get('backup_directory');
  }

  /// Sets the custom backup directory path.
  static Future<void> setCustomBackupDirectory(String? path) async {
    await _ensureInit();
    final metaBox = Hive.box<String>(_metadataBoxName);
    
    final current = metaBox.get('backup_directory');
    if (current != path) {
      if (path == null) {
        await metaBox.delete('backup_directory');
      } else {
        await metaBox.put('backup_directory', path);
      }
      
      // Wipe all saved hashes to force a fresh backup at the new location
      for (final boxName in boxesToBackup) {
        await metaBox.delete('${boxName}_hash');
      }
      await metaBox.delete('last_backup_time');
      await metaBox.delete('last_saved_path');
    }
  }

  /// Gets the chosen backup JSON file path, if set.
  static Future<String?> getChosenBackupJsonPath() async {
    await _ensureInit();
    final metaBox = Hive.box<String>(_metadataBoxName);
    return metaBox.get('chosen_backup_json_path');
  }

  /// Sets the chosen backup JSON file path.
  static Future<void> setChosenBackupJsonPath(String? path) async {
    await _ensureInit();
    final metaBox = Hive.box<String>(_metadataBoxName);
    
    final current = metaBox.get('chosen_backup_json_path');
    if (current != path) {
      if (path == null) {
        await metaBox.delete('chosen_backup_json_path');
      } else {
        await metaBox.put('chosen_backup_json_path', path);
      }
      
      // Wipe all saved hashes to force a fresh backup at the new location
      for (final boxName in boxesToBackup) {
        await metaBox.delete('${boxName}_hash');
      }
      await metaBox.delete('last_backup_time');
      await metaBox.delete('last_saved_path');
    }
  }

  /// Gets the last saved path from the metadata box.
  static Future<String?> getLastSavedPath() async {
    await _ensureInit();
    final metaBox = Hive.box<String>(_metadataBoxName);
    return metaBox.get('last_saved_path');
  }

  /// Checks if the directory at the given path is writeable and readable.
  static Future<bool> isDirectoryAccessible(String path) async {
    try {
      final dir = Directory(path);
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      final testFile = File('$path/.pokedex_permission_test');
      await testFile.writeAsString('test');
      final content = await testFile.readAsString();
      await testFile.delete();
      return content == 'test';
    } catch (_) {
      return false;
    }
  }
}
