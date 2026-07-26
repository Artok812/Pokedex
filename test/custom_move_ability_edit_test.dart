import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:Pokedex/models/pokemon.dart';
import 'package:Pokedex/services/fakemon_storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final tempDir = await Directory.systemTemp.createTemp('fakemon_edit_test');
    Hive.init(tempDir.path);

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall methodCall) async {
        return tempDir.path;
      },
    );

    await FakemonStorageService.init();
  });

  group('Custom Move & Ability Edit Tests', () {
    test('editing custom move updates storage and renames move in Fakemon', () async {
      final initialMove = {
        'name': 'Plasma Blast',
        'type': 'electric',
        'damage_class': 'special',
        'power': 100,
        'accuracy': 95,
        'pp': 10,
        'flavor_text': 'Fires a stream of hot plasma.',
        'assignedPokemon': [25],
      };
      await FakemonStorageService.saveCustomMove(initialMove);

      final fakemon = Pokemon(
        id: -1,
        speciesId: -1,
        name: 'Zapling',
        types: ['electric'],
        stats: {'hp': 50, 'attack': 60, 'defense': 40, 'special-attack': 85, 'special-defense': 50, 'speed': 90},
        spriteUrl: '',
        artworkUrl: '',
        shinyArtworkUrl: null,
        homeArtworkUrl: '',
        abilities: ['static'],
        moves: ['Plasma Blast', 'thunderbolt'],
        height: 5,
        weight: 100,
        isCustom: true,
      );
      await FakemonStorageService.saveFakemon(fakemon);

      final updatedMove = {
        'name': 'Nova Blast',
        'type': 'fire',
        'damage_class': 'special',
        'power': 130,
        'accuracy': 90,
        'pp': 5,
        'flavor_text': 'Fires a searing burst of nova energy.',
        'assignedPokemon': [25],
      };
      await FakemonStorageService.updateCustomMove('Plasma Blast', updatedMove);

      expect(FakemonStorageService.getCustomMove('Plasma Blast'), isNull);
      final fetchedNova = FakemonStorageService.getCustomMove('Nova Blast');
      expect(fetchedNova, isNotNull);
      expect(fetchedNova!['power'], 130);
      expect(fetchedNova['type'], 'fire');

      final updatedFakemon = FakemonStorageService.getFakemon(-1);
      expect(updatedFakemon, isNotNull);
      expect(updatedFakemon!.moves, contains('Nova Blast'));
      expect(updatedFakemon.moves, isNot(contains('Plasma Blast')));
    });

    test('editing custom ability updates storage and renames ability in Fakemon', () async {
      final initialAbility = {
        'name': 'Overcharge',
        'flavor_text': 'Increases Special Attack when hit by Electric moves.',
        'assignedPokemon': [],
      };
      await FakemonStorageService.saveCustomAbility(initialAbility);

      final fakemon = Pokemon(
        id: -2,
        speciesId: -2,
        name: 'Voltron',
        types: ['electric', 'steel'],
        stats: {'hp': 70, 'attack': 70, 'defense': 90, 'special-attack': 110, 'special-defense': 80, 'speed': 60},
        spriteUrl: '',
        artworkUrl: '',
        shinyArtworkUrl: null,
        homeArtworkUrl: '',
        abilities: ['Overcharge'],
        moves: ['tackle'],
        height: 12,
        weight: 350,
        isCustom: true,
      );
      await FakemonStorageService.saveFakemon(fakemon);

      final updatedAbility = {
        'name': 'Ultra Charge',
        'flavor_text': 'Greatly increases Special Attack when hit by Electric moves.',
        'assignedPokemon': [],
      };
      await FakemonStorageService.updateCustomAbility('Overcharge', updatedAbility);

      expect(FakemonStorageService.getCustomAbility('Overcharge'), isNull);
      final fetchedUltra = FakemonStorageService.getCustomAbility('Ultra Charge');
      expect(fetchedUltra, isNotNull);
      expect(fetchedUltra!['flavor_text'], contains('Greatly increases'));

      final updatedFakemon = FakemonStorageService.getFakemon(-2);
      expect(updatedFakemon, isNotNull);
      expect(updatedFakemon!.abilities, contains('Ultra Charge'));
      expect(updatedFakemon.abilities, isNot(contains('Overcharge')));
    });

    test('assigning official moves/abilities to official Pokemon preserves assignedPokemon', () async {
      final customMove = {
        'name': 'thunderbolt',
        'type': 'electric',
        'damage_class': 'special',
        'power': 95,
        'accuracy': 100,
        'pp': 15,
        'flavor_text': 'A strong electric attack override.',
        'assignedPokemon': [25, 6],
      };
      await FakemonStorageService.saveCustomMove(customMove);

      final fetchedMove = FakemonStorageService.getCustomMove('thunderbolt');
      expect(fetchedMove, isNotNull);
      expect(fetchedMove!['assignedPokemon'], containsAll([25, 6]));

      final customAbility = {
        'name': 'intimidate',
        'flavor_text': 'Lowers opponent Attack stat override.',
        'assignedPokemon': [150],
      };
      await FakemonStorageService.saveCustomAbility(customAbility);

      final fetchedAbility = FakemonStorageService.getCustomAbility('intimidate');
      expect(fetchedAbility, isNotNull);
      expect(fetchedAbility!['assignedPokemon'], contains(150));
    });
  });
}
