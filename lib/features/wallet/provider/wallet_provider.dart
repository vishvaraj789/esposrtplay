import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/money.dart';
import '../repository/razorpay_checkout.dart';
import '../repository/wallet_repository.dart';

final walletRepositoryProvider = Provider<WalletRepository>((ref) {
  return WalletRepository();
});

final walletBalanceProvider = StreamProvider.family<num, String>((ref, uid) {
  return ref.watch(walletRepositoryProvider).watchBalance(uid);
});

/// The same balance as [walletBalanceProvider], as whole paise.
final walletMoneyProvider = Provider.family<AsyncValue<Money>, String>((ref, uid) {
  return ref.watch(walletBalanceProvider(uid)).whenData(Money.fromRupees);
});

/// Pending withdrawals and manual deposits (money held or awaiting approval).
final walletPendingProvider = StreamProvider.family<List<WalletTransaction>, String>((ref, uid) {
  return ref.watch(walletRepositoryProvider).watchPendingTransactions(uid);
});

final walletTransactionsProvider = StreamProvider.family<List<WalletTransaction>, String>((ref, uid) {
  return ref.watch(walletRepositoryProvider).watchTransactions(uid);
});

// --- Deposit (manual UPI) ---

/// Where to send the money. Loaded when the Add Money sheet opens.
final depositInfoProvider = FutureProvider.autoDispose<DepositInfo>((ref) {
  return ref.watch(walletRepositoryProvider).getDepositInfo();
});

/// Submits a deposit the player has already paid by UPI. Nothing is credited
/// instantly: an admin checks the payment first, and the transaction shows as
/// pending until then.
/// How an online payment ended, from the player's point of view.
enum DepositOutcome {
  /// Verified by the server; the wallet is credited.
  credited,

  /// Paid, but the server has not confirmed it yet (bank still settling, or the
  /// verify call failed). Razorpay's webhook credits it; nothing is lost.
  processing,

  /// Cancelled or failed. Nothing was charged. See the controller's error.
  failed,
}

class DepositController extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() => const AsyncData(null);

  /// Add money online: create the order on the server, open Google Pay / UPI,
  /// then have the server verify the payment and credit the wallet once.
  Future<DepositOutcome> payOnline({required num amount}) async {
    if (amount <= 0 || amount != amount.truncate()) {
      state = AsyncError(Exception('Enter a whole rupee amount.'), StackTrace.current);
      return DepositOutcome.failed;
    }
    state = const AsyncLoading();
    try {
      final repo = ref.read(walletRepositoryProvider);
      final order = await repo.createDepositOrder(amount.toInt());
      final user = FirebaseAuth.instance.currentUser;
      final result = await RazorpayCheckout().pay(
        keyId: order.keyId,
        orderId: order.orderId,
        amountPaise: order.amountPaise,
        userEmail: user?.email,
        userPhone: user?.phoneNumber,
      );
      if (!result.success) throw Exception(result.message ?? 'Payment was not completed.');

      // The sheet said "paid". The money has left the player, so from here on
      // never report a failure: at worst it is still processing.
      state = const AsyncData(null);
      final orderId = result.orderId, paymentId = result.paymentId, signature = result.signature;
      if (orderId == null || paymentId == null || signature == null) return DepositOutcome.processing;
      try {
        final status = await repo.verifyDeposit(orderId: orderId, paymentId: paymentId, signature: signature);
        return status == DepositStatus.credited ? DepositOutcome.credited : DepositOutcome.processing;
      } catch (_) {
        return DepositOutcome.processing;
      }
    } catch (e, st) {
      state = AsyncError(e, st);
      return DepositOutcome.failed;
    }
  }

  Future<bool> submit({required num amount, required String utr}) async {
    if (amount <= 0 || amount != amount.truncate()) {
      state = AsyncError(Exception('Enter a whole rupee amount.'), StackTrace.current);
      return false;
    }
    state = const AsyncLoading();
    try {
      await ref.read(walletRepositoryProvider).requestDeposit(amountRupees: amount.toInt(), utr: utr);
      state = const AsyncData(null);
      return true;
    } catch (e, st) {
      state = AsyncError(e, st);
      return false;
    }
  }
}

final depositControllerProvider =
NotifierProvider<DepositController, AsyncValue<void>>(DepositController.new);

// --- Withdraw action ---

/// Submits a withdrawal request. Nothing is paid out instantly: an admin
/// reviews it, and a rejected request is refunded by the server.
class WithdrawController extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() => const AsyncData(null);

  Future<bool> withdraw({required num amount, required String destination}) async {
    if (amount <= 0 || amount != amount.truncate()) {
      state = AsyncError(Exception('Enter a whole rupee amount.'), StackTrace.current);
      return false;
    }
    state = const AsyncLoading();
    try {
      await ref
          .read(walletRepositoryProvider)
          .requestWithdrawal(amountRupees: amount.toInt(), destination: destination);
      state = const AsyncData(null);
      return true;
    } catch (e, st) {
      state = AsyncError(e, st);
      return false;
    }
  }
}

final withdrawControllerProvider =
NotifierProvider<WithdrawController, AsyncValue<void>>(WithdrawController.new);