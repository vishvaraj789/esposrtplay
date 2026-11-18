import 'package:cloud_firestore/cloud_firestore.dart';

/// Lifecycle of a registration. Rejected and cancelled are terminal.
enum RegistrationStatus { pending, approved, rejected, cancelled }

enum PaymentStatus { unpaid, paid, refunded, waived }

RegistrationStatus registrationStatusFromString(String? s) {
  // Registrations created before the approval workflow existed have no
  // `status` field. They were accepted immediately, so they count as approved.
  if (s == null) return RegistrationStatus.approved;
  return RegistrationStatus.values.firstWhere(
        (e) => e.name == s,
    orElse: () => RegistrationStatus.pending,
  );
}

PaymentStatus? paymentStatusFromString(String? s) {
  if (s == null) return null;
  for (final p in PaymentStatus.values) {
    if (p.name == s) return p;
  }
  return null;
}

String labelFor(Enum e) => e.name[0].toUpperCase() + e.name.substring(1);

/// Allowed status transitions. Anything not listed here is refused by the
/// repository, whatever the UI shows.
const Map<RegistrationStatus, Set<RegistrationStatus>> kAllowedTransitions = {
  RegistrationStatus.pending: {
    RegistrationStatus.approved,
    RegistrationStatus.rejected,
    RegistrationStatus.cancelled,
  },
  RegistrationStatus.approved: {RegistrationStatus.cancelled},
  RegistrationStatus.rejected: {},
  RegistrationStatus.cancelled: {},
};

/// Pending and approved registrations both hold a slot in the tournament.
bool holdsSlot(RegistrationStatus s) =>
    s == RegistrationStatus.pending || s == RegistrationStatus.approved;

/// Lives at tournaments/{tournamentId}/registrations/{teamId}.
class AdminRegistration {
  final String tournamentId;
  final String teamId;
  final String teamName;
  final String? logoUrl;
  final DateTime? registeredAt;
  final RegistrationStatus status;

  /// Fee and payment as stored on the registration. Null on older documents;
  /// [entryFee] and [paymentStatus] fall back to sensible values.
  final double? storedEntryFee;
  final PaymentStatus? storedPaymentStatus;

  final String? statusReason;
  final String? statusUpdatedBy;
  final DateTime? statusUpdatedAt;

  /// Filled in from the tournament document by the provider.
  final String tournamentName;
  final double tournamentEntryFee;

  const AdminRegistration({
    required this.tournamentId,
    required this.teamId,
    required this.teamName,
    this.logoUrl,
    this.registeredAt,
    required this.status,
    this.storedEntryFee,
    this.storedPaymentStatus,
    this.statusReason,
    this.statusUpdatedBy,
    this.statusUpdatedAt,
    this.tournamentName = '',
    this.tournamentEntryFee = 0,
  });

  double get entryFee => storedEntryFee ?? tournamentEntryFee;

  PaymentStatus get paymentStatus =>
      storedPaymentStatus ?? (entryFee > 0 ? PaymentStatus.unpaid : PaymentStatus.waived);

  bool get paymentSettled =>
      paymentStatus == PaymentStatus.paid || paymentStatus == PaymentStatus.waived;

  String get key => '$tournamentId/$teamId';

  factory AdminRegistration.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    final tournamentId = doc.reference.parent.parent?.id ?? '';
    DateTime? ts(String k) => (data[k] as Timestamp?)?.toDate();

    return AdminRegistration(
      tournamentId: tournamentId,
      teamId: doc.id,
      teamName: (data['teamName'] ?? 'Unknown team').toString(),
      logoUrl: data['logoUrl'] as String?,
      registeredAt: ts('registeredAt'),
      status: registrationStatusFromString(data['status'] as String?),
      storedEntryFee: (data['entryFee'] as num?)?.toDouble(),
      storedPaymentStatus: paymentStatusFromString(data['paymentStatus'] as String?),
      statusReason: data['statusReason'] as String?,
      statusUpdatedBy: data['statusUpdatedBy'] as String?,
      statusUpdatedAt: ts('statusUpdatedAt'),
    );
  }

  AdminRegistration withTournament({required String name, required double entryFee}) {
    return AdminRegistration(
      tournamentId: tournamentId,
      teamId: teamId,
      teamName: teamName,
      logoUrl: logoUrl,
      registeredAt: registeredAt,
      status: status,
      storedEntryFee: storedEntryFee,
      storedPaymentStatus: storedPaymentStatus,
      statusReason: statusReason,
      statusUpdatedBy: statusUpdatedBy,
      statusUpdatedAt: statusUpdatedAt,
      tournamentName: name,
      tournamentEntryFee: entryFee,
    );
  }
}

/// Minimal tournament info needed to label and price registrations.
class TournamentLookup {
  final String id;
  final String name;
  final double entryFee;
  const TournamentLookup({required this.id, required this.name, required this.entryFee});
}

/// One immutable row of tournaments/{t}/registrations/{teamId}/audit/{id}.
class RegistrationAuditEntry {
  final String id;
  final RegistrationStatus from;
  final RegistrationStatus to;
  final String actorUid;
  final String actorEmail;
  final DateTime? at;
  final String? reason;
  final bool overrodeUnpaid;
  final String paymentStatusAtTime;

  const RegistrationAuditEntry({
    required this.id,
    required this.from,
    required this.to,
    required this.actorUid,
    required this.actorEmail,
    this.at,
    this.reason,
    this.overrodeUnpaid = false,
    this.paymentStatusAtTime = '',
  });

  factory RegistrationAuditEntry.fromFirestore(String id, Map<String, dynamic> d) {
    return RegistrationAuditEntry(
      id: id,
      from: registrationStatusFromString(d['from'] as String?),
      to: registrationStatusFromString(d['to'] as String?),
      actorUid: (d['actorUid'] ?? '').toString(),
      actorEmail: (d['actorEmail'] ?? '').toString(),
      at: (d['at'] as Timestamp?)?.toDate(),
      reason: d['reason'] as String?,
      overrodeUnpaid: d['overrodeUnpaid'] == true,
      paymentStatusAtTime: (d['paymentStatusAtTime'] ?? '').toString(),
    );
  }
}