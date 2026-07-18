import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/team.dart';
import '../../models/pokemon.dart';
import '../../providers/team_provider.dart';

class TeamDialogs {
  static void showDeleteTeamConfirmation(
    BuildContext context,
    PokemonTeam team, {
    VoidCallback? onDeleted,
  }) {
    final teamProvider = context.read<TeamProvider>();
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
            'Are you sure you want to delete this team? This action cannot be undone.',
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
                teamProvider.deleteTeam(team.id);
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
    final teamProvider = context.read<TeamProvider>();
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
                teamProvider.createTeam(name);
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

  static void showRenameTeamDialog(BuildContext context, PokemonTeam team) {
    final teamProvider = context.read<TeamProvider>();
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
                  teamProvider.renameTeam(team.id, newName.trim());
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

  static void showRemoveConfirmation(
    BuildContext context,
    Pokemon pokemon, {
    required VoidCallback onConfirm,
  }) {
    showDialog(
      context: context,
      builder: (context) {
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
            'Remove ${pokemon.displayName}?',
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          content: Text(
            'Are you sure you want to remove ${pokemon.displayName} from this team slot?',
            style: const TextStyle(color: Colors.white70),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'Cancel',
                style: TextStyle(color: Colors.grey[400]),
              ),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                onConfirm();
              },
              child: const Text(
                'Remove',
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
}
