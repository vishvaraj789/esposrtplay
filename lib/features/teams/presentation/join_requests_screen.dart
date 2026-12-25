import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/provider/auth_provider.dart';
import '../provider/join_request_provider.dart';
import '../provider/team_provider.dart';

/// Captain only: accept or decline players who asked to join.
class JoinRequestsScreen extends ConsumerWidget {
  const JoinRequestsScreen({super.key});

  Future<void> _run(BuildContext context, Future<void> Function() action, String done) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
      messenger.showSnackBar(SnackBar(content: Text(done)));
    } catch (e) {
      debugPrint('[join request] failed: $e');
      messenger.showSnackBar(SnackBar(content: Text(e is String ? e : 'Something went wrong')));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(authStateProvider).value?.uid;
    final team = uid == null ? null : ref.watch(userTeamProvider(uid)).value;
    final repo = ref.read(joinRequestRepositoryProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Join Requests')),
      body: team == null || team.captainUid != uid
          ? const Center(child: Text('Only a team captain can see requests'))
          : ref.watch(teamJoinRequestsProvider(team.id)).when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => const Center(child: Text("Couldn't load requests")),
        data: (requests) => requests.isEmpty
            ? const Center(child: Text('No requests yet'))
            : ListView(
          children: [
            for (final r in requests)
              ListTile(
                leading: const CircleAvatar(child: Icon(Icons.person)),
                title: Text(r.playerName),
                subtitle: Text(r.role),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Decline',
                      icon: const Icon(Icons.close),
                      onPressed: () => _run(context, () => repo.remove(r.id), 'Request declined'),
                    ),
                    IconButton(
                      tooltip: 'Accept',
                      icon: const Icon(Icons.check),
                      onPressed: () =>
                          _run(context, () => repo.accept(r), '${r.playerName} joined your team'),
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