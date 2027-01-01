import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../models/pokemon.dart';
import '../models/roster.dart';
import '../services/roster_storage_service.dart';

class RosterProvider with ChangeNotifier {
  List<RotatingRoster> _rosters = [];
  String? _activeRosterId;

  List<RotatingRoster> get rosters => _rosters;

  RotatingRoster? get activeRoster {
    if (_activeRosterId == null) return null;
    try {
      return _rosters.firstWhere((r) => r.id == _activeRosterId);
    } catch (e) {
      return null;
    }
  }

  RosterTeam? get activeTeam => activeRoster?.activeTeam;

  RosterProvider() {
    _loadRosters();
  }

  void reload() {
    _loadRosters();
  }

  void _saveActiveRosterId(String? id) {
    if (!Hive.isBoxOpen('ui_state_box')) return;
    final box = Hive.box<String>('ui_state_box');
    if (id == null) {
      box.delete('last_active_roster_id');
    } else {
      box.put('last_active_roster_id', id);
    }
  }

  String? _loadActiveRosterId() {
    if (!Hive.isBoxOpen('ui_state_box')) return null;
    return Hive.box<String>('ui_state_box').get('last_active_roster_id');
  }

  void _loadRosters() {
    _rosters = RosterStorageService.loadAllRosters();
    if (_rosters.isEmpty) {
      final defaultRoster = RotatingRoster(name: 'My Roster');
      _rosters.add(defaultRoster);
      _activeRosterId = defaultRoster.id;
      RosterStorageService.saveRoster(defaultRoster);
      _saveActiveRosterId(_activeRosterId);
    } else {
      final savedId = _loadActiveRosterId();
      if (savedId != null && _rosters.any((r) => r.id == savedId)) {
        _activeRosterId = savedId;
      } else {
        _activeRosterId = _rosters.first.id;
      }
    }
    notifyListeners();
  }

  void setActiveRoster(String id) {
    _activeRosterId = id;
    _saveActiveRosterId(id);
    notifyListeners();
  }

  void createRoster(String name) {
    final roster = RotatingRoster(name: name);
    _rosters.insert(0, roster); // Add to top
    _activeRosterId = roster.id;
    _saveActiveRosterId(_activeRosterId);
    RosterStorageService.saveRoster(roster);
    RosterStorageService.saveRosterOrder(_rosters.map((r) => r.id).toList());
    notifyListeners();
  }

  void deleteRoster(String id) {
    _rosters.removeWhere((r) => r.id == id);
    if (_activeRosterId == id) {
      _activeRosterId = _rosters.isNotEmpty ? _rosters.first.id : null;
      _saveActiveRosterId(_activeRosterId);
    }
    RosterStorageService.deleteRoster(id);
    RosterStorageService.saveRosterOrder(_rosters.map((r) => r.id).toList());
    if (_rosters.isEmpty) {
      createRoster('My Roster');
    } else {
      notifyListeners();
    }
  }

  void reorderRosters(int oldIndex, int newIndex) {
    if (oldIndex < newIndex) {
      newIndex -= 1;
    }
    final RotatingRoster item = _rosters.removeAt(oldIndex);
    _rosters.insert(newIndex, item);
    RosterStorageService.saveRosterOrder(_rosters.map((r) => r.id).toList());
    notifyListeners();
  }

  void renameRoster(String id, String newName) {
    final roster = _rosters.firstWhere((r) => r.id == id);
    roster.name = newName;
    RosterStorageService.saveRoster(roster);
    notifyListeners();
  }

  // --- Team Management inside Active Roster ---

  void createTeamInActiveRoster(String name) {
    final roster = activeRoster;
    if (roster == null) return;

    final newTeam = RosterTeam(name: name);
    roster.teams.add(newTeam);
    roster.activeTeamId = newTeam.id;
    RosterStorageService.saveRoster(roster);
    notifyListeners();
  }

  void renameTeamInActiveRoster(String teamId, String newName) {
    final roster = activeRoster;
    if (roster == null) return;

    try {
      final team = roster.teams.firstWhere((t) => t.id == teamId);
      team.name = newName;
      RosterStorageService.saveRoster(roster);
      notifyListeners();
    } catch (e) {
      // Team not found
    }
  }

  void deleteTeamInActiveRoster(String teamId) {
    final roster = activeRoster;
    if (roster == null) return;

    roster.teams.removeWhere((t) => t.id == teamId);
    if (roster.activeTeamId == teamId) {
      roster.activeTeamId = roster.teams.isNotEmpty ? roster.teams.first.id : null;
    }

    // Ensure we always have at least one team
    if (roster.teams.isEmpty) {
      final defaultTeam = RosterTeam(name: 'Team 1');
      roster.teams.add(defaultTeam);
      roster.activeTeamId = defaultTeam.id;
    }

    RosterStorageService.saveRoster(roster);
    notifyListeners();
  }

  void setActiveTeamInActiveRoster(String teamId) {
    final roster = activeRoster;
    if (roster == null) return;

    if (roster.teams.any((t) => t.id == teamId)) {
      roster.activeTeamId = teamId;
      RosterStorageService.saveRoster(roster);
      notifyListeners();
    }
  }

  void reorderTeamsInActiveRoster(int oldIndex, int newIndex) {
    final roster = activeRoster;
    if (roster == null) return;

    if (oldIndex < newIndex) {
      newIndex -= 1;
    }
    final RosterTeam item = roster.teams.removeAt(oldIndex);
    roster.teams.insert(newIndex, item);
    RosterStorageService.saveRoster(roster);
    notifyListeners();
  }

  // --- Member Management inside Active Roster ---

  bool addPokemonToRoster(Pokemon pokemon) {
    final roster = activeRoster;
    if (roster == null || roster.isFull) return false;

    final member = RosterMember(
      pokemon: pokemon,
      selectedAbility: pokemon.abilities.isNotEmpty ? pokemon.abilities.first : 'None',
    );

    roster.members.add(member);
    RosterStorageService.saveRoster(roster);
    notifyListeners();
    return true;
  }

  void removePokemonFromRoster(String memberId) {
    final roster = activeRoster;
    if (roster == null) return;

    roster.members.removeWhere((m) => m.id == memberId);

    // If it was in any sub-team of this roster, clear the slot
    for (final team in roster.teams) {
      for (int i = 0; i < team.slots.length; i++) {
        if (team.slots[i].rosterMemberId == memberId) {
          team.slots[i] = SubTeamSlot();
        }
      }
    }

    RosterStorageService.saveRoster(roster);
    notifyListeners();
  }

  void updateRosterMemberAbility(String memberId, String ability) {
    final roster = activeRoster;
    if (roster == null) return;

    try {
      final member = roster.members.firstWhere((m) => m.id == memberId);
      member.selectedAbility = ability;
      RosterStorageService.saveRoster(roster);
      notifyListeners();
    } catch (e) {
      // Member not found
    }
  }

  // --- Sub-Team Slot Management (on active team) ---

  void setSubTeamSlot(int slotIndex, String? memberId) {
    final roster = activeRoster;
    if (roster == null) return;

    final team = roster.activeTeam;
    if (team == null) return;

    if (slotIndex >= 0 && slotIndex < 6) {
      // Prevent the exact same RosterMember instance from being in multiple slots of the ACTIVE team
      if (memberId != null) {
        for (int i = 0; i < team.slots.length; i++) {
          if (team.slots[i].rosterMemberId == memberId) {
            team.slots[i] = SubTeamSlot(rosterMemberId: null, heldItem: team.slots[i].heldItem);
          }
        }
      }

      team.slots[slotIndex] = SubTeamSlot(
        rosterMemberId: memberId,
        heldItem: team.slots[slotIndex].heldItem,
      );
      RosterStorageService.saveRoster(roster);
      notifyListeners();
    }
  }

  void updateSubTeamSlotHeldItem(int slotIndex, String? heldItem) {
    final roster = activeRoster;
    if (roster == null) return;

    final team = roster.activeTeam;
    if (team == null) return;

    if (slotIndex >= 0 && slotIndex < 6) {
      team.slots[slotIndex] = SubTeamSlot(
        rosterMemberId: team.slots[slotIndex].rosterMemberId,
        heldItem: heldItem,
      );
      RosterStorageService.saveRoster(roster);
      notifyListeners();
    }
  }

  void removeMemberFromSubTeam(int slotIndex) {
    final roster = activeRoster;
    if (roster == null) return;

    final team = roster.activeTeam;
    if (team == null) return;

    if (slotIndex >= 0 && slotIndex < 6) {
      team.slots[slotIndex] = SubTeamSlot();
      RosterStorageService.saveRoster(roster);
      notifyListeners();
    }
  }

  // --- Helper Queries for UI ---

  bool isMemberOnActiveTeam(String memberId) {
    final team = activeRoster?.activeTeam;
    if (team == null) return false;
    return team.slots.any((s) => s.rosterMemberId == memberId);
  }

  int? getActiveTeamSlotIndex(String memberId) {
    final team = activeRoster?.activeTeam;
    if (team == null) return null;
    for (int i = 0; i < team.slots.length; i++) {
      if (team.slots[i].rosterMemberId == memberId) {
        return i;
      }
    }
    return null;
  }

  List<String> getMemberTeamNames(String memberId) {
    final roster = activeRoster;
    if (roster == null) return [];

    final List<String> names = [];
    for (final team in roster.teams) {
      if (team.slots.any((s) => s.rosterMemberId == memberId)) {
        names.add(team.name);
      }
    }
    return names;
  }

  bool isPokemonOnActiveRoster(Pokemon pokemon) {
    final roster = activeRoster;
    if (roster == null) return false;
    return roster.members.any((m) => m.pokemon.id == pokemon.id);
  }

  void swapSubTeamSlots(int slotIndex1, int slotIndex2) {
    final roster = activeRoster;
    if (roster == null) return;

    final team = roster.activeTeam;
    if (team == null) return;

    if (slotIndex1 >= 0 && slotIndex1 < 6 && slotIndex2 >= 0 && slotIndex2 < 6) {
      final temp = team.slots[slotIndex1];
      team.slots[slotIndex1] = team.slots[slotIndex2];
      team.slots[slotIndex2] = temp;
      RosterStorageService.saveRoster(roster);
      notifyListeners();
    }
  }
}
