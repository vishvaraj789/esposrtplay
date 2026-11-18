/// Points awarded for one team in one match, split into its parts.
class ScoreBreakdown {
  final int placementPoints;
  final int killPoints;
  final int bonusPoints;

  const ScoreBreakdown({
    required this.placementPoints,
    required this.killPoints,
    required this.bonusPoints,
  });

  int get total => placementPoints + killPoints + bonusPoints;
}

/// A tournament's scoring system:
///
///   Total = Placement Points + Kill Points + Bonus Points
///
/// Stored on the tournament document as `scoringRules`, so changing how a
/// tournament is scored is a data change, not an app release. The results
/// repository is the only place that applies it for real; the admin screen
/// uses it for a live preview only.
class ScoringRules {
  /// Placement (1-based rank) -> points. A placement missing from the table
  /// scores 0.
  final Map<int, int> placementPoints;

  /// Points for each kill / elimination.
  final int pointsPerKill;

  const ScoringRules({required this.placementPoints, this.pointsPerKill = 1});

  /// Free Fire MAX official format. Used only when a tournament has no
  /// `scoringRules` of its own.
  static const freeFireMax = ScoringRules(
    placementPoints: {1: 12, 2: 9, 3: 8, 4: 7, 5: 6, 6: 5, 7: 4, 8: 3, 9: 2, 10: 1, 11: 0, 12: 0},
    pointsPerKill: 1,
  );

  ScoreBreakdown calculate({required int placement, required int kills, int bonus = 0}) {
    return ScoreBreakdown(
      placementPoints: placementPoints[placement] ?? 0,
      killPoints: kills * pointsPerKill,
      bonusPoints: bonus,
    );
  }

  /// Firestore map keys must be strings, so ranks are stored as '1', '2', ...
  Map<String, dynamic> toMap() => {
    'placementPoints': {for (final e in placementPoints.entries) '${e.key}': e.value},
    'pointsPerKill': pointsPerKill,
  };

  /// Reads stored rules. Missing or unusable data falls back to
  /// [freeFireMax] so older tournaments keep working.
  factory ScoringRules.fromMap(Object? raw) {
    if (raw is! Map) return freeFireMax;

    final table = <int, int>{};
    final rawTable = raw['placementPoints'];
    if (rawTable is Map) {
      for (final e in rawTable.entries) {
        final rank = int.tryParse(e.key.toString());
        final pts = e.value is num ? (e.value as num).toInt() : null;
        if (rank != null && rank > 0 && pts != null) table[rank] = pts;
      }
    }
    if (table.isEmpty) return freeFireMax;

    final perKill = raw['pointsPerKill'];
    return ScoringRules(
      placementPoints: table,
      pointsPerKill: perKill is num ? perKill.toInt() : 1,
    );
  }
}