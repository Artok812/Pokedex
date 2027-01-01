import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../models/pokemon.dart';
import '../models/team.dart';
import '../models/team_member.dart';
import '../services/team_storage_service.dart';

class TeamProvider with ChangeNotifier {
  List<PokemonTeam> _teams = [];
  String? _activeTeamId;

  List<PokemonTeam> get teams => _teams;

  PokemonTeam? get activeTeam {
    if (_activeTeamId == null) return null;
    try {
      return _teams.firstWhere((t) => t.id == _activeTeamId);
    } catch (e) {
      return null;
    }
  }

  TeamProvider() {
    _loadTeams();
  }

  void reload() {
    _loadTeams();
  }

  void _saveActiveTeamId(String? id) {
    if (!Hive.isBoxOpen('ui_state_box')) return;
    final box = Hive.box<String>('ui_state_box');
    if (id == null) {
      box.delete('last_active_team_id');
    } else {
      box.put('last_active_team_id', id);
    }
  }

  String? _loadActiveTeamId() {
    if (!Hive.isBoxOpen('ui_state_box')) return null;
    return Hive.box<String>('ui_state_box').get('last_active_team_id');
  }

  void _loadTeams() {
    _teams = TeamStorageService.loadAllTeams();
    if (_teams.isEmpty) {
      final defaultTeam = PokemonTeam(name: 'My Team');
      _teams.add(defaultTeam);
      _activeTeamId = defaultTeam.id;
      TeamStorageService.saveTeam(defaultTeam);
      _saveActiveTeamId(_activeTeamId);
    } else {
      final savedId = _loadActiveTeamId();
      if (savedId != null && _teams.any((t) => t.id == savedId)) {
        _activeTeamId = savedId;
      } else {
        _activeTeamId = _teams.first.id;
      }
    }
    notifyListeners();
  }

  void setActiveTeam(String id) {
    _activeTeamId = id;
    _saveActiveTeamId(id);
    notifyListeners();
  }

  void createTeam(String name) {
    final team = PokemonTeam(name: name);
    _teams.insert(0, team); // Add to top
    _activeTeamId = team.id;
    _saveActiveTeamId(_activeTeamId);
    TeamStorageService.saveTeam(team);
    TeamStorageService.saveTeamOrder(_teams.map((t) => t.id).toList());
    notifyListeners();
  }

  void deleteTeam(String id) {
    _teams.removeWhere((t) => t.id == id);
    if (_activeTeamId == id) {
      _activeTeamId = _teams.isNotEmpty ? _teams.first.id : null;
      _saveActiveTeamId(_activeTeamId);
    }
    TeamStorageService.deleteTeam(id);
    TeamStorageService.saveTeamOrder(_teams.map((t) => t.id).toList());
    if (_teams.isEmpty) {
      createTeam('My Team');
    } else {
      notifyListeners();
    }
  }

  void reorderTeams(int oldIndex, int newIndex) {
    if (oldIndex < newIndex) {
      newIndex -= 1;
    }
    final PokemonTeam item = _teams.removeAt(oldIndex);
    _teams.insert(newIndex, item);
    TeamStorageService.saveTeamOrder(_teams.map((t) => t.id).toList());
    notifyListeners();
  }

  void renameTeam(String id, String newName) {
    final team = _teams.firstWhere((t) => t.id == id);
    team.name = newName;
    TeamStorageService.saveTeam(team);
    notifyListeners();
  }

  bool addToActiveTeam(Pokemon pokemon) {
    final team = activeTeam;
    if (team == null || !team.canAdd(pokemon)) return false;
    
    final index = team.members.indexOf(null);
    if (index != -1) {
      team.members[index] = TeamMember(
        pokemon: pokemon,
        selectedAbility: pokemon.abilities.isNotEmpty ? pokemon.abilities.first : null,
      );
      TeamStorageService.saveTeam(team);
      notifyListeners();
      return true;
    }
    return false;
  }

  void setMemberInActiveTeam(int index, Pokemon? pokemon) {
    final team = activeTeam;
    if (team == null) return;
    
    if (index >= 0 && index < PokemonTeam.maxSize) {
      team.members[index] = pokemon == null
          ? null
          : TeamMember(
              pokemon: pokemon,
              selectedAbility: pokemon.abilities.isNotEmpty ? pokemon.abilities.first : null,
            );
      TeamStorageService.saveTeam(team);
      notifyListeners();
    }
  }

  void removeFromActiveTeam(int index) {
    setMemberInActiveTeam(index, null);
  }

  void updateActiveTeamMemberAbility(int index, String ability) {
    final team = activeTeam;
    if (team == null) return;
    if (index >= 0 && index < team.members.length) {
      final member = team.members[index];
      if (member != null) {
        member.selectedAbility = ability;
        TeamStorageService.saveTeam(team);
        notifyListeners();
      }
    }
  }

  void updateActiveTeamMemberNature(int index, String nature) {
    final team = activeTeam;
    if (team == null) return;
    if (index >= 0 && index < team.members.length) {
      final member = team.members[index];
      if (member != null) {
        member.selectedNature = nature;
        TeamStorageService.saveTeam(team);
        notifyListeners();
      }
    }
  }

  void updateActiveTeamMemberHeldItem(int index, String heldItem) {
    final team = activeTeam;
    if (team == null) return;
    if (index >= 0 && index < team.members.length) {
      final member = team.members[index];
      if (member != null) {
        member.heldItem = heldItem;
        TeamStorageService.saveTeam(team);
        notifyListeners();
      }
    }
  }

  void updateActiveTeamMemberEv(int index, String statKey, int value) {
    final team = activeTeam;
    if (team == null) return;
    if (index >= 0 && index < team.members.length) {
      final member = team.members[index];
      if (member != null) {
        member.evs[statKey] = value;
        TeamStorageService.saveTeam(team);
        notifyListeners();
      }
    }
  }

  void updateActiveTeamMemberIv(int index, String statKey, int value) {
    final team = activeTeam;
    if (team == null) return;
    if (index >= 0 && index < team.members.length) {
      final member = team.members[index];
      if (member != null) {
        member.ivs[statKey] = value;
        TeamStorageService.saveTeam(team);
        notifyListeners();
      }
    }
  }

  void updateActiveTeamMemberMove(int index, int moveIndex, String? moveName) {
    final team = activeTeam;
    if (team == null) return;
    if (index >= 0 && index < team.members.length) {
      final member = team.members[index];
      if (member != null && moveIndex >= 0 && moveIndex < 4) {
        member.selectedMoves[moveIndex] = moveName;
        TeamStorageService.saveTeam(team);
        notifyListeners();
      }
    }
  }

  bool isActiveTeamFull() {
    return activeTeam?.isFull ?? true;
  }

  bool isPokemonOnActiveTeam(Pokemon pokemon) {
    return activeTeam?.members.any((m) => m != null && m.pokemon.id == pokemon.id) ?? false;
  }

  void swapActiveTeamMembers(int index1, int index2) {
    final team = activeTeam;
    if (team == null) return;
    if (index1 >= 0 && index1 < team.members.length &&
        index2 >= 0 && index2 < team.members.length) {
      final temp = team.members[index1];
      team.members[index1] = team.members[index2];
      team.members[index2] = temp;
      TeamStorageService.saveTeam(team);
      notifyListeners();
    }
  }
}
