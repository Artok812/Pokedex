import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../utils/app_colors.dart';
import 'type_badge.dart';

/// Represents a single stat selectable on a Trump Card.
enum TrumpStatKey {
  hp('hp', 'HP'),
  attack('attack', 'ATK'),
  defense('defense', 'DEF'),
  specialAttack('special-attack', 'SP. ATK'),
  specialDefense('special-defense', 'SP. DEF'),
  speed('speed', 'SPEED'),
  height('height', 'HEIGHT'),
  weight('weight', 'WEIGHT');

  final String key;
  final String label;
  const TrumpStatKey(this.key, this.label);

  static TrumpStatKey? fromKey(String? key) {
    if (key == null) return null;
    for (final s in TrumpStatKey.values) {
      if (s.key == key) return s;
    }
    return null;
  }
}

class TrumpCardData {
  final int id;
  final String name;
  final List<String> types;
  final Map<String, int> stats;
  final int height; // decimeters (PokeAPI unit)
  final int weight; // hectograms (PokeAPI unit)

  const TrumpCardData({
    required this.id,
    required this.name,
    required this.types,
    required this.stats,
    required this.height,
    required this.weight,
  });

  double get heightMeters => height / 10.0;
  double get weightKg => weight / 10.0;

  num valueFor(TrumpStatKey stat) {
    switch (stat) {
      case TrumpStatKey.height:
        return height;
      case TrumpStatKey.weight:
        return weight;
      default:
        return stats[stat.key] ?? 0;
    }
  }

  String formattedValueFor(TrumpStatKey stat) {
    switch (stat) {
      case TrumpStatKey.height:
        return '${heightMeters.toStringAsFixed(1)} m';
      case TrumpStatKey.weight:
        return '${weightKg.toStringAsFixed(1)} kg';
      default:
        return '${stats[stat.key] ?? 0}';
    }
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'types': types,
        'stats': stats,
        'height': height,
        'weight': weight,
      };

  factory TrumpCardData.fromJson(Map<String, dynamic> json) {
    final rawTypes = json['types'] as List? ?? [];
    final rawStats = json['stats'] as Map<String, dynamic>? ?? {};
    return TrumpCardData(
      id: (json['id'] as num?)?.toInt() ?? 1,
      name: json['name'] as String? ?? 'unknown',
      types: rawTypes.map((e) => e.toString()).toList(),
      stats: rawStats.map((k, v) => MapEntry(k, (v as num?)?.toInt() ?? 0)),
      height: (json['height'] as num?)?.toInt() ?? 0,
      weight: (json['weight'] as num?)?.toInt() ?? 0,
    );
  }
}

class TrumpCardWidget extends StatelessWidget {
  final TrumpCardData card;
  final String displayName;
  final TrumpStatKey? highlightedStat;
  final bool interactive;
  final void Function(TrumpStatKey stat)? onStatTap;
  final VoidCallback? onCardTap;

  const TrumpCardWidget({
    super.key,
    required this.card,
    required this.displayName,
    this.highlightedStat,
    this.interactive = false,
    this.onStatTap,
    this.onCardTap,
  });

  String get _artUrl =>
      'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/other/official-artwork/${card.id}.png';

  Widget _invisibleStatButton({
    required double left,
    required double top,
    required double width,
    required double height,
    required TrumpStatKey stat,
    BorderRadius? borderRadius,
  }) {
    final isHighlighted = highlightedStat == stat;
    return Positioned(
      left: left,
      top: top,
      width: width,
      height: height,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: interactive && onStatTap != null
            ? () => onStatTap!(stat)
            : onCardTap,
        child: isHighlighted
            ? DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xFFFFD600).withValues(alpha: 0.24),
                  borderRadius: borderRadius ?? BorderRadius.circular(8),
                  border: Border.all(
                    color: const Color(0xFFFFD600).withValues(alpha: 0.85),
                    width: 1.8,
                  ),
                ),
              )
            : const SizedBox.expand(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final type1 = card.types.isNotEmpty ? card.types[0] : 'normal';
    final type2 = card.types.length > 1 ? card.types[1] : null;
    final dexNo = card.id.toString().padLeft(3, '0');

    return AspectRatio(
      aspectRatio: 0.75, // Matches 1500x2000 template exactly
      child: GestureDetector(
        onTap: onCardTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              final h = constraints.maxHeight;

              // Reusable stat value text style matching the cream template panel
              final valueStyle = TextStyle(
                color: const Color(0xFF1A1E2E),
                fontSize: (w * 0.041).clamp(9.0, 18.0),
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
              );

              final isMono = type2 == null;

              return Stack(
                fit: StackFit.expand,
                children: [
                  // Base card template image (mono-type vs dual-type)
                  Image.asset(
                    isMono
                        ? 'assets/images/trump_card_template_mono.jpg'
                        : 'assets/images/trump_card_template.jpg',
                    fit: BoxFit.cover,
                  ),

                  // 1. Pokémon Name banner cover + text
                  Positioned(
                    left: w * 0.068,
                    top: h * 0.088,
                    width: w * (isMono ? 0.635 : 0.505),
                    height: h * 0.050,
                    child: Container(
                      color: const Color(0xFFF5EFE0),
                      padding: EdgeInsets.symmetric(horizontal: w * 0.025),
                      alignment: Alignment.centerLeft,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          displayName.toUpperCase(),
                          style: TextStyle(
                            color: const Color(0xFF111524),
                            fontSize: w * 0.062,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                    ),
                  ),

                  // 2. Type badge circle(s)
                  if (isMono)
                    Positioned(
                      left: w * 0.818,
                      top: h * 0.073,
                      width: w * 0.114,
                      height: w * 0.114,
                      child: _TypeCircleOverlay(type: type1),
                    )
                  else ...[
                    Positioned(
                      left: w * 0.692,
                      top: h * 0.073,
                      width: w * 0.114,
                      height: w * 0.114,
                      child: _TypeCircleOverlay(type: type1),
                    ),
                    Positioned(
                      left: w * 0.818,
                      top: h * 0.073,
                      width: w * 0.114,
                      height: w * 0.114,
                      child: _TypeCircleOverlay(type: type2),
                    ),
                  ],

                  // 3. Center artwork frame (covers placeholder text softly)
                  Positioned(
                    left: w * 0.115,
                    top: h * 0.188,
                    width: w * 0.770,
                    height: h * 0.282,
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          colors: [
                            const Color(0xFFF6F2E8),
                            const Color(0xFFECE6D8).withValues(alpha: 0.97),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      padding: EdgeInsets.all(w * 0.02),
                      child: CachedNetworkImage(
                        imageUrl: _artUrl,
                        fit: BoxFit.contain,
                        placeholder: (_, __) => const Center(
                          child: SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                        errorWidget: (_, __, ___) => const Icon(
                          Icons.catching_pokemon,
                          color: Color(0xFF5A6275),
                          size: 48,
                        ),
                      ),
                    ),
                  ),

                  // 4. Info strip (NO. 000 • HT: X.X m • WT: X.X kg)
                  Positioned(
                    left: w * 0.205,
                    top: h * 0.489,
                    width: w * 0.590,
                    height: h * 0.036,
                    child: Container(
                      color: const Color(0xFFF4EDE0),
                      alignment: Alignment.center,
                      padding: EdgeInsets.symmetric(horizontal: w * 0.015),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'NO. $dexNo  •  HT: ${card.heightMeters.toStringAsFixed(1)} m  •  WT: ${card.weightKg.toStringAsFixed(1)} kg',
                          style: TextStyle(
                            color: const Color(0xFF1A1E2E),
                            fontSize: w * 0.034,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ),
                    ),
                  ),

                  // 5. Base stat value overlays covering "[ 000 ]" placeholders
                  // Left column: HP, ATTACK, DEFENSE
                  Positioned(
                    left: w * 0.370,
                    top: h * 0.688,
                    width: w * 0.130,
                    height: h * 0.056,
                    child: Container(
                      color: const Color(0xFFF5EFE0),
                      alignment: Alignment.center,
                      child: Text(
                        '${card.stats['hp'] ?? 0}',
                        style: valueStyle,
                      ),
                    ),
                  ),
                  Positioned(
                    left: w * 0.370,
                    top: h * 0.763,
                    width: w * 0.130,
                    height: h * 0.056,
                    child: Container(
                      color: const Color(0xFFF5EFE0),
                      alignment: Alignment.center,
                      child: Text(
                        '${card.stats['attack'] ?? 0}',
                        style: valueStyle,
                      ),
                    ),
                  ),
                  Positioned(
                    left: w * 0.370,
                    top: h * 0.838,
                    width: w * 0.130,
                    height: h * 0.056,
                    child: Container(
                      color: const Color(0xFFF5EFE0),
                      alignment: Alignment.center,
                      child: Text(
                        '${card.stats['defense'] ?? 0}',
                        style: valueStyle,
                      ),
                    ),
                  ),

                  // Right column: SPECIAL ATTACK, SPECIAL DEFENSE, SPEED
                  Positioned(
                    left: w * 0.775,
                    top: h * 0.688,
                    width: w * 0.125,
                    height: h * 0.056,
                    child: Container(
                      color: const Color(0xFFF5EFE0),
                      alignment: Alignment.center,
                      child: Text(
                        '${card.stats['special-attack'] ?? 0}',
                        style: valueStyle,
                      ),
                    ),
                  ),
                  Positioned(
                    left: w * 0.775,
                    top: h * 0.763,
                    width: w * 0.125,
                    height: h * 0.056,
                    child: Container(
                      color: const Color(0xFFF5EFE0),
                      alignment: Alignment.center,
                      child: Text(
                        '${card.stats['special-defense'] ?? 0}',
                        style: valueStyle,
                      ),
                    ),
                  ),
                  Positioned(
                    left: w * 0.775,
                    top: h * 0.838,
                    width: w * 0.125,
                    height: h * 0.056,
                    child: Container(
                      color: const Color(0xFFF5EFE0),
                      alignment: Alignment.center,
                      child: Text(
                        '${card.stats['speed'] ?? 0}',
                        style: valueStyle,
                      ),
                    ),
                  ),

                  // 6. INVISIBLE STAT BUTTONS (all 6 base stats + HT + WT)
                  _invisibleStatButton(
                    left: w * 0.375,
                    top: h * 0.484,
                    width: w * 0.210,
                    height: h * 0.048,
                    stat: TrumpStatKey.height,
                  ),
                  _invisibleStatButton(
                    left: w * 0.588,
                    top: h * 0.484,
                    width: w * 0.210,
                    height: h * 0.048,
                    stat: TrumpStatKey.weight,
                  ),
                  _invisibleStatButton(
                    left: w * 0.095,
                    top: h * 0.684,
                    width: w * 0.405,
                    height: h * 0.064,
                    stat: TrumpStatKey.hp,
                  ),
                  _invisibleStatButton(
                    left: w * 0.095,
                    top: h * 0.759,
                    width: w * 0.405,
                    height: h * 0.064,
                    stat: TrumpStatKey.attack,
                  ),
                  _invisibleStatButton(
                    left: w * 0.095,
                    top: h * 0.834,
                    width: w * 0.405,
                    height: h * 0.064,
                    stat: TrumpStatKey.defense,
                  ),
                  _invisibleStatButton(
                    left: w * 0.505,
                    top: h * 0.684,
                    width: w * 0.400,
                    height: h * 0.064,
                    stat: TrumpStatKey.specialAttack,
                  ),
                  _invisibleStatButton(
                    left: w * 0.505,
                    top: h * 0.759,
                    width: w * 0.400,
                    height: h * 0.064,
                    stat: TrumpStatKey.specialDefense,
                  ),
                  _invisibleStatButton(
                    left: w * 0.505,
                    top: h * 0.834,
                    width: w * 0.400,
                    height: h * 0.064,
                    stat: TrumpStatKey.speed,
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _TypeCircleOverlay extends StatelessWidget {
  final String type;

  const _TypeCircleOverlay({required this.type});

  @override
  Widget build(BuildContext context) {
    final color = TypeColors.getColor(type);
    return Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        border: Border.all(
          color: const Color(0xFFE5C97B),
          width: 2,
        ),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.45),
            blurRadius: 6,
          ),
        ],
      ),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(2),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          type.toUpperCase(),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 10,
            fontWeight: FontWeight.w900,
            shadows: [
              Shadow(color: Colors.black54, blurRadius: 3),
            ],
          ),
        ),
      ),
    );
  }
}
