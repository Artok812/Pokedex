import 'package:flutter/material.dart';
import '../../models/team.dart';
import '../../providers/team_provider.dart';
import '../dialogs/team_dialogs.dart';
import '../offline_image.dart';

class TeamSelectorSheet {
  static void show(
    BuildContext context, {
    required TeamProvider teamProvider,
    required PokemonTeam activeTeam,
    required VoidCallback onNewTeamCreated,
  }) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1A1A2E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final teams = teamProvider.teams;
            return SafeArea(
              child: Container(
                padding: const EdgeInsets.only(top: 20, bottom: 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Select Team',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.add_circle_outline, color: Color(0xFFFFD600), size: 28),
                            tooltip: 'Create New Team',
                            onPressed: () {
                              Navigator.pop(ctx);
                              TeamDialogs.showCreateTeamDialog(
                                context,
                                onSuccess: onNewTeamCreated,
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                      child: Text(
                        'Long press and drag to reorder teams',
                        style: TextStyle(
                          color: Colors.grey,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    const Divider(color: Colors.white12, height: 16),
                    Flexible(
                      child: Theme(
                        data: Theme.of(context).copyWith(
                          canvasColor: const Color(0xFF1E1E2E),
                        ),
                        child: ReorderableListView.builder(
                          shrinkWrap: true,
                          itemCount: teams.length,
                          onReorderItem: (oldIndex, newIndex) {
                            final adjusted =
                                oldIndex < newIndex ? newIndex + 1 : newIndex;
                            setModalState(() {
                              teamProvider.reorderTeams(oldIndex, adjusted);
                            });
                          },
                          itemBuilder: (context, index) {
                            final t = teams[index];
                            final isSelected = t.id == activeTeam.id;
                            return Material(
                              key: ValueKey(t.id),
                              color: Colors.transparent,
                              child: ListTile(
                                leading: Icon(
                                  isSelected ? Icons.check_circle : Icons.circle_outlined,
                                  color: isSelected ? const Color(0xFFFFD600) : Colors.grey,
                                ),
                                title: Text(
                                  t.name,
                                  style: TextStyle(
                                    color: isSelected ? Colors.white : Colors.white70,
                                    fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                  ),
                                ),
                                subtitle: Builder(
                                  builder: (context) {
                                    final pokemonIds = t.members
                                        .where((m) => m != null)
                                        .map((m) => m!.pokemon.id)
                                        .toList();
                                    if (pokemonIds.isEmpty) {
                                      return const Text(
                                        'Empty Team',
                                        style: TextStyle(color: Colors.grey, fontSize: 11),
                                      );
                                    }
                                    return Padding(
                                      padding: const EdgeInsets.only(top: 6),
                                      child: Row(
                                        children: pokemonIds.map((id) {
                                          return Container(
                                            margin: const EdgeInsets.only(right: 6),
                                            width: 28,
                                            height: 28,
                                            decoration: BoxDecoration(
                                              color: Colors.white.withValues(alpha: 0.05),
                                              shape: BoxShape.circle,
                                            ),
                                            child: Center(
                                              child: OfflineImage(
                                                pokemonId: id,
                                                width: 24,
                                                height: 24,
                                                fit: BoxFit.contain,
                                              ),
                                            ),
                                          );
                                        }).toList(),
                                      ),
                                    );
                                  },
                                ),
                                trailing: Icon(
                                  Icons.drag_handle_rounded,
                                  color: Colors.grey[700],
                                ),
                                onTap: () {
                                  teamProvider.setActiveTeam(t.id);
                                  Navigator.pop(ctx);
                                },
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
