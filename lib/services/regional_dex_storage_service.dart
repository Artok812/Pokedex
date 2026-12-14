import 'dart:convert';
import 'package:hive_flutter/hive_flutter.dart';
import '../models/regional_dex.dart';

abstract class RegionalDexStorage {
  List<RegionalDex> loadAllDexes();
  Future<void> saveDex(RegionalDex dex);
  Future<void> deleteDex(String id);
  Future<void> saveDexOrder(List<String> orderedIds);
}

class HiveRegionalDexStorage implements RegionalDexStorage {
  const HiveRegionalDexStorage();

  @override
  List<RegionalDex> loadAllDexes() => RegionalDexStorageService.loadAllDexes();

  @override
  Future<void> saveDex(RegionalDex dex) => RegionalDexStorageService.saveDex(dex);

  @override
  Future<void> deleteDex(String id) => RegionalDexStorageService.deleteDex(id);

  @override
  Future<void> saveDexOrder(List<String> orderedIds) =>
      RegionalDexStorageService.saveDexOrder(orderedIds);
}

/// Persists user-created Regional Pokédexes in Hive with explicit list ordering.
class RegionalDexStorageService {
  static const String boxName = 'regional_dexes_box';
  static const String orderKey = 'regional_dex_order';

  static Future<void> init() async {
    await Hive.openBox<String>(boxName);
  }

  static Future<void> saveDex(RegionalDex dex) async {
    final box = Hive.box<String>(boxName);
    await box.put(dex.id, jsonEncode(dex.toJson()));
  }

  static Future<void> deleteDex(String id) async {
    final box = Hive.box<String>(boxName);
    await box.delete(id);
  }

  static Future<void> saveDexOrder(List<String> orderedIds) async {
    final box = Hive.box<String>(boxName);
    await box.put(orderKey, jsonEncode(orderedIds));
  }

  static List<String> loadDexOrder() {
    if (!Hive.isBoxOpen(boxName)) return [];
    final box = Hive.box<String>(boxName);
    final data = box.get(orderKey);
    if (data == null) return [];
    try {
      return List<String>.from(jsonDecode(data));
    } catch (_) {
      return [];
    }
  }

  static List<RegionalDex> loadAllDexes() {
    if (!Hive.isBoxOpen(boxName)) return [];
    final box = Hive.box<String>(boxName);
    final dexes = <RegionalDex>[];

    for (final key in box.keys) {
      if (key == orderKey) continue;
      final data = box.get(key);
      if (data == null) continue;
      try {
        dexes.add(RegionalDex.fromJson(Map<String, dynamic>.from(jsonDecode(data))));
      } catch (_) {
        // Ignore corrupted entry
      }
    }

    final order = loadDexOrder();
    if (order.isNotEmpty) {
      final orderMap = {for (int i = 0; i < order.length; i++) order[i]: i};
      dexes.sort((a, b) {
        final idxA = orderMap[a.id];
        final idxB = orderMap[b.id];
        if (idxA != null && idxB != null) return idxA.compareTo(idxB);
        if (idxA != null) return -1;
        if (idxB != null) return 1;
        return a.name.compareTo(b.name);
      });
    } else {
      dexes.sort((a, b) => a.name.compareTo(b.name));
    }
    return dexes;
  }
}
