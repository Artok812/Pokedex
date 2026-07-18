import 'package:uuid/uuid.dart';
import 'pokemon.dart';

class RosterMember {
  final String id; // Unique UUID for this instance in the roster
  final Pokemon pokemon;
  String selectedAbility; // Must be present

  RosterMember({
    String? id,
    required this.pokemon,
    required this.selectedAbility,
  }) : id = id ?? const Uuid().v4();

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'pokemon': pokemon.toJson(),
      'selectedAbility': selectedAbility,
    };
  }

  factory RosterMember.fromJson(Map<String, dynamic> json) {
    return RosterMember(
      id: json['id'] as String,
      pokemon: Pokemon.fromJson(Map<String, dynamic>.from(json['pokemon'])),
      selectedAbility: json['selectedAbility'] as String,
    );
  }
}

class SubTeamSlot {
  final String? rosterMemberId; // UUID of RosterMember, or null if empty
  final String? heldItem;       // Held item name for this slot, or null if none

  SubTeamSlot({
    this.rosterMemberId,
    this.heldItem,
  });

  Map<String, dynamic> toJson() {
    return {
      'rosterMemberId': rosterMemberId,
      'heldItem': heldItem,
    };
  }

  factory SubTeamSlot.fromJson(Map<String, dynamic> json) {
    return SubTeamSlot(
      rosterMemberId: json['rosterMemberId'] as String?,
      heldItem: json['heldItem'] as String?,
    );
  }
}

class RosterTeam {
  final String id;
  String name;
  final List<SubTeamSlot> slots; // Exactly 6 slots

  RosterTeam({
    String? id,
    required this.name,
    List<SubTeamSlot>? slots,
  })  : id = id ?? const Uuid().v4(),
        slots = slots ?? List<SubTeamSlot>.generate(6, (_) => SubTeamSlot());

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'slots': slots.map((s) => s.toJson()).toList(),
    };
  }

  factory RosterTeam.fromJson(Map<String, dynamic> json) {
    final slotsJson = json['slots'] as List? ?? [];
    final slotsList = List<SubTeamSlot>.generate(6, (i) {
      if (i < slotsJson.length) {
        return SubTeamSlot.fromJson(Map<String, dynamic>.from(slotsJson[i]));
      }
      return SubTeamSlot();
    });

    return RosterTeam(
      id: json['id'] as String,
      name: json['name'] as String,
      slots: slotsList,
    );
  }
}

class RotatingRoster {
  final String id;
  String name;
  final List<RosterMember> members; // Pool (up to 200)
  final List<RosterTeam> teams;     // Multiple sub-teams
  String? activeTeamId;

  RotatingRoster({
    String? id,
    required this.name,
    List<RosterMember>? members,
    List<RosterTeam>? teams,
    this.activeTeamId,
  })  : id = id ?? const Uuid().v4(),
        members = members ?? [],
        teams = teams ?? [] {
    // Ensure we have at least one team
    if (this.teams.isEmpty) {
      final defaultTeam = RosterTeam(name: 'Team 1');
      this.teams.add(defaultTeam);
      activeTeamId ??= defaultTeam.id;
    } else {
      activeTeamId ??= this.teams.first.id;
    }
  }

  bool get isFull => members.length >= 200;
  bool get isEmpty => members.isEmpty;

  RosterTeam? get activeTeam {
    if (activeTeamId == null) return null;
    try {
      return teams.firstWhere((t) => t.id == activeTeamId);
    } catch (e) {
      return null;
    }
  }

  Map<String, int> get activeTeamTypeCoverage {
    final coverage = <String, int>{};
    final team = activeTeam;
    if (team == null) return coverage;

    for (final slot in team.slots) {
      if (slot.rosterMemberId == null) continue;
      try {
        final member = members.firstWhere((m) => m.id == slot.rosterMemberId);
        for (final type in member.pokemon.types) {
          coverage[type] = (coverage[type] ?? 0) + 1;
        }
      } catch (e) {
        // Roster member not found or deleted
      }
    }
    return coverage;
  }

  int get activeTeamTotalStats {
    int total = 0;
    final team = activeTeam;
    if (team == null) return total;

    for (final slot in team.slots) {
      if (slot.rosterMemberId == null) continue;
      try {
        final member = members.firstWhere((m) => m.id == slot.rosterMemberId);
        for (final stat in member.pokemon.stats.values) {
          total += stat;
        }
      } catch (e) {
        // Roster member not found or deleted
      }
    }
    return total;
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'activeTeamId': activeTeamId,
      'members': members.map((m) => m.toJson()).toList(),
      'teams': teams.map((t) => t.toJson()).toList(),
    };
  }

  factory RotatingRoster.fromJson(Map<String, dynamic> json) {
    final membersJson = json['members'] as List? ?? [];
    final membersList = membersJson
        .map((m) => RosterMember.fromJson(Map<String, dynamic>.from(m)))
        .toList();

    final teamsJson = json['teams'] as List?;
    List<RosterTeam> teamsList = [];
    String? activeTeamId = json['activeTeamId'] as String?;

    if (teamsJson == null && json['subTeam'] != null) {
      // Migrate old single team format to multiple teams
      final subTeamJson = json['subTeam'] as List? ?? [];
      final subTeamList = List<SubTeamSlot>.generate(6, (i) {
        if (i < subTeamJson.length) {
          return SubTeamSlot.fromJson(Map<String, dynamic>.from(subTeamJson[i]));
        }
        return SubTeamSlot();
      });
      final defaultTeam = RosterTeam(
        name: 'Team 1',
        slots: subTeamList,
      );
      teamsList = [defaultTeam];
      activeTeamId = defaultTeam.id;
    } else if (teamsJson != null) {
      teamsList = teamsJson
          .map((t) => RosterTeam.fromJson(Map<String, dynamic>.from(t)))
          .toList();
    }

    if (teamsList.isEmpty) {
      final defaultTeam = RosterTeam(name: 'Team 1');
      teamsList.add(defaultTeam);
      activeTeamId = defaultTeam.id;
    } else if (activeTeamId == null || !teamsList.any((t) => t.id == activeTeamId)) {
      activeTeamId = teamsList.first.id;
    }

    return RotatingRoster(
      id: json['id'] as String,
      name: json['name'] as String,
      members: membersList,
      teams: teamsList,
      activeTeamId: activeTeamId,
    );
  }
}
