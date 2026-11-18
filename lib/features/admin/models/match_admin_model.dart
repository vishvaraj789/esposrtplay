import 'package:cloud_firestore/cloud_firestore.dart';

import '../../matches/models/match_model.dart' show MatchStatus, matchStatusFromString;

export '../../matches/models/match_model.dart' show MatchStatus, matchStatusFromString;

/// Allowed match status moves. Completed and cancelled are final.
const Map<MatchStatus, Set<MatchStatus>> kMatchTransitions = {
  MatchStatus.upcoming: {MatchStatus.live, MatchStatus.cancelled},
  MatchStatus.live: {MatchStatus.completed, MatchStatus.cancelled},
  MatchStatus.completed: {},
  MatchStatus.cancelled: {},
};

const List<String> kMatchTypes = ['Battle Royale', 'Clash Squad', 'Lone Wolf', 'Custom Room'];

/// Mirrors TournamentMode names stored on tournaments.
const List<String> kMatchModes = ['solo', 'duo', 'squad', 'clashSquad'];

String modeLabel(String mode) => switch (mode) {
  'solo' => 'Solo',
  'duo' => 'Duo',
  'squad' => 'Squad',
  'clashSquad' => 'Clash Squad',
  _ => mode,
};

String statusLabel(MatchStatus s) => s.name[0].toUpperCase() + s.name.substring(1);

class AssignedTeam {
  final String teamId;
  final String teamName;

  const AssignedTeam({required this.teamId, required this.teamName});

  Map<String, dynamic> toMap() => {'teamId': teamId, 'teamName': teamName};

  factory AssignedTeam.fromMap(Map<String, dynamic> m) => AssignedTeam(
    teamId: (m['teamId'] ?? '').toString(),
    teamName: (m['teamName'] ?? 'Unknown team').toString(),
  );
}

/// Public match document: matches/{matchId}.
/// It never holds the room ID or password; those live in matches/{id}/private/room.
class ManagedMatch {
  final String id;
  final String tournamentId;

  /// Null on older bracket-style matches that only have a round.
  final int? matchNumber;
  final int round;
  final String matchType;
  final String mode;
  final String map;
  final DateTime scheduledAt;
  final MatchStatus status;
  final List<AssignedTeam> teams;

  /// True once the admin has published credentials to the assigned teams.
  final bool roomPublished;

  /// True if this document still carries a plaintext room ID or password from
  /// before the private-room change. Run the migration to remove it.
  final bool hasLegacyCredentials;

  const ManagedMatch({
    required this.id,
    required this.tournamentId,
    this.matchNumber,
    this.round = 1,
    required this.matchType,
    required this.mode,
    required this.map,
    required this.scheduledAt,
    required this.status,
    required this.teams,
    required this.roomPublished,
    this.hasLegacyCredentials = false,
  });

  String get label => matchNumber != null ? 'Match #$matchNumber' : 'Round $round';
  bool get isUpcoming => status == MatchStatus.upcoming;
  bool get isLive => status == MatchStatus.live;
  bool get isFinished => status == MatchStatus.completed || status == MatchStatus.cancelled;

  factory ManagedMatch.fromFirestore(String id, Map<String, dynamic> d) {
    List<AssignedTeam> teams;
    final raw = d['assignedTeams'];
    if (raw is List) {
      teams = raw.map((e) => AssignedTeam.fromMap(Map<String, dynamic>.from(e as Map))).toList();
    } else {
      // Older 1v1 bracket matches: show their two teams.
      teams = [
        if ((d['teamAId'] ?? '').toString().isNotEmpty)
          AssignedTeam(teamId: d['teamAId'].toString(), teamName: (d['teamAName'] ?? 'TBD').toString()),
        if ((d['teamBId'] ?? '').toString().isNotEmpty)
          AssignedTeam(teamId: d['teamBId'].toString(), teamName: (d['teamBName'] ?? 'TBD').toString()),
      ];
    }

    return ManagedMatch(
      id: id,
      tournamentId: (d['tournamentId'] ?? '').toString(),
      matchNumber: (d['matchNumber'] as num?)?.toInt(),
      round: (d['round'] as num?)?.toInt() ?? 1,
      matchType: (d['matchType'] ?? 'Battle Royale').toString(),
      mode: (d['mode'] ?? 'squad').toString(),
      map: (d['map'] ?? '').toString(),
      scheduledAt: (d['scheduledAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      status: matchStatusFromString((d['status'] ?? 'upcoming').toString()),
      teams: teams,
      roomPublished: d['roomPublished'] == true,
      hasLegacyCredentials: d['roomPassword'] != null || d['roomId'] != null,
    );
  }
}

/// Admin view of matches/{matchId}/private/room.
class RoomCredentials {
  final String roomId;
  final String roomPassword;
  final bool published;
  final int recipientCount;
  final DateTime? publishedAt;

  const RoomCredentials({
    required this.roomId,
    required this.roomPassword,
    required this.published,
    required this.recipientCount,
    this.publishedAt,
  });

  bool get isComplete => roomId.isNotEmpty && roomPassword.isNotEmpty;

  factory RoomCredentials.fromFirestore(Map<String, dynamic> d) => RoomCredentials(
    roomId: (d['roomId'] ?? '').toString(),
    roomPassword: (d['roomPassword'] ?? '').toString(),
    published: d['published'] == true,
    recipientCount: (d['allowedUids'] as List?)?.length ?? 0,
    publishedAt: (d['publishedAt'] as Timestamp?)?.toDate(),
  );
}