import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../auth/provider/auth_provider.dart';
import '../provider/wallet_provider.dart';
import 'wallet_widgets.dart';

/// The full transaction history, with the same status filters and the same
/// loading / error / retry handling as the wallet screen.
class TransactionScreen extends ConsumerStatefulWidget {
  const TransactionScreen({super.key});

  @override
  ConsumerState<TransactionScreen> createState() => _TransactionScreenState();
}

class _TransactionScreenState extends ConsumerState<TransactionScreen> {
  TransactionFilter _filter = TransactionFilter.all;

  @override
  Widget build(BuildContext context) {
    final uid = ref.watch(authStateProvider).value?.uid;

    return Scaffold(
      backgroundColor: AppColors.backgroundDark,
      appBar: AppBar(
        title: const Text('Transaction History'),
        backgroundColor: AppColors.backgroundDark,
        elevation: 0,
      ),
      body: uid == null
          ? const Center(child: Text('Please log in', style: TextStyle(color: AppColors.textSecondary)))
          : RefreshIndicator(
        color: AppColors.pink,
        onRefresh: () async {
          ref.invalidate(walletTransactionsProvider(uid));
          try {
            await ref.read(walletTransactionsProvider(uid).future);
          } catch (_) {}
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            TransactionFilterBar(selected: _filter, onChanged: (f) => setState(() => _filter = f)),
            const SizedBox(height: 12),
            ref.watch(walletTransactionsProvider(uid)).when(
              loading: () => const WalletSkeletonList(count: 6),
              error: (e, _) => WalletErrorView(
                error: e,
                onRetry: () => ref.invalidate(walletTransactionsProvider(uid)),
              ),
              data: (all) {
                final filtered = _filter.apply(all);
                if (filtered.isEmpty) {
                  return WalletEmptyView(
                    message: all.isEmpty
                        ? 'No transactions yet'
                        : 'No ${_filter.label.toLowerCase()} transactions',
                  );
                }
                return Column(children: [for (final t in filtered) WalletTransactionTile(t)]);
              },
            ),
          ],
        ),
      ),
    );
  }
}