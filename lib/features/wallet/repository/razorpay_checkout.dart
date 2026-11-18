import 'dart:async';

import 'package:razorpay_flutter/razorpay_flutter.dart';

class CheckoutResult {
  final bool success;
  final String? message;

  /// Set on success. Razorpay's proof of payment, to be verified by the server.
  final String? orderId;
  final String? paymentId;
  final String? signature;

  const CheckoutResult.success({this.orderId, this.paymentId, this.signature})
      : success = true,
        message = null;
  const CheckoutResult.failure(this.message)
      : success = false,
        orderId = null,
        paymentId = null,
        signature = null;
}

/// Opens the Google Pay app (via Razorpay's UPI intent) for an order the server created.
///
/// A "success" here only means the sheet reported success. It does NOT credit
/// the wallet: the server verifies the returned order/payment/signature (and
/// Razorpay's webhook is the backstop) before the balance changes.
class RazorpayCheckout {
  Future<CheckoutResult> pay({
    required String keyId,
    required String orderId,
    required int amountPaise,
    String? userEmail,
    String? userPhone,
  }) {
    final completer = Completer<CheckoutResult>();
    final razorpay = Razorpay();

    void finish(CheckoutResult result) {
      if (completer.isCompleted) return;
      razorpay.clear();
      completer.complete(result);
    }

    razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, (PaymentSuccessResponse r) {
      finish(CheckoutResult.success(
        orderId: r.orderId,
        paymentId: r.paymentId,
        signature: r.signature,
      ));
    });
    razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, (PaymentFailureResponse r) {
      finish(CheckoutResult.failure(r.message ?? 'Payment was cancelled or failed.'));
    });
    razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, (ExternalWalletResponse _) {
      finish(const CheckoutResult.failure('External wallets are not supported.'));
    });

    try {
      razorpay.open({
        'key': keyId,
        'order_id': orderId,
        'amount': amountPaise,
        'currency': 'INR',
        'name': 'EsportPlay',
        'description': 'Add money to wallet',
        'prefill': {
          if (userEmail != null) 'email': userEmail,
          if (userPhone != null) 'contact': userPhone,
          'method': 'upi',
        },
        'theme': {'color': '#FF3D5A'},
        // Google Pay only: the one block below opens the Google Pay app
        // (UPI intent). Cards, netbanking, wallets and other UPI apps are
        // hidden. Razorpay stays behind the scenes so the server can verify
        // the payment before the wallet is credited.
        'config': {
          'display': {
            'blocks': {
              'gpay': {
                'name': 'Pay with Google Pay',
                'instruments': [
                  {'method': 'upi', 'apps': ['google_pay']},
                ],
              },
            },
            'sequence': ['block.gpay'],
            'preferences': {'show_default_blocks': false},
          },
        },
      });
    } catch (e) {
      finish(CheckoutResult.failure('Could not open the payment sheet.'));
    }

    return completer.future;
  }
}