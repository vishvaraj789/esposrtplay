import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/utils/money.dart';

enum TransactionType { deposit, withdrawal, entryFee, prizePayout, refund }

TransactionType _typeFromString(String s) =>
    TransactionType.values.firstWhere((e) => e.name == s, orElse: () => TransactionType.deposit);

/// How a ledger entry ended, for display: green, amber or red.
enum TransactionStatus { successful, pending, failed }

TransactionStatus _statusFromString(String s) {
  switch (s) {
    case 'completed':
    case 'success':
    case 'successful':
      return TransactionStatus.successful;
    case 'pending':
    case 'processing':
      return TransactionStatus.pending;
    default: // 'rejected', 'failed', 'cancelled', 'mismatch', anything unknown
      return TransactionStatus.failed;
  }
}

class WalletTransaction {
  final String id;
  final TransactionType type;

  /// Whole paise. Firestore stores rupees; this is converted once, on read.
  final int amountPaise;
  final String description;
  final DateTime createdAt;

  /// Raw status from the ledger: 'completed', 'pending' or 'rejected'. Older
  /// records have no status and are treated as completed.
  final String status;

  const WalletTransaction({
    required this.id,
    required this.type,
    required this.amountPaise,
    required this.description,
    required this.createdAt,
    this.status = 'completed',
  });

  Money get money => Money(amountPaise);
  TransactionStatus get state => _statusFromString(status);
  bool get isCredit =>
      type == TransactionType.deposit || type == TransactionType.prizePayout || type == TransactionType.refund;
  bool get isPending => state == TransactionStatus.pending;

  factory WalletTransaction.fromFirestore(String id, Map<String, dynamic> data) {
    final raw = data['amount'];
    return WalletTransaction(
      id: id,
      type: _typeFromString(data['type'] ?? 'deposit'),
      amountPaise: raw is num ? Money.fromRupees(raw).paise : 0,
      description: data['description'] ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      status: data['status'] ?? 'completed',
    );
  }
}

/// A readable message for a failed Cloud Function call. Firebase sometimes
/// returns just the error code as the message (for example "NOT_FOUND" when the
/// function isn't deployed), which means nothing to a player.
String _callableMessage(FirebaseFunctionsException e, String fallback) {
  switch (e.code) {
    case 'not-found':
      return 'This isn’t available right now. Please try again later.';
    case 'unavailable':
    case 'deadline-exceeded':
      return 'Can’t reach the server. Check your internet connection and try again.';
    case 'unauthenticated':
      return 'Please sign in again to continue.';
    case 'internal':
    case 'unknown':
      return fallback;
  }
  final m = e.message;
  // A bare code like "PERMISSION_DENIED" is not a message.
  if (m == null || m.trim().isEmpty || RegExp(r'^[A-Z_]+$').hasMatch(m.trim())) return fallback;
  return m;
}

/// What the server decided about a Google Play purchase.
enum DepositStatus { credited, pending, failed }

class PlayVerifyResult {
  final DepositStatus status;

  /// Rupees credited (set by the server from its own price list).
  final int amount;
  const PlayVerifyResult(this.status, this.amount);
}

/// Where players send money for a manual deposit (set by the admin in Firestore).
class DepositInfo {
  final String upiId;
  final String payeeName;
  final int minAmount;
  final int maxAmount;
  const DepositInfo({required this.upiId, required this.payeeName, required this.minAmount, required this.maxAmount});
}

class DepositOrder {
  final String orderId;
  final String keyId;
  final int amountPaise;

  const DepositOrder({required this.orderId, required this.keyId, required this.amountPaise});

  factory DepositOrder.fromMap(Map<String, dynamic> map) {
    return DepositOrder(
      orderId: map['orderId'] as String,
      keyId: map['keyId'] as String,
      amountPaise: (map['amount'] as num).toInt(),
    );
  }
}

/// Read access to the wallet, plus requests to the server.
///
/// This class never writes walletBalance or transactions. Firestore rules
/// deny those writes from the client; the balance changes only inside Cloud
/// Functions (see functions/index.js).
class WalletRepository {
  final FirebaseFirestore _firestore;
  final FirebaseFunctions _functions;

  WalletRepository({FirebaseFirestore? firestore, FirebaseFunctions? functions})
      : _firestore = firestore ?? FirebaseFirestore.instance,
        _functions = functions ?? FirebaseFunctions.instanceFor(region: 'asia-south1');

  DocumentReference<Map<String, dynamic>> _userRef(String uid) => _firestore.collection('users').doc(uid);

  CollectionReference<Map<String, dynamic>> _transactionsRef(String uid) =>
      _userRef(uid).collection('transactions');

  Stream<num> watchBalance(String uid) {
    return _userRef(uid).snapshots().map((doc) => doc.data()?['walletBalance'] ?? 0);
  }

  /// Everything still waiting for a decision (pending withdrawals and manual
  /// deposits). A separate query, so an old pending request never drops out of
  /// the recent-history window. Equality-only, so it needs no composite index.
  Stream<List<WalletTransaction>> watchPendingTransactions(String uid) {
    return _transactionsRef(uid)
        .where('status', isEqualTo: 'pending')
        .limit(20)
        .snapshots()
        .map((snap) {
      final list = snap.docs.map((d) => WalletTransaction.fromFirestore(d.id, d.data())).toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  Stream<List<WalletTransaction>> watchTransactions(String uid, {int limit = 50}) {
    return _transactionsRef(uid)
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) => snap.docs.map((d) => WalletTransaction.fromFirestore(d.id, d.data())).toList());
  }

  /// Sends a finished Google Play purchase to the server. It asks Google Play
  /// about the purchase token, credits the wallet once and consumes the
  /// purchase. Safe to call again: a repeat never double-credits.
  ///
  /// Throws for temporary problems (network, Play unavailable) so the caller
  /// can retry; a purchase the server rejects comes back as
  /// [DepositStatus.failed].
  Future<PlayVerifyResult> verifyPlayPurchase({
    required String productId,
    required String purchaseToken,
  }) async {
    try {
      final result = await _functions.httpsCallable('verifyPlayPurchase').call({
        'productId': productId,
        'purchaseToken': purchaseToken,
      });
      final data = Map<String, dynamic>.from(result.data as Map);
      final status = switch (data['status']) {
        'credited' => DepositStatus.credited,
        'pending' => DepositStatus.pending,
        _ => DepositStatus.failed,
      };
      return PlayVerifyResult(status, (data['amount'] as num?)?.toInt() ?? 0);
    } on FirebaseFunctionsException catch (e) {
      if (e.code == 'permission-denied' || e.code == 'invalid-argument' || e.code == 'failed-precondition') {
        return const PlayVerifyResult(DepositStatus.failed, 0);
      }
      throw Exception(_callableMessage(e, 'Could not verify the payment.'));
    }
  }

  /// Creates a Razorpay order on the server.
  Future<DepositOrder> createDepositOrder(int amountRupees) async {
    try {
      final result = await _functions.httpsCallable('createDepositOrder').call({'amount': amountRupees});
      return DepositOrder.fromMap(Map<String, dynamic>.from(result.data as Map));
    } on FirebaseFunctionsException catch (e) {
      throw Exception(_callableMessage(e, 'Could not create payment order.'));
    }
  }

  /// Verifies a Razorpay payment using the orderId, paymentId, and signature.
  Future<DepositStatus> verifyDeposit({
    required String orderId,
    required String paymentId,
    required String signature,
  }) async {
    try {
      final result = await _functions.httpsCallable('verifyDeposit').call({
        'orderId': orderId,
        'paymentId': paymentId,
        'signature': signature,
      });
      final status = result.data as String;
      return status == 'credited' ? DepositStatus.credited : DepositStatus.pending;
    } on FirebaseFunctionsException catch (e) {
      throw Exception(_callableMessage(e, 'Could not verify payment.'));
    }
  }

  /// The UPI ID to pay for a manual deposit, plus the allowed amount range.
  ///
  /// Read straight from Firestore `config/payment` (works on the free Spark
  /// plan, no Cloud Function needed). The UPI ID is not a secret: every player
  /// pays it. Fields: upiId (text), payeeName (text), minAmount, maxAmount.
  Future<DepositInfo> getDepositInfo() async {
    try {
      final snap = await _firestore.collection('config').doc('payment').get();
      final data = snap.data();
      final upiId = (data?['upiId'] is String) ? (data!['upiId'] as String).trim() : '';
      if (upiId.isEmpty) throw Exception('Adding money is not set up yet.');

      int number(Object? v, int fallback) {
        final n = v is num ? v : num.tryParse('${v ?? ''}'.trim());
        return (n == null || !n.isFinite || n < 1) ? fallback : n.floor();
      }

      final min = number(data?['minAmount'], 10);
      var max = number(data?['maxAmount'], 50000);
      if (max < min) max = min;
      final name = (data?['payeeName'] is String && (data!['payeeName'] as String).trim().isNotEmpty)
          ? (data['payeeName'] as String).trim()
          : 'EsportPlay';
      return DepositInfo(upiId: upiId, payeeName: name, minAmount: min, maxAmount: max);
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        throw Exception('Payment details are locked. Update the Firestore rules for config/payment.');
      }
      throw Exception('Could not load payment details.');
    }
  }

  /// Records that the player paid by UPI, for the admin to check and approve.
  /// Free route: a plain Firestore write (no Cloud Function). The balance is NOT
  /// changed here. The document id is `<uid>_<utr>`, so the same player cannot
  /// submit the same UTR twice.
  Future<void> submitDepositRequest({
    required String uid,
    required int amountRupees,
    required String utr,
  }) async {
    try {
      await _firestore.collection('depositRequests').doc('${uid}_$utr').set({
        'uid': uid,
        'amount': amountRupees,
        'utr': utr,
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        throw Exception('This UTR was already submitted, or the details are not valid.');
      }
      throw Exception('Could not submit. Check your internet connection and try again.');
    }
  }

  /// Submits a deposit: the player already paid [amountRupees] by UPI and
  /// gives the 12-digit UPI reference ([utr]). The balance is NOT changed
  /// here; an admin checks the payment and approves it.
  Future<void> requestDeposit({required int amountRupees, required String utr}) async {
    try {
      await _functions.httpsCallable('requestDeposit').call({'amount': amountRupees, 'utr': utr});
    } on FirebaseFunctionsException catch (e) {
      throw Exception(_callableMessage(e, 'Could not submit the deposit.'));
    }
  }

  /// Asks for a withdrawal. Nothing is held yet: the admin pays the player by
  /// UPI and marks it paid, which deducts the balance (free plan, no Functions).
  Future<void> requestWithdrawal({required int amountRupees, required String destination}) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) throw Exception('Please sign in again.');
    try {
      await _firestore.collection('withdrawalRequests').add({
        'uid': uid,
        'amount': amountRupees,
        'destination': destination.trim(),
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        throw Exception('You can only withdraw up to your wallet balance.');
      }
      throw Exception('Could not request the withdrawal.');
    }
  }
}