import 'package:cloud_firestore/cloud_firestore.dart';

enum MatchStatus { upcoming, live, completed, cancelled }

MatchStatus matchStatusFromString(String s) =>
    MatchStatus.values.firstWhere((e) => e.name == s, orElse: () => MatchStatus.upcoming);

/// One team (or, in solo matches, one player) assigned to a match.
class MatchTeam {
  final String id;
  final String name;
  const MatchTeam({required this.id, required this.name});
}

String matchModeLabel(String mode) => switch (mode) {
  'solo' => 'Solo',
  'duo' => 'Duo',
  'squad' => 'Squad',
  'clashSquad' => 'Clash Squad',
  _ => mode,
};

class MatchModel {
  final String id;
  final String tournamentId;
  final int round;
  final int matchIndex; // NEW: position within the round, for bracket ordering
  final String teamAId;
  final String teamAName;
  final String teamBId;
  final String teamBName;
  final String? roomId;
  final String? roomPassword;
  /// Public flag only (no secrets). Real credentials live in matches/{id}/private/room.
  final bool roomPublished;

  /// Public flag: the admin has published this match's results.
  final bool resultPublished;
  final String map;
  final DateTime scheduledAt;
  final MatchStatus status;
  final String? winnerId;
  final String? winnerName;
  final DateTime createdAt;

  /// Every team in the match. Battle-royale matches list many; older bracket
  /// matches list the two teams from teamA/teamB.
  final List<MatchTeam> teams;
  final int? matchNumber;
  final String mode;
  final String matchType;

  /// Optional per-match instructions written by the admin (matches/{id}.instructions).
  final String instructions;

  const MatchModel({
    required this.id,
    required this.tournamentId,
    required this.round,
    this.matchIndex = 0,
    required this.teamAId,
    required this.teamAName,
    required this.teamBId,
    required this.teamBName,
    this.roomId,
    this.roomPassword,
    this.roomPublished = false,
    this.resultPublished = false,
    required this.map,
    required this.scheduledAt,
    this.status = MatchStatus.upcoming,
    this.winnerId,
    this.winnerName,
    required this.createdAt,
    this.teams = const [],
    this.matchNumber,
    this.mode = 'squad',
    this.matchType = 'Battle Royale',
    this.instructions = '',
  });

  String get label => matchNumber != null ? 'Match #$matchNumber' : 'Round $round';
  bool get isHeadToHead => teams.length <= 2;

  /// "A vs B" for two-team matches, otherwise "Match #3 · Squad".
  String get title => isHeadToHead ? '$teamAName vs $teamBName' : '$label · ${matchModeLabel(mode)}';

  /// True if any of [ids] (the viewer's team ids, plus their uid for solo) is in this match.
  bool involves(Iterable<String> ids) => teams.any((t) => ids.contains(t.id));

  bool get isLive => status == MatchStatus.live;
  bool get isUpcoming => status == MatchStatus.upcoming;
  bool get isCompleted => status == MatchStatus.completed;
  bool get isCancelled => status == MatchStatus.cancelled;
  bool get hasWinner => winnerId != null;
  bool get hasRoomInfo => roomId != null && roomPassword != null;

  factory MatchModel.fromFirestore(String id, Map<String, dynamic> data) {
    final rawTeams = data['assignedTeams'];
    final List<MatchTeam> teams;
    if (rawTeams is List) {
      teams = rawTeams
          .whereType<Map>()
          .map((m) => MatchTeam(id: (m['teamId'] ?? '').toString(), name: (m['teamName'] ?? 'Unknown team').toString()))
          .toList();
    } else {
      teams = [
        if ((data['teamAId'] ?? '').toString().isNotEmpty)
          MatchTeam(id: data['teamAId'].toString(), name: (data['teamAName'] ?? 'TBD').toString()),
        if ((data['teamBId'] ?? '').toString().isNotEmpty)
          MatchTeam(id: data['teamBId'].toString(), name: (data['teamBName'] ?? 'TBD').toString()),
      ];
    }

    return MatchModel(
      id: id,
      tournamentId: data['tournamentId'] ?? '',
      round: data['round'] ?? 1,
      matchIndex: data['matchIndex'] ?? 0,
      teamAId: data['teamAId'] ?? '',
      teamAName: data['teamAName'] ?? 'TBD',
      teamBId: data['teamBId'] ?? '',
      teamBName: data['teamBName'] ?? 'TBD',
      roomId: data['roomId'],
      roomPassword: data['roomPassword'],
      roomPublished: data['roomPublished'] == true,
      resultPublished: data['resultPublished'] == true,
      map: data['map'] ?? '',
      scheduledAt: (data['scheduledAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      status: matchStatusFromString(data['status'] ?? 'upcoming'),
      winnerId: data['winnerId'],
      winnerName: data['winnerName'],
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      teams: teams,
      matchNumber: (data['matchNumber'] as num?)?.toInt(),
      mode: (data['mode'] ?? 'squad').toString(),
      matchType: (data['matchType'] ?? 'Battle Royale').toString(),
      instructions: (data['instructions'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'tournamentId': tournamentId,
      'round': round,
      'matchIndex': matchIndex,
      'teamAId': teamAId,
      'teamAName': teamAName,
      'teamBId': teamBId,
      'teamBName': teamBName,
      'roomId': roomId,
      'roomPassword': roomPassword,
      'map': map,
      'scheduledAt': Timestamp.fromDate(scheduledAt),
      'status': status.name,
      'winnerId': winnerId,
      'winnerName': winnerName,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}