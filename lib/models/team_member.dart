import 'pokemon.dart';

class TeamMember {
  final Pokemon pokemon;
  String? selectedAbility;
  String? selectedNature;
  String? heldItem;
  final Map<String, int> evs;
  final Map<String, int> ivs;
  final List<String?> selectedMoves;

  TeamMember({
    required this.pokemon,
    this.selectedAbility,
    this.selectedNature,
    this.heldItem,
    Map<String, int>? evs,
    Map<String, int>? ivs,
    List<String?>? selectedMoves,
  })  : evs = evs ?? {
          'hp': 0,
          'attack': 0,
          'defense': 0,
          'special-attack': 0,
          'special-defense': 0,
          'speed': 0,
        },
        ivs = ivs ?? {
          'hp': 31,
          'attack': 31,
          'defense': 31,
          'special-attack': 31,
          'special-defense': 31,
          'speed': 31,
        },
        selectedMoves = selectedMoves ?? List<String?>.filled(4, null);

  Map<String, dynamic> toJson() {
    return {
      'pokemon': pokemon.toJson(),
      'selectedAbility': selectedAbility,
      'selectedNature': selectedNature,
      'heldItem': heldItem,
      'evs': evs,
      'ivs': ivs,
      'selectedMoves': selectedMoves,
    };
  }

  factory TeamMember.fromJson(Map<String, dynamic> json) {
    return TeamMember(
      pokemon: Pokemon.fromJson(Map<String, dynamic>.from(json['pokemon'])),
      selectedAbility: json['selectedAbility'] as String?,
      selectedNature: json['selectedNature'] as String?,
      heldItem: json['heldItem'] as String?,
      evs: json['evs'] != null
          ? Map<String, int>.from(json['evs'] as Map)
          : null,
      ivs: json['ivs'] != null
          ? Map<String, int>.from(json['ivs'] as Map)
          : null,
      selectedMoves: json['selectedMoves'] != null
          ? List<String?>.from(json['selectedMoves'] as List)
          : null,
    );
  }
}
