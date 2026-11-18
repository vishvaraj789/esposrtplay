import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// How an attempt to open Google Pay ended. This is about OPENING THE APP only.
enum GooglePayStatus {
  /// Google Pay opened with the payment prefilled. The player has gone to pay;
  /// whether they paid is unknown until the server verifies it.
  opened,

  /// Google Pay was unavailable, so Android's generic UPI chooser was opened.
  openedFallback,

  /// The amount or the receiving UPI ID was invalid. Nothing was opened.
  invalidRequest,

  /// No Google Pay (and no usable UPI app) on this device, or not Android.
  unavailable,

  /// Something unexpected went wrong while opening the app.
  failed,
}

/// What the payment app said when it returned to EsportPlay.
///
/// UNTRUSTED. Any app on the phone can send this, and it can be forged or
/// simply missing (Google Pay often returns nothing useful). Use it for
/// wording only. NEVER credit a wallet, or mark a deposit paid, because of it.
class UpiAppResponse {
  /// Lower-cased "Status" the app reported: success, failure, submitted, ...
  final String? reportedStatus;

  /// True when the player backed out of the payment app without paying.
  final bool cancelled;

  const UpiAppResponse({this.reportedStatus, this.cancelled = false});

  bool get looksFailed => cancelled || reportedStatus == 'failure' || reportedStatus == 'failed';
}

class GooglePayLaunchResult {
  final GooglePayStatus status;

  /// A short message that is safe to show to the player (null when none needed).
  final String? message;

  /// The `tr` value sent to the app. Keep it for support and reconciliation.
  final String? transactionRef;

  /// Set only when the payment app came back. Untrusted, see [UpiAppResponse].
  final UpiAppResponse? appResponse;

  const GooglePayLaunchResult({
    required this.status,
    this.message,
    this.transactionRef,
    this.appResponse,
  });

  /// A payment app (Google Pay or the fallback chooser) was opened.
  bool get appOpened => status == GooglePayStatus.opened || status == GooglePayStatus.openedFallback;
}

/// Opens the Google Pay India app with a prefilled UPI payment request.
///
/// ## What this does NOT do
/// It never changes a wallet balance, and "the app opened" or "the app said
/// SUCCESS" is NOT proof of payment. Credit the wallet only from a server-side
/// verification (Cloud Functions), see the setup notes. Today that is
/// `requestDeposit` (player submits the UTR) followed by an admin check in
/// `reviewDeposit`; later, a payment-gateway webhook.
///
/// ## Configuration
/// The receiving UPI ID is never hardcoded. It comes from the server
/// (`getDepositInfo`, which reads Firestore `config/payment`).
class GooglePayService {
  GooglePayService._();

  static const MethodChannel _channel = MethodChannel('com.esportplay/upi');

  /// Google Pay India's Android package (the native side pins the intent to it).
  static const String googlePayPackage = 'com.google.android.apps.nbu.paisa.user';

  static const String merchantName = 'EsportPlay';
  static const String transactionNote = 'EsportPlay wallet top-up';

  /// Same shape the server accepts (see UPI_RE in functions/index.js).
  static final RegExp _upiIdPattern = RegExp(r'^[a-zA-Z0-9._-]{2,256}@[a-zA-Z][a-zA-Z0-9]{1,63}$');

  /// A unique reference for one payment attempt, e.g. `EPLX3K9Q2M7HT4RB`.
  ///
  /// Uppercase letters and digits only, 19 characters (UPI allows up to 35):
  /// the time in base 36 plus 8 secure-random characters. It holds no personal
  /// data. Uniqueness is enforced where it is stored, not here.
  static String generateTransactionRef() {
    const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final random = Random.secure();
    final time = DateTime.now().millisecondsSinceEpoch.toRadixString(36).toUpperCase();
    final suffix = List.generate(8, (_) => alphabet[random.nextInt(alphabet.length)]).join();
    return 'EP$time$suffix';
  }

  /// Builds the `upi://pay` link. Spaces become %20 (not '+'), which UPI apps
  /// read correctly; '@' stays readable in the payee address.
  @visibleForTesting
  static String buildUpiUri({
    required String upiId,
    required int amountRupees,
    required String transactionRef,
  }) {
    final params = <String, String>{
      'pa': upiId,
      'pn': merchantName,
      'tr': transactionRef,
      'tn': transactionNote,
      'am': amountRupees.toStringAsFixed(2),
      'cu': 'INR',
    };
    final query = params.entries.map((e) {
      var value = Uri.encodeComponent(e.value);
      if (e.key == 'pa') value = value.replaceAll('%40', '@');
      return '${e.key}=$value';
    }).join('&');
    return 'upi://pay?$query';
  }

  /// True when Google Pay India is installed and enabled. Android only.
  static Future<bool> isGooglePayInstalled() async {
    if (!_isAndroid) return false;
    try {
      return (await _channel.invokeMethod<bool>('isGooglePayInstalled')) ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Validates the request, then opens Google Pay with the details prefilled.
  ///
  /// [upiId] is the receiving UPI ID from the server. [minAmount] and
  /// [maxAmount] should come from the server too (`getDepositInfo`); the
  /// server enforces them again, so this check is for the player's benefit.
  ///
  /// When Google Pay is missing or cannot be opened and [fallbackToChooser] is
  /// true, Android's UPI chooser opens instead (status `openedFallback`).
  static Future<GooglePayLaunchResult> payWithGooglePay({
    required String upiId,
    required int amountRupees,
    int minAmount = 10,
    int maxAmount = 50000,
    bool fallbackToChooser = true,
  }) async {
    if (amountRupees < minAmount || amountRupees > maxAmount) {
      return GooglePayLaunchResult(
        status: GooglePayStatus.invalidRequest,
        message: 'Enter a whole amount between ₹$minAmount and ₹$maxAmount.',
      );
    }
    final cleanUpiId = upiId.trim();
    if (!_upiIdPattern.hasMatch(cleanUpiId)) {
      return const GooglePayLaunchResult(
        status: GooglePayStatus.invalidRequest,
        message: 'Adding money is not available right now. Please try again later.',
      );
    }
    if (!_isAndroid) {
      return const GooglePayLaunchResult(
        status: GooglePayStatus.unavailable,
        message: 'Google Pay payments are only available on Android.',
      );
    }

    final ref = generateTransactionRef();
    final uri = buildUpiUri(upiId: cleanUpiId, amountRupees: amountRupees, transactionRef: ref);

    try {
      final first = await _invoke('launchGooglePay', uri);
      final status = first['status'] as String?;

      if (status == 'RETURNED') {
        return GooglePayLaunchResult(
          status: GooglePayStatus.opened,
          transactionRef: ref,
          appResponse: _parseResponse(first),
        );
      }

      // NOT_INSTALLED or CANNOT_OPEN.
      if (!fallbackToChooser) {
        return GooglePayLaunchResult(
          status: GooglePayStatus.unavailable,
          transactionRef: ref,
          message: status == 'NOT_INSTALLED'
              ? 'Google Pay isn’t installed on this device.'
              : 'Google Pay couldn’t be opened.',
        );
      }

      final second = await _invoke('launchUpiChooser', uri);
      if (second['status'] == 'RETURNED') {
        return GooglePayLaunchResult(
          status: GooglePayStatus.openedFallback,
          transactionRef: ref,
          message: status == 'NOT_INSTALLED'
              ? 'Google Pay isn’t installed, so you chose another UPI app.'
              : 'Google Pay couldn’t be opened, so you chose another UPI app.',
          appResponse: _parseResponse(second),
        );
      }
      return GooglePayLaunchResult(
        status: GooglePayStatus.unavailable,
        transactionRef: ref,
        message: 'No UPI app was found on this device. Install Google Pay or another UPI app, '
            'or use “Pay manually” below.',
      );
    } on PlatformException catch (e) {
      return GooglePayLaunchResult(
        status: GooglePayStatus.failed,
        transactionRef: ref,
        message: e.code == 'BUSY'
            ? 'A payment app is already open.'
            : 'Could not open the payment app. Please try again.',
      );
    } on MissingPluginException {
      return GooglePayLaunchResult(
        status: GooglePayStatus.failed,
        transactionRef: ref,
        message: 'Payments are not available in this build of the app.',
      );
    }
  }

  static bool get _isAndroid => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<Map<String, dynamic>> _invoke(String method, String uri) async {
    final raw = await _channel.invokeMapMethod<String, dynamic>(method, {'uri': uri});
    return raw ?? const {'status': 'CANNOT_OPEN'};
  }

  /// Reads "txnId=..&responseCode=00&Status=SUCCESS&txnRef=.." (or the Status
  /// extra) into an [UpiAppResponse]. Untrusted, see that class.
  static UpiAppResponse _parseResponse(Map<String, dynamic> map) {
    String? reported = (map['statusExtra'] as String?)?.trim();
    final response = map['response'] as String?;
    if (response != null && response.isNotEmpty) {
      for (final part in response.split('&')) {
        final eq = part.indexOf('=');
        if (eq > 0 && part.substring(0, eq).trim().toLowerCase() == 'status') {
          reported = part.substring(eq + 1).trim();
        }
      }
    }
    final resultCode = map['resultCode'];
    return UpiAppResponse(
      reportedStatus: (reported == null || reported.isEmpty) ? null : reported.toLowerCase(),
      cancelled: resultCode is int && resultCode == 0 && (reported == null || reported.isEmpty),
    );
  }
}