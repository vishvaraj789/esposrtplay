import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

DateTime _ts(dynamic v) => v is Timestamp ? v.toDate() : DateTime.fromMillisecondsSinceEpoch(0);

// ---------------------------------------------------------------------------
// Support tickets
// ---------------------------------------------------------------------------

enum TicketCategory { account, payments, tournament, technical, other }

extension TicketCategoryX on TicketCategory {
  String get label => switch (this) {
    TicketCategory.account => 'Account',
    TicketCategory.payments => 'Payments',
    TicketCategory.tournament => 'Tournament',
    TicketCategory.technical => 'App problem',
    TicketCategory.other => 'Something else',
  };

  IconData get icon => switch (this) {
    TicketCategory.account => Icons.person_outline,
    TicketCategory.payments => Icons.payments_outlined,
    TicketCategory.tournament => Icons.emoji_events_outlined,
    TicketCategory.technical => Icons.bug_report_outlined,
    TicketCategory.other => Icons.help_outline,
  };
}

TicketCategory ticketCategoryFromString(String? s) =>
    TicketCategory.values.firstWhere((e) => e.name == s, orElse: () => TicketCategory.other);

/// open = waiting for support, answered = support replied, closed = finished.
enum TicketStatus { open, answered, closed }

extension TicketStatusX on TicketStatus {
  String get label => switch (this) {
    TicketStatus.open => 'Waiting for support',
    TicketStatus.answered => 'Support replied',
    TicketStatus.closed => 'Closed',
  };

  Color get color => switch (this) {
    TicketStatus.open => const Color(0xFFFFC24B),
    TicketStatus.answered => const Color(0xFF3DDC84),
    TicketStatus.closed => const Color(0xFF9CA0AF),
  };
}

TicketStatus ticketStatusFromString(String? s) =>
    TicketStatus.values.firstWhere((e) => e.name == s, orElse: () => TicketStatus.open);

class SupportTicket {
  final String id;
  final String uid;
  final String userName;
  final TicketCategory category;
  final String subject;
  final TicketStatus status;
  final String lastMessage;
  final bool lastFromStaff;
  final DateTime createdAt;
  final DateTime updatedAt;

  const SupportTicket({
    required this.id,
    required this.uid,
    required this.userName,
    required this.category,
    required this.subject,
    required this.status,
    required this.lastMessage,
    required this.lastFromStaff,
    required this.createdAt,
    required this.updatedAt,
  });

  factory SupportTicket.fromFirestore(String id, Map<String, dynamic> d) {
    return SupportTicket(
      id: id,
      uid: d['uid'] ?? '',
      userName: d['userName'] ?? 'Player',
      category: ticketCategoryFromString(d['category'] as String?),
      subject: d['subject'] ?? '',
      status: ticketStatusFromString(d['status'] as String?),
      lastMessage: d['lastMessage'] ?? '',
      lastFromStaff: d['lastFromStaff'] == true,
      createdAt: _ts(d['createdAt']),
      updatedAt: _ts(d['updatedAt']),
    );
  }
}

class SupportMessage {
  final String id;
  final String senderUid;
  final String senderName;
  final bool isStaff;
  final String text;
  final DateTime createdAt;

  const SupportMessage({
    required this.id,
    required this.senderUid,
    required this.senderName,
    required this.isStaff,
    required this.text,
    required this.createdAt,
  });

  factory SupportMessage.fromFirestore(String id, Map<String, dynamic> d) {
    return SupportMessage(
      id: id,
      senderUid: d['senderUid'] ?? '',
      senderName: d['senderName'] ?? '',
      isStaff: d['isStaff'] == true,
      text: d['text'] ?? '',
      createdAt: _ts(d['createdAt']),
    );
  }
}

// ---------------------------------------------------------------------------
// Appeals
// ---------------------------------------------------------------------------

enum AppealType { reportDecision, accountSuspension, teamSuspension }

extension AppealTypeX on AppealType {
  String get label => switch (this) {
    AppealType.reportDecision => 'Report decision',
    AppealType.accountSuspension => 'Account suspension',
    AppealType.teamSuspension => 'Team suspension',
  };

  String get hint => switch (this) {
    AppealType.reportDecision => 'Tell us why the decision on your report should be reviewed again.',
    AppealType.accountSuspension => 'Explain why your account should be reinstated.',
    AppealType.teamSuspension => 'Explain why your team should be reinstated.',
  };
}

AppealType appealTypeFromString(String? s) =>
    AppealType.values.firstWhere((e) => e.name == s, orElse: () => AppealType.reportDecision);

enum AppealStatus { pending, underReview, upheld, denied }

extension AppealStatusX on AppealStatus {
  String get label => switch (this) {
    AppealStatus.pending => 'Pending',
    AppealStatus.underReview => 'Under review',
    AppealStatus.upheld => 'Appeal accepted',
    AppealStatus.denied => 'Appeal denied',
  };

  Color get color => switch (this) {
    AppealStatus.pending => const Color(0xFFFFC24B),
    AppealStatus.underReview => const Color(0xFF3DA9FC),
    AppealStatus.upheld => const Color(0xFF3DDC84),
    AppealStatus.denied => const Color(0xFFE23744),
  };

  bool get isOpen => this == AppealStatus.pending || this == AppealStatus.underReview;
}

AppealStatus appealStatusFromString(String? s) =>
    AppealStatus.values.firstWhere((e) => e.name == s, orElse: () => AppealStatus.pending);

class Appeal {
  final String id;
  final AppealType type;
  final String targetId;
  final String targetLabel;
  final String appellantUid;
  final String appellantName;
  final String reason;
  final List<String> evidenceUrls;
  final AppealStatus status;
  final String? decisionNote;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Appeal({
    required this.id,
    required this.type,
    required this.targetId,
    required this.targetLabel,
    required this.appellantUid,
    required this.appellantName,
    required this.reason,
    required this.evidenceUrls,
    required this.status,
    required this.decisionNote,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Appeal.fromFirestore(String id, Map<String, dynamic> d) {
    return Appeal(
      id: id,
      type: appealTypeFromString(d['type'] as String?),
      targetId: d['targetId'] ?? '',
      targetLabel: d['targetLabel'] ?? '',
      appellantUid: d['appellantUid'] ?? '',
      appellantName: d['appellantName'] ?? 'Player',
      reason: d['reason'] ?? '',
      evidenceUrls: List<String>.from(d['evidenceUrls'] ?? const []),
      status: appealStatusFromString(d['status'] as String?),
      decisionNote: d['decisionNote'] as String?,
      createdAt: _ts(d['createdAt']),
      updatedAt: _ts(d['updatedAt']),
    );
  }
}

/// A team the user captains that is currently suspended (appealable).
class SuspendedTeam {
  final String id;
  final String name;
  const SuspendedTeam({required this.id, required this.name});
}