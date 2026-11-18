import 'package:cloud_firestore/cloud_firestore.dart';

import '../../admin/models/match_admin_model.dart';
import '../models/match_result.dart';
import '../models/scoring_rules.dart';

const int kMaxKillsPerTeam = 99;
const int kMaxBonusMagnitude = 100;

/// Checks the admin's input against the teams in the match and returns the
/// scored entries, ordered by placement. Throws an [Exception] with a message
/// the admin can act on.
///
/// Pure (no Firestore) so it can be unit-tested.
List<ResultEntry> validateAndScore({
  required List<AssignedTeam> teams,
  required List<ResultInput> inputs,
  required ScoringRules rules,
}) {
  if (teams.isEmpty) throw Exception('This match has no teams assigned.');

  final expected = {for (final t in teams) t.teamId: t};
  final seenTeams = <String>{};
  for (final i in inputs) {
    if (!expected.containsKey(i.teamId)) throw Exception('${i.teamName} is not in this match.');
    if (!seenTeams.add(i.teamId)) throw Exception('${i.teamName} was entered more than once.');
  }
  final missing = teams.where((t) => !seenTeams.contains(t.teamId)).toList();
  if (missing.isNotEmpty) {
    throw Exception('Missing results for ${missing.map((t) => t.teamName).join(', ')}.');
  }

  final usedPlacements = <int, String>{};
  final entries = <ResultEntry>[];
  for (final i in inputs) {
    final name = expected[i.teamId]!.teamName;
    final placement = i.placement;
    final kills = i.kills;
    final bonus = i.bonus ?? 0;

    if (placement == null) throw Exception('Enter a placement for $name.');
    if (placement < 1 || placement > teams.length) {
      throw Exception('$name: placement must be between 1 and ${teams.length}.');
    }
    final clash = usedPlacements[placement];
    if (clash != null) throw Exception('$clash and $name both have placement $placement.');
    usedPlacements[placement] = name;

    if (kills == null) throw Exception('Enter the kills for $name (0 if none).');
    if (kills < 0 || kills > kMaxKillsPerTeam) {
      throw Exception('$name: kills must be between 0 and $kMaxKillsPerTeam.');
    }
    if (bonus.abs() > kMaxBonusMagnitude) {
      throw Exception('$name: bonus points must be between -$kMaxBonusMagnitude and $kMaxBonusMagnitude.');
    }

    final score = rules.calculate(placement: placement, kills: kills, bonus: bonus);
    entries.add(ResultEntry(
      teamId: i.teamId,
      teamName: name,
      placement: placement,
      kills: kills,
      placementPoints: score.placementPoints,
      killPoints: score.killPoints,
      bonusPoints: score.bonusPoints,
      totalPoints: score.total,
    ));
  }

  entries.sort((a, b) => a.placement.compareTo(b.placement));
  return entries;
}

/// Totals every published match result into leaderboard rows, best first.
/// Ties on points are broken by kills, then match wins, then team name.
///
/// Uses the points stored on each result, so a later rules change doesn't
/// rewrite matches that were already scored. [memberCounts] (teamId -> number
/// of members) fills the Members column for duo/squad tournaments.
List<Map<String, dynamic>> buildLeaderboard(
    Iterable<List<ResultEntry>> publishedResults, {
      Map<String, int> memberCounts = const {},
      Map<String, List<Map<String, String>>> rosters = const {},
    }) {
  final byTeam = <String, Map<String, dynamic>>{};

  for (final entries in publishedResults) {
    for (final e in entries) {
      final row = byTeam.putIfAbsent(e.teamId, () => {
        'teamId': e.teamId,
        'teamName': e.teamName,
        'points': 0,
        'kills': 0,
        'placementPoints': 0,
        'killPoints': 0,
        'bonusPoints': 0,
        'wins': 0,
        'matchesPlayed': 0,
      });
      row['teamName'] = e.teamName;
      row['points'] = (row['points'] as int) + e.totalPoints;
      row['kills'] = (row['kills'] as int) + e.kills;
      row['placementPoints'] = (row['placementPoints'] as int) + e.placementPoints;
      row['killPoints'] = (row['killPoints'] as int) + e.killPoints;
      row['bonusPoints'] = (row['bonusPoints'] as int) + e.bonusPoints;
      row['wins'] = (row['wins'] as int) + (e.placement == 1 ? 1 : 0);
      row['matchesPlayed'] = (row['matchesPlayed'] as int) + 1;
    }
  }

  final rows = byTeam.values.toList()
    ..sort((a, b) {
      final byPoints = (b['points'] as int).compareTo(a['points'] as int);
      if (byPoints != 0) return byPoints;
      final byKills = (b['kills'] as int).compareTo(a['kills'] as int);
      if (byKills != 0) return byKills;
      final byWins = (b['wins'] as int).compareTo(a['wins'] as int);
      if (byWins != 0) return byWins;
      return (a['teamName'] as String).toLowerCase().compareTo((b['teamName'] as String).toLowerCase());
    });

  for (var i = 0; i < rows.length; i++) {
    rows[i]['rank'] = i + 1;
    final roster = rosters[rows[i]['teamId']] ?? const <Map<String, String>>[];
    rows[i]['roster'] = roster;
    rows[i]['members'] = memberCounts[rows[i]['teamId']] ?? roster.length;
  }
  return rows;
}

/// Results workflow:
/// match completed -> admin enters results -> validate -> calculate -> save
/// -> update leaderboard -> publish.
///
/// Points are always calculated here from the tournament's stored scoring
/// rules; the UI never sends points.
class ResultsRepository {
  final FirebaseFirestore _firestore;

  ResultsRepository({FirebaseFirestore? firestore}) : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _matches => _firestore.collection('matches');
  CollectionReference<Map<String, dynamic>> get _results => _firestore.collection('matchResults');

  Stream<MatchResult?> watchResult(String matchId) {
    return _results
        .doc(matchId)
        .snapshots()
        .map((d) => d.exists ? MatchResult.fromFirestore(d.id, d.data()!) : null);
  }

  /// teamId -> member count, read from the team documents. A team that can't
  /// be read is left out (its Members column shows 0) rather than blocking a
  /// publish.
  Future<Map<String, int>> _memberCounts(Set<String> teamIds) async {
    final counts = <String, int>{};
    await Future.wait(teamIds.map((id) async {
      try {
        final snap = await _firestore.collection('teams').doc(id).get();
        final uids = snap.data()?['memberUids'];
        if (uids is List) counts[id] = uids.length;
      } catch (_) {}
    }));
    return counts;
  }

  /// teamId -> the team's players (uid + display name), saved on the leaderboard
  /// row so the Players ranking needs no extra reads. A team or player that
  /// can't be read is left out rather than blocking a publish. Solo entries
  /// (teamId is the player's uid) have no team document and get no roster.
  Future<Map<String, List<Map<String, String>>>> _rosters(Set<String> teamIds) async {
    final rosters = <String, List<Map<String, String>>>{};
    await Future.wait(teamIds.map((id) async {
      try {
        final snap = await _firestore.collection('teams').doc(id).get();
        final uids = snap.data()?['memberUids'];
        if (uids is! List) return;
        final members = await Future.wait(uids.map((u) async {
          final uid = u.toString();
          var name = 'Player';
          try {
            final user = await _firestore.collection('users').doc(uid).get();
            final nick = (user.data()?['nickname'] ?? '').toString().trim();
            final full = (user.data()?['fullName'] ?? '').toString().trim();
            name = nick.isNotEmpty ? nick : (full.isNotEmpty ? full : 'Player');
          } catch (_) {}
          return {'uid': uid, 'name': name};
        }));
        rosters[id] = members;
      } catch (_) {}
    }));
    return rosters;
  }

  /// Published results for a tournament, for the players' match history.
  Stream<List<MatchResult>> watchPublishedResults(String tournamentId) {
    return _results
        .where('tournamentId', isEqualTo: tournamentId)
        .where('published', isEqualTo: true)
        .snapshots()
        .map((snap) => snap.docs.map((d) => MatchResult.fromFirestore(d.id, d.data())).toList());
  }

  Future<ScoringRules> loadRules(String tournamentId) async {
    if (tournamentId.isEmpty) return ScoringRules.freeFireMax;
    final snap = await _firestore.collection('tournaments').doc(tournamentId).get();
    return ScoringRules.fromMap(snap.data()?['scoringRules']);
  }

  /// Validates, scores and saves a match's results.
  ///
  /// With [publish] false the result is stored as a draft: players can't see it
  /// and it isn't counted on the leaderboard (if it was published before, it is
  /// pulled back). With [publish] true it also becomes visible, sets the match
  /// winner and is added to the leaderboard. The result, the match flags and
  /// the leaderboard are written in a single batch, so they never disagree.
  Future<void> saveResults({
    required String matchId,
    required List<ResultInput> inputs,
    required bool publish,
    required String actorUid,
  }) async {
    if (actorUid.isEmpty) throw Exception('Sign in again to continue.');

    final matchSnap = await _matches.doc(matchId).get();
    final matchData = matchSnap.data();
    if (matchData == null) throw Exception('Match not found.');

    final match = ManagedMatch.fromFirestore(matchId, matchData);
    if (match.status != MatchStatus.completed) {
      throw Exception('Results can only be entered once the match is completed.');
    }

    final rules = await loadRules(match.tournamentId);
    final entries = validateAndScore(teams: match.teams, inputs: inputs, rules: rules);

    // Other published matches in this tournament, for the leaderboard total.
    final others = await _results
        .where('tournamentId', isEqualTo: match.tournamentId)
        .where('published', isEqualTo: true)
        .get();
    final publishedSets = <List<ResultEntry>>[
      for (final d in others.docs)
        if (d.id != matchId) MatchResult.fromFirestore(d.id, d.data()).entries,
      if (publish) entries,
    ];
    final teamIds = {
      for (final set in publishedSets)
        for (final e in set) e.teamId,
    };
    final memberCounts = await _memberCounts(teamIds);
    final rosters = await _rosters(teamIds);
    final leaderboard = buildLeaderboard(publishedSets, memberCounts: memberCounts, rosters: rosters);

    final winner = entries.first; // placement 1 (entries are sorted)
    final batch = _firestore.batch();

    batch.set(_results.doc(matchId), {
      'matchId': matchId,
      'tournamentId': match.tournamentId,
      'entries': entries.map((e) => e.toMap()).toList(),
      'rules': rules.toMap(),
      'published': publish,
      'savedBy': actorUid,
      'savedAt': FieldValue.serverTimestamp(),
      if (publish) 'publishedAt': FieldValue.serverTimestamp(),
    });

    batch.update(_matches.doc(matchId), {
      'resultPublished': publish,
      'winnerId': publish ? winner.teamId : null,
      'winnerName': publish ? winner.teamName : null,
      'updatedBy': actorUid,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    batch.set(_firestore.collection('leaderboard').doc(match.tournamentId), {
      'entries': leaderboard,
      'matchesCounted': publishedSets.length,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    await batch.commit();
  }
}