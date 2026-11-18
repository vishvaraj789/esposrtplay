import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../auth/provider/auth_provider.dart';
import '../provider/wallet_provider.dart';
import '../repository/wallet_repository.dart';
import 'add_money_sheet.dart';
import 'transaction_screen.dart';
import 'wallet_widgets.dart';
import 'withdraw_screen.dart';

/// How many history rows the wallet screen shows before "See all".
const _kRecentCount = 10;

class WalletScreen extends ConsumerStatefulWidget {
  const WalletScreen({super.key});

  @override
  ConsumerState<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends ConsumerState<WalletScreen> {
  TransactionFilter _filter = TransactionFilter.all;

  void _reload(String uid) {
    ref.invalidate(walletBalanceProvider(uid));
    ref.invalidate(walletPendingProvider(uid));
    ref.invalidate(walletTransactionsProvider(uid));
  }

  @override
  Widget build(BuildContext context) {
    final uid = ref.watch(authStateProvider).value?.uid;

    if (uid == null) {
      return const Scaffold(
        backgroundColor: AppColors.backgroundDark,
        body: Center(
          child: Text('Please log in to view your wallet', style: TextStyle(color: AppColors.textSecondary)),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.backgroundDark,
      appBar: AppBar(title: const Text('Wallet'), backgroundColor: AppColors.backgroundDark, elevation: 0),
      body: RefreshIndicator(
        color: AppColors.pink,
        onRefresh: () async {
          _reload(uid);
          try {
            await ref.read(walletTransactionsProvider(uid).future);
          } catch (_) {
            // the error view below explains it; the spinner just stops
          }
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            _BalanceCard(uid: uid, onRetry: () => _reload(uid)),
            const SizedBox(height: 20),
            _PendingSection(uid: uid),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Transaction History',
                    style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
                TextButton(
                  onPressed: () =>
                      Navigator.push(context, MaterialPageRoute(builder: (_) => const TransactionScreen())),
                  child: const Text('See all', style: TextStyle(color: AppColors.gold, fontSize: 12.5)),
                ),
              ],
            ),
            TransactionFilterBar(selected: _filter, onChanged: (f) => setState(() => _filter = f)),
            const SizedBox(height: 12),
            _History(uid: uid, filter: _filter, onRetry: () => _reload(uid)),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ balance card

class _BalanceCard extends ConsumerWidget {
  final String uid;
  final VoidCallback onRetry;
  const _BalanceCard({required this.uid, required this.onRetry});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balance = ref.watch(walletMoneyProvider(uid));
    final pending = ref.watch(walletPendingProvider(uid)).value ?? const <WalletTransaction>[];

    // A pending withdrawal has already been taken out of the balance and is held.
    final held = pending
        .where((t) => t.type == TransactionType.withdrawal)
        .fold<Money>(const Money.zero(), (sum, t) => sum + t.money);

    final canWithdraw = balance.value?.isPositive ?? false;

    return Container(
      decoration: BoxDecoration(gradient: AppColors.brandGradient, borderRadius: BorderRadius.circular(18)),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Available balance', style: TextStyle(color: Colors.white70, fontSize: 13)),
          const SizedBox(height: 6),
          balance.when(
            data: (m) => Semantics(
              label: 'Available balance ${m.formatted}',
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(m.formatted,
                    style: const TextStyle(
                        color: Colors.white, fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
              ),
            ),
            loading: () => Container(
              height: 38,
              width: 150,
              decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(8)),
            ),
            error: (e, _) => Row(
              children: [
                const Expanded(
                  child: Text('Couldn’t load balance', style: TextStyle(color: Colors.white, fontSize: 16)),
                ),
                TextButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh_rounded, color: Colors.white, size: 18),
                  label: const Text('Retry', style: TextStyle(color: Colors.white)),
                ),
              ],
            ),
          ),
          if (held.isPositive) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(Icons.lock_clock_outlined, color: Colors.white70, size: 14),
                const SizedBox(width: 6),
                Text('${held.formatted} held for pending withdrawal',
                    style: const TextStyle(color: Colors.white70, fontSize: 12)),
              ],
            ),
          ],
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => showAddMoneySheet(context),
                  icon: const Icon(Icons.add, color: AppColors.pink, size: 18),
                  label: const Text('Add Money',
                      style: TextStyle(color: AppColors.pink, fontWeight: FontWeight.w700)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: canWithdraw
                      ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => const WithdrawScreen()))
                      : null,
                  icon: Icon(Icons.north_east_rounded, color: canWithdraw ? Colors.white : Colors.white38, size: 18),
                  label: Text('Withdraw',
                      style: TextStyle(color: canWithdraw ? Colors.white : Colors.white38, fontWeight: FontWeight.w700)),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: canWithdraw ? Colors.white70 : Colors.white24),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ pending

/// Money that is waiting on a decision: withdrawals held until an admin pays
/// them out, and manual deposits waiting for approval. Hidden when there are none.
class _PendingSection extends ConsumerWidget {
  final String uid;
  const _PendingSection({required this.uid});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(walletPendingProvider(uid));

    return pending.when(
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(), // the history below shows the retryable error
      data: (items) {
        if (items.isEmpty) return const SizedBox.shrink();
        final hasWithdrawal = items.any((t) => t.type == TransactionType.withdrawal);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text('Pending', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                  decoration: BoxDecoration(
                    color: AppColors.gold.withOpacity(0.18),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text('${items.length}',
                      style: const TextStyle(color: AppColors.gold, fontSize: 11.5, fontWeight: FontWeight.w800)),
                ),
              ],
            ),
            if (hasWithdrawal) ...[
              const SizedBox(height: 4),
              const Text(
                'Withdrawals are held until we send the money. If one is rejected, the amount returns to your balance.',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 11.5),
              ),
            ],
            const SizedBox(height: 10),
            for (final t in items) WalletTransactionTile(t),
            const SizedBox(height: 12),
          ],
        );
      },
    );
  }
}

// ------------------------------------------------------------------ history

class _History extends ConsumerWidget {
  final String uid;
  final TransactionFilter filter;
  final VoidCallback onRetry;
  const _History({required this.uid, required this.filter, required this.onRetry});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final transactions = ref.watch(walletTransactionsProvider(uid));

    return transactions.when(
      loading: () => const WalletSkeletonList(),
      error: (e, _) => WalletErrorView(error: e, onRetry: onRetry),
      data: (all) {
        final filtered = filter.apply(all);
        if (filtered.isEmpty) {
          return WalletEmptyView(
            message: all.isEmpty ? 'No transactions yet' : 'No ${filter.label.toLowerCase()} transactions',
          );
        }
        final shown = filtered.take(_kRecentCount).toList();
        return Column(
          children: [
            for (final t in shown) WalletTransactionTile(t),
            if (filtered.length > shown.length)
              TextButton(
                onPressed: () =>
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const TransactionScreen())),
                child: Text('View all ${filtered.length} transactions',
                    style: const TextStyle(color: AppColors.gold)),
              ),
          ],
        );
      },
    );
  }
}