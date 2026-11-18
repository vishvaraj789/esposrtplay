import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../provider/wallet_provider.dart';
import '../repository/wallet_repository.dart';
import '../services/google_pay_service.dart';

const _kCard = Color(0xFF171821);
const _kHairline = Color(0xFF2A2C38);
const _kTextSecondary = Color(0xFF9CA0AF);
const _kGold = Color(0xFFFFC24B);

// Quick amounts. The real limits come from the server (getDepositInfo), and
// the server checks them again, so changing them here cannot raise the maximum.
const _kQuickAmounts = [100, 200, 500, 1000];
const _kDefaultMin = 10;
const _kDefaultMax = 50000;

/// Add money, by manual UPI:
///   1. choose an amount,
///   2. tap "Pay with Google Pay" to open the app with the payment filled in
///      (or copy our UPI ID and pay from any UPI app),
///   3. enter the 12-digit UTR and submit.
///
/// The request waits as "pending" until an admin confirms the money arrived
/// (see requestDeposit and reviewDeposit in functions/index.js). Nothing on
/// this screen ever changes the balance.
Future<void> showAddMoneySheet(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: _kCard,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => const _AddMoneySheet(),
  );
}

class _AddMoneySheet extends ConsumerStatefulWidget {
  const _AddMoneySheet();

  @override
  ConsumerState<_AddMoneySheet> createState() => _AddMoneySheetState();
}

class _AddMoneySheetState extends ConsumerState<_AddMoneySheet> {
  final _amount = TextEditingController();
  final _utr = TextEditingController();
  String? _error;
  String? _notice;
  bool _opening = false;

  @override
  void dispose() {
    _amount.dispose();
    _utr.dispose();
    super.dispose();
  }

  int? get _typedAmount => int.tryParse(_amount.text.trim());

  /// The amount if it is within the server's limits, otherwise null (and the
  /// reason is shown to the player).
  int? _validAmount(DepositInfo? info) {
    final min = info?.minAmount ?? _kDefaultMin;
    final max = info?.maxAmount ?? _kDefaultMax;
    final amount = _typedAmount;
    if (amount == null || amount < min || amount > max) {
      setState(() => _error = 'Enter an amount between ₹$min and ₹$max.');
      return null;
    }
    setState(() => _error = null);
    return amount;
  }

  void _copyUpiId(String upiId) {
    Clipboard.setData(ClipboardData(text: upiId));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('UPI ID copied')));
  }

  /// Optional shortcut: opens a UPI app with the payment filled in. Opening an
  /// app proves nothing, so this never touches the balance.
  Future<void> _openUpiApp(DepositInfo info) async {
    final amount = _validAmount(info);
    if (amount == null || _opening) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _opening = true;
      _notice = null;
    });

    final result = await GooglePayService.payWithGooglePay(
      upiId: info.upiId,
      amountRupees: amount,
      minAmount: info.minAmount,
      maxAmount: info.maxAmount,
    );
    if (!mounted) return;

    setState(() {
      _opening = false;
      if (result.appOpened) {
        final looksFailed = result.appResponse?.looksFailed ?? false;
        _error = null;
        _notice = looksFailed
            ? 'The payment doesn’t look completed. If money was debited, enter the UTR below.'
            : 'After paying, enter the 12-digit UTR below and submit it.';
      } else {
        _error = '${result.message ?? 'Could not open a UPI app.'} '
            'You can still copy the UPI ID above and pay from any UPI app.';
      }
    });
  }

  Future<void> _submit(DepositInfo info) async {
    final amount = _validAmount(info);
    if (amount == null) return;
    final utr = _utr.text.trim();
    if (!RegExp(r'^\d{12}$').hasMatch(utr)) {
      setState(() => _error = 'Enter the 12-digit UPI reference number (UTR) from your payment.');
      return;
    }
    FocusScope.of(context).unfocus();
    final ok = await ref.read(depositControllerProvider.notifier).submit(amount: amount, utr: utr);
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Deposit submitted. Your balance updates once we confirm the payment.'),
      ));
    } else {
      final e = ref.read(depositControllerProvider).error;
      setState(() => _error = e?.toString().replaceFirst('Exception: ', '') ?? 'Could not submit the deposit.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final info = ref.watch(depositInfoProvider);
    final submitting = ref.watch(depositControllerProvider).isLoading;
    final data = info.value;
    final min = data?.minAmount ?? _kDefaultMin;
    final max = data?.maxAmount ?? _kDefaultMax;
    final typed = _typedAmount;
    final amountOk = typed != null && typed >= min && typed <= max;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Add Money',
                style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),

            // ---- Step 1: amount ----
            _stepLabel('1', 'How much do you want to add?'),
            const SizedBox(height: 8),
            TextField(
              controller: _amount,
              enabled: !submitting,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
              onChanged: (_) => setState(() => _error = null),
              style: const TextStyle(color: Colors.white),
              decoration: _decoration('Amount (₹)', 'Between ₹$min and ₹$max'),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final a in _kQuickAmounts)
                  ActionChip(
                    label: Text('₹$a', style: const TextStyle(color: Colors.white)),
                    backgroundColor: Colors.transparent,
                    side: const BorderSide(color: _kHairline),
                    onPressed: submitting
                        ? null
                        : () => setState(() {
                      _amount.text = '$a';
                      _error = null;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 18),

            // ---- Step 2: pay the UPI ID ----
            _stepLabel('2', 'Pay with Google Pay'),
            const SizedBox(height: 8),
            info.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator(color: Colors.white)),
              ),
              error: (e, _) => _LoadError(
                message: e.toString().replaceFirst('Exception: ', ''),
                onRetry: () => ref.invalidate(depositInfoProvider),
              ),
              data: (d) => _PayCard(
                info: d,
                amount: amountOk ? typed : null,
                opening: _opening,
                onCopy: () => _copyUpiId(d.upiId),
                onOpenApp: () => _openUpiApp(d),
              ),
            ),
            const SizedBox(height: 18),

            // ---- Step 3: UTR ----
            _stepLabel('3', 'Enter the UTR and submit'),
            const SizedBox(height: 8),
            TextField(
              controller: _utr,
              enabled: !submitting,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(12)],
              onChanged: (_) => setState(() => _error = null),
              style: const TextStyle(color: Colors.white),
              decoration: _decoration('UPI reference number (UTR)',
                  '12 digits, shown in your UPI app after paying (UPI transaction ID).'),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 50,
              width: double.infinity,
              child: ElevatedButton(
                onPressed: (submitting || data == null) ? null : () => _submit(data),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _kGold,
                  disabledBackgroundColor: _kHairline,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: submitting
                    ? const SizedBox(
                    width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                    : const Text("I've paid, submit for approval",
                    style: TextStyle(color: Colors.black, fontWeight: FontWeight.w700)),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: const TextStyle(color: Colors.redAccent, fontSize: 12.5)),
            ],
            if (_notice != null) ...[
              const SizedBox(height: 10),
              Text(_notice!, style: const TextStyle(color: _kGold, fontSize: 12.5)),
            ],
            const SizedBox(height: 10),
            const Text(
              'Deposits are credited after an admin confirms the payment. Only submit a payment you '
                  'actually made: wrong or repeated references are rejected.',
              style: TextStyle(color: _kTextSecondary, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stepLabel(String n, String text) => Row(
    children: [
      CircleAvatar(
        radius: 10,
        backgroundColor: _kGold,
        child: Text(n, style: const TextStyle(color: Colors.black, fontSize: 11, fontWeight: FontWeight.w800)),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Text(text, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
      ),
    ],
  );
}

/// The Google Pay button (opens the app with the payment filled in), with the
/// UPI ID and a copy button underneath for paying by hand.
class _PayCard extends StatelessWidget {
  final DepositInfo info;
  final int? amount;
  final bool opening;
  final VoidCallback onCopy;
  final VoidCallback onOpenApp;

  const _PayCard({
    required this.info,
    required this.amount,
    required this.opening,
    required this.onCopy,
    required this.onOpenApp,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 52,
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: opening ? null : onOpenApp,
            icon: opening
                ? const SizedBox(
                width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.lock_outline, size: 18, color: Colors.white),
            label: Text(
              opening ? 'Opening Google Pay…' : (amount == null ? 'Pay with Google Pay' : 'Pay ₹$amount with Google Pay'),
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1A73E8),
              disabledBackgroundColor: const Color(0xFF1A73E8).withValues(alpha: 0.5),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Opens the Google Pay app with the amount filled in. Opening the app does not add money: '
              'your wallet is credited only after we confirm your payment.',
          style: TextStyle(color: _kTextSecondary, fontSize: 11),
        ),
        const SizedBox(height: 14),
        const Text("Can't open Google Pay? Pay this UPI ID from any UPI app:",
            style: TextStyle(color: _kTextSecondary, fontSize: 12)),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
          decoration: BoxDecoration(
            border: Border.all(color: _kHairline),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(info.payeeName, style: const TextStyle(color: _kTextSecondary, fontSize: 11)),
                    const SizedBox(height: 2),
                    SelectableText(info.upiId,
                        style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Copy UPI ID',
                icon: const Icon(Icons.copy_rounded, color: Colors.white70, size: 20),
                onPressed: onCopy,
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Some UPI apps refuse prefilled payments to personal UPI IDs. If that happens, copy the '
              'UPI ID and pay from inside your UPI app instead.',
          style: TextStyle(color: _kTextSecondary, fontSize: 11),
        ),
      ],
    );
  }
}

class _LoadError extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _LoadError({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(message, style: const TextStyle(color: Colors.redAccent, fontSize: 12.5)),
        const SizedBox(height: 6),
        TextButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh, size: 16, color: Colors.white70),
          label: const Text('Try again', style: TextStyle(color: Colors.white70)),
        ),
      ],
    );
  }
}

InputDecoration _decoration(String label, String helper) => InputDecoration(
  labelText: label,
  helperText: helper,
  helperMaxLines: 2,
  labelStyle: const TextStyle(color: _kTextSecondary),
  helperStyle: const TextStyle(color: _kTextSecondary, fontSize: 11),
  enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: _kHairline)),
  focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Colors.white54)),
);