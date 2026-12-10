import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../auth/provider/auth_provider.dart';
import '../provider/wallet_provider.dart';
import '../repository/wallet_repository.dart';
import '../services/google_pay_service.dart';

const _kCard = Color(0xFF171821);
const _kHairline = Color(0xFF2A2C38);
const _kTextSecondary = Color(0xFF9CA0AF);

// The real limits come from the server (getDepositInfo); these are only the
// fallback while it loads.
const _kDefaultMin = 10;
const _kDefaultMax = 5000; // keep low: many banks cap a single UPI payment

/// Add money: the player enters an amount and taps Pay, which opens the Google
/// Pay app with the payment filled in. Opening the app never changes the
/// wallet balance.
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
  String? _error;
  bool _opening = false;
  bool _paymentStarted = false; // Google Pay opened (or UPI ID copied): ask for the UTR
  bool _submitting = false;
  bool _showQr = false; // QR code panel expanded
  final _utr = TextEditingController();

  @override
  void dispose() {
    _amount.dispose();
    _utr.dispose();
    super.dispose();
  }

  int? get _typedAmount => int.tryParse(_amount.text.trim());

  Future<void> _pay(DepositInfo info) async {
    if (_opening) return;
    final amount = _typedAmount;
    if (amount == null || amount < info.minAmount || amount > info.maxAmount) {
      setState(() => _error = 'Enter an amount between ₹${info.minAmount} and ₹${info.maxAmount}.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _opening = true;
      _error = null;
    });

    // Opens the Google Pay app (native intent pinned to Google Pay). If Google
    // Pay can't open, the player gets the list of UPI apps instead.
    final result = await GooglePayService.payWithGooglePay(
      upiId: info.upiId,
      amountRupees: amount,
      minAmount: info.minAmount,
      maxAmount: info.maxAmount,
    );
    if (!mounted) return;

    setState(() {
      _opening = false;
      _error = result.appOpened ? null : (result.message ?? 'Could not open Google Pay.');
      if (result.appOpened) _paymentStarted = true;
    });
  }

  /// After paying: send the amount and UTR to the admin for approval.
  Future<void> _submitUtr(DepositInfo? info) async {
    if (_submitting) return;
    final uid = ref.read(authStateProvider).value?.uid;
    final amount = _typedAmount;
    final utr = _utr.text.trim();
    final min = info?.minAmount ?? _kDefaultMin;
    final max = info?.maxAmount ?? _kDefaultMax;
    if (uid == null) {
      setState(() => _error = 'Please sign in again.');
      return;
    }
    if (amount == null || amount < min || amount > max) {
      setState(() => _error = 'Enter the amount you paid (₹$min to ₹$max) above.');
      return;
    }
    if (!RegExp(r'^[0-9]{12}$').hasMatch(utr)) {
      setState(() => _error = 'The UTR is the 12-digit number shown in Google Pay after paying.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await ref.read(walletRepositoryProvider).submitDepositRequest(uid: uid, amountRupees: amount, utr: utr);
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Submitted. Your wallet is credited after the payment is checked.'),
      ));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  /// UPI deep link with the amount filled in, so the UPI app opens the
  /// payment with the amount already set (no typing).
  String _upiUri(DepositInfo info, int amount) {
    final q = {
      'pa': info.upiId,
      'pn': info.payeeName,
      'am': amount.toString(),
      'cu': 'INR',
      'tn': 'EsportPlay wallet',
    };
    return 'upi://pay?${q.entries.map((e) => '${e.key}=${Uri.encodeComponent(e.value)}').join('&')}';
  }

  /// QR for the typed amount; falls back to the static QR image when the
  /// amount is not valid yet.
  Widget _qrWidget(DepositInfo? info, int? amount, bool amountOk, {double size = 240}) {
    if (info != null && amountOk && amount != null) {
      return Container(
        color: Colors.white,
        padding: const EdgeInsets.all(12),
        child: QrImageView(
          data: _upiUri(info, amount),
          version: QrVersions.auto,
          size: size,
          backgroundColor: Colors.white,
        ),
      );
    }
    return Image.asset(
      'assets/images/payment_qr.png',
      width: size,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => const Padding(
        padding: EdgeInsets.all(12),
        child: Text('QR code unavailable.', style: TextStyle(color: Colors.redAccent, fontSize: 12.5)),
      ),
    );
  }

  void _openQrFullScreen(BuildContext context, DepositInfo? info, int? amount, bool amountOk) {
    showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.white,
        insetPadding: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: _qrWidget(info, amount, amountOk, size: 300),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final info = ref.watch(depositInfoProvider);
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
            const Text('How much do you want to add?',
                style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 14),
            TextField(
              controller: _amount,
              enabled: !_opening,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
              onChanged: (_) => setState(() => _error = null),
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                labelText: 'Amount (₹)',
                helperText: 'Between ₹$min and ₹$max',
                labelStyle: const TextStyle(color: _kTextSecondary),
                helperStyle: const TextStyle(color: _kTextSecondary, fontSize: 11),
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: _kHairline)),
                focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Colors.white54)),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: [for (final v in const [100, 500, 1000, 2000]) if (v >= min && v <= max)
                ActionChip(
                  label: Text('₹$v'),
                  onPressed: _opening ? null : () => setState(() {
                    _amount.text = '$v';
                    _error = null;
                  }),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Payment failed with a "bank limit" message? Your bank caps UPI payments. '
                  'Nothing was charged - retry with a smaller amount, or pay in two parts.',
              style: TextStyle(color: _kTextSecondary, fontSize: 11.5),
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 52,
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: (_opening || data == null) ? null : () => _pay(data),
                icon: (_opening || info.isLoading)
                    ? const SizedBox(
                    width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.lock_outline, size: 18, color: Colors.white),
                label: Text(
                  _opening ? 'Opening Google Pay…' : (amountOk ? 'Pay ₹$typed with Google Pay' : 'Pay with Google Pay'),
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1A73E8),
                  disabledBackgroundColor: const Color(0xFF1A73E8).withValues(alpha: 0.5),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
            // Fallback when Google Pay blocks a payment started from the app:
            // copy the UPI ID and pay it by hand inside Google Pay.
            if (data != null)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () async {
                    final messenger = ScaffoldMessenger.of(context); // taken before the await
                    await Clipboard.setData(ClipboardData(text: data.upiId));
                    if (!mounted) return;
                    setState(() => _paymentStarted = true);
                    messenger.showSnackBar(const SnackBar(
                      content: Text('UPI ID copied. Open Google Pay, choose Pay by UPI ID and paste it.'),
                    ));
                  },
                  icon: const Icon(Icons.copy_rounded, size: 15, color: _kTextSecondary),
                  label: Text('Payment blocked? Copy UPI ID (${data.upiId})',
                      style: const TextStyle(color: _kTextSecondary, fontSize: 12.5)),
                ),
              ),
            // Pay by scanning the QR with any UPI app (another phone, or save a
            // screenshot and scan it from the gallery).
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => setState(() {
                  _showQr = !_showQr;
                  if (_showQr) _paymentStarted = true; // show the UTR box too
                }),
                icon: Icon(_showQr ? Icons.keyboard_arrow_up_rounded : Icons.qr_code_2_rounded,
                    size: 17, color: _kTextSecondary),
                label: Text(_showQr ? 'Hide QR code' : 'Pay using QR code',
                    style: const TextStyle(color: _kTextSecondary, fontSize: 12.5)),
              ),
            ),
            if (_showQr) ...[
              Center(
                child: GestureDetector(
                  onTap: () => _openQrFullScreen(context, data, typed, amountOk),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: _qrWidget(data, typed, amountOk),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Center(
                child: Text(
                  amountOk
                      ? 'Amount ₹$typed is filled in automatically. Scan with any UPI app, pay, then submit the UTR below.'
                      : 'Enter an amount above and the QR will fill it in automatically.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: _kTextSecondary, fontSize: 11.5),
                ),
              ),
              const SizedBox(height: 6),
            ],
            // After paying: the UTR box (hidden until Google Pay has been opened).
            if (!_paymentStarted)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => setState(() => _paymentStarted = true),
                  child: const Text('Already paid? Enter your UTR',
                      style: TextStyle(color: _kTextSecondary, fontSize: 12.5)),
                ),
              ),
            if (_paymentStarted) ...[
              const SizedBox(height: 10),
              const Text('After paying, enter the 12-digit UTR shown in Google Pay:',
                  style: TextStyle(color: _kTextSecondary, fontSize: 12.5)),
              const SizedBox(height: 8),
              TextField(
                controller: _utr,
                enabled: !_submitting,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(12)],
                onChanged: (_) => setState(() => _error = null),
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  labelText: 'UTR / reference number',
                  labelStyle: const TextStyle(color: _kTextSecondary),
                  enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: _kHairline)),
                  focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Colors.white54)),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 48,
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _submitting ? null : () => _submitUtr(data),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: _submitting
                      ? const SizedBox(
                      width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                      : const Text("I've paid, submit for approval",
                      style: TextStyle(color: Colors.black, fontWeight: FontWeight.w700)),
                ),
              ),
            ],
            if (info.hasError) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    // The real reason (not deployed, not signed in, bad config...).
                    child: Text(
                      info.error.toString().replaceFirst('Exception: ', ''),
                      style: const TextStyle(color: Colors.redAccent, fontSize: 12.5),
                    ),
                  ),
                  TextButton(
                    onPressed: () => ref.invalidate(depositInfoProvider),
                    child: const Text('Try again', style: TextStyle(color: Colors.white70)),
                  ),
                ],
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: const TextStyle(color: Colors.redAccent, fontSize: 12.5)),
            ],
          ],
        ),
      ),
    );
  }
}