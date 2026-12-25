import 'package:cloud_firestore/cloud_firestore.dart';

import 'team_repository.dart';

/// A player's request to join a team.
class JoinRequest {
  final String id;
  final String teamId;
  final String playerUid;
  final String playerName;
  final String role;

  const JoinRequest({
    required this.id,
    required this.teamId,
    required this.playerUid,
    required this.playerName,
    required this.role,
  });

  factory JoinRequest.fromDoc(String id, Map<String, dynamic> d) => JoinRequest(
    id: id,
    teamId: d['teamId'] ?? '',
    playerUid: d['playerUid'] ?? '',
    playerName: d['playerName'] ?? 'Player',
    role: d['role'] ?? 'Player',
  );
}

class JoinRequestRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _requests => _db.collection('join_requests');

  Future<List<TeamModel>> listTeams() async {
    final snap = await _db.collection('teams').orderBy('name').limit(100).get();
    return snap.docs.map((d) => TeamModel.fromFirestore(d.id, d.data())).toList();
  }

  Future<void> send({required String teamId, required String playerUid}) async {
    final profile = (await _db.collection('users').doc(playerUid).get()).data();
    await _requests.doc('${teamId}_$playerUid').set({
      'teamId': teamId,
      'playerUid': playerUid,
      'playerName': profile?['nickname'] ?? 'Player',
      'role': profile?['inGameRole'] ?? 'Player',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Stream<List<JoinRequest>> _watch(String field, String value) => _requests
      .where(field, isEqualTo: value)
      .snapshots()
      .map((s) => s.docs.map((d) => JoinRequest.fromDoc(d.id, d.data())).toList());

  Stream<List<JoinRequest>> watchForTeam(String teamId) => _watch('teamId', teamId);
  Stream<List<JoinRequest>> watchMine(String playerUid) => _watch('playerUid', playerUid);

  Future<void> remove(String id) => _requests.doc(id).delete();

  Future<void> accept(JoinRequest request) async {
    final uid = request.playerUid;
    final current = await _db.collection('teams').where('memberUids', arrayContains: uid).limit(1).get();
    if (current.docs.isNotEmpty) throw 'This player is already on a team.';

    final teamRef = _db.collection('teams').doc(request.teamId);
    await _db.runTransaction((txn) async {
      final data = (await txn.get(teamRef)).data();
      if (data == null) throw 'This team no longer exists.';
      final members = List<String>.from(data['memberUids'] ?? []);
      if (members.length >= (data['maxMembers'] ?? 4)) throw 'Your team is full.';

      txn.update(teamRef, {
        'memberUids': FieldValue.arrayUnion([uid]),
      });
      txn.set(teamRef.collection('members').doc(uid), {
        'name': request.playerName,
        'role': request.role,
        'isCaptain': false,
        'joinedAt': FieldValue.serverTimestamp(),
      });
      txn.delete(_requests.doc(request.id));
    });
  }
}
