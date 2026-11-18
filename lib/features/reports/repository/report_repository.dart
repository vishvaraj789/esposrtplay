import 'dart:io';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/report_model.dart';

/// Max screenshots per report (also enforced in the UI).
const int kMaxEvidenceImages = 3;

/// Max size of one screenshot. Screenshots are stored in Firestore (no
/// Firebase Storage), and a Firestore document is limited to 1 MB.
const int kMaxEvidenceBytes = 300 * 1024;

/// Everything for the `reports` collection.
///
/// Layout:
///   reports/{id}                    -> the report itself
///   reports/{id}/history/{autoId}   -> audit trail (one doc per action)
///   reports/{id}/evidence/{n}       -> one screenshot each (bytes in `data`)
class ReportRepository {
  final FirebaseFirestore _firestore;

  ReportRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _reports => _firestore.collection('reports');

  // --------------------------------------------------------------------------
  // Player side
  // --------------------------------------------------------------------------

  /// Files a new report. The report, its first history entry and every
  /// screenshot are written in one batch, so a report is never half-filed.
  /// Returns the new report id.
  Future<String> submitReport({
    required String reporterUid,
    required String reporterName,
    required ReportType type,
    required String title,
    required String description,
    String? reportedUid,
    String? reportedName,
    String? reportedTeamId,
    String? reportedTeamName,
    String? matchId,
    String? matchLabel,
    List<File> evidence = const [],
  }) async {
    final ref = _reports.doc();

    final images = <Uint8List>[];
    for (var i = 0; i < evidence.length && i < kMaxEvidenceImages; i++) {
      final bytes = await evidence[i].readAsBytes();
      if (bytes.length > kMaxEvidenceBytes) {
        throw Exception('Screenshot ${i + 1} is too large '
            '(${(bytes.length / 1024).round()} KB, max ${kMaxEvidenceBytes ~/ 1024} KB). '
            'Choose a smaller image.');
      }
      images.add(bytes);
    }

    String? clean(String? v) => (v == null || v.trim().isEmpty) ? null : v.trim();

    final batch = _firestore.batch();
    batch.set(ref, {
      'type': type.name,
      'title': title.trim(),
      'description': description.trim(),
      'reporterUid': reporterUid,
      'reporterName': reporterName,
      'reportedUid': clean(reportedUid),
      'reportedName': clean(reportedName),
      'reportedTeamId': clean(reportedTeamId),
      'reportedTeamName': clean(reportedTeamName),
      'matchId': clean(matchId),
      'matchLabel': clean(matchLabel),
      'evidenceUrls': <String>[],
      'evidenceCount': images.length,
      'status': ReportStatus.pending.name,
      'escalated': false,
      'escalationReason': null,
      'assignedToUid': null,
      'assignedToName': null,
      'resolutionNote': null,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    batch.set(ref.collection('history').doc(), {
      'action': ReportActionType.submitted.name,
      'byUid': reporterUid,
      'byName': reporterName,
      'note': null,
      'seq': 0,
      'createdAt': FieldValue.serverTimestamp(),
    });
    for (var i = 0; i < images.length; i++) {
      batch.set(ref.collection('evidence').doc('$i'), {
        'n': i,
        'reporterUid': reporterUid,
        'data': Blob(images[i]),
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
    return ref.id;
  }

  /// The screenshots of one report, in the order they were attached.
  Future<List<Uint8List>> fetchEvidence(String reportId) async {
    final snap = await _reports.doc(reportId).collection('evidence').orderBy('n').get();
    return snap.docs.map((d) => (d.data()['data'] as Blob).bytes).toList();
  }

  /// The signed-in player's own reports, newest first.
  /// Sorted on the client so no composite index is needed.
  Stream<List<Report>> watchMyReports(String uid) {
    return _reports.where('reporterUid', isEqualTo: uid).snapshots().map((snap) {
      final list = snap.docs.map((d) => Report.fromFirestore(d.id, d.data())).toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  // --------------------------------------------------------------------------
  // Shared reads
  // --------------------------------------------------------------------------

  Stream<Report?> watchReport(String id) {
    return _reports.doc(id).snapshots().map(
          (doc) => doc.exists ? Report.fromFirestore(doc.id, doc.data()!) : null,
    );
  }

  /// Audit trail, oldest first. Entries written in the same batch share a
  /// server timestamp, so `seq` breaks the tie. Sorted on the client so no
  /// composite index is needed.
  Stream<List<ReportAction>> watchHistory(String id) {
    return _reports.doc(id).collection('history').snapshots().map((snap) {
      final list = snap.docs.map((d) => ReportAction.fromFirestore(d.id, d.data())).toList();
      list.sort((a, b) {
        final byTime = a.createdAt.compareTo(b.createdAt);
        return byTime != 0 ? byTime : a.seq.compareTo(b.seq);
      });
      return list;
    });
  }

  // --------------------------------------------------------------------------
  // Admin side
  // --------------------------------------------------------------------------

  /// All reports, newest first (client-side sort, same reason as above).
  Stream<List<Report>> watchAllReports() {
    return _reports.snapshots().map((snap) {
      final list = snap.docs.map((d) => Report.fromFirestore(d.id, d.data())).toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  /// Users flagged `isModerator: true`.
  Stream<List<Moderator>> watchModerators() {
    return _firestore.collection('users').where('isModerator', isEqualTo: true).snapshots().map((snap) {
      final list = snap.docs.map((d) {
        final data = d.data();
        final nick = (data['nickname'] ?? '') as String;
        final full = (data['fullName'] ?? '') as String;
        return Moderator(uid: d.id, name: nick.isNotEmpty ? nick : (full.isNotEmpty ? full : d.id));
      }).toList();
      list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      return list;
    });
  }

  /// Assigns the report to a moderator. A still-pending report moves to
  /// Under Review at the same time.
  Future<void> assign({
    required String reportId,
    required String moderatorUid,
    required String moderatorName,
    required String byUid,
    required String byName,
  }) {
    return _transition(
      reportId,
      byUid: byUid,
      byName: byName,
      build: (current) {
        final wasPending = current.status == ReportStatus.pending;
        return _Change(
          fields: {
            'assignedToUid': moderatorUid,
            'assignedToName': moderatorName,
            if (wasPending) 'status': ReportStatus.underReview.name,
          },
          entries: [
            if (wasPending) _Entry(ReportActionType.reviewStarted, null),
            _Entry(ReportActionType.assigned, 'Assigned to $moderatorName'),
          ],
        );
      },
    );
  }

  /// Marks a pending report as Under Review without assigning anyone.
  Future<void> startReview({required String reportId, required String byUid, required String byName}) {
    return _transition(
      reportId,
      byUid: byUid,
      byName: byName,
      build: (current) {
        if (current.status != ReportStatus.pending) {
          throw StateError('Only pending reports can be moved to review.');
        }
        return _Change(
          fields: {'status': ReportStatus.underReview.name},
          entries: [_Entry(ReportActionType.reviewStarted, null)],
        );
      },
    );
  }

  /// Flags the report for senior attention. Keeps it open (Under Review).
  Future<void> escalate({
    required String reportId,
    required String reason,
    required String byUid,
    required String byName,
  }) {
    return _transition(
      reportId,
      byUid: byUid,
      byName: byName,
      build: (current) {
        final wasPending = current.status == ReportStatus.pending;
        return _Change(
          fields: {
            'escalated': true,
            'escalationReason': reason.trim(),
            if (wasPending) 'status': ReportStatus.underReview.name,
          },
          entries: [
            if (wasPending) _Entry(ReportActionType.reviewStarted, null),
            _Entry(ReportActionType.escalated, reason.trim()),
          ],
        );
      },
    );
  }

  Future<void> resolve({
    required String reportId,
    required String note,
    required String byUid,
    required String byName,
  }) {
    return _transition(
      reportId,
      byUid: byUid,
      byName: byName,
      build: (_) => _Change(
        fields: {'status': ReportStatus.resolved.name, 'resolutionNote': note.trim()},
        entries: [_Entry(ReportActionType.resolved, note.trim())],
      ),
    );
  }

  Future<void> reject({
    required String reportId,
    required String note,
    required String byUid,
    required String byName,
  }) {
    return _transition(
      reportId,
      byUid: byUid,
      byName: byName,
      build: (_) => _Change(
        fields: {'status': ReportStatus.rejected.name, 'resolutionNote': note.trim()},
        entries: [_Entry(ReportActionType.rejected, note.trim())],
      ),
    );
  }

  // --------------------------------------------------------------------------

  /// Reads the current report, lets [build] decide the change, then writes the
  /// field update and its history entries in one atomic batch. Closed reports
  /// can't be changed again.
  Future<void> _transition(
      String reportId, {
        required String byUid,
        required String byName,
        required _Change Function(Report current) build,
      }) async {
    final ref = _reports.doc(reportId);
    final snap = await ref.get();
    if (!snap.exists) throw StateError('This report no longer exists.');

    final current = Report.fromFirestore(snap.id, snap.data()!);
    if (current.status.isClosed) {
      throw StateError('This report is already ${current.status.label.toLowerCase()}.');
    }

    final change = build(current);

    final batch = _firestore.batch();
    batch.update(ref, {...change.fields, 'updatedAt': FieldValue.serverTimestamp()});
    for (var i = 0; i < change.entries.length; i++) {
      final e = change.entries[i];
      batch.set(ref.collection('history').doc(), {
        'action': e.action.name,
        'byUid': byUid,
        'byName': byName,
        'note': e.note,
        'seq': i,
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
  }
}

class _Change {
  final Map<String, dynamic> fields;
  final List<_Entry> entries;
  const _Change({required this.fields, required this.entries});
}

class _Entry {
  final ReportActionType action;
  final String? note;
  const _Entry(this.action, this.note);
}