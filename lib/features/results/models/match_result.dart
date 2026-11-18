import 'scoring_rules.dart';

/// What the admin types in for one team. Nullable so the repository can report
/// "missing" and "not a number" in one place.
class ResultInput {
  final String teamId;
  final String teamName;
  final int? placement;
  final int? kills;
  final int? bonus;

  const ResultInput({
    required this.teamId,
    required this.teamName,
    required this.placement,
    required this.kills,
    this.bonus = 0,
  });
}

/// One team's saved result for a match, with the points the backend worked out.
class ResultEntry {
  final String teamId;
  final String teamName;
  final int placement;
  final int kills;
  final int placementPoints;
  final int killPoints;
  final int bonusPoints;
  final int totalPoints;

  const ResultEntry({
    required this.teamId,
    required this.teamName,
    required this.placement,
    required this.kills,
    required this.placementPoints,
    required this.killPoints,
    required this.bonusPoints,
    required this.totalPoints,
  });

  Map<String, dynamic> toMap() => {
    'teamId': teamId,
    'teamName': teamName,
    'placement': placement,
    'kills': kills,
    'placementPoints': placementPoints,
    'killPoints': killPoints,
    'bonusPoints': bonusPoints,
    'totalPoints': totalPoints,
  };

  factory ResultEntry.fromMap(Map<String, dynamic> m) {
    int n(String k) => (m[k] as num?)?.toInt() ?? 0;
    return ResultEntry(
      teamId: (m['teamId'] ?? '').toString(),
      teamName: (m['teamName'] ?? 'Unknown team').toString(),
      placement: n('placement'),
      kills: n('kills'),
      placementPoints: n('placementPoints'),
      killPoints: n('killPoints'),
      bonusPoints: n('bonusPoints'),
      totalPoints: n('totalPoints'),
    );
  }
}

/// matchResults/{matchId}. `published` controls whether players can read it
/// and whether it counts toward the leaderboard.
class MatchResult {
  final String matchId;
  final String tournamentId;
  final List<ResultEntry> entries;
  final bool published;

  /// The rules these points were calculated with, kept so a later rules change
  /// never silently rewrites a finished match.
  final ScoringRules rules;

  const MatchResult({
    required this.matchId,
    required this.tournamentId,
    required this.entries,
    required this.published,
    required this.rules,
  });

  factory MatchResult.fromFirestore(String id, Map<String, dynamic> d) {
    final raw = d['entries'];
    final entries = raw is List
        ? raw.map((e) => ResultEntry.fromMap(Map<String, dynamic>.from(e as Map))).toList()
        : <ResultEntry>[];
    entries.sort((a, b) => a.placement.compareTo(b.placement));
    return MatchResult(
      matchId: id,
      tournamentId: (d['tournamentId'] ?? '').toString(),
      entries: entries,
      published: d['published'] == true,
      rules: ScoringRules.fromMap(d['rules']),
    );
  }
}