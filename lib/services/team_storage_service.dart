import 'dart:convert';
import 'package:hive_flutter/hive_flutter.dart';
import '../models/team.dart';

class TeamStorageService {
  static const String _teamsBox = 'teams_box';

  static Future<void> init() async {
    await Hive.openBox<String>(_teamsBox);
  }

  static Future<void> saveTeam(PokemonTeam team) async {
    final box = Hive.box<String>(_teamsBox);
    await box.put(team.id, jsonEncode(team.toJson()));
  }

  static Future<void> deleteTeam(String id) async {
    final box = Hive.box<String>(_teamsBox);
    await box.delete(id);
  }

  static Future<void> saveTeamOrder(List<String> orderedIds) async {
    final box = Hive.box<String>(_teamsBox);
    await box.put('team_order', jsonEncode(orderedIds));
  }

  static List<String> loadTeamOrder() {
    final box = Hive.box<String>(_teamsBox);
    final data = box.get('team_order');
    if (data != null) {
      try {
        return List<String>.from(jsonDecode(data));
      } catch (e) {
        return [];
      }
    }
    return [];
  }

  static List<PokemonTeam> loadAllTeams() {
    final box = Hive.box<String>(_teamsBox);
    final List<PokemonTeam> teams = [];
    
    for (final key in box.keys) {
      if (key == 'team_order') continue; // Skip order key
      final data = box.get(key);
      if (data != null) {
        try {
          teams.add(PokemonTeam.fromJson(jsonDecode(data)));
        } catch (e) {
          // ignore corrupted data
        }
      }
    }
    
    // Sort according to team_order first, then fallback to name alphabetically
    final order = loadTeamOrder();
    if (order.isNotEmpty) {
      final orderMap = {for (int i = 0; i < order.length; i++) order[i]: i};
      teams.sort((a, b) {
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
      teams.sort((a, b) => a.name.compareTo(b.name));
    }
    return teams;
  }
}
