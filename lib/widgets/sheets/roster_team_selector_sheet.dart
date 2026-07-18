import 'package:flutter/material.dart';
import '../../models/roster.dart';
import '../../providers/roster_provider.dart';
import '../dialogs/roster_team_dialogs.dart';
import '../offline_image.dart';

class RosterTeamSelectorSheet {
  static void show(
    BuildContext context, {
    required RosterProvider rosterProvider,
    required RotatingRoster activeRoster,
    required RosterTeam activeTeam,
    required VoidCallback onNewTeamCreated,
  }) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1A1A2E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        String searchQuery = '';
        return StatefulBuilder(
          builder: (modalContext, setModalState) {
            final teams = activeRoster.teams;
            final filteredTeams = teams.where((t) {
              return t.name.toLowerCase().contains(searchQuery.toLowerCase());
            }).toList();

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
                              RosterTeamDialogs.showCreateTeamDialog(
                                context,
                                onSuccess: onNewTeamCreated,
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (teams.length > 3)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                        child: Container(
                          height: 38,
                          decoration: BoxDecoration(
                            color: const Color(0xFF1E1E2E),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.grey[800]!),
                          ),
                          child: Row(
                            children: [
                              const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 10),
                                child: Icon(Icons.search, color: Colors.grey, size: 16),
                              ),
                              Expanded(
                                child: TextField(
                                  style: const TextStyle(color: Colors.white, fontSize: 13),
                                  decoration: const InputDecoration(
                                    border: InputBorder.none,
                                    hintText: 'Search teams...',
                                    hintStyle: TextStyle(color: Colors.grey, fontSize: 13),
                                    contentPadding: EdgeInsets.only(bottom: 12),
                                  ),
                                  onChanged: (val) {
                                    setModalState(() {
                                      searchQuery = val;
                                    });
                                  },
                                ),
                              ),
                            ],
                          ),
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
                          itemCount: filteredTeams.length,
                          onReorder: (oldIndex, newIndex) {
                            final item = filteredTeams[oldIndex];
                            final targetIndex = newIndex;
                            
                            final origOldIndex = activeRoster.teams.indexOf(item);
                            
                            int origNewIndex = targetIndex;
                            if (targetIndex < filteredTeams.length) {
                              final targetItem = filteredTeams[targetIndex];
                              origNewIndex = activeRoster.teams.indexOf(targetItem);
                            } else {
                              origNewIndex = activeRoster.teams.length;
                            }

                            setModalState(() {
                              rosterProvider.reorderTeamsInActiveRoster(origOldIndex, origNewIndex);
                            });
                          },
                          itemBuilder: (context, index) {
                            final t = filteredTeams[index];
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
                                    final pokemonIds = t.slots
                                        .where((s) => s.rosterMemberId != null)
                                        .map((s) {
                                          final member = activeRoster.members
                                              .where((m) => m.id == s.rosterMemberId)
                                              .firstOrNull;
                                          return member?.pokemon.id;
                                        })
                                        .whereType<int>()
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
                                  rosterProvider.setActiveTeamInActiveRoster(t.id);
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
