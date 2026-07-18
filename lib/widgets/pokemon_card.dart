import 'package:flutter/material.dart';
import '../models/pokemon.dart';
import 'type_badge.dart';
import 'offline_image.dart';

class PokemonCard extends StatelessWidget {
  final PokemonListItem pokemon;
  final VoidCallback onTap;

  const PokemonCard({
    super.key,
    required this.pokemon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final typeColor = TypeColors.getColor(_guessTypeFromId(pokemon.id));

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFF1E1E2E),
              Color.lerp(const Color(0xFF1E1E2E), typeColor, 0.15)!,
            ],
          ),
          border: Border.all(
            color: typeColor.withValues(alpha: 0.2),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: typeColor.withValues(alpha: 0.1),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Stack(
          children: [
            // Background Pokeball watermark
            Positioned(
              right: -15,
              bottom: -15,
              child: Icon(
                Icons.catching_pokemon,
                size: 90,
                color: Colors.white.withValues(alpha: 0.04),
              ),
            ),
            // Content
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Pokédex number
                  Text(
                    pokemon.pokedexNumber,
                    style: TextStyle(
                      color: Colors.grey[600],
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  // Name
                  Text(
                    pokemon.displayName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.3,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const Spacer(),
                  // Pokemon image
                  Center(
                    child: Hero(
                      tag: 'pokemon-${pokemon.id}',
                      child: OfflineImage(
                        pokemonId: pokemon.id,
                        height: 90,
                        width: 90,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Rough type guess based on ID for coloring before detail loads.
  /// This is just for visual variety in the grid.
  String _guessTypeFromId(int id) {
    const types = [
      'grass', 'fire', 'water', 'electric', 'psychic',
      'ice', 'dragon', 'dark', 'fairy', 'fighting',
      'flying', 'poison', 'ground', 'rock', 'bug',
      'ghost', 'steel', 'normal',
    ];
    return types[id % types.length];
  }
}
