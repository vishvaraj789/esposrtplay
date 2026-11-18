import 'package:cloud_firestore/cloud_firestore.dart';

/// What the report is about.
enum ReportType { player, team, cheating, matchDispute }

extension ReportTypeX on ReportType {
  String get label => switch (this) {
    ReportType.player => 'Player report',
    ReportType.team => 'Team report',
    ReportType.cheating => 'Cheating / hacking',
    ReportType.matchDispute => 'Match-result dispute',
  };

  String get shortLabel => switch (this) {
    ReportType.player => 'Player',
    ReportType.team => 'Team',
    ReportType.cheating => 'Cheating',
    ReportType.matchDispute => 'Dispute',
  };

  String get hint => switch (this) {
    ReportType.player => 'Abuse, toxic behaviour, fake identity, etc.',
    ReportType.team => 'A team breaking the rules or misrepresenting itself.',
    ReportType.cheating => 'Hacks, aimbots, teaming, emulator abuse, etc.',
    ReportType.matchDispute => 'You disagree with a published match result.',
  };
}

ReportType reportTypeFromString(String? s) =>
    ReportType.values.firstWhere((e) => e.name == s, orElse: () => ReportType.player);

/// Pending -> Under Review -> Resolved / Rejected.
enum ReportStatus { pending, underReview, resolved, rejected }

extension ReportStatusX on ReportStatus {
  String get label => switch (this) {
    ReportStatus.pending => 'Pending',
    ReportStatus.underReview => 'Under Review',
    ReportStatus.resolved => 'Resolved',
    ReportStatus.rejected => 'Rejected',
  };

  bool get isClosed => this == ReportStatus.resolved || this == ReportStatus.rejected;
}

ReportStatus reportStatusFromString(String? s) =>
    ReportStatus.values.firstWhere((e) => e.name == s, orElse: () => ReportStatus.pending);

DateTime _ts(dynamic v) => v is Timestamp ? v.toDate() : DateTime.fromMillisecondsSinceEpoch(0);

class Report {
  final String id;
  final ReportType type;
  final String title;
  final String description;

  final String reporterUid;
  final String reporterName;

  // Optional subject of the report.
  final String? reportedUid;
  final String? reportedName;
  final String? reportedTeamId;
  final String? reportedTeamName;

  // Optional match context (match disputes / in-match cheating).
  final String? matchId;
  final String? matchLabel;

  final List<String> evidenceUrls;

  /// Number of screenshots stored under reports/{id}/evidence.
  final int evidenceCount;

  final ReportStatus status;

  /// Escalated reports stay "Under Review" but are flagged for senior attention.
  final bool escalated;
  final String? escalationReason;

  final String? assignedToUid;
  final String? assignedToName;

  /// Closing note shown to the reporter (resolution / rejection reason).
  final String? resolutionNote;

  final DateTime createdAt;
  final DateTime updatedAt;

  const Report({
    required this.id,
    required this.type,
    required this.title,
    required this.description,
    required this.reporterUid,
    required this.reporterName,
    this.reportedUid,
    this.reportedName,
    this.reportedTeamId,
    this.reportedTeamName,
    this.matchId,
    this.matchLabel,
    this.evidenceUrls = const [],
    this.evidenceCount = 0,
    this.status = ReportStatus.pending,
    this.escalated = false,
    this.escalationReason,
    this.assignedToUid,
    this.assignedToName,
    this.resolutionNote,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isAssigned => assignedToUid != null && assignedToUid!.isNotEmpty;
  bool get isOpen => !status.isClosed;

  /// "Who/what is this about", for list tiles.
  String get subjectLabel {
    if (reportedName != null && reportedName!.isNotEmpty) return reportedName!;
    if (reportedTeamName != null && reportedTeamName!.isNotEmpty) return reportedTeamName!;
    if (matchLabel != null && matchLabel!.isNotEmpty) return matchLabel!;
    return type.shortLabel;
  }

  factory Report.fromFirestore(String id, Map<String, dynamic> d) {
    return Report(
      id: id,
      type: reportTypeFromString(d['type'] as String?),
      title: d['title'] ?? '',
      description: d['description'] ?? '',
      reporterUid: d['reporterUid'] ?? '',
      reporterName: d['reporterName'] ?? 'Player',
      reportedUid: d['reportedUid'] as String?,
      reportedName: d['reportedName'] as String?,
      reportedTeamId: d['reportedTeamId'] as String?,
      reportedTeamName: d['reportedTeamName'] as String?,
      matchId: d['matchId'] as String?,
      matchLabel: d['matchLabel'] as String?,
      evidenceUrls: List<String>.from(d['evidenceUrls'] ?? const []),
      evidenceCount: (d['evidenceCount'] as num?)?.toInt() ??
          List<String>.from(d['evidenceUrls'] ?? const []).length,
      status: reportStatusFromString(d['status'] as String?),
      escalated: d['escalated'] == true,
      escalationReason: d['escalationReason'] as String?,
      assignedToUid: d['assignedToUid'] as String?,
      assignedToName: d['assignedToName'] as String?,
      resolutionNote: d['resolutionNote'] as String?,
      createdAt: _ts(d['createdAt']),
      updatedAt: _ts(d['updatedAt']),
    );
  }
}

/// Entries in reports/{id}/history: the audit trail.
enum ReportActionType { submitted, assigned, reviewStarted, escalated, resolved, rejected, note }

ReportActionType reportActionFromString(String? s) =>
    ReportActionType.values.firstWhere((e) => e.name == s, orElse: () => ReportActionType.note);

extension ReportActionTypeX on ReportActionType {
  String get label => switch (this) {
    ReportActionType.submitted => 'Report submitted',
    ReportActionType.assigned => 'Assigned to moderator',
    ReportActionType.reviewStarted => 'Review started',
    ReportActionType.escalated => 'Escalated',
    ReportActionType.resolved => 'Resolved',
    ReportActionType.rejected => 'Rejected',
    ReportActionType.note => 'Note added',
  };
}

class ReportAction {
  final String id;
  final ReportActionType action;
  final String byUid;
  final String byName;
  final String? note;

  /// Position within a batch of entries that share one timestamp.
  final int seq;
  final DateTime createdAt;

  const ReportAction({
    required this.id,
    required this.action,
    required this.byUid,
    required this.byName,
    this.note,
    this.seq = 0,
    required this.createdAt,
  });

  factory ReportAction.fromFirestore(String id, Map<String, dynamic> d) {
    return ReportAction(
      id: id,
      action: reportActionFromString(d['action'] as String?),
      byUid: d['byUid'] ?? '',
      byName: d['byName'] ?? '',
      note: d['note'] as String?,
      seq: (d['seq'] as num?)?.toInt() ?? 0,
      createdAt: _ts(d['createdAt']),
    );
  }
}

/// A user flagged `isModerator: true` that reports can be assigned to.
class Moderator {
  final String uid;
  final String name;
  const Moderator({required this.uid, required this.name});
}