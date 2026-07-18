import 'package:flutter_test/flutter_test.dart';
import 'package:Pokedex/models/team_member.dart';
import 'package:Pokedex/models/pokemon.dart';

void main() {
  group('TeamMember Moves tests', () {
    final mockPokemon = Pokemon(
      id: 25,
      speciesId: 25,
      name: 'pikachu',
      types: ['electric'],
      stats: {'hp': 35, 'attack': 55, 'defense': 40, 'special-attack': 50, 'special-defense': 50, 'speed': 90},
      spriteUrl: 'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/25.png',
      artworkUrl: 'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/other/official-artwork/25.png',
      shinyArtworkUrl: null,
      homeArtworkUrl: '',
      abilities: ['static', 'lightning-rod'],
      moves: ['thunderbolt', 'quick-attack', 'iron-tail', 'electro-ball'],
      height: 4,
      weight: 60,
    );

    test('TeamMember initializes with 4 null moves by default', () {
      final member = TeamMember(pokemon: mockPokemon);
      expect(member.selectedMoves.length, 4);
      expect(member.selectedMoves.every((m) => m == null), isTrue);
    });

    test('TeamMember serializes and deserializes selectedMoves correctly', () {
      final member = TeamMember(
        pokemon: mockPokemon,
        selectedMoves: ['thunderbolt', 'quick-attack', null, null],
      );

      final json = member.toJson();
      expect(json['selectedMoves'], ['thunderbolt', 'quick-attack', null, null]);

      final deserialized = TeamMember.fromJson(json);
      expect(deserialized.selectedMoves.length, 4);
      expect(deserialized.selectedMoves[0], 'thunderbolt');
      expect(deserialized.selectedMoves[1], 'quick-attack');
      expect(deserialized.selectedMoves[2], isNull);
      expect(deserialized.selectedMoves[3], isNull);
    });

    test('TeamMember deserialization defaults to 4 null moves if field is missing', () {
      final member = TeamMember(pokemon: mockPokemon);
      final json = member.toJson();
      json.remove('selectedMoves'); // Remove selectedMoves key to simulate old database records

      final deserialized = TeamMember.fromJson(json);
      expect(deserialized.selectedMoves.length, 4);
      expect(deserialized.selectedMoves.every((m) => m == null), isTrue);
    });
  });
}
