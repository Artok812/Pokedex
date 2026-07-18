import 'package:flutter/material.dart';
import '../models/team.dart';
import '../models/pokemon.dart';
import '../data/type_chart.dart';
import 'type_badge.dart';
import 'offline_image.dart';

class TypeEffectivenessChart extends StatelessWidget {
  final PokemonTeam team;

  const TypeEffectivenessChart({super.key, required this.team});

  @override
  Widget build(BuildContext context) {
    if (team.isEmpty) {
      return const SizedBox.shrink();
    }

    final resistances = <String, List<Pokemon>>{};
    final weaknesses = <String, List<Pokemon>>{};
    final immunities = <String, List<Pokemon>>{};

    for (final attackingType in TypeChart.types) {
      resistances[attackingType] = [];
      weaknesses[attackingType] = [];
      immunities[attackingType] = [];

      for (final member in team.members) {
        if (member == null) continue;
        final pokemon = member.pokemon;
        final mult = TypeChart.getMultiplier(attackingType, pokemon.types);
        if (mult == 0.0) {
          immunities[attackingType]!.add(pokemon);
        } else if (mult < 1.0) {
          resistances[attackingType]!.add(pokemon);
        } else if (mult > 1.0) {
          weaknesses[attackingType]!.add(pokemon);
        }
      }
    }

    // Sort types so we only display ones that are relevant
    final relevantResistantTypes = TypeChart.types
        .where((t) => resistances[t]!.isNotEmpty || immunities[t]!.isNotEmpty)
        .toList();
    final relevantWeakTypes = TypeChart.types
        .where((t) => weaknesses[t]!.isNotEmpty)
        .toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = constraints.maxWidth < 600;

        final resistantColumn = _buildColumn(
          'Resistant to',
          relevantResistantTypes,
          resistances,
          immunities: immunities,
        );

        final weakColumn = _buildColumn(
          'Weak against',
          relevantWeakTypes,
          weaknesses,
        );

        if (isNarrow) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              resistantColumn,
              const SizedBox(height: 32),
              weakColumn,
            ],
          );
        } else {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: resistantColumn),
              const SizedBox(width: 20),
              Expanded(child: weakColumn),
            ],
          );
        }
      },
    );
  }

  Widget _buildColumn(
      String title, List<String> types, Map<String, List<Pokemon>> data,
      {Map<String, List<Pokemon>>? immunities}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 12),
        if (types.isEmpty)
          Text(
            'None',
            style: TextStyle(
              color: Colors.grey[600],
              fontSize: 14,
            ),
          )
        else
          ...types.map((type) => _buildTypeRow(
              type, data[type]!, immunities != null ? immunities[type]! : [])),
      ],
    );
  }

  Widget _buildTypeRow(
      String type, List<Pokemon> primaryList, List<Pokemon> immuneList) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E2E),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 95, // Adequate space for type badge (e.g. Fighting, Electric)
            child: Align(
              alignment: Alignment.centerLeft,
              child: TypeBadge(type: type),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ...immuneList.map((p) => _buildSprite(p, isImmune: true)),
                ...primaryList.map((p) => _buildSprite(p)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSprite(Pokemon pokemon, {bool isImmune = false}) {
    return Stack(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: const Color(0xFF0F0F1A),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white.withValues(alpha: 0.08), width: 1),
          ),
          child: ClipOval(
            child: OfflineImage(
              pokemonId: pokemon.id,
              fit: BoxFit.contain,
            ),
          ),
        ),
        if (isImmune)
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: const BoxDecoration(
                color: Colors.blueAccent,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.shield, size: 8, color: Colors.white),
            ),
          ),
      ],
    );
  }
}
