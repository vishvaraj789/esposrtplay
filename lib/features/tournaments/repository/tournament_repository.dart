import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

import '../model/registration_models.dart';
import '../model/tournament_model.dart';

class TournamentRepository {
  final FirebaseFirestore _firestore;

  TournamentRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _tournaments => _firestore.collection('tournaments');
  CollectionReference<Map<String, dynamic>> get _matches => _firestore.collection('matches');
  CollectionReference<Map<String, dynamic>> get _teams => _firestore.collection('teams');
  CollectionReference<Map<String, dynamic>> get _leaderboard => _firestore.collection('leaderboard');

  // --- Tournaments ---

  Stream<List<Tournament>> watchTournaments({TournamentStatus? status}) {
    Query<Map<String, dynamic>> query = _tournaments.orderBy('startTime');
    if (status != null) {
      query = query.where('status', isEqualTo: status.name);
      // Live and upcoming lists are short-lived; cap them so the first load
      // stays small. (Completed/cancelled are left as they were.)
      if (status == TournamentStatus.live || status == TournamentStatus.upcoming) {
        query = query.limit(50);
      }
    }
    // Drafts are admin-only: hide them from every player-facing list.
    return query.snapshots().map(
          (snap) => snap.docs
          .map((d) => Tournament.fromFirestore(d.id, d.data()))
          .where((t) => t.isPublished)
          .toList(),
    );
  }

  Stream<Tournament?> watchTournament(String id) {
    return _tournaments.doc(id).snapshots().map(
          (doc) => doc.exists ? Tournament.fromFirestore(doc.id, doc.data()!) : null,
    );
  }

  Future<String> createTournament(Tournament tournament) async {
    final ref = await _tournaments.add(tournament.toFirestore());
    return ref.id;
  }

  // --- Team registrations (subcollection under a tournament) ---

  Stream<List<TeamRegistration>> watchRegistrations(String tournamentId) {
    return _tournaments
        .doc(tournamentId)
        .collection('registrations')
        .snapshots()
        .map((snap) => snap.docs.map((d) => TeamRegistration.fromFirestore(d.id, d.data())).toList());
  }

  FirebaseFunctions get _functions => FirebaseFunctions.instanceFor(region: 'asia-south1');

  /// Asks the server what would stop this entry from registering, without
  /// registering. Free Fire UIDs, team size, duplicates and the
  /// registration window are all judged on the server, never trusted from here.
  /// [teamId] is ignored for Solo tournaments (the player is the entry).
  Future<RegistrationCheck> checkEligibility({required String tournamentId, String? teamId}) async {
    try {
      final result = await _functions
          .httpsCallable('joinTournament')
          .call({'tournamentId': tournamentId, 'teamId': teamId, 'dryRun': true});
      return RegistrationCheck.fromMap(Map<String, dynamic>.from(result.data as Map));
    } on FirebaseFunctionsException catch (e) {
      throw Exception(e.message ?? 'Could not check eligibility.');
    }
  }

  /// Registers. The server re-runs every check and takes
  /// the slot in one transaction. Returns the registration id (the team id, or
  /// the player's uid in Solo).
  Future<String> joinTournament({required String tournamentId, String? teamId}) async {
    try {
      final result = await _functions
          .httpsCallable('joinTournament')
          .call({'tournamentId': tournamentId, 'teamId': teamId});
      final data = Map<String, dynamic>.from(result.data as Map);
      return data['registrationId'] as String;
    } on FirebaseFunctionsException catch (e) {
      throw Exception(e.message ?? 'Could not register.');
    }
  }

  /// Cancels while the window allows. The server frees the slot.
  Future<void> cancelRegistration({required String tournamentId, required String registrationId}) async {
    try {
      await _functions
          .httpsCallable('cancelRegistration')
          .call({'tournamentId': tournamentId, 'registrationId': registrationId});
    } on FirebaseFunctionsException catch (e) {
      throw Exception(e.message ?? 'Could not cancel the registration.');
    }
  }

  Stream<TeamRegistration?> watchRegistration(String tournamentId, String registrationId) {
    return _tournaments
        .doc(tournamentId)
        .collection('registrations')
        .doc(registrationId)
        .snapshots()
        .map((doc) => doc.exists ? TeamRegistration.fromFirestore(doc.id, doc.data()!) : null);
  }

  /// Players with their Free Fire UIDs. Only team members and admins can read
  /// this document (Firestore rules), so it errors for everyone else.
  Stream<List<RosterMember>> watchRoster(String tournamentId, String registrationId) {
    return _tournaments
        .doc(tournamentId)
        .collection('registrations')
        .doc(registrationId)
        .collection('private')
        .doc('roster')
        .snapshots()
        .map((doc) {
      final raw = (doc.data()?['members'] as List?) ?? const [];
      return raw.map((m) => RosterMember.fromMap(Map<String, dynamic>.from(m as Map))).toList();
    });
  }

  // --- Teams ---

  Stream<List<Team>> watchTeamsForUser(String uid) {
    return _teams
        .where('memberUids', arrayContains: uid)
        .snapshots()
        .map((snap) => snap.docs.map((d) => Team.fromFirestore(d.id, d.data())).toList());
  }

  // --- Matches (top-level, filtered by tournamentId) ---

  Future<void> submitMatchResult({
    required String matchId,
    required int scoreA,
    required int scoreB,
    required String winnerTeamId,
  }) {
    return _matches.doc(matchId).update({
      'scoreA': scoreA,
      'scoreB': scoreB,
      'winnerTeamId': winnerTeamId,
    });
  }

  // --- Leaderboard (single doc per tournament) ---

  Stream<List<LeaderboardEntry>> watchLeaderboard(String tournamentId) {
    return _leaderboard.doc(tournamentId).snapshots().map((doc) {
      final data = doc.data();
      if (data == null || data['entries'] == null) return <LeaderboardEntry>[];
      final entries = (data['entries'] as List)
          .map((e) => LeaderboardEntry.fromMap(Map<String, dynamic>.from(e)))
          .toList();
      entries.sort((a, b) => a.rank.compareTo(b.rank));
      return entries;
    });
  }
}