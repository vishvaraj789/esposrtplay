import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

import '../model/tournament_model.dart';

class TournamentRepository {
  final FirebaseFirestore _firestore;
  final FirebaseFunctions _functions;

  TournamentRepository({FirebaseFirestore? firestore, FirebaseFunctions? functions})
      : _firestore = firestore ?? FirebaseFirestore.instance,
        _functions = functions ?? FirebaseFunctions.instanceFor(region: 'asia-south1');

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

  // --- Registration (Cloud Functions) ---
  // The functions read every player's profile (the app can only read its own),
  // take the entry fee from the wallet, and write the roster. The app is not
  // allowed to do any of that itself.

  Future<dynamic> _call(String name, Map<String, dynamic> data, String fallback) async {
    try {
      final res = await _functions.httpsCallable(name).call(data);
      return res.data;
    } on FirebaseFunctionsException catch (e) {
      if (e.code == 'unavailable' || e.code == 'deadline-exceeded') {
        throw Exception('Network problem. Check your connection and try again.');
      }
      final msg = (e.message ?? '').trim();
      throw Exception(msg.isNotEmpty && e.code != 'internal' && e.code != 'unknown' ? msg : fallback);
    }
  }

  /// Dry run: what would stop this entry from registering (including a
  /// wallet balance that is too low for the entry fee).
  Future<RegistrationCheck> checkEligibility({required String tournamentId, String? teamId}) async {
    final data = Map<String, dynamic>.from((await _call(
      'joinTournament',
      {'tournamentId': tournamentId, if (teamId != null) 'teamId': teamId, 'dryRun': true},
      'Could not check eligibility. Check your connection and try again.',
    )) as Map);
    return RegistrationCheck(
      eligible: data['eligible'] == true,
      issues: List<String>.from((data['issues'] as List?) ?? const []),
      requiredPlayers: (data['requiredPlayers'] as num?)?.toInt() ?? 1,
    );
  }

  /// Registers and charges the entry fee. Returns the registration id (the
  /// team id, or the uid in Solo).
  Future<String> joinTournament({required String tournamentId, String? teamId}) async {
    final data = Map<String, dynamic>.from((await _call(
      'joinTournament',
      {'tournamentId': tournamentId, if (teamId != null) 'teamId': teamId},
      'Could not register. Please try again.',
    )) as Map);
    return (data['registrationId'] ?? '').toString();
  }

  /// Cancels while the window allows. Frees the slot and refunds the fee.
  Future<void> cancelRegistration({required String tournamentId, required String registrationId}) async {
    await _call(
      'cancelRegistration',
      {'tournamentId': tournamentId, 'registrationId': registrationId},
      'Could not cancel the registration.',
    );
  }

  /// Re-reads every player's profile into the roster (picks up UIDs that were
  /// added after registering).
  Future<void> refreshRoster({required String tournamentId, required String registrationId}) async {
    await _call(
      'refreshRoster',
      {'tournamentId': tournamentId, 'registrationId': registrationId},
      'Could not refresh the players.',
    );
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