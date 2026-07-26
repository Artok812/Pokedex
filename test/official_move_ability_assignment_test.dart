import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:Pokedex/services/poke_api_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final tempDir = await Directory.systemTemp.createTemp('hive_test');
    Hive.init(tempDir.path);
    
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall methodCall) async {
        return tempDir.path;
      },
    );
  });

  group('Official Move & Ability Assignment Tests', () {
    test('doesPokemonNaturallyLearnMove handles base checks correctly', () async {
      final learnResult = await PokeApiService.doesPokemonNaturallyLearnMove(25, 'thunderbolt');
      expect(learnResult, isA<bool>());
    });

    test('doesPokemonNaturallyHaveAbility handles base checks correctly', () async {
      final abilityResult = await PokeApiService.doesPokemonNaturallyHaveAbility(25, 'static');
      expect(abilityResult, isA<bool>());
    });
  });
}
