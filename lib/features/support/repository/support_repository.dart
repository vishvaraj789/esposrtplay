import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_storage/firebase_storage.dart';

import '../models/support_models.dart';

const int kMaxAppealEvidence = 4;

/// Support tickets and appeals.
///
/// Reads come straight from Firestore. Every write goes through a Cloud
/// Function (functions/index.js) that enforces limits and permissions, so this
/// class never writes the tickets or appeals collections itself.
class SupportRepository {
  final FirebaseFirestore _firestore;
  final FirebaseStorage _storage;
  final FirebaseFunctions _functions;

  SupportRepository({FirebaseFirestore? firestore, FirebaseStorage? storage, FirebaseFunctions? functions})
      : _firestore = firestore ?? FirebaseFirestore.instance,
        _storage = storage ?? FirebaseStorage.instance,
        _functions = functions ?? FirebaseFunctions.instanceFor(region: 'asia-south1');

  CollectionReference<Map<String, dynamic>> get _tickets => _firestore.collection('supportTickets');
  CollectionReference<Map<String, dynamic>> get _appeals => _firestore.collection('appeals');

  Future<Map<String, dynamic>> _call(String name, Map<String, dynamic> data) async {
    try {
      final result = await _functions.httpsCallable(name).call(data);
      return Map<String, dynamic>.from((result.data as Map?) ?? const {});
    } on FirebaseFunctionsException catch (e) {
      throw Exception(e.message ?? 'Something went wrong. Try again.');
    }
  }

  // --- Tickets: reads ---

  /// Sorted here rather than in the query, so no composite index is needed.
  Stream<List<SupportTicket>> watchMyTickets(String uid) {
    return _tickets.where('uid', isEqualTo: uid).snapshots().map((snap) {
      final list = snap.docs.map((d) => SupportTicket.fromFirestore(d.id, d.data())).toList()
        ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      return list;
    });
  }

  Stream<List<SupportTicket>> watchAllTickets() {
    return _tickets
        .orderBy('updatedAt', descending: true)
        .limit(200)
        .snapshots()
        .map((snap) => snap.docs.map((d) => SupportTicket.fromFirestore(d.id, d.data())).toList());
  }

  Stream<SupportTicket?> watchTicket(String id) {
    return _tickets
        .doc(id)
        .snapshots()
        .map((doc) => doc.exists ? SupportTicket.fromFirestore(doc.id, doc.data()!) : null);
  }

  Stream<List<SupportMessage>> watchMessages(String ticketId) {
    return _tickets
        .doc(ticketId)
        .collection('messages')
        .orderBy('createdAt')
        .snapshots()
        .map((snap) => snap.docs.map((d) => SupportMessage.fromFirestore(d.id, d.data())).toList());
  }

  // --- Tickets: writes (server) ---

  Future<String> createTicket({
    required TicketCategory category,
    required String subject,
    required String message,
  }) async {
    final data = await _call('createSupportTicket', {
      'category': category.name,
      'subject': subject,
      'message': message,
    });
    return data['ticketId'] as String;
  }

  Future<void> reply({required String ticketId, required String text}) =>
      _call('replySupportTicket', {'ticketId': ticketId, 'text': text});

  Future<void> closeTicket(String ticketId) => _call('closeSupportTicket', {'ticketId': ticketId});

  // --- Appeals ---

  Stream<List<Appeal>> watchMyAppeals(String uid) {
    return _appeals.where('appellantUid', isEqualTo: uid).snapshots().map((snap) {
      final list = snap.docs.map((d) => Appeal.fromFirestore(d.id, d.data())).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  Stream<List<Appeal>> watchAllAppeals() {
    return _appeals
        .orderBy('createdAt', descending: true)
        .limit(200)
        .snapshots()
        .map((snap) => snap.docs.map((d) => Appeal.fromFirestore(d.id, d.data())).toList());
  }

  Stream<Appeal?> watchAppeal(String id) {
    return _appeals
        .doc(id)
        .snapshots()
        .map((doc) => doc.exists ? Appeal.fromFirestore(doc.id, doc.data()!) : null);
  }

  /// Uploads screenshots to appeal_evidence/{uid}/{batch}/{n}.jpg and returns
  /// their download URLs. The server only accepts URLs from this user's folder.
  Future<List<String>> uploadEvidence({required String uid, required List<File> files}) async {
    final batch = DateTime.now().millisecondsSinceEpoch.toString();
    final urls = <String>[];
    for (var i = 0; i < files.length && i < kMaxAppealEvidence; i++) {
      final ref = _storage.ref('appeal_evidence/$uid/$batch/$i.jpg');
      await ref.putFile(files[i], SettableMetadata(contentType: 'image/jpeg'));
      urls.add(await ref.getDownloadURL());
    }
    return urls;
  }

  Future<String> submitAppeal({
    required AppealType type,
    required String targetId,
    required String reason,
    required List<String> evidenceUrls,
  }) async {
    final data = await _call('submitAppeal', {
      'type': type.name,
      'targetId': targetId,
      'reason': reason,
      'evidenceUrls': evidenceUrls,
    });
    return data['appealId'] as String;
  }

  Future<void> decideAppeal({required String appealId, required bool uphold, required String note}) =>
      _call('decideAppeal', {'appealId': appealId, 'decision': uphold ? 'uphold' : 'deny', 'note': note});

  // --- What the signed-in user can appeal ---

  /// The account's `status` field ('active' or 'suspended').
  Stream<String?> watchAccountStatus(String uid) {
    return _firestore.collection('users').doc(uid).snapshots().map((doc) => doc.data()?['status'] as String?);
  }

  Stream<List<SuspendedTeam>> watchSuspendedTeams(String uid) {
    return _firestore.collection('teams').where('captainUid', isEqualTo: uid).snapshots().map((snap) => snap.docs
        .where((d) => d.data()['status'] == 'suspended')
        .map((d) => SuspendedTeam(id: d.id, name: (d.data()['name'] as String?) ?? 'Team'))
        .toList());
  }
}
