import 'package:cloud_firestore/cloud_firestore.dart';

import '../../results/models/scoring_rules.dart';

enum TournamentStatus { live, upcoming, completed, cancelled }

/// Free Fire MAX maps an admin can pick for a tournament.
const List<String> kFreeFireMaps = [
  'Bermuda',
  'Bermuda Remastered',
  'Purgatory',
  'Kalahari',
  'Alpine',
  'NeXTerra',
  'Solara',
  'All Maps',
];
enum TournamentMode { solo, duo, squad, clashSquad }

/// Players needed per entry: Solo 1, Duo 2, Squad 4, Clash Squad 4.
int requiredPlayersFor(TournamentMode mode) {
  switch (mode) {
    case TournamentMode.solo:
      return 1;
    case TournamentMode.duo:
      return 2;
    case TournamentMode.squad:
    case TournamentMode.clashSquad:
      return 4;
  }
}

enum RegistrationStatus { pending, approved, rejected, cancelled }
enum PaymentStatus { unpaid, paid, refunded }

TournamentStatus statusFromString(String s) =>
    TournamentStatus.values.firstWhere((e) => e.name == s, orElse: () => TournamentStatus.upcoming);

TournamentMode modeFromString(String s) =>
    TournamentMode.values.firstWhere((e) => e.name == s, orElse: () => TournamentMode.squad);

RegistrationStatus _registrationStatusFromString(String? s) =>
    RegistrationStatus.values.firstWhere((e) => e.name == s, orElse: () => RegistrationStatus.approved);

PaymentStatus _paymentStatusFromString(String? s) =>
    PaymentStatus.values.firstWhere((e) => e.name == s, orElse: () => PaymentStatus.unpaid);

class Tournament {
  final String id;
  final String name;
  final TournamentStatus status;
  final TournamentMode mode;
  final String map;
  final DateTime startTime;
  final int maxParticipants; // max teams
  final int currentParticipants; // registered teams
  final double entryFee;
  final double prizePool;
  final Map<String, double> prizeBreakdown;
  final String createdBy;
  final DateTime createdAt;

  // --- Admin-managed details (all optional so older documents still load) ---
  final String description;
  final String game;
  final String matchType;
  final String rules;
  final String? bannerUrl;
  final DateTime? registrationStart;
  final DateTime? registrationEnd;

  /// Draft (false) vs Published (true). Players only see published tournaments.
  /// Documents created before this field existed count as published.
  final bool isPublished;

  /// How match results are turned into points. Tournaments without stored
  /// rules use the Free Fire MAX defaults.
  final ScoringRules scoringRules;

  const Tournament({
    required this.id,
    required this.name,
    required this.status,
    required this.mode,
    required this.map,
    required this.startTime,
    required this.maxParticipants,
    required this.currentParticipants,
    required this.entryFee,
    required this.prizePool,
    required this.prizeBreakdown,
    required this.createdBy,
    required this.createdAt,
    this.description = '',
    this.game = 'Free Fire MAX',
    this.matchType = 'Battle Royale',
    this.rules = '',
    this.bannerUrl,
    this.registrationStart,
    this.registrationEnd,
    this.isPublished = true,
    this.scoringRules = ScoringRules.freeFireMax,
  });


  /// True when "now" is inside the registration window (an unset bound is open).
  bool get isRegistrationOpen {
    final now = DateTime.now();
    if (registrationStart != null && now.isBefore(registrationStart!)) return false;
    if (registrationEnd != null && now.isAfter(registrationEnd!)) return false;
    return true;
  }

  bool get isFull => currentParticipants >= maxParticipants;

  /// Out of date, so players no longer see it in Events or on Home. An
  /// upcoming tournament expires once its start time passes; a live one 24
  /// hours after it, in case it was never marked completed. Nothing is deleted.
  bool get isExpired {
    final age = DateTime.now().difference(startTime);
    if (status == TournamentStatus.upcoming) return age > Duration.zero;
    if (status == TournamentStatus.live) return age > const Duration(hours: 24);
    return false;
  }

  /// Last moment a player may cancel: when registration closes, or one hour
  /// before the start if no closing time was set. Mirrors the server rule in
  /// functions/index.js (cancelDeadlineMs).
  DateTime get cancelDeadline => registrationEnd ?? startTime.subtract(const Duration(hours: 1));

  bool get canCancelNow => status == TournamentStatus.upcoming && DateTime.now().isBefore(cancelDeadline);

  factory Tournament.fromFirestore(String id, Map<String, dynamic> data) {
    return Tournament(
      id: id,
      name: data['name'] ?? '',
      status: statusFromString(data['status'] ?? 'upcoming'),
      mode: modeFromString(data['mode'] ?? 'squad'),
      map: data['map'] ?? '',
      startTime: (data['startTime'] as Timestamp?)?.toDate() ?? DateTime.now(),
      maxParticipants: data['maxParticipants'] ?? 0,
      currentParticipants: data['currentParticipants'] ?? 0,
      entryFee: (data['entryFee'] as num?)?.toDouble() ?? 0,
      prizePool: (data['prizePool'] ?? 0).toDouble(),
      prizeBreakdown: Map<String, double>.from(
        (data['prizeBreakdown'] ?? {}).map((k, v) => MapEntry(k.toString(), (v as num).toDouble())),
      ),
      createdBy: data['createdBy'] ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      description: data['description'] ?? '',
      game: data['game'] ?? 'Free Fire MAX',
      matchType: data['matchType'] ?? 'Battle Royale',
      rules: data['rules'] ?? '',
      bannerUrl: data['bannerUrl'],
      registrationStart: (data['registrationStart'] as Timestamp?)?.toDate(),
      registrationEnd: (data['registrationEnd'] as Timestamp?)?.toDate(),
      isPublished: data['isPublished'] ?? true,
      scoringRules: ScoringRules.fromMap(data['scoringRules']),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'status': status.name,
      'mode': mode.name,
      'map': map,
      'startTime': Timestamp.fromDate(startTime),
      'maxParticipants': maxParticipants,
      'currentParticipants': currentParticipants,
      'entryFee': entryFee,
      'prizePool': prizePool,
      'prizeBreakdown': prizeBreakdown,
      'createdBy': createdBy,
      'createdAt': Timestamp.fromDate(createdAt),
      'description': description,
      'game': game,
      'matchType': matchType,
      'rules': rules,
      'bannerUrl': bannerUrl,
      'registrationStart': registrationStart == null ? null : Timestamp.fromDate(registrationStart!),
      'registrationEnd': registrationEnd == null ? null : Timestamp.fromDate(registrationEnd!),
      'isPublished': isPublished,
      'scoringRules': scoringRules.toMap(),
    };
  }
}

/// A team's registration for a specific tournament.
/// Lives at tournaments/{tournamentId}/registrations/{teamId}.
class TeamRegistration {
  final String teamId;
  final String teamName;
  final String? logoUrl;
  final bool checkedIn;
  final DateTime registeredAt;
  final RegistrationStatus status;
  final num entryFee;
  final PaymentStatus paymentStatus;

  /// Why the entry was rejected or cancelled, when someone gave a reason.
  final String? statusReason;

  /// Who registered the entry (the team captain, or the player in Solo).
  final String? captainUid;
  final List<String> memberUids;
  final bool isSolo;

  const TeamRegistration({
    required this.teamId,
    required this.teamName,
    this.logoUrl,
    this.checkedIn = false,
    required this.registeredAt,
    this.status = RegistrationStatus.pending,
    this.entryFee = 0,
    this.paymentStatus = PaymentStatus.unpaid,
    this.statusReason,
    this.captainUid,
    this.memberUids = const [],
    this.isSolo = false,
  });

  factory TeamRegistration.fromFirestore(String teamId, Map<String, dynamic> data) {
    return TeamRegistration(
      teamId: teamId,
      teamName: data['teamName'] ?? 'Unknown Team',
      logoUrl: data['logoUrl'],
      checkedIn: data['checkedIn'] ?? false,
      registeredAt: (data['registeredAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      // Admin screens write `status`; older player-side writes used
      // `registrationStatus`. Read the new field first, fall back to the old.
      status: _registrationStatusFromString(data['status'] ?? data['registrationStatus']),
      entryFee: (data['entryFee'] as num?) ?? 0,
      paymentStatus: _paymentStatusFromString(data['paymentStatus']),
      statusReason: data['statusReason'],
      captainUid: data['captainUid'],
      memberUids: List<String>.from(data['memberUids'] ?? const []),
      isSolo: data['type'] == 'solo',
    );
  }
}
/// Basic team info, read from the top-level teams/{teamId} collection.
class Team {
  final String id;
  final String name;
  final String? logoUrl;
  final List<String> memberUids;
  final String captainUid;

  const Team({
    required this.id,
    required this.name,
    this.logoUrl,
    required this.memberUids,
    required this.captainUid,
  });

  factory Team.fromFirestore(String id, Map<String, dynamic> data) {
    return Team(
      id: id,
      name: data['name'] ?? '',
      logoUrl: data['logoUrl'],
      memberUids: List<String>.from(data['memberUids'] ?? []),
      captainUid: data['captainUid'] ?? '',
    );
  }
}

/// A player listed under a team on the leaderboard.
class LeaderboardMember {
  final String uid;
  final String name;

  const LeaderboardMember({required this.uid, required this.name});

  factory LeaderboardMember.fromMap(Map<String, dynamic> data) => LeaderboardMember(
    uid: (data['uid'] ?? '').toString(),
    name: (data['name'] ?? '').toString(),
  );
}

/// One row of leaderboard/{tournamentId}'s `entries` array field.
/// One row of a tournament leaderboard. Built from published match results
/// (see ResultsRepository), never edited by hand. In a solo tournament the
/// "team" is the player.
class LeaderboardEntry {
  final String teamId;
  final String teamName;
  final int rank;
  final int points;
  final int matches;
  final int wins;
  final int kills;
  final int members;
  final int placementPoints;
  final int killPoints;
  final int bonusPoints;
  final List<LeaderboardMember> roster;

  const LeaderboardEntry({
    required this.teamId,
    required this.teamName,
    required this.rank,
    required this.points,
    this.matches = 0,
    this.wins = 0,
    this.kills = 0,
    this.members = 0,
    this.placementPoints = 0,
    this.killPoints = 0,
    this.bonusPoints = 0,
    this.roster = const [],
  });

  factory LeaderboardEntry.fromMap(Map<String, dynamic> data) {
    int n(String key) => (data[key] as num?)?.toInt() ?? 0;
    final rawRoster = data['roster'];
    return LeaderboardEntry(
      teamId: (data['teamId'] ?? '').toString(),
      teamName: (data['teamName'] ?? '').toString(),
      rank: n('rank'),
      points: n('points'),
      matches: n('matchesPlayed'),
      wins: n('wins'),
      kills: n('kills'),
      members: n('members'),
      placementPoints: n('placementPoints'),
      killPoints: n('killPoints'),
      bonusPoints: n('bonusPoints'),
      roster: rawRoster is List
          ? rawRoster
          .whereType<Map>()
          .map((m) => LeaderboardMember.fromMap(Map<String, dynamic>.from(m)))
          .toList()
          : const [],
    );
  }
}

String _modeLabel(TournamentMode mode) {
  switch (mode) {
    case TournamentMode.solo:
      return 'SOLO';
    case TournamentMode.duo:
      return 'DUO';
    case TournamentMode.squad:
      return 'SQUAD';
    case TournamentMode.clashSquad:
      return 'CLASH SQUAD';
  }
}

/// One player in a registration's private roster:
/// tournaments/{id}/registrations/{regId}/private/roster { members: [...] }
class RosterMember {
  final String uid;
  final String name;
  final String nickname;
  final String freeFireUid;

  const RosterMember({
    required this.uid,
    required this.name,
    required this.nickname,
    required this.freeFireUid,
  });

  factory RosterMember.fromMap(Map<String, dynamic> data) => RosterMember(
    uid: (data['uid'] ?? '').toString(),
    name: (data['name'] ?? '').toString(),
    nickname: (data['nickname'] ?? '').toString(),
    freeFireUid: (data['freeFireUid'] ?? '').toString(),
  );

  Map<String, dynamic> toMap() => {
    'uid': uid,
    'name': name,
    'nickname': nickname,
    'freeFireUid': freeFireUid,
  };
}

/// Result of a dry-run eligibility check before registering.
class RegistrationCheck {
  final bool eligible;
  final List<String> issues;
  final int requiredPlayers;

  const RegistrationCheck({
    required this.eligible,
    required this.issues,
    required this.requiredPlayers,
  });
}