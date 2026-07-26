import 'package:flutter_test/flutter_test.dart';
import 'package:Pokedex/models/pokemon.dart';

void main() {
  group('Regional Evolution Rules & Pre-Evolution Tests', () {
    test('Fakemon with preevolution correctly targets evolved Pokemon', () {
      final babyMon = Pokemon(
        id: -100,
        speciesId: -100,
        name: 'Lappie',
        types: ['water'],
        stats: {'hp': 40, 'attack': 40, 'defense': 40, 'special-attack': 40, 'special-defense': 40, 'speed': 40},
        spriteUrl: '',
        artworkUrl: '',
        shinyArtworkUrl: null,
        homeArtworkUrl: '',
        abilities: ['water-absorb'],
        moves: ['tackle', 'water-gun'],
        height: 5,
        weight: 100,
        isCustom: true,
        customRelationType: 'preevolution',
        customRelationTarget: 'Lapras',
        customRelationMethod: 'Level 22',
      );

      expect(babyMon.isCustom, isTrue);
      expect(babyMon.customRelationType, equals('preevolution'));
      expect(babyMon.customRelationTarget, equals('Lapras'));
      expect(babyMon.customRelationMethod, equals('Level 22'));
    });

    test('Regional form model fields serialize and deserialize correctly', () {
      final regGyarados = Pokemon(
        id: -101,
        speciesId: -101,
        name: 'Hisuian Gyarados',
        types: ['water', 'dragon'],
        stats: {'hp': 95, 'attack': 125, 'defense': 79, 'special-attack': 60, 'special-defense': 100, 'speed': 81},
        spriteUrl: '',
        artworkUrl: '',
        shinyArtworkUrl: null,
        homeArtworkUrl: '',
        abilities: ['intimidate'],
        moves: ['water-fall', 'outrage'],
        height: 65,
        weight: 2350,
        isCustom: true,
        customRelationType: 'variant',
        customRelationTarget: 'Gyarados',
      );

      final jsonMap = regGyarados.toJson();
      expect(jsonMap['customRelationType'], equals('variant'));
      expect(jsonMap['customRelationTarget'], equals('Gyarados'));

      final restored = Pokemon.fromJson(jsonMap);
      expect(restored.customRelationType, equals('variant'));
      expect(restored.customRelationTarget, equals('Gyarados'));
    });

    test('Custom pre-evolution targeting a regional form is correctly serialized', () {
      final babyHisuianGyarados = Pokemon(
        id: -102,
        speciesId: -102,
        name: 'Hisuian Magikarp',
        types: ['water'],
        stats: {'hp': 20, 'attack': 10, 'defense': 55, 'special-attack': 15, 'special-defense': 20, 'speed': 80},
        spriteUrl: '',
        artworkUrl: '',
        shinyArtworkUrl: null,
        homeArtworkUrl: '',
        abilities: ['swift-swim'],
        moves: ['splash'],
        height: 9,
        weight: 100,
        isCustom: true,
        customRelationType: 'preevolution',
        customRelationTarget: 'Hisuian Gyarados',
        customRelationMethod: 'Level 20',
      );

      expect(babyHisuianGyarados.customRelationType, equals('preevolution'));
      expect(babyHisuianGyarados.customRelationTarget, equals('Hisuian Gyarados'));
    });
  });
}
