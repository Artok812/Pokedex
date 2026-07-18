import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:Pokedex/services/backup_service.dart';
import 'package:Pokedex/models/pokemon.dart';

void main() {
  late Directory tempDir;
  late String backupDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('backup_order_test_hive');
    Hive.init(tempDir.path);
    backupDir = '${tempDir.path}/backup';
    await Directory(backupDir).create(recursive: true);
    
    // Open metadata box and set custom backup directory
    final metaBox = await Hive.openBox<String>('backup_metadata_box');
    await metaBox.put('backup_directory', backupDir);
    
    // Open target boxes
    await Hive.openBox<String>('fakemon_box');
    await Hive.openBox<String>('teams_box');
    await Hive.openBox<String>('rosters_box');
    await Hive.openBox<String>('custom_moves_box');
    await Hive.openBox<String>('custom_abilities_box');
  });

  tearDownAll(() async {
    await Hive.close();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  setUp(() async {
    // Clear boxes before each test
    await Hive.box<String>('fakemon_box').clear();
    await Hive.box<String>('backup_metadata_box').clear();
    final metaBox = Hive.box<String>('backup_metadata_box');
    await metaBox.put('backup_directory', backupDir);
    
    final file = File('$backupDir/pokedex_backup.json');
    if (await file.exists()) {
      await file.delete();
    }
  });

  test('BackupService handles fakemon __order__ key properly', () async {
    final fakemonBox = Hive.box<String>('fakemon_box');
    
    // 1. Save mock Fakemons and order
    final mockFakemon1 = Pokemon(
      id: -1,
      speciesId: -1,
      name: 'FakemonOne',
      types: ['fire'],
      stats: {'hp': 50},
      spriteUrl: '',
      artworkUrl: '',
      shinyArtworkUrl: null,
      homeArtworkUrl: '',
      abilities: [],
      moves: [],
      height: 10,
      weight: 100,
    );
    final mockFakemon2 = Pokemon(
      id: -2,
      speciesId: -2,
      name: 'FakemonTwo',
      types: ['water'],
      stats: {'hp': 60},
      spriteUrl: '',
      artworkUrl: '',
      shinyArtworkUrl: null,
      homeArtworkUrl: '',
      abilities: [],
      moves: [],
      height: 12,
      weight: 120,
    );
    
    await fakemonBox.put('-1', jsonEncode(mockFakemon1.toJson()));
    await fakemonBox.put('-2', jsonEncode(mockFakemon2.toJson()));
    await fakemonBox.put('__order__', jsonEncode([-2, -1])); // Custom order (newest first, or specific custom order)

    // 2. Retrieve sync items. Verify __order__ is filtered out of UI sync items
    final syncItems = await BackupService.getSyncItems();
    final hasOrderKeyItem = syncItems.any((item) => item.id == '__order__');
    expect(hasOrderKeyItem, isFalse, reason: '__order__ should not appear as a visible sync item');
    
    final fakemonItems = syncItems.where((i) => i.boxName == 'fakemon_box').toList();
    expect(fakemonItems.length, 2);
    expect(fakemonItems.any((i) => i.id == '-1'), isTrue);
    expect(fakemonItems.any((i) => i.id == '-2'), isTrue);

    // 3. Save selected items to backup. Verify order is automatically saved and filtered
    final success = await BackupService.saveToBackup(fakemonItems);
    expect(success, isTrue);

    // Check backup file content
    final backupFile = File('$backupDir/pokedex_backup.json');
    expect(await backupFile.exists(), isTrue);

    final backupContent = await backupFile.readAsString();
    final Map<String, dynamic> decodedBackup = jsonDecode(backupContent);
    final backupFakemonBox = decodedBackup['boxes']['fakemon_box'] as Map<String, dynamic>;
    
    // Verify backup contains items and order key
    expect(backupFakemonBox.containsKey('-1'), isTrue);
    expect(backupFakemonBox.containsKey('-2'), isTrue);
    expect(backupFakemonBox.containsKey('__order__'), isTrue, reason: '__order__ should be automatically saved to backup');
    
    final backupOrder = jsonDecode(backupFakemonBox['__order__']) as List;
    expect(backupOrder, equals([-2, -1]));

    // 4. Test deleteFromApp cleans up local __order__
    final itemToDelete = fakemonItems.firstWhere((i) => i.id == '-1');
    final deleteAppSuccess = await BackupService.deleteFromApp([itemToDelete]);
    expect(deleteAppSuccess, isTrue);
    
    final localOrderStrAfterDelete = fakemonBox.get('__order__');
    expect(localOrderStrAfterDelete, isNotNull);
    final localOrderAfterDelete = jsonDecode(localOrderStrAfterDelete!) as List;
    expect(localOrderAfterDelete, equals([-2]), reason: 'Deleted Fakemon -1 should be removed from local __order__');

    // 5. Test loadIntoApp merges/restores __order__ properly
    // Let's clear local fakemon_box completely to simulate fresh restore
    await fakemonBox.clear();
    expect(fakemonBox.isEmpty, isTrue);

    final payload = await BackupService.loadBackupPayload();
    expect(payload, isNotNull);

    // Restore the items from backup
    final restoreSuccess = await BackupService.loadIntoApp(fakemonItems, payload!);
    expect(restoreSuccess, isTrue);

    expect(fakemonBox.containsKey('-1'), isTrue);
    expect(fakemonBox.containsKey('-2'), isTrue);
    expect(fakemonBox.containsKey('__order__'), isTrue);
    
    final localOrderStrAfterRestore = fakemonBox.get('__order__');
    final localOrderAfterRestore = jsonDecode(localOrderStrAfterRestore!) as List;
    expect(localOrderAfterRestore, equals([-2, -1]), reason: 'Fakemon order should be restored and merged correctly');

    // 6. Test deleteFromBackup updates __order__ in the backup file
    final deleteBackupSuccess = await BackupService.deleteFromBackup([itemToDelete]);
    expect(deleteBackupSuccess, isTrue);

    final updatedBackupContent = await backupFile.readAsString();
    final Map<String, dynamic> decodedBackup2 = jsonDecode(updatedBackupContent);
    final backupFakemonBox2 = decodedBackup2['boxes']['fakemon_box'] as Map<String, dynamic>;
    
    expect(backupFakemonBox2.containsKey('-1'), isFalse);
    expect(backupFakemonBox2.containsKey('-2'), isTrue);
    expect(backupFakemonBox2.containsKey('__order__'), isTrue);
    
    final backupOrder2 = jsonDecode(backupFakemonBox2['__order__']) as List;
    expect(backupOrder2, equals([-2]), reason: 'Deleted Fakemon -1 should be removed from remote __order__ in backup file');
  });
}
