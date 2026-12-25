import 'package:flutter/material.dart';
import '../../models/roster.dart';
import '../../providers/roster_provider.dart';
import '../dialogs/roster_dialogs.dart';

class RosterSelectorSheet {
  static void show(
    BuildContext context, {
    required RosterProvider rosterProvider,
    required RotatingRoster activeRoster,
    required VoidCallback onNewRosterCreated,
  }) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1A1A2E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (modalContext, setModalState) {
            final rosters = rosterProvider.rosters;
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
                            'Select Roster',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.add_circle_outline, color: Color(0xFFFFD600), size: 28),
                            tooltip: 'Create New Roster',
                            onPressed: () {
                              Navigator.pop(ctx);
                              RosterDialogs.showCreateRosterDialog(
                                context,
                                onSuccess: onNewRosterCreated,
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                      child: Text(
                        'Long press and drag to reorder rosters',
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
                          itemCount: rosters.length,
                          onReorderItem: (oldIndex, newIndex) {
                            final adjusted =
                                oldIndex < newIndex ? newIndex + 1 : newIndex;
                            setModalState(() {
                              rosterProvider.reorderRosters(oldIndex, adjusted);
                            });
                          },
                          itemBuilder: (context, index) {
                            final r = rosters[index];
                            final isSelected = r.id == activeRoster.id;
                            return Material(
                              key: ValueKey(r.id),
                              color: Colors.transparent,
                              child: ListTile(
                                leading: Icon(
                                  isSelected ? Icons.check_circle : Icons.circle_outlined,
                                  color: isSelected ? const Color(0xFFFFD600) : Colors.grey,
                                ),
                                title: Text(
                                  r.name,
                                  style: TextStyle(
                                    color: isSelected ? Colors.white : Colors.white70,
                                    fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                  ),
                                ),
                                trailing: Icon(
                                  Icons.drag_handle_rounded,
                                  color: Colors.grey[700],
                                ),
                                onTap: () {
                                  rosterProvider.setActiveRoster(r.id);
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
