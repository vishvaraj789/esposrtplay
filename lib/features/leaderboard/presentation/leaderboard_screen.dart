import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/provider/auth_provider.dart';
import '../../tournaments/model/tournament_model.dart';
import '../../tournaments/provider/tournament_provider.dart';
import '../provider/leaderboard_provider.dart';
import '../widgets/match_history_section.dart';
import '../widgets/top_three_card.dart';

const _kBg = Color(0xFF0F172A);
const _kTextSecondary = Color(0xFF9CA0AF);
const _kGreen = Color(0xFF3DDC84);
const _kGold = Color(0xFFFFC24B);

enum _RankView { teams, players }

class LeaderboardScreen extends ConsumerStatefulWidget {
  const LeaderboardScreen({super.key});

  @override
  ConsumerState<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends ConsumerState<LeaderboardScreen> {
  var _view = _RankView.teams;

  @override
  Widget build(BuildContext context) {
    final tournamentsAsync = ref.watch(leaderboardEligibleTournamentsProvider);
    final selectedId = ref.watch(selectedLeaderboardTournamentProvider);

    return Scaffold(
      backgroundColor: _kBg,
      appBar: AppBar(title: const Text('Results & Leaderboards'), backgroundColor: _kBg, elevation: 0),
      body: tournamentsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Failed to load: $e', style: const TextStyle(color: Colors.white))),
        data: (tournaments) {
          if (tournaments.isEmpty) {
            return const Center(
              child: Text('No tournaments to show a leaderboard for yet', style: TextStyle(color: _kTextSecondary)),
            );
          }

          // Default to the first tournament once loaded.
          final effectiveId = selectedId ?? tournaments.first.id;
          final selected = tournaments.firstWhere((t) => t.id == effectiveId, orElse: () => tournaments.first);
          if (selectedId == null) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              ref.read(selectedLeaderboardTournamentProvider.notifier).state = effectiveId;
            });
          }
          final isSolo = selected.mode == TournamentMode.solo;

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: DropdownButtonFormField<String>(
                  initialValue: effectiveId,
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: const Color(0xFF1E293B),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                  ),
                  dropdownColor: const Color(0xFF1E293B),
                  style: const TextStyle(color: Colors.white),
                  items: tournaments
                      .map((t) => DropdownMenuItem(value: t.id, child: Text(t.name, overflow: TextOverflow.ellipsis)))
                      .toList(),
                  onChanged: (id) => ref.read(selectedLeaderboardTournamentProvider.notifier).state = id,
                ),
              ),
              _StatusRow(tournament: selected),
              if (!isSolo)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<_RankView>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: _RankView.teams, label: Text('Teams'), icon: Icon(Icons.groups_outlined)),
                        ButtonSegment(value: _RankView.players, label: Text('Players'), icon: Icon(Icons.person_outline)),
                      ],
                      selected: {_view},
                      onSelectionChanged: (v) => setState(() => _view = v.first),
                    ),
                  ),
                ),
              Expanded(
                child: Consumer(
                  builder: (context, ref, _) {
                    final leaderboardAsync = ref.watch(leaderboardProvider(effectiveId));
                    final uid = ref.watch(authStateProvider).value?.uid;
                    final teams = uid == null ? const <Team>[] : (ref.watch(userTeamsProvider(uid)).value ?? const <Team>[]);
                    // The viewer's own rows: their solo entry (keyed by uid) or any team they belong to.
                    final myTeamIds = <String>{if (uid != null) uid, ...teams.map((t) => t.id)};

                    return leaderboardAsync.when(
                      loading: () => const Center(child: CircularProgressIndicator()),
                      error: (e, _) => Center(child: Text('Error: $e', style: const TextStyle(color: Colors.white))),
                      data: (entries) {
                        if (entries.isEmpty) {
                          return const Center(
                            child: Text('No published results yet for this tournament',
                                style: TextStyle(color: _kTextSecondary)),
                          );
                        }
                        final playerView = !isSolo && _view == _RankView.players;
                        return ListView(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                          children: [
                            TopThreeCard(entries: entries),
                            const SizedBox(height: 16),
                            LeaderboardTable(
                              entries: entries,
                              mode: selected.mode,
                              players: playerView,
                              myTeamIds: myTeamIds,
                              myUid: uid,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              playerView
                                  ? 'Players share their team\'s result: kills and points are recorded per team, not per player.'
                                  : 'Ties are broken by kills, then match wins. Only published results count.',
                              style: const TextStyle(color: _kTextSecondary, fontSize: 11.5),
                            ),
                            const SizedBox(height: 20),
                            MatchHistorySection(tournamentId: effectiveId, myTeamIds: myTeamIds),
                          ],
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// "Final results" once a tournament is completed, "Live standings" while it runs.
class _StatusRow extends StatelessWidget {
  final Tournament tournament;
  const _StatusRow({required this.tournament});

  @override
  Widget build(BuildContext context) {
    final isFinal = tournament.status == TournamentStatus.completed;
    final color = isFinal ? _kGold : _kGreen;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
      child: Row(children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: color.withOpacity(0.15),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(isFinal ? Icons.verified : Icons.sensors, size: 14, color: color),
            const SizedBox(width: 5),
            Text(isFinal ? 'FINAL RESULTS' : 'LIVE STANDINGS',
                style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w800)),
          ]),
        ),
      ]),
    );
  }
}

// ---- Standings table ----

const _kCard = Color(0xFF171821);
const _kHairline = Color(0xFF2A2C38);
const _kSilver = Color(0xFFC0C6D4);
const _kBronze = Color(0xFFCD7F32);

class _Row {
  final int rank;
  final String name;
  final String? subtitle;
  final int members;
  final int matches;
  final int wins;
  final int kills;
  final int placementPoints;
  final int killPoints;
  final int points;
  final bool mine;

  const _Row({
    required this.rank,
    required this.name,
    this.subtitle,
    required this.members,
    required this.matches,
    required this.wins,
    required this.kills,
    required this.placementPoints,
    required this.killPoints,
    required this.points,
    required this.mine,
  });
}

/// Full standings for a tournament.
///
///   Solo:     Rank | Player | Matches | Wins | Kills | Place pts | Kill pts | Total
///   Teams:    Rank | Team   | Members | Matches | Wins | Kills | Place pts | Kill pts | Total
///   Players:  Rank | Player (team underneath) | same stats as their team
///
/// Rows come from the generated leaderboard document, so nothing here is
/// calculated or edited by hand. Scrolls sideways on narrow phones.
class LeaderboardTable extends StatelessWidget {
  final List<LeaderboardEntry> entries;
  final TournamentMode mode;

  /// Show one row per player instead of one per team (duo / squad / clash squad).
  final bool players;
  final Set<String> myTeamIds;
  final String? myUid;

  const LeaderboardTable({
    super.key,
    required this.entries,
    required this.mode,
    this.players = false,
    this.myTeamIds = const {},
    this.myUid,
  });

  bool get _isSolo => mode == TournamentMode.solo;
  bool get _showMembers => !_isSolo && !players;

  static const double _rankW = 34;
  static const double _nameW = 150;
  static const double _statW = 54;

  List<_Row> _rows() {
    final rows = <_Row>[];
    for (final e in entries) {
      _Row make({required String name, String? subtitle, required bool mine}) => _Row(
        rank: e.rank,
        name: name,
        subtitle: subtitle,
        members: e.members,
        matches: e.matches,
        wins: e.wins,
        kills: e.kills,
        placementPoints: e.placementPoints,
        killPoints: e.killPoints,
        points: e.points,
        mine: mine,
      );

      if (players && e.roster.isNotEmpty) {
        for (final m in e.roster) {
          rows.add(make(name: m.name, subtitle: e.teamName, mine: m.uid == myUid));
        }
      } else if (players) {
        // No roster saved (older leaderboard): show the team so nothing disappears.
        rows.add(make(name: e.teamName, subtitle: 'Roster not available yet', mine: myTeamIds.contains(e.teamId)));
      } else {
        rows.add(make(name: e.teamName, mine: myTeamIds.contains(e.teamId)));
      }
    }
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows();
    final statCols = (_showMembers ? 1 : 0) + 5 + 1; // members?, matches, wins, kills, place, kill pts, total
    final minWidth = _rankW + _nameW + statCols * _statW;

    return Container(
      decoration: BoxDecoration(
        color: _kCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _kHairline),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth < minWidth ? minWidth : constraints.maxWidth;
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: width,
              child: Column(
                children: [
                  _headerRow(),
                  const Divider(color: _kHairline, height: 12),
                  for (final r in rows) _row(r),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _headerRow() {
    return Row(children: [
      _cell('Rank', _rankW, header: true),
      Expanded(child: _text(_isSolo || players ? 'Player' : 'Team', header: true, align: TextAlign.left)),
      if (_showMembers) _cell('Members', _statW, header: true),
      _cell('Matches', _statW, header: true),
      _cell('Wins', _statW, header: true),
      _cell('Kills', _statW, header: true),
      _cell('Place pts', _statW, header: true),
      _cell('Kill pts', _statW, header: true),
      _cell('Total', _statW, header: true),
    ]);
  }

  Widget _row(_Row r) {
    final color = switch (r.rank) {
      1 => _kGold,
      2 => _kSilver,
      3 => _kBronze,
      _ => _kTextSecondary,
    };
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 1),
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: r.mine ? _kGreen.withOpacity(0.10) : null,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(children: [
        SizedBox(
          width: _rankW,
          child: Text('${r.rank}',
              textAlign: TextAlign.center,
              style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.w800)),
        ),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(r.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: r.mine ? _kGreen : Colors.white, fontSize: 13.5, fontWeight: FontWeight.w600)),
            if (r.subtitle != null)
              Text(r.subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: _kTextSecondary, fontSize: 11)),
          ]),
        ),
        if (_showMembers) _cell('${r.members}', _statW),
        _cell('${r.matches}', _statW),
        _cell('${r.wins}', _statW),
        _cell('${r.kills}', _statW),
        _cell('${r.placementPoints}', _statW),
        _cell('${r.killPoints}', _statW),
        _cell('${r.points}', _statW, bold: true, color: r.rank <= 3 ? color : Colors.white),
      ]),
    );
  }

  Widget _cell(String text, double width, {bool header = false, bool bold = false, Color? color}) {
    return SizedBox(
      width: width,
      child: _text(text, header: header, bold: bold, color: color, align: TextAlign.center),
    );
  }

  /// Scales down instead of wrapping, so full words fit without abbreviating.
  Widget _text(String text, {bool header = false, bool bold = false, Color? color, TextAlign align = TextAlign.center}) {
    final style = header
        ? const TextStyle(color: _kTextSecondary, fontSize: 10.5, fontWeight: FontWeight.w700)
        : TextStyle(color: color ?? Colors.white, fontSize: 13, fontWeight: bold ? FontWeight.w800 : FontWeight.w500);
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: align == TextAlign.left ? Alignment.centerLeft : Alignment.center,
      child: Text(text, maxLines: 1, style: style),
    );
  }
}