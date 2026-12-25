import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/match_admin_model.dart';
import '../models/registration_admin_model.dart' show RegistrationStatus, registrationStatusFromString;

/// All admin writes to matches. Room credentials are NEVER written to the
/// public match document; they go to matches/{id}/private/room, which security
/// rules only let admins and the published recipients read.
class MatchAdminRepository {
  final FirebaseFirestore _firestore;

  MatchAdminRepository({FirebaseFirestore? firestore}) : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _matches => _firestore.collection('matches');

  DocumentReference<Map<String, dynamic>> _privateRoom(String matchId) =>
      _matches.doc(matchId).collection('private').doc('room');

  // --- Streams ---

  Stream<List<ManagedMatch>> watchAll() {
    // Newest 200 matches only: listening to the whole collection gets slower
    // (and costs more reads) with every match ever created.
    return _matches
        .orderBy('scheduledAt', descending: true)
        .limit(200)
        .snapshots()
        .map((snap) => snap.docs.map((d) => ManagedMatch.fromFirestore(d.id, d.data())).toList());
  }

  Stream<ManagedMatch?> watchOne(String matchId) {
    return _matches
        .doc(matchId)
        .snapshots()
        .map((d) => d.exists ? ManagedMatch.fromFirestore(d.id, d.data()!) : null);
  }

  Stream<RoomCredentials?> watchRoom(String matchId) {
    return _privateRoom(matchId)
        .snapshots()
        .map((d) => d.exists ? RoomCredentials.fromFirestore(d.data()!) : null);
  }

  /// Teams with an approved registration in the tournament. Registrations that
  /// predate the approval workflow have no status and count as approved.
  Stream<List<AssignedTeam>> watchApprovedTeams(String tournamentId) {
    return _firestore
        .collection('tournaments')
        .doc(tournamentId)
        .collection('registrations')
        .snapshots()
        .map((snap) {
      final teams = snap.docs
          .where((d) => registrationStatusFromString(d.data()['status'] as String?) == RegistrationStatus.approved)
          .map((d) => AssignedTeam(teamId: d.id, teamName: (d.data()['teamName'] ?? 'Unknown team').toString()))
          .toList();
      teams.sort((a, b) => a.teamName.toLowerCase().compareTo(b.teamName.toLowerCase()));
      return teams;
    });
  }

  // --- Validation helpers ---

  void _requireActor(String actorUid) {
    if (actorUid.isEmpty) throw Exception('Sign in again to continue.');
  }

  void _validateDetails({required int matchNumber, required String map, required DateTime scheduledAt}) {
    if (matchNumber < 1) throw Exception('Match number must be 1 or higher.');
    if (map.trim().isEmpty) throw Exception('Map is required.');
    if (!scheduledAt.isAfter(DateTime.now())) throw Exception('Start time must be in the future.');
  }

  Future<void> _assertMatchNumberFree(String tournamentId, int matchNumber, {String? excludeMatchId}) async {
    // Ask Firestore for just the matching number instead of downloading every
    // match in the tournament.
    final snap = await _matches
        .where('tournamentId', isEqualTo: tournamentId)
        .where('matchNumber', isEqualTo: matchNumber)
        .limit(2)
        .get();
    final clash = snap.docs.any((d) => d.id != excludeMatchId);
    if (clash) throw Exception('Match #$matchNumber already exists in this tournament.');
  }

  /// Only teams with an approved registration may be in a match.
  Future<void> _assertApproved(String tournamentId, List<AssignedTeam> teams) async {
    // Fetch all registrations in parallel (one round trip instead of one per team).
    final regs = await Future.wait(teams.map((t) => _firestore
        .collection('tournaments')
        .doc(tournamentId)
        .collection('registrations')
        .doc(t.teamId)
        .get()));
    for (var i = 0; i < teams.length; i++) {
      final reg = regs[i];
      final status = registrationStatusFromString(reg.data()?['status'] as String?);
      if (!reg.exists || status != RegistrationStatus.approved) {
        throw Exception('${teams[i].teamName} does not have an approved registration.');
      }
    }
  }

  /// Everyone who should receive the room credentials: members (and captain)
  /// of the assigned teams.
  Future<List<String>> _memberUids(List<AssignedTeam> teams) async {
    final uids = <String>{};
    final snaps = await Future.wait(teams.map((t) => _firestore.collection('teams').doc(t.teamId).get()));
    for (final snap in snaps) {
      final data = snap.data();
      if (data == null) continue;
      uids.addAll(List<String>.from(data['memberUids'] ?? const <String>[]));
      final captain = data['captainUid'];
      if (captain is String && captain.isNotEmpty) uids.add(captain);
    }
    return uids.toList();
  }

  // --- Create / edit ---

  Future<String> createMatch({
    required String tournamentId,
    required int matchNumber,
    required String matchType,
    required String mode,
    required String map,
    required DateTime scheduledAt,
    required List<AssignedTeam> teams,
    String? roomId,
    String? roomPassword,
    required String actorUid,
  }) async {
    _requireActor(actorUid);
    _validateDetails(matchNumber: matchNumber, map: map, scheduledAt: scheduledAt);
    await Future.wait([
      _assertMatchNumberFree(tournamentId, matchNumber),
      _assertApproved(tournamentId, teams),
    ]);

    final hasCreds = (roomId ?? '').trim().isNotEmpty || (roomPassword ?? '').trim().isNotEmpty;
    if (hasCreds && ((roomId ?? '').trim().isEmpty || (roomPassword ?? '').trim().isEmpty)) {
      throw Exception('Enter both a room ID and a password, or leave both empty.');
    }

    final matchRef = _matches.doc();
    final batch = _firestore.batch();

    batch.set(matchRef, {
      'tournamentId': tournamentId,
      'matchNumber': matchNumber,
      // `round` and `matchIndex` keep these matches inside the existing
      // tournament match list, which orders by round.
      'round': 1,
      'matchIndex': matchNumber - 1,
      'matchType': matchType,
      'mode': mode,
      'map': map.trim(),
      'scheduledAt': Timestamp.fromDate(scheduledAt),
      'status': MatchStatus.upcoming.name,
      'assignedTeams': teams.map((t) => t.toMap()).toList(),
      'teamIds': teams.map((t) => t.teamId).toList(),
      'roomPublished': false,
      'winnerId': null,
      'winnerName': null,
      'createdBy': actorUid,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedBy': actorUid,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    if (hasCreds) {
      batch.set(_privateRoom(matchRef.id), {
        'roomId': roomId!.trim(),
        'roomPassword': roomPassword!.trim(),
        'published': false,
        'allowedUids': <String>[],
        'updatedBy': actorUid,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }

    await batch.commit();
    return matchRef.id;
  }

  /// Edits match details. Only upcoming matches can be edited, and the
  /// tournament can't be changed afterwards.
  Future<void> updateMatch({
    required String matchId,
    required int matchNumber,
    required String matchType,
    required String mode,
    required String map,
    required DateTime scheduledAt,
    required String actorUid,
  }) async {
    _requireActor(actorUid);
    _validateDetails(matchNumber: matchNumber, map: map, scheduledAt: scheduledAt);

    final snap = await _matches.doc(matchId).get();
    final data = snap.data();
    if (data == null) throw Exception('Match not found.');
    if (data['status'] != MatchStatus.upcoming.name) throw Exception('Only upcoming matches can be edited.');

    await _assertMatchNumberFree(data['tournamentId'].toString(), matchNumber, excludeMatchId: matchId);

    await _matches.doc(matchId).update({
      'matchNumber': matchNumber,
      'matchIndex': matchNumber - 1,
      'matchType': matchType,
      'mode': mode,
      'map': map.trim(),
      'scheduledAt': Timestamp.fromDate(scheduledAt),
      'updatedBy': actorUid,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Replaces the teams in an upcoming match. If the room is already
  /// published, the recipient list is refreshed in the same batch so removed
  /// teams lose access immediately.
  Future<void> assignTeams({
    required String matchId,
    required List<AssignedTeam> teams,
    required String actorUid,
  }) async {
    _requireActor(actorUid);

    final snap = await _matches.doc(matchId).get();
    final data = snap.data();
    if (data == null) throw Exception('Match not found.');
    if (data['status'] != MatchStatus.upcoming.name) throw Exception('Teams can only be changed before the match starts.');

    await _assertApproved(data['tournamentId'].toString(), teams);

    final batch = _firestore.batch();
    batch.update(_matches.doc(matchId), {
      'assignedTeams': teams.map((t) => t.toMap()).toList(),
      'teamIds': teams.map((t) => t.teamId).toList(),
      'updatedBy': actorUid,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    if (data['roomPublished'] == true) {
      batch.set(
        _privateRoom(matchId),
        {'allowedUids': await _memberUids(teams), 'updatedBy': actorUid, 'updatedAt': FieldValue.serverTimestamp()},
        SetOptions(merge: true),
      );
    }

    await batch.commit();
  }

  // --- Room credentials ---

  Future<void> saveRoomCredentials({
    required String matchId,
    required String roomId,
    required String roomPassword,
    required String actorUid,
  }) async {
    _requireActor(actorUid);
    final id = roomId.trim();
    final pw = roomPassword.trim();
    if (id.isEmpty || pw.isEmpty) throw Exception('Enter both a room ID and a password.');
    if (id.length > 64 || pw.length > 64) throw Exception('Room ID and password must be 64 characters or fewer.');

    final match = (await _matches.doc(matchId).get()).data();
    if (match == null) throw Exception('Match not found.');
    if (match['status'] != MatchStatus.upcoming.name && match['status'] != MatchStatus.live.name) {
      throw Exception('Room details can no longer be changed for this match.');
    }

    final ref = _privateRoom(matchId);
    final existing = await ref.get();
    final payload = <String, dynamic>{
      'roomId': id,
      'roomPassword': pw,
      'updatedBy': actorUid,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (!existing.exists) {
      payload['published'] = false;
      payload['allowedUids'] = <String>[];
    }
    await ref.set(payload, SetOptions(merge: true));
  }

  /// Gives the assigned teams' members access to the saved credentials.
  /// Safe to call again to refresh recipients after team rosters change.
  Future<int> publishRoom({required String matchId, required String actorUid}) async {
    _requireActor(actorUid);

    final matchSnap = await _matches.doc(matchId).get();
    final match = matchSnap.data();
    if (match == null) throw Exception('Match not found.');
    final status = match['status'];
    if (status != MatchStatus.upcoming.name && status != MatchStatus.live.name) {
      throw Exception('Room details can only be published for upcoming or live matches.');
    }

    final model = ManagedMatch.fromFirestore(matchId, match);
    if (model.teams.isEmpty) throw Exception('Assign at least one team before publishing.');

    final creds = (await _privateRoom(matchId).get()).data();
    if (creds == null || (creds['roomId'] ?? '').toString().isEmpty || (creds['roomPassword'] ?? '').toString().isEmpty) {
      throw Exception('Save the room ID and password first.');
    }

    await _assertApproved(model.tournamentId, model.teams);

    final uids = await _memberUids(model.teams);
    if (uids.isEmpty) throw Exception('The assigned teams have no members to notify.');

    final batch = _firestore.batch();
    batch.set(
      _privateRoom(matchId),
      {
        'published': true,
        'allowedUids': uids,
        'publishedAt': FieldValue.serverTimestamp(),
        'publishedBy': actorUid,
      },
      SetOptions(merge: true),
    );
    batch.update(_matches.doc(matchId), {
      'roomPublished': true,
      'updatedBy': actorUid,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
    return uids.length;
  }

  // --- Status ---

  /// Start / end / cancel. Starting needs teams and published room details.
  /// Ending or cancelling revokes access to the room credentials.
  Future<void> changeStatus({
    required String matchId,
    required MatchStatus to,
    required String actorUid,
  }) async {
    _requireActor(actorUid);
    final matchRef = _matches.doc(matchId);

    await _firestore.runTransaction((txn) async {
      final snap = await txn.get(matchRef);
      final data = snap.data();
      if (data == null) throw Exception('Match not found.');

      final from = matchStatusFromString((data['status'] ?? 'upcoming').toString());
      if (!(kMatchTransitions[from]?.contains(to) ?? false)) {
        throw Exception('Cannot change a ${from.name} match to ${to.name}.');
      }

      final model = ManagedMatch.fromFirestore(matchId, data);
      if (to == MatchStatus.live) {
        if (model.teams.isEmpty) throw Exception('Assign at least one team before starting.');
        if (!model.roomPublished) throw Exception('Publish the room details before starting.');
      }

      final update = <String, dynamic>{
        'status': to.name,
        'updatedBy': actorUid,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      switch (to) {
        case MatchStatus.live:
          update['startedAt'] = FieldValue.serverTimestamp();
        case MatchStatus.completed:
          update['endedAt'] = FieldValue.serverTimestamp();
        case MatchStatus.cancelled:
          update['cancelledAt'] = FieldValue.serverTimestamp();
        case MatchStatus.upcoming:
          break;
      }

      if (to == MatchStatus.completed || to == MatchStatus.cancelled) {
        update['roomPublished'] = false;
        txn.set(
          _privateRoom(matchId),
          {'published': false, 'allowedUids': <String>[], 'revokedAt': FieldValue.serverTimestamp()},
          SetOptions(merge: true),
        );
      }

      txn.update(matchRef, update);
    });
  }

  // --- One-off migration ---

  /// Moves room IDs/passwords that older code stored on the PUBLIC match
  /// document into the private subcollection, then deletes them from the public
  /// document. Returns how many matches were cleaned. Run once, from an admin
  /// session, after deploying the new rules.
  Future<int> migrateLegacyCredentials({required String actorUid}) async {
    _requireActor(actorUid);
    final snap = await _matches.get();
    var cleaned = 0;

    for (final doc in snap.docs) {
      final d = doc.data();
      if (d['roomPassword'] == null && d['roomId'] == null) continue;

      final status = (d['status'] ?? 'upcoming').toString();
      final active = status == MatchStatus.upcoming.name || status == MatchStatus.live.name;
      final batch = _firestore.batch();

      final roomId = (d['roomId'] ?? '').toString();
      final password = (d['roomPassword'] ?? '').toString();

      if (active && roomId.isNotEmpty && password.isNotEmpty) {
        final model = ManagedMatch.fromFirestore(doc.id, d);
        // Live matches already showed the room to players, so keep it published.
        final publish = status == MatchStatus.live.name;
        batch.set(_privateRoom(doc.id), {
          'roomId': roomId,
          'roomPassword': password,
          'published': publish,
          'allowedUids': publish ? await _memberUids(model.teams) : <String>[],
          'updatedBy': actorUid,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        batch.update(doc.reference, {
          'roomId': FieldValue.delete(),
          'roomPassword': FieldValue.delete(),
          'roomPublished': publish,
        });
      } else {
        batch.update(doc.reference, {
          'roomId': FieldValue.delete(),
          'roomPassword': FieldValue.delete(),
        });
      }

      await batch.commit();
      cleaned++;
    }
    return cleaned;
  }
}