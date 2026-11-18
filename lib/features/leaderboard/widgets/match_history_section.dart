import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../matches/models/match_model.dart';
import '../../matches/provider/match_provider.dart';
import '../../results/models/match_result.dart';
import '../provider/leaderboard_provider.dart';

const _kCard = Color(0xFF171821);
const _kHairline = Color(0xFF2A2C38);
const _kTextSecondary = Color(0xFF9CA0AF);
const _kGreen = Color(0xFF3DDC84);
const _kGold = Color(0xFFFFC24B);

/// Match-by-match history for a tournament, newest first. Each match expands to
/// its published standings (placement, kills, points); the viewer's own team is
/// highlighted. Only published results are readable, so drafts never show.
class MatchHistorySection extends ConsumerWidget {
  final String tournamentId;
  final Set<String> myTeamIds;

  const MatchHistorySection({super.key, required this.tournamentId, required this.myTeamIds});

  String _date(DateTime d) {
    d = d.toLocal();
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${d.day} ${months[d.month - 1]}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final results = ref.watch(tournamentResultsProvider(tournamentId));
    // Match numbers, maps and dates live on the match documents.
    final matches = ref.watch(tournamentMatchesProvider(tournamentId)).value ?? const <MatchModel>[];
    final byId = {for (final m in matches) m.id: m};

    return results.when(
      loading: () => const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
      error: (_, __) => const SizedBox.shrink(),
      data: (list) {
        if (list.isEmpty) return const SizedBox.shrink();

        final sorted = [...list]..sort((a, b) {
          final da = byId[a.matchId]?.scheduledAt;
          final db = byId[b.matchId]?.scheduledAt;
          if (da == null || db == null) return 0;
          return db.compareTo(da);
        });

        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Match history',
              style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          for (final r in sorted) _tile(r, byId[r.matchId]),
        ]);
      },
    );
  }

  Widget _tile(MatchResult r, MatchModel? match) {
    final winner = r.entries.isEmpty ? null : r.entries.first;
    final mine = r.entries.where((e) => myTeamIds.contains(e.teamId)).firstOrNull;
    final title = match == null ? 'Match' : '${match.label}${match.map.isEmpty ? '' : ' · ${match.map}'}';

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: _kCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: mine != null ? _kGreen.withOpacity(0.6) : _kHairline),
      ),
      child: Theme(
        data: ThemeData.dark().copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 14),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
          iconColor: _kTextSecondary,
          collapsedIconColor: _kTextSecondary,
          title: Text(title, style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w700)),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(
              [
                if (match != null) _date(match.scheduledAt),
                if (winner != null) 'Winner: ${winner.teamName}',
                if (mine != null) 'You: #${mine.placement} · ${mine.totalPoints} pts',
              ].join('  ·  '),
              style: TextStyle(color: mine != null ? _kGreen : _kTextSecondary, fontSize: 11.5),
            ),
          ),
          children: [
            for (final e in r.entries)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(children: [
                  SizedBox(
                    width: 30,
                    child: Text('#${e.placement}',
                        style: TextStyle(
                            color: e.placement == 1 ? _kGold : _kTextSecondary, fontWeight: FontWeight.w800)),
                  ),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(e.teamName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: myTeamIds.contains(e.teamId) ? _kGreen : Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 13)),
                      Text(
                        'Placement ${e.placementPoints} + Kills ${e.killPoints} (${e.kills})'
                            '${e.bonusPoints != 0 ? ' + Bonus ${e.bonusPoints}' : ''}',
                        style: const TextStyle(color: _kTextSecondary, fontSize: 11),
                      ),
                    ]),
                  ),
                  Text('${e.totalPoints} pts',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
                ]),
              ),
          ],
        ),
      ),
    );
  }
}