import 'dart:convert';
import 'package:hive_flutter/hive_flutter.dart';
import '../models/roster.dart';

class RosterStorageService {
  static const String _rostersBox = 'rosters_box';

  static Future<void> init() async {
    await Hive.openBox<String>(_rostersBox);
  }

  static Future<void> saveRoster(RotatingRoster roster) async {
    final box = Hive.box<String>(_rostersBox);
    await box.put(roster.id, jsonEncode(roster.toJson()));
  }

  static Future<void> deleteRoster(String id) async {
    final box = Hive.box<String>(_rostersBox);
    await box.delete(id);
  }

  static Future<void> saveRosterOrder(List<String> orderedIds) async {
    final box = Hive.box<String>(_rostersBox);
    await box.put('roster_order', jsonEncode(orderedIds));
  }

  static List<String> loadRosterOrder() {
    final box = Hive.box<String>(_rostersBox);
    final data = box.get('roster_order');
    if (data != null) {
      try {
        return List<String>.from(jsonDecode(data));
      } catch (e) {
        return [];
      }
    }
    return [];
  }

  static List<RotatingRoster> loadAllRosters() {
    final box = Hive.box<String>(_rostersBox);
    final List<RotatingRoster> rosters = [];
    
    for (final key in box.keys) {
      if (key == 'roster_order') continue; // Skip order key
      final data = box.get(key);
      if (data != null) {
        try {
          rosters.add(RotatingRoster.fromJson(jsonDecode(data)));
        } catch (e) {
          // ignore corrupted data
        }
      }
    }
    
    // Sort according to roster_order first, then fallback to name alphabetically
    final order = loadRosterOrder();
    if (order.isNotEmpty) {
      final orderMap = {for (int i = 0; i < order.length; i++) order[i]: i};
      rosters.sort((a, b) {
        final indexA = orderMap[a.id];
        final indexB = orderMap[b.id];
        if (indexA != null && indexB != null) {
          return indexA.compareTo(indexB);
        }
        if (indexA != null) return -1;
        if (indexB != null) return 1;
        return a.name.compareTo(b.name);
      });
    } else {
      rosters.sort((a, b) => a.name.compareTo(b.name));
    }
    return rosters;
  }
}
