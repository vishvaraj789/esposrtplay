import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const _kBg = Color(0xFF0F172A);
const _kCard = Color(0xFF171821);
const _kHairline = Color(0xFF2A2C38);
const _kTextSecondary = Color(0xFF9CA0AF);
const _kGreen = Color(0xFF3DDC84);
const _kRed = Color(0xFFFF3D5A);


class _WalletRequest {
  final String id;
  final String uid;
  final num amount;
  final String? utr;
  final String? destination;
  final DateTime createdAt;
  const _WalletRequest({
    required this.id,
    required this.uid,
    required this.amount,
    required this.utr,
    required this.destination,
    required this.createdAt,
  });

  factory _WalletRequest.fromMap(Map m) => _WalletRequest(
    id: m['id'] as String,
    uid: (m['uid'] as String?) ?? '',
    amount: (m['amount'] as num?) ?? 0,
    utr: m['utr'] as String?,
    destination: m['destination'] as String?,
    createdAt: DateTime.fromMillisecondsSinceEpoch((m['createdAtMs'] as num?)?.toInt() ?? 0),
  );
}

class _Pending {
  final List<_WalletRequest> deposits;
  final List<_WalletRequest> withdrawals;
  const _Pending(this.deposits, this.withdrawals);
}

Map<String, dynamic> _shape(QueryDocumentSnapshot<Map<String, dynamic>> d) {
  final x = d.data();
  return {
    'id': d.id,
    'uid': x['uid'] ?? '',
    'amount': x['amount'] ?? 0,
    'utr': x['utr'],
    'destination': x['destination'],
    'createdAtMs': (x['createdAt'] as Timestamp?)?.millisecondsSinceEpoch ?? 0,
  };
}

final _pendingProvider = FutureProvider.autoDispose<_Pending>((ref) async {
  final db = FirebaseFirestore.instance;
  final results = await Future.wait([
    db.collection('depositRequests').where('status', isEqualTo: 'pending').limit(100).get(),
    db.collection('withdrawalRequests').where('status', isEqualTo: 'pending').limit(100).get(),
  ]);
  List<_WalletRequest> parse(QuerySnapshot<Map<String, dynamic>> q) {
    final list = q.docs.map((d) => _WalletRequest.fromMap(_shape(d))).toList();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  return _Pending(parse(results[0]), parse(results[1]));
});

/// Approve / reject, written straight to Firestore (free plan, no Cloud
/// Functions). Each one is a transaction, so a request is never applied twice.
Future<void> _runAdminAction(String function, Map<String, dynamic> data) async {
  final db = FirebaseFirestore.instance;
  final admin = FirebaseAuth.instance.currentUser?.uid ?? '';
  final approve = data['action'] == 'approve';
  final note = (data['note'] ?? '').toString();

  if (function == 'reviewDeposit') {
    final ref = db.collection('depositRequests').doc(data['depositId'] as String);
    await db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (!snap.exists) throw Exception('Deposit request not found.');
      final d = snap.data()!;
      if (d['status'] != 'pending') throw Exception('Already reviewed.');
      if (!approve) {
        tx.update(ref, {'status': 'rejected', 'note': note, 'reviewedAt': FieldValue.serverTimestamp(), 'reviewedBy': admin});
        return;
      }
      final amount = (d['amount'] as num).toInt();
      final userRef = db.collection('users').doc(d['uid'] as String);
      tx.update(userRef, {'walletBalance': FieldValue.increment(amount)});
      tx.set(userRef.collection('transactions').doc(ref.id), {
        'type': 'deposit',
        'amount': amount,
        'status': 'completed',
        'description': 'UPI deposit (UTR ${d['utr']})',
        'createdAt': FieldValue.serverTimestamp(),
      });
      tx.update(ref, {'status': 'approved', 'reviewedAt': FieldValue.serverTimestamp(), 'reviewedBy': admin});
    });
  } else if (function == 'reviewWithdrawal') {
    final ref = db.collection('withdrawalRequests').doc(data['withdrawalId'] as String);
    await db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (!snap.exists) throw Exception('Withdrawal request not found.');
      final w = snap.data()!;
      if (w['status'] != 'pending') throw Exception('Already reviewed.');
      if (!approve) {
        tx.update(ref, {'status': 'rejected', 'note': note, 'reviewedAt': FieldValue.serverTimestamp(), 'reviewedBy': admin});
        return;
      }
      final amount = (w['amount'] as num).toInt();
      final userRef = db.collection('users').doc(w['uid'] as String);
      final user = await tx.get(userRef);
      final balance = (user.data()?['walletBalance'] as num?) ?? 0;
      if (balance < amount) throw Exception('The player no longer has enough balance (₹$balance).');
      tx.update(userRef, {'walletBalance': FieldValue.increment(-amount)});
      tx.set(userRef.collection('transactions').doc(ref.id), {
        'type': 'withdrawal',
        'amount': amount,
        'status': 'completed',
        'description': 'Withdrawal to ${w['destination']}',
        'createdAt': FieldValue.serverTimestamp(),
      });
      tx.update(ref, {
        'status': 'paid',
        'payoutRef': (data['payoutRef'] ?? '').toString(),
        'reviewedAt': FieldValue.serverTimestamp(),
        'reviewedBy': admin,
      });
    });
  } else {
    throw Exception('Unknown action.');
  }
}

/// Admin: confirm deposits that players paid by UPI, and mark withdrawals paid.
class AdminWalletRequestsScreen extends ConsumerWidget {
  const AdminWalletRequestsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(_pendingProvider);
    final deposits = pending.value?.deposits.length ?? 0;
    final withdrawals = pending.value?.withdrawals.length ?? 0;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: _kBg,
        appBar: AppBar(
          backgroundColor: _kBg,
          title: const Text('Wallet Requests'),
          actions: [
            IconButton(
              tooltip: 'Refresh',
              icon: const Icon(Icons.refresh),
              onPressed: () => ref.invalidate(_pendingProvider),
            ),
          ],
          bottom: TabBar(
            tabs: [
              Tab(text: deposits > 0 ? 'Deposits ($deposits)' : 'Deposits'),
              Tab(text: withdrawals > 0 ? 'Withdrawals ($withdrawals)' : 'Withdrawals'),
            ],
          ),
        ),
        body: pending.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(e.toString(), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)),
                  const SizedBox(height: 12),
                  TextButton(onPressed: () => ref.invalidate(_pendingProvider), child: const Text('Retry')),
                ],
              ),
            ),
          ),
          data: (p) => TabBarView(
            children: [
              _RequestList(items: p.deposits, isDeposit: true),
              _RequestList(items: p.withdrawals, isDeposit: false),
            ],
          ),
        ),
      ),
    );
  }
}

class _RequestList extends ConsumerWidget {
  final List<_WalletRequest> items;
  final bool isDeposit;
  const _RequestList({required this.items, required this.isDeposit});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (items.isEmpty) {
      return Center(
        child: Text(isDeposit ? 'No deposits waiting' : 'No withdrawals waiting',
            style: const TextStyle(color: _kTextSecondary)),
      );
    }
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(_pendingProvider),
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (_, i) => _RequestCard(item: items[i], isDeposit: isDeposit),
      ),
    );
  }
}

class _RequestCard extends ConsumerStatefulWidget {
  final _WalletRequest item;
  final bool isDeposit;
  const _RequestCard({required this.item, required this.isDeposit});

  @override
  ConsumerState<_RequestCard> createState() => _RequestCardState();
}

class _RequestCardState extends ConsumerState<_RequestCard> {
  bool _busy = false;

  String get _reference => widget.isDeposit ? (widget.item.utr ?? '') : (widget.item.destination ?? '');

  Future<String?> _ask({
    required String title,
    required String message,
    String? fieldLabel,
    String confirmLabel = 'Confirm',
    Color confirmColor = _kGreen,
  }) {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _kCard,
        title: Text(title, style: const TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(message, style: const TextStyle(color: Colors.white70)),
            if (fieldLabel != null) ...[
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                autofocus: true,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(labelText: fieldLabel, labelStyle: const TextStyle(color: _kTextSecondary)),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text(confirmLabel, style: TextStyle(color: confirmColor)),
          ),
        ],
      ),
    );
  }

  Future<void> _call(String function, Map<String, dynamic> data, String doneMessage) async {
    setState(() => _busy = true);
    try {
      await _runAdminAction(function, data);
      ref.invalidate(_pendingProvider);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(doneMessage)));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _approve() async {
    final i = widget.item;
    if (widget.isDeposit) {
      final ok = await _ask(
        title: 'Approve ₹${i.amount}?',
        message: 'Only approve if ₹${i.amount} with reference ${i.utr} is really in your UPI / bank account. '
            'This credits the player\'s wallet.',
        confirmLabel: 'Approve',
      );
      if (ok == null) return;
      await _call('reviewDeposit', {'depositId': i.id, 'action': 'approve'}, 'Deposit approved and credited.');
    } else {
      final ref = await _ask(
        title: 'Mark ₹${i.amount} as paid',
        message: 'Send ₹${i.amount} to ${i.destination} first, then enter the payout reference (UTR).',
        fieldLabel: 'Payout reference (UTR)',
        confirmLabel: 'Mark paid',
      );
      if (ref == null) return;
      await _call('reviewWithdrawal', {'withdrawalId': i.id, 'action': 'approve', 'payoutRef': ref}, 'Marked as paid.');
    }
  }

  Future<void> _reject() async {
    final i = widget.item;
    final reason = await _ask(
      title: 'Reject ₹${i.amount}?',
      message: widget.isDeposit
          ? 'The player is told this deposit was rejected. No money is credited.'
          : 'The held money goes back to the player\'s wallet.',
      fieldLabel: 'Reason',
      confirmLabel: 'Reject',
      confirmColor: _kRed,
    );
    if (reason == null) return;
    if (widget.isDeposit) {
      await _call('reviewDeposit', {'depositId': i.id, 'action': 'reject', 'note': reason}, 'Deposit rejected.');
    } else {
      await _call('reviewWithdrawal', {'withdrawalId': i.id, 'action': 'reject', 'note': reason},
          'Withdrawal rejected and refunded.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final i = widget.item;
    final d = i.createdAt;
    final when =
        '${d.day}/${d.month}/${d.year}  ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _kCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _kHairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('₹${i.amount}',
                  style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
              const Spacer(),
              Text(when, style: const TextStyle(color: _kTextSecondary, fontSize: 11)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: SelectableText(
                  '${widget.isDeposit ? 'UTR' : 'Pay to'}: $_reference',
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Copy',
                icon: const Icon(Icons.copy_rounded, color: Colors.white54, size: 18),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: _reference));
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Copied')));
                },
              ),
            ],
          ),
          Text('Player: ${i.uid}', style: const TextStyle(color: _kTextSecondary, fontSize: 11)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _busy ? null : _reject,
                  style: OutlinedButton.styleFrom(side: const BorderSide(color: _kRed)),
                  child: const Text('Reject', style: TextStyle(color: _kRed)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  onPressed: _busy ? null : _approve,
                  style: ElevatedButton.styleFrom(backgroundColor: _kGreen),
                  child: _busy
                      ? const SizedBox(
                      width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                      : Text(widget.isDeposit ? 'Approve' : 'Mark paid',
                      style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}