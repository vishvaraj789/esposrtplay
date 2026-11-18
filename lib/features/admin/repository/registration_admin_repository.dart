import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/registration_admin_model.dart';

class RegistrationAdminRepository {
  final FirebaseFirestore _firestore;

  RegistrationAdminRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> _regRef(String tournamentId, String teamId) =>
      _firestore.collection('tournaments').doc(tournamentId).collection('registrations').doc(teamId);

  /// Every registration across all tournaments. No orderBy or where clause on
  /// purpose: a bare collection-group read needs no composite index. Sorting
  /// and filtering happen on the client.
  Stream<List<AdminRegistration>> watchAll() {
    return _firestore
        .collectionGroup('registrations')
        .snapshots()
        .map((snap) => snap.docs.map(AdminRegistration.fromFirestore).toList());
  }

  Stream<AdminRegistration?> watchOne(String tournamentId, String teamId) {
    return _regRef(tournamentId, teamId)
        .snapshots()
        .map((d) => d.exists ? AdminRegistration.fromFirestore(d) : null);
  }

  Stream<List<TournamentLookup>> watchTournamentLookups() {
    return _firestore.collection('tournaments').snapshots().map((snap) => snap.docs.map((d) {
      final data = d.data();
      return TournamentLookup(
        id: d.id,
        name: (data['name'] ?? 'Untitled tournament').toString(),
        entryFee: (data['entryFee'] as num?)?.toDouble() ?? 0,
      );
    }).toList());
  }

  Stream<List<RegistrationAuditEntry>> watchAudit(String tournamentId, String teamId) {
    return _regRef(tournamentId, teamId)
        .collection('audit')
        .orderBy('at', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map((d) => RegistrationAuditEntry.fromFirestore(d.id, d.data())).toList());
  }

  /// The ONLY way the app changes a registration's status.
  ///
  /// In one transaction it: checks the transition is allowed, updates the
  /// registration, adjusts the tournament's `currentParticipants`, and appends
  /// an audit entry. If any part fails, none of it is saved.
  ///
  /// There is deliberately no method for editing other registration fields
  /// (fee, payment status, team, dates).
  Future<void> changeStatus({
    required String tournamentId,
    required String teamId,
    required RegistrationStatus to,
    required String actorUid,
    required String actorEmail,
    String? reason,
    bool overrodeUnpaid = false,
  }) async {
    final trimmedReason = reason?.trim();
    final needsReason = to == RegistrationStatus.rejected || to == RegistrationStatus.cancelled;
    if (needsReason && (trimmedReason == null || trimmedReason.length < 3)) {
      throw Exception('A reason is required.');
    }
    if (actorUid.isEmpty) throw Exception('Sign in again to continue.');

    final regRef = _regRef(tournamentId, teamId);
    final tournamentRef = _firestore.collection('tournaments').doc(tournamentId);
    final auditRef = regRef.collection('audit').doc();

    await _firestore.runTransaction((txn) async {
      // All reads first.
      final regSnap = await txn.get(regRef);
      final tournamentSnap = await txn.get(tournamentRef);

      final regData = regSnap.data();
      if (regData == null) throw Exception('Registration no longer exists.');

      final from = registrationStatusFromString(regData['status'] as String?);
      if (!(kAllowedTransitions[from]?.contains(to) ?? false)) {
        throw Exception('Cannot change a ${from.name} registration to ${to.name}.');
      }

      final tournamentFee = (tournamentSnap.data()?['entryFee'] as num?)?.toDouble() ?? 0;
      final fee = (regData['entryFee'] as num?)?.toDouble() ?? tournamentFee;
      final payment = paymentStatusFromString(regData['paymentStatus'] as String?) ??
          (fee > 0 ? PaymentStatus.unpaid : PaymentStatus.waived);
      final settled = payment == PaymentStatus.paid || payment == PaymentStatus.waived;

      if (to == RegistrationStatus.approved && !settled && !overrodeUnpaid) {
        throw Exception('Payment is not confirmed. Approve with the unpaid override instead.');
      }

      // Writes.
      txn.update(regRef, {
        'status': to.name,
        'statusReason': trimmedReason,
        'statusUpdatedBy': actorUid,
        'statusUpdatedAt': FieldValue.serverTimestamp(),
        // Lets Firestore rules require that this change came with an audit entry.
        'statusAuditId': auditRef.id,
      });

      // Rejecting or cancelling frees the slot the registration was holding.
      if (holdsSlot(from) && !holdsSlot(to) && tournamentSnap.exists) {
        final current = (tournamentSnap.data()?['currentParticipants'] as num?)?.toInt() ?? 0;
        txn.update(tournamentRef, {'currentParticipants': current > 0 ? current - 1 : 0});
      }

      txn.set(auditRef, {
        'action': 'status_change',
        'from': from.name,
        'to': to.name,
        'actorUid': actorUid,
        'actorEmail': actorEmail,
        'reason': trimmedReason,
        'overrodeUnpaid': overrodeUnpaid,
        'paymentStatusAtTime': payment.name,
        'at': FieldValue.serverTimestamp(),
      });
    });
  }

  /// Basic team info for the details screen (captain lookup).
  Future<Map<String, dynamic>?> fetchTeam(String teamId) async {
    final snap = await _firestore.collection('teams').doc(teamId).get();
    return snap.data();
  }
}