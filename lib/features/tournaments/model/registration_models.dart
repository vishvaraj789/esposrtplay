/// What the server says about a prospective registration (a dry run).
class RegistrationCheck {
  final bool eligible;

  /// Human-readable reasons the entry cannot register yet. Empty when eligible.
  final List<String> issues;
  final int requiredPlayers;

  const RegistrationCheck({
    required this.eligible,
    required this.issues,
    required this.requiredPlayers,
  });

  factory RegistrationCheck.fromMap(Map<String, dynamic> map) {
    return RegistrationCheck(
      eligible: map['eligible'] == true,
      issues: List<String>.from(map['issues'] ?? const []),
      requiredPlayers: (map['requiredPlayers'] as num?)?.toInt() ?? 1,
    );
  }
}

/// One player in a registered entry, as snapshotted at registration time.
class RosterMember {
  final String uid;
  final String name;
  final String nickname;
  final String freeFireUid;

  const RosterMember({
    required this.uid,
    required this.name,
    required this.nickname,
    required this.freeFireUid,
  });

  factory RosterMember.fromMap(Map<String, dynamic> map) {
    return RosterMember(
      uid: map['uid'] ?? '',
      name: map['name'] ?? '',
      nickname: map['nickname'] ?? '',
      freeFireUid: map['freeFireUid'] ?? '',
    );
  }
}