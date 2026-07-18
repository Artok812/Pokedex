import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/roster.dart';
import '../../providers/roster_provider.dart';

class RosterTeamDialogs {
  static void showDeleteTeamConfirmation(
    BuildContext context,
    RosterTeam team, {
    VoidCallback? onDeleted,
  }) {
    final rosterProvider = context.read<RosterProvider>();
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1E1E2E),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: Colors.grey[800]!.withValues(alpha: 0.5),
              width: 1,
            ),
          ),
          title: Text(
            'Delete "${team.name}"?',
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          content: const Text(
            'Are you sure you want to delete this team? This action will not delete Pokémon from your roster pool.',
            style: TextStyle(color: Colors.white70),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                'Cancel',
                style: TextStyle(color: Colors.grey[400]),
              ),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                rosterProvider.deleteTeamInActiveRoster(team.id);
                if (onDeleted != null) {
                  onDeleted();
                }
              },
              child: const Text(
                'Delete',
                style: TextStyle(
                  color: Colors.redAccent,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  static void showCreateTeamDialog(
    BuildContext context, {
    VoidCallback? onSuccess,
  }) {
    final rosterProvider = context.read<RosterProvider>();
    showDialog(
      context: context,
      builder: (ctx) {
        String newName = '';
        return AlertDialog(
          backgroundColor: const Color(0xFF1E1E2E),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: Colors.grey[800]!.withValues(alpha: 0.5),
              width: 1,
            ),
          ),
          title: const Text(
            'Create New Team',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          content: TextField(
            autofocus: true,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: 'Enter team name',
              hintStyle: TextStyle(color: Colors.grey[600]),
              enabledBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: Colors.grey[700]!),
              ),
              focusedBorder: const UnderlineInputBorder(
                borderSide: BorderSide(color: Color(0xFFFFD600)),
              ),
            ),
            onChanged: (val) => newName = val,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                'Cancel',
                style: TextStyle(color: Colors.grey[400]),
              ),
            ),
            TextButton(
              onPressed: () {
                final name = newName.trim().isEmpty ? 'New Team' : newName.trim();
                rosterProvider.createTeamInActiveRoster(name);
                Navigator.pop(ctx);
                if (onSuccess != null) {
                  onSuccess();
                }
              },
              child: const Text(
                'Create',
                style: TextStyle(
                  color: Color(0xFFFFD600),
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  static void showRenameTeamDialog(BuildContext context, RosterTeam team) {
    final rosterProvider = context.read<RosterProvider>();
    showDialog(
      context: context,
      builder: (ctx) {
        String newName = team.name;
        return AlertDialog(
          backgroundColor: const Color(0xFF1E1E2E),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: Colors.grey[800]!.withValues(alpha: 0.5),
              width: 1,
            ),
          ),
          title: const Text(
            'Rename Team',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          content: TextFormField(
            initialValue: team.name,
            autofocus: true,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: 'Enter team name',
              hintStyle: TextStyle(color: Colors.grey[600]),
              enabledBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: Colors.grey[700]!),
              ),
              focusedBorder: const UnderlineInputBorder(
                borderSide: BorderSide(color: Color(0xFFFFD600)),
              ),
            ),
            onChanged: (val) => newName = val,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                'Cancel',
                style: TextStyle(color: Colors.grey[400]),
              ),
            ),
            TextButton(
              onPressed: () {
                if (newName.trim().isNotEmpty) {
                  rosterProvider.renameTeamInActiveRoster(team.id, newName.trim());
                }
                Navigator.pop(ctx);
              },
              child: const Text(
                'Save',
                style: TextStyle(
                  color: Color(0xFFFFD600),
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
