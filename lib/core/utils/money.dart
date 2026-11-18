import 'package:flutter/foundation.dart';

/// An amount of money held as whole **paise** (1 rupee = 100 paise), so
/// arithmetic never touches floating point. Convert to rupees only to display it.
///
/// Firestore still stores wallet amounts in rupees (the Cloud Functions use
/// them), so the app converts at the boundary with [Money.fromRupees].
@immutable
class Money implements Comparable<Money> {
  final int paise;

  const Money(this.paise);
  const Money.zero() : paise = 0;

  /// From a rupee amount read from Firestore (an int or a double such as 19.99).
  /// Rounds to the nearest paisa, so 19.99 becomes 1999 and not 1998.99999.
  factory Money.fromRupees(num rupees) {
    if (!rupees.isFinite) return const Money.zero();
    return Money((rupees * 100).round());
  }

  bool get isZero => paise == 0;
  bool get isNegative => paise < 0;
  bool get isPositive => paise > 0;

  Money operator +(Money other) => Money(paise + other.paise);
  Money operator -(Money other) => Money(paise - other.paise);
  bool operator <(Money other) => paise < other.paise;
  bool operator <=(Money other) => paise <= other.paise;
  bool operator >(Money other) => paise > other.paise;
  bool operator >=(Money other) => paise >= other.paise;

  /// "₹1,25,000.50": Indian digit grouping, always two decimals.
  String get formatted => _format(paise);

  /// "+₹500.00" / "-₹500.00" (zero has no sign).
  String get formattedSigned {
    if (paise == 0) return formatted;
    return '${paise > 0 ? '+' : '-'}${_format(paise.abs())}';
  }

  /// "₹500" when it is a whole number of rupees, otherwise "₹500.50".
  String get formattedCompact => paise % 100 == 0 ? _format(paise).replaceFirst(RegExp(r'\.00$'), '') : _format(paise);

  static String _format(int paise) {
    final negative = paise < 0;
    final abs = paise.abs();
    final rupees = abs ~/ 100;
    final fraction = (abs % 100).toString().padLeft(2, '0');
    return '${negative ? '-' : ''}₹${_group(rupees)}.$fraction';
  }

  /// Indian grouping: the last three digits, then pairs. 1234567 -> 12,34,567
  static String _group(int n) {
    final s = n.toString();
    if (s.length <= 3) return s;
    final last3 = s.substring(s.length - 3);
    var rest = s.substring(0, s.length - 3);
    final parts = <String>[];
    while (rest.length > 2) {
      parts.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) parts.insert(0, rest);
    return '${parts.join(',')},$last3';
  }

  @override
  int compareTo(Money other) => paise.compareTo(other.paise);

  @override
  bool operator ==(Object other) => other is Money && other.paise == paise;

  @override
  int get hashCode => paise.hashCode;

  @override
  String toString() => 'Money($paise paise)';
}