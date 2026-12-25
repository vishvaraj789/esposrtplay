import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../model/tournament_model.dart';

class TournamentRepository {
  final FirebaseFirestore _firestore;

  TournamentRepository({FirebaseFirestore? firestore}) : _firestore = firestore ?? FirebaseFirestore.instance;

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

  // --- Registration ---
  // Written directly by the app (no Cloud Functions on the free plan). The
  // Firestore rules re-check captain, team size, dates, fee and free slots.

  String get _uid {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) throw Exception('Please sign in again.');
    return uid;
  }

  /// Everything needed to decide whether [_uid] may register this entry.
  Future<_Entry> _evaluate(String tournamentId, String? teamId) async {
    final uid = _uid;
    final tRef = _tournaments.doc(tournamentId);
    final tData = (await tRef.get()).data();
    if (tData == null) throw Exception('This tournament no longer exists.');

    final t = Tournament.fromFirestore(tournamentId, tData);
    final solo = t.mode == TournamentMode.solo;
    final required = requiredPlayersFor(t.mode);
    final issues = <String>[];

    if (!t.isPublished || t.status != TournamentStatus.upcoming || t.isExpired || !t.isRegistrationOpen) {
      issues.add('Registration is not open.');
    }
    if (t.isFull) issues.add('This tournament is full.');

    final profile = (await _firestore.collection('users').doc(uid).get()).data() ?? {};
    final nickname = (profile['nickname'] ?? '').toString().trim();
    final freeFireUid = (profile['freeFireUid'] ?? '').toString().trim();
    if (freeFireUid.isEmpty) issues.add('Add your Free Fire UID in your profile.');

    final fee = (tData['entryFee'] as num?) ?? 0;
    if (fee > ((profile['walletBalance'] as num?) ?? 0)) {
      issues.add('Your wallet balance is too low for the entry fee.');
    }

    Map<String, dynamic>? team;
    var memberUids = [uid];
    if (!solo) {
      if (teamId != null) team = (await _teams.doc(teamId).get()).data();
      if (team == null) {
        issues.add('Choose a team.');
      } else {
        memberUids = List<String>.from(team['memberUids'] ?? []);
        if (team['captainUid'] != uid) issues.add('Only the team captain can register.');
        if (memberUids.length != required) {
          issues.add('Your team needs exactly $required players (it has ${memberUids.length}).');
        }
      }
    }

    final regId = solo ? uid : (teamId ?? uid);
    final registrations = await tRef.collection('registrations').get();
    final alreadyIn = registrations.docs.any((d) {
      final status = d.data()['status'] ?? 'approved';
      if (status == 'cancelled') return false;
      final players = List<String>.from(d.data()['memberUids'] ?? []);
      return d.id == regId || players.any(memberUids.contains);
    });
    if (alreadyIn) issues.add('You or a teammate are already registered.');

    final roster = <RosterMember>[];
    for (final member in memberUids) {
      if (member == uid) {
        final fullName = (profile['fullName'] ?? '').toString();
        roster.add(RosterMember(
          uid: uid,
          name: fullName.isEmpty ? nickname : fullName,
          nickname: nickname,
          freeFireUid: freeFireUid,
        ));
      } else {
        // Players can't read each other's profiles; the admin can.
        final data = (await _teams.doc(teamId).collection('members').doc(member).get()).data();
        final name = (data?['name'] ?? 'Player').toString();
        roster.add(RosterMember(uid: member, name: name, nickname: name, freeFireUid: ''));
      }
    }

    return _Entry(
      regId: regId,
      solo: solo,
      requiredPlayers: required,
      issues: issues,
      fee: fee,
      teamName: solo ? (nickname.isEmpty ? 'Player' : nickname) : (team?['name'] ?? 'Team').toString(),
      logoUrl: team?['logoUrl'] as String?,
      memberUids: memberUids,
      roster: roster,
    );
  }

  Future<RegistrationCheck> checkEligibility({required String tournamentId, String? teamId}) async {
    final entry = await _evaluate(tournamentId, teamId);
    return RegistrationCheck(
      eligible: entry.issues.isEmpty,
      issues: entry.issues,
      requiredPlayers: entry.requiredPlayers,
    );
  }

  /// Registers the entry and returns its id (the team id, or the uid in Solo).
  /// A paid entry stays "pending" until the admin approves it; the app cannot
  /// take money from the wallet itself.
  Future<String> joinTournament({required String tournamentId, String? teamId}) async {
    final entry = await _evaluate(tournamentId, teamId);
    if (entry.issues.isNotEmpty) throw Exception(entry.issues.join(' '));

    final tRef = _tournaments.doc(tournamentId);
    final regRef = tRef.collection('registrations').doc(entry.regId);
    final batch = _firestore.batch()
      ..set(regRef, {
        'teamId': entry.regId,
        'teamName': entry.teamName,
        'logoUrl': entry.logoUrl,
        'type': entry.solo ? 'solo' : 'team',
        'captainUid': _uid,
        'memberUids': entry.memberUids,
        'status': entry.fee > 0 ? 'pending' : 'approved',
        'paymentStatus': 'unpaid',
        'entryFee': entry.fee,
        'checkedIn': false,
        'registeredAt': FieldValue.serverTimestamp(),
      })
      ..set(regRef.collection('private').doc('roster'), {
        'members': entry.roster.map((m) => m.toMap()).toList(),
      })
      ..update(tRef, {'currentParticipants': FieldValue.increment(1)});
    await batch.commit();
    return entry.regId;
  }

  /// Cancels the entry and frees the slot.
  Future<void> cancelRegistration({required String tournamentId, required String registrationId}) async {
    final tRef = _tournaments.doc(tournamentId);
    final batch = _firestore.batch()
      ..update(tRef.collection('registrations').doc(registrationId), {
        'status': 'cancelled',
        'statusReason': 'Cancelled by the player.',
        'cancelledAt': FieldValue.serverTimestamp(),
      })
      ..update(tRef, {'currentParticipants': FieldValue.increment(-1)});
    await batch.commit();
  }

  /// Refreshes the roster with the latest team names and your own profile.
  Future<void> refreshRoster({required String tournamentId, required String registrationId}) async {
    final regRef = _tournaments.doc(tournamentId).collection('registrations').doc(registrationId);
    final uids = List<String>.from((await regRef.get()).data()?['memberUids'] ?? []);
    final me = (await _firestore.collection('users').doc(_uid).get()).data() ?? {};
    final rosterRef = regRef.collection('private').doc('roster');
    final old = ((await rosterRef.get()).data()?['members'] as List?) ?? const [];
    final known = {
      for (final m in old) (m as Map)['uid']: RosterMember.fromMap(Map<String, dynamic>.from(m)),
    };

    final members = uids.map((uid) {
      if (uid != _uid) {
        return known[uid] ?? RosterMember(uid: uid, name: 'Player', nickname: 'Player', freeFireUid: '');
      }
      final nickname = (me['nickname'] ?? '').toString();
      return RosterMember(
        uid: uid,
        name: (me['fullName'] ?? nickname).toString(),
        nickname: nickname,
        freeFireUid: (me['freeFireUid'] ?? '').toString(),
      );
    }).map((m) => m.toMap()).toList();

    await rosterRef.set({'members': members});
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

/// One entry being checked for registration.
class _Entry {
  final String regId;
  final bool solo;
  final int requiredPlayers;
  final List<String> issues;
  final num fee;
  final String teamName;
  final String? logoUrl;
  final List<String> memberUids;
  final List<RosterMember> roster;

  const _Entry({
    required this.regId,
    required this.solo,
    required this.requiredPlayers,
    required this.issues,
    required this.fee,
    required this.teamName,
    required this.logoUrl,
    required this.memberUids,
    required this.roster,
  });
}