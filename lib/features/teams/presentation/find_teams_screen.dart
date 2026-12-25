import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/provider/auth_provider.dart';
import '../provider/join_request_provider.dart';
import '../repository/join_request_repository.dart';
import '../repository/team_repository.dart';

/// Players without a team: browse teams and ask to join.
class FindTeamsScreen extends ConsumerStatefulWidget {
  const FindTeamsScreen({super.key});

  @override
  ConsumerState<FindTeamsScreen> createState() => _FindTeamsScreenState();
}

class _FindTeamsScreenState extends ConsumerState<FindTeamsScreen> {
  late final Future<List<TeamModel>> _teams = ref.read(joinRequestRepositoryProvider).listTeams();
  String _search = '';

  Future<void> _run(Future<void> Function() action, String done) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
      messenger.showSnackBar(SnackBar(content: Text(done)));
    } catch (e) {
      debugPrint('[join request] failed: $e');
      messenger.showSnackBar(const SnackBar(content: Text('Something went wrong')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = ref.watch(authStateProvider).value?.uid;
    final mine = ref.watch(myJoinRequestsProvider).value ?? const <JoinRequest>[];
    final repo = ref.read(joinRequestRepositoryProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Find Teams')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              onChanged: (v) => setState(() => _search = v.trim().toLowerCase()),
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search team name'),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<TeamModel>>(
              future: _teams,
              builder: (context, snap) {
                if (snap.hasError) return const Center(child: Text("Couldn't load teams"));
                if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                final teams = snap.data!.where((t) => t.name.toLowerCase().contains(_search)).toList();
                if (teams.isEmpty) return const Center(child: Text('No teams found'));
                return ListView.builder(
                  itemCount: teams.length,
                  itemBuilder: (context, i) {
                    final team = teams[i];
                    final requestId = '${team.id}_$uid';
                    final requested = mine.any((r) => r.id == requestId);
                    return ListTile(
                      leading: const CircleAvatar(child: Icon(Icons.shield)),
                      title: Text(team.name),
                      subtitle: Text('${team.memberUids.length}/${team.maxMembers} members'),
                      trailing: TextButton(
                        onPressed: uid == null
                            ? null
                            : requested
                            ? () => _run(() => repo.remove(requestId), 'Request cancelled')
                            : team.isFull
                            ? null
                            : () => _run(() => repo.send(teamId: team.id, playerUid: uid), 'Request sent'),
                        child: Text(requested ? 'Cancel' : (team.isFull ? 'Full' : 'Request')),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
