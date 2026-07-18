import 'package:flutter/material.dart';
import '../data/type_chart.dart';
import 'type_badge.dart';

class PokemonTypeEffectiveness extends StatelessWidget {
  final List<String> types;

  const PokemonTypeEffectiveness({super.key, required this.types});

  @override
  Widget build(BuildContext context) {
    final Map<String, double> multipliers = {};
    for (final t in TypeChart.types) {
      multipliers[t] = TypeChart.getMultiplier(t, types);
    }

    final superEffective = multipliers.entries.where((e) => e.value > 1.0).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final normalDamage = multipliers.entries.where((e) => e.value == 1.0).toList();
    final resistantTo = multipliers.entries.where((e) => e.value > 0.0 && e.value < 1.0).toList()
      ..sort((a, b) => a.value.compareTo(b.value));
    final immuneTo = multipliers.entries.where((e) => e.value == 0.0).toList();

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E2E),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[800]!.withValues(alpha: 0.5)),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Left Column
              Expanded(
                child: Column(
                  children: [
                    _buildSectionHeader('Super Effective!'),
                    ...superEffective.map((e) => _buildTypeRow(e.key, e.value)),
                    if (superEffective.isEmpty) _buildEmptyRow('None'),
                    
                    const SizedBox(height: 12),
                    _buildSectionHeader('Normal Damage:'),
                    ...normalDamage.map((e) => _buildTypeRow(e.key, e.value)),
                  ],
                ),
              ),
              // Divider
              Container(
                width: 1,
                height: _calculateMaxHeight(superEffective.length, normalDamage.length, resistantTo.length, immuneTo.length),
                color: Colors.grey[800],
              ),
              // Right Column
              Expanded(
                child: Column(
                  children: [
                    _buildSectionHeader('Resistant to:'),
                    ...resistantTo.map((e) => _buildTypeRow(e.key, e.value)),
                    if (resistantTo.isEmpty) _buildEmptyRow('None'),
                    
                    const SizedBox(height: 12),
                    _buildSectionHeader('Immune to:'),
                    ...immuneTo.map((e) => _buildTypeRow(e.key, e.value)),
                    if (immuneTo.isEmpty) _buildEmptyRow('Nothing'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  double _calculateMaxHeight(int se, int nd, int rt, int it) {
    final leftItems = (se == 0 ? 1 : se) + nd + 2; // +2 for headers
    final rightItems = (rt == 0 ? 1 : rt) + (it == 0 ? 1 : it) + 2; // +2 for headers
    final maxItems = leftItems > rightItems ? leftItems : rightItems;
    return maxItems * 34.0; // Approximation for divider height
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        title,
        style: TextStyle(
          color: Colors.grey[300],
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildEmptyRow(String text) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 6),
      margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Center(
        child: Text(
          text,
          style: TextStyle(color: Colors.grey[500], fontSize: 13),
        ),
      ),
    );
  }

  Widget _buildTypeRow(String type, double multiplier) {
    String multiplierText;
    if (multiplier == 0.5) {
      multiplierText = '½×';
    } else if (multiplier == 0.25) {
      multiplierText = '¼×';
    } else if (multiplier == 0.0) {
      multiplierText = '0×';
    } else {
      multiplierText = '${multiplier.toInt()}×';
    }

    final color = TypeColors.getColor(type);

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: Colors.black.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 32,
            child: Text(
              multiplierText,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 14,
                shadows: [Shadow(blurRadius: 2, color: Colors.black54)],
              ),
            ),
          ),
          Text(
            type[0].toUpperCase() + type.substring(1),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w500,
              fontSize: 14,
              shadows: [Shadow(blurRadius: 2, color: Colors.black54)],
            ),
          ),
        ],
      ),
    );
  }
}
