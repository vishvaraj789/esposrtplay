import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../tournaments/model/tournament_model.dart';
import '../provider/tournament_admin_provider.dart';

/// Asks the admin to confirm, then deletes [t] on the server.
/// Returns true if the tournament was deleted.
Future<bool> confirmAndDeleteTournament(BuildContext context, WidgetRef ref, Tournament t) async {
  final messenger = ScaffoldMessenger.of(context);

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Delete tournament?'),
      content: Text(
        '"${t.name}", its registrations, matches and banner will be permanently removed.',
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Delete', style: TextStyle(color: Colors.redAccent)),
        ),
      ],
    ),
  );
  if (confirmed != true) return false;

  final deleted = await ref.read(tournamentAdminActionsControllerProvider.notifier).delete(t.id);
  if (!deleted) {
    final error = ref.read(tournamentAdminActionsControllerProvider).error;
    messenger.showSnackBar(SnackBar(
      content: Text('Could not delete: ${error?.toString().replaceFirst('Exception: ', '') ?? 'try again'}'),
    ));
    return false;
  }
  messenger.showSnackBar(const SnackBar(content: Text('Tournament deleted.')));
  return true;
}