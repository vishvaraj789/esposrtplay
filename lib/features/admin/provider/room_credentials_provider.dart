import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class PlayerRoomCredentials {
  final String roomId;
  final String roomPassword;
  const PlayerRoomCredentials({required this.roomId, required this.roomPassword});
}

/// Whether the admin has published room details for this match. Read from the
/// public match document (a plain flag, no secrets). The credentials are only
/// requested once this is true, because Firestore ends a listener permanently
/// when a read is denied.
final roomPublishedProvider = StreamProvider.autoDispose.family<bool, String>((ref, matchId) {
  return FirebaseFirestore.instance
      .collection('matches')
      .doc(matchId)
      .snapshots()
      .map((d) => d.data()?['roomPublished'] == true);
});

/// matches/{id}/private/room. Security rules only allow this read for admins
/// and members of teams the room was published to; anyone else gets a
/// permission error, which the UI shows as "not available".
final roomCredentialsProvider =
StreamProvider.autoDispose.family<PlayerRoomCredentials?, String>((ref, matchId) {
  return FirebaseFirestore.instance
      .collection('matches')
      .doc(matchId)
      .collection('private')
      .doc('room')
      .snapshots()
      .map((d) {
    final data = d.data();
    if (data == null || data['published'] != true) return null;
    final id = (data['roomId'] ?? '').toString();
    final pw = (data['roomPassword'] ?? '').toString();
    if (id.isEmpty || pw.isEmpty) return null;
    return PlayerRoomCredentials(roomId: id, roomPassword: pw);
  });
});