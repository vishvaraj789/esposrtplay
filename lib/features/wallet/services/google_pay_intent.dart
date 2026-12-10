import 'dart:io';

import 'package:android_intent_plus/android_intent.dart';
import 'package:url_launcher/url_launcher.dart';

import 'google_pay_service.dart';

/// Opens Google Pay India with a prefilled UPI payment.
///
/// Android: an intent pinned to Google Pay's package.
/// iOS: Google Pay's `tez://` scheme.
///
/// Opening the app proves nothing about payment and never changes the wallet.
class GooglePayIntent {
  GooglePayIntent._();

  static const String _androidPackage = 'com.google.android.apps.nbu.paisa.user';

  /// Returns null when Google Pay was opened, otherwise a message for the player.
  static Future<String?> open({required String upiId, required int amountRupees}) async {
    // Same query the rest of the app uses: pa, pn, tr, tn, am, cu (spaces as %20).
    final upi = GooglePayService.buildUpiUri(
      upiId: upiId,
      amountRupees: amountRupees,
      transactionRef: GooglePayService.generateTransactionRef(),
    );

    try {
      if (Platform.isAndroid) {
        await AndroidIntent(
          action: 'android.intent.action.VIEW',
          data: upi,
          package: _androidPackage,
        ).launch();
        return null;
      }
      if (Platform.isIOS) {
        final query = upi.substring(upi.indexOf('?') + 1);
        final uri = Uri.parse('tez://upi/pay?$query');
        if (await canLaunchUrl(uri)) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
          return null;
        }
        return 'Google Pay is not installed on this device.';
      }
      return 'Google Pay is only available on Android and iOS.';
    } catch (_) {
      return 'Failed to open Google Pay. Make sure it is installed.';
    }
  }
}