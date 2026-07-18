import 'package:flutter/material.dart';
import '../models/team.dart';
import '../widgets/type_effectiveness_chart.dart';
import '../widgets/offline_image.dart';

class TeamTypeAnalysisScreen extends StatelessWidget {
  final PokemonTeam team;

  const TeamTypeAnalysisScreen({super.key, required this.team});

  @override
  Widget build(BuildContext context) {
    final activeMembers = team.members.where((m) => m != null).toList();

    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'Type Analysis',
          style: TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Team Context Bar
            if (activeMembers.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E1E2E),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.05),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Analyzing: ${team.name}',
                      style: TextStyle(
                        color: Colors.grey[400],
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: activeMembers.map((m) {
                        final pokemon = m!.pokemon;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8.0),
                          child: Tooltip(
                            message: pokemon.displayName,
                            child: Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: const Color(0xFF0F0F1A),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.08),
                                  width: 1.5,
                                ),
                              ),
                              child: ClipOval(
                                child: OfflineImage(
                                  pokemonId: pokemon.id,
                                  fit: BoxFit.contain,
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
            ],

            // Analysis Chart
            if (team.isEmpty)
              const Center(
                child: Padding(
                  padding: EdgeInsets.only(top: 40.0),
                  child: Text(
                    'Add Pokémon to see type analysis',
                    style: TextStyle(color: Colors.grey, fontSize: 16),
                  ),
                ),
              )
            else
              TypeEffectivenessChart(team: team),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}
