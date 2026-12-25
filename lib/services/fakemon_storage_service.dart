import 'dart:convert';
import 'package:hive_flutter/hive_flutter.dart';
import '../models/pokemon.dart';
import '../models/fake_shiny_entry.dart';

class FakemonStorageService {
  static const String _fakemonBox = 'fakemon_box';
  static const String _customMovesBox = 'custom_moves_box';
  static const String _customAbilitiesBox = 'custom_abilities_box';
  static const String _fakeShiniesBox = 'fake_shinies_box';

  static Future<void> init() async {
    await Hive.openBox<String>(_fakemonBox);
    await Hive.openBox<String>(_customMovesBox);
    await Hive.openBox<String>(_customAbilitiesBox);
    await Hive.openBox<String>(_fakeShiniesBox);
  }

  static Future<void> saveFakemonOrder(List<int> ids) async {
    final box = Hive.box<String>(_fakemonBox);
    await box.put('__order__', jsonEncode(ids));
  }

  static Future<void> saveFakemon(Pokemon fakemon) async {
    final box = Hive.box<String>(_fakemonBox);
    final isNew = !box.containsKey(fakemon.id.toString());
    await box.put(fakemon.id.toString(), jsonEncode(fakemon.toJson()));
    
    if (isNew) {
      final orderData = box.get('__order__');
      List<int> intIds = [];
      if (orderData != null) {
        try {
          final List<dynamic> orderIds = jsonDecode(orderData);
          intIds = orderIds.map((x) => x as int).toList();
        } catch (_) {}
      }
      if (!intIds.contains(fakemon.id)) {
        intIds.insert(0, fakemon.id);
        await box.put('__order__', jsonEncode(intIds));
      }
    }
  }

  static Future<void> deleteFakemon(int id) async {
    final box = Hive.box<String>(_fakemonBox);
    await box.delete(id.toString());
    
    final orderData = box.get('__order__');
    if (orderData != null) {
      try {
        final List<dynamic> orderIds = jsonDecode(orderData);
        final intIds = orderIds.map((x) => x as int).toList();
        if (intIds.remove(id)) {
          await box.put('__order__', jsonEncode(intIds));
        }
      } catch (_) {}
    }
  }

  static Pokemon? getFakemon(int id) {
    if (!Hive.isBoxOpen(_fakemonBox)) return null;
    final box = Hive.box<String>(_fakemonBox);
    final data = box.get(id.toString());
    if (data != null) {
      try {
        return Pokemon.fromJson(jsonDecode(data));
      } catch (e) {
        return null;
      }
    }
    return null;
  }

  static List<Pokemon> loadAllFakemon() {
    if (!Hive.isBoxOpen(_fakemonBox)) return [];
    final box = Hive.box<String>(_fakemonBox);
    final List<Pokemon> list = [];
    for (final key in box.keys) {
      if (key == '__order__') continue;
      final data = box.get(key);
      if (data != null) {
        try {
          list.add(Pokemon.fromJson(jsonDecode(data)));
        } catch (e) {
          // ignore corrupted data
        }
      }
    }
    
    // Sort by custom order if saved
    final orderData = box.get('__order__');
    if (orderData != null) {
      try {
        final List<dynamic> orderIds = jsonDecode(orderData);
        final Map<int, int> orderMap = {
          for (int i = 0; i < orderIds.length; i++) orderIds[i] as int: i
        };
        list.sort((a, b) {
          final idxA = orderMap[a.id];
          final idxB = orderMap[b.id];
          if (idxA != null && idxB != null) {
            return idxA.compareTo(idxB);
          }
          if (idxA != null) return -1;
          if (idxB != null) return 1;
          return b.id.compareTo(a.id); // fallback descending
        });
      } catch (_) {
        list.sort((a, b) => b.id.compareTo(a.id));
      }
    } else {
      // Sort by ID descending (newest first, since IDs go from -1 downwards)
      list.sort((a, b) => b.id.compareTo(a.id));
    }
    return list;
  }

  static int generateNextId() {
    final list = loadAllFakemon();
    if (list.isEmpty) return -1;
    int minId = -1;
    for (final p in list) {
      if (p.id < minId) {
        minId = p.id;
      }
    }
    return minId - 1;
  }

  // --- Custom/Fake Moves storage ---
  static Future<void> saveCustomMove(Map<String, dynamic> move) async {
    final box = Hive.box<String>(_customMovesBox);
    final name = move['name'] as String;
    await box.put(name.toLowerCase().trim(), jsonEncode(move));
  }

  static Map<String, dynamic>? getCustomMove(String name) {
    if (!Hive.isBoxOpen(_customMovesBox)) return null;
    final box = Hive.box<String>(_customMovesBox);
    final data = box.get(name.toLowerCase().trim());
    if (data != null) {
      return jsonDecode(data) as Map<String, dynamic>;
    }
    return null;
  }

  static List<Map<String, dynamic>> loadAllCustomMoves() {
    if (!Hive.isBoxOpen(_customMovesBox)) return [];
    final box = Hive.box<String>(_customMovesBox);
    final List<Map<String, dynamic>> list = [];
    for (final key in box.keys) {
      final data = box.get(key);
      if (data != null) {
        list.add(jsonDecode(data) as Map<String, dynamic>);
      }
    }
    return list;
  }

  // --- Custom/Fake Abilities storage ---
  static Future<void> saveCustomAbility(Map<String, dynamic> ability) async {
    final box = Hive.box<String>(_customAbilitiesBox);
    final name = ability['name'] as String;
    await box.put(name.toLowerCase().trim(), jsonEncode(ability));
  }

  static Map<String, dynamic>? getCustomAbility(String name) {
    if (!Hive.isBoxOpen(_customAbilitiesBox)) return null;
    final box = Hive.box<String>(_customAbilitiesBox);
    final data = box.get(name.toLowerCase().trim());
    if (data != null) {
      return jsonDecode(data) as Map<String, dynamic>;
    }
    return null;
  }

  static List<Map<String, dynamic>> loadAllCustomAbilities() {
    if (!Hive.isBoxOpen(_customAbilitiesBox)) return [];
    final box = Hive.box<String>(_customAbilitiesBox);
    final List<Map<String, dynamic>> list = [];
    for (final key in box.keys) {
      final data = box.get(key);
      if (data != null) {
        list.add(jsonDecode(data) as Map<String, dynamic>);
      }
    }
    return list;
  }

  static Future<void> deleteCustomMove(String name) async {
    final box = Hive.box<String>(_customMovesBox);
    await box.delete(name.toLowerCase().trim());
  }

  static Future<void> deleteCustomAbility(String name) async {
    final box = Hive.box<String>(_customAbilitiesBox);
    await box.delete(name.toLowerCase().trim());
  }

  // --- Fake Shiny images storage (official Pokémon only) ---
  static Future<void> saveFakeShinyEntry(FakeShinyEntry entry) async {
    if (!Hive.isBoxOpen(_fakeShiniesBox)) {
      await Hive.openBox<String>(_fakeShiniesBox);
    }
    final box = Hive.box<String>(_fakeShiniesBox);
    await box.put(entry.pokemonId.toString(), jsonEncode(entry.toJson()));
  }

  static FakeShinyEntry? getFakeShinyEntry(int pokemonId) {
    if (!Hive.isBoxOpen(_fakeShiniesBox)) return null;
    final box = Hive.box<String>(_fakeShiniesBox);
    final data = box.get(pokemonId.toString());
    if (data == null) return null;
    try {
      return FakeShinyEntry.fromJson(jsonDecode(data) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  static List<FakeShinyEntry> loadAllFakeShinyEntries() {
    if (!Hive.isBoxOpen(_fakeShiniesBox)) return [];
    final box = Hive.box<String>(_fakeShiniesBox);
    final list = <FakeShinyEntry>[];
    for (final key in box.keys) {
      final data = box.get(key);
      if (data == null) continue;
      try {
        list.add(
          FakeShinyEntry.fromJson(jsonDecode(data) as Map<String, dynamic>),
        );
      } catch (_) {
        // ignore corrupted data
      }
    }
    list.sort((a, b) => a.pokemonId.compareTo(b.pokemonId));
    return list;
  }

  static Future<void> deleteFakeShinyEntry(int pokemonId) async {
    if (!Hive.isBoxOpen(_fakeShiniesBox)) return;
    final box = Hive.box<String>(_fakeShiniesBox);
    await box.delete(pokemonId.toString());
  }

  static Future<void> updateCustomMove(String oldName, Map<String, dynamic> newMove) async {
    final newName = newMove['name'] as String;
    final oldKey = oldName.toLowerCase().trim();
    final newKey = newName.toLowerCase().trim();

    if (oldKey != newKey) {
      await deleteCustomMove(oldName);
    }
    await saveCustomMove(newMove);

    if (oldName != newName) {
      final allFakemon = loadAllFakemon();
      for (final p in allFakemon) {
        if (p.moves.contains(oldName)) {
          final updatedMoves = p.moves.map((m) => m == oldName ? newName : m).toList();
          final updatedP = Pokemon(
            id: p.id,
            speciesId: p.speciesId,
            name: p.name,
            types: p.types,
            stats: p.stats,
            spriteUrl: p.spriteUrl,
            artworkUrl: p.artworkUrl,
            shinyArtworkUrl: p.shinyArtworkUrl,
            homeArtworkUrl: p.homeArtworkUrl,
            abilities: p.abilities,
            moves: updatedMoves,
            height: p.height,
            weight: p.weight,
            isCustom: p.isCustom,
            customDescription: p.customDescription,
            genderRate: p.genderRate,
          );
          await saveFakemon(updatedP);
        }
      }
    }
  }

  static Future<void> updateCustomAbility(String oldName, Map<String, dynamic> newAbility) async {
    final newName = newAbility['name'] as String;
    final oldKey = oldName.toLowerCase().trim();
    final newKey = newName.toLowerCase().trim();

    if (oldKey != newKey) {
      await deleteCustomAbility(oldName);
    }
    await saveCustomAbility(newAbility);

    if (oldName != newName) {
      final allFakemon = loadAllFakemon();
      for (final p in allFakemon) {
        if (p.abilities.contains(oldName)) {
          final updatedAbilities = p.abilities.map((a) => a == oldName ? newName : a).toList();
          final updatedP = Pokemon(
            id: p.id,
            speciesId: p.speciesId,
            name: p.name,
            types: p.types,
            stats: p.stats,
            spriteUrl: p.spriteUrl,
            artworkUrl: p.artworkUrl,
            shinyArtworkUrl: p.shinyArtworkUrl,
            homeArtworkUrl: p.homeArtworkUrl,
            abilities: updatedAbilities,
            moves: p.moves,
            height: p.height,
            weight: p.weight,
            isCustom: p.isCustom,
            customDescription: p.customDescription,
            genderRate: p.genderRate,
          );
          await saveFakemon(updatedP);
        }
      }
    }
  }
}
