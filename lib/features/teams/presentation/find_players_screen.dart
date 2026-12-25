import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/provider/auth_provider.dart';
import '../provider/invite_provider.dart';
import '../provider/team_provider.dart';
import '../repository/invite_repository.dart';
import '../repository/team_repository.dart';

/// Captain only: search players and invite them to the team.
class FindPlayersScreen extends ConsumerStatefulWidget {
  const FindPlayersScreen({super.key});

  @override
  ConsumerState<FindPlayersScreen> createState() => _FindPlayersScreenState();
}

class _FindPlayersScreenState extends ConsumerState<FindPlayersScreen> {
  late Future<List<PlayerCardInfo>> _players = ref.read(inviteRepositoryProvider).findPlayers('');

  void _search(String text) {
    setState(() {
      _players = ref.read(inviteRepositoryProvider).findPlayers(text);
    });
  }

  Future<void> _invite(TeamModel team, PlayerCardInfo player) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(inviteRepositoryProvider).sendInvite(
        teamId: team.id,
        teamName: team.name,
        captainUid: team.captainUid,
        playerUid: player.uid,
      );
      messenger.showSnackBar(SnackBar(content: Text('Request sent to ${player.nickname}')));
    } catch (e) {
      debugPrint('[invite] send failed: $e');
      messenger.showSnackBar(const SnackBar(content: Text("Couldn't send the request")));
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = ref.watch(authStateProvider).value?.uid;
    final team = uid == null ? null : ref.watch(userTeamProvider(uid)).value;
    final sent = ref.watch(sentInvitesProvider).value ?? const <TeamInvite>[];
    final canInvite = team != null && team.captainUid == uid;

    return Scaffold(
      appBar: AppBar(title: const Text('Find Players')),
      body: !canInvite
          ? const Center(child: Text('Only a team captain can invite players'))
          : Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              onChanged: _search,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search by nickname',
              ),
            ),
          ),
          if (team.isFull) const Text('Your team is full'),
          Expanded(
            child: FutureBuilder<List<PlayerCardInfo>>(
              future: _players,
              builder: (context, snap) {
                if (snap.hasError) return const Center(child: Text("Couldn't load players"));
                if (snap.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                final players = snap.data!.where((p) => !team.memberUids.contains(p.uid)).toList();
                if (players.isEmpty) return const Center(child: Text('No players found'));
                return ListView.builder(
                  itemCount: players.length,
                  itemBuilder: (context, i) {
                    final p = players[i];
                    final invited = sent.any((s) => s.teamId == team.id && s.playerUid == p.uid);
                    return ListTile(
                      leading: const CircleAvatar(child: Icon(Icons.person)),
                      title: Text(p.nickname),
                      subtitle: Text(p.role),
                      trailing: TextButton(
                        onPressed: invited || team.isFull ? null : () => _invite(team, p),
                        child: Text(invited ? 'Sent' : 'Invite'),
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