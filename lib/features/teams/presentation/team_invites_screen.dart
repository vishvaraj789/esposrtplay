import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../provider/invite_provider.dart';
import '../repository/invite_repository.dart';

/// Join requests that teams have sent to this player.
class TeamInvitesScreen extends ConsumerWidget {
  const TeamInvitesScreen({super.key});

  Future<void> _run(BuildContext context, Future<void> Function() action, String done) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
      messenger.showSnackBar(SnackBar(content: Text(done)));
    } catch (e) {
      debugPrint('[invite] action failed: $e');
      messenger.showSnackBar(SnackBar(content: Text(e is String ? e : 'Something went wrong')));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final invites = ref.watch(receivedInvitesProvider);
    final repo = ref.read(inviteRepositoryProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Team Requests')),
      body: invites.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => const Center(child: Text("Couldn't load requests")),
        data: (List<TeamInvite> list) => list.isEmpty
            ? const Center(child: Text('No requests yet'))
            : ListView(
          children: [
            for (final invite in list)
              ListTile(
                leading: const Icon(Icons.shield),
                title: Text(invite.teamName),
                subtitle: const Text('wants you to join'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Decline',
                      icon: const Icon(Icons.close),
                      onPressed: () => _run(context, () => repo.removeInvite(invite.id), 'Request declined'),
                    ),
                    IconButton(
                      tooltip: 'Accept',
                      icon: const Icon(Icons.check),
                      onPressed: () => _run(context, () => repo.accept(invite), 'You joined ${invite.teamName}'),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
