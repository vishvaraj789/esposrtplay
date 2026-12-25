import 'package:cloud_firestore/cloud_firestore.dart';

/// Public, searchable info about a player. Never put private fields here.
class PlayerCardInfo {
  final String uid;
  final String nickname;
  final String role;

  const PlayerCardInfo({required this.uid, required this.nickname, required this.role});
}

class TeamInvite {
  final String id;
  final String teamId;
  final String teamName;
  final String playerUid;

  const TeamInvite({required this.id, required this.teamId, required this.teamName, required this.playerUid});

  factory TeamInvite.fromDoc(String id, Map<String, dynamic> d) => TeamInvite(
    id: id,
    teamId: d['teamId'] ?? '',
    teamName: d['teamName'] ?? '',
    playerUid: d['playerUid'] ?? '',
  );
}

class InviteRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _cards => _db.collection('player_cards');
  CollectionReference<Map<String, dynamic>> get _invites => _db.collection('team_invites');

  /// Copies the player's nickname and role into the searchable list.
  Future<void> publishCard(String uid) async {
    final data = (await _db.collection('users').doc(uid).get()).data();
    final nickname = (data?['nickname'] as String? ?? '').trim();
    if (nickname.isEmpty || data?['status'] == 'suspended') return;
    await _cards.doc(uid).set({
      'nickname': nickname,
      'nicknameLower': nickname.toLowerCase(),
      'role': data?['inGameRole'] ?? 'Player',
    });
  }

  /// First 50 players by nickname, or those whose nickname starts with [search].
  Future<List<PlayerCardInfo>> findPlayers(String search) async {
    final q = search.trim().toLowerCase();
    Query<Map<String, dynamic>> query = _cards.orderBy('nicknameLower');
    if (q.isNotEmpty) query = query.startAt([q]).endAt(['$q\uf8ff']);
    final snap = await query.limit(50).get();
    return snap.docs
        .map((d) => PlayerCardInfo(
      uid: d.id,
      nickname: d.data()['nickname'] ?? 'Player',
      role: d.data()['role'] ?? 'Player',
    ))
        .toList();
  }

  Future<void> sendInvite({
    required String teamId,
    required String teamName,
    required String captainUid,
    required String playerUid,
  }) {
    return _invites.doc('${teamId}_$playerUid').set({
      'teamId': teamId,
      'teamName': teamName,
      'captainUid': captainUid,
      'playerUid': playerUid,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Stream<List<TeamInvite>> _watch(String field, String uid) => _invites
      .where(field, isEqualTo: uid)
      .snapshots()
      .map((s) => s.docs.map((d) => TeamInvite.fromDoc(d.id, d.data())).toList());

  Stream<List<TeamInvite>> watchReceived(String uid) => _watch('playerUid', uid);
  Stream<List<TeamInvite>> watchSent(String uid) => _watch('captainUid', uid);

  Future<void> removeInvite(String id) => _invites.doc(id).delete();

  Future<void> accept(TeamInvite invite) async {
    final uid = invite.playerUid;
    final current = await _db.collection('teams').where('memberUids', arrayContains: uid).limit(1).get();
    if (current.docs.isNotEmpty) throw 'Leave your current team first.';

    final profile = (await _db.collection('users').doc(uid).get()).data();
    final teamRef = _db.collection('teams').doc(invite.teamId);

    await _db.runTransaction((txn) async {
      final data = (await txn.get(teamRef)).data();
      if (data == null) throw 'This team no longer exists.';
      final members = List<String>.from(data['memberUids'] ?? []);
      if (members.length >= (data['maxMembers'] ?? 4)) throw 'This team is full.';

      txn.update(teamRef, {
        'memberUids': FieldValue.arrayUnion([uid]),
      });
      txn.set(teamRef.collection('members').doc(uid), {
        'name': profile?['nickname'] ?? 'Player',
        'role': profile?['inGameRole'] ?? 'Player',
        'isCaptain': false,
        'joinedAt': FieldValue.serverTimestamp(),
      });
      txn.delete(_invites.doc(invite.id));
    });
  }
}
