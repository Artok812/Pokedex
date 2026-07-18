import 'package:uuid/uuid.dart';
import 'pokemon.dart';
import 'team_member.dart';

class PokemonTeam {
  static const int maxSize = 6;
  
  final String id;
  String name;
  final List<TeamMember?> members;

  PokemonTeam({
    String? id,
    this.name = 'My Team',
    List<TeamMember?>? members,
  })  : id = id ?? const Uuid().v4(),
        members = members ?? List<TeamMember?>.filled(maxSize, null);

  bool get isFull => members.where((m) => m != null).length >= maxSize;
  bool get isEmpty => members.every((m) => m == null);
  int get size => members.where((m) => m != null).length;

  bool canAdd(Pokemon pokemon) {
    if (isFull) return false;
    return true;
  }

  Map<String, int> get typeCoverage {
    final coverage = <String, int>{};
    for (final member in members) {
      if (member == null) continue;
      for (final type in member.pokemon.types) {
        coverage[type] = (coverage[type] ?? 0) + 1;
      }
    }
    return coverage;
  }

  int get totalStats {
    int total = 0;
    for (final member in members) {
      if (member == null) continue;
      for (final stat in member.pokemon.stats.values) {
        total += stat;
      }
    }
    return total;
  }

  // Serialization for Hive
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'members': members.map((m) {
        if (m == null) return null;
        return m.toJson();
      }).toList(),
    };
  }

  factory PokemonTeam.fromJson(Map<String, dynamic> json) {
    final rawMembers = json['members'] as List;
    final List<TeamMember?> membersList = List<TeamMember?>.filled(maxSize, null);
    for (int i = 0; i < rawMembers.length && i < maxSize; i++) {
      final m = rawMembers[i];
      if (m != null) {
        membersList[i] = TeamMember.fromJson(Map<String, dynamic>.from(m));
      }
    }
    return PokemonTeam(
      id: json['id'] as String,
      name: json['name'] as String,
      members: membersList,
    );
  }
}
