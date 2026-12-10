import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../repository/wallet_repository.dart';

/// Widgets shared by the wallet screen and the full transaction history.

// ---------------------------------------------------------------- statuses

Color statusColor(TransactionStatus s) {
  switch (s) {
    case TransactionStatus.successful:
      return AppColors.green;
    case TransactionStatus.pending:
      return AppColors.gold;
    case TransactionStatus.failed:
      return AppColors.pink;
  }
}

String statusLabel(TransactionStatus s) {
  switch (s) {
    case TransactionStatus.successful:
      return 'Successful';
    case TransactionStatus.pending:
      return 'Pending';
    case TransactionStatus.failed:
      return 'Failed';
  }
}

class WalletStatusChip extends StatelessWidget {
  final TransactionStatus status;
  const WalletStatusChip(this.status, {super.key});

  @override
  Widget build(BuildContext context) {
    final color = statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.16),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(statusLabel(status), style: TextStyle(color: color, fontSize: 10.5, fontWeight: FontWeight.w700)),
    );
  }
}

// ------------------------------------------------------------------ labels

String transactionLabel(TransactionType type) {
  switch (type) {
    case TransactionType.deposit:
      return 'Added Money';
    case TransactionType.withdrawal:
      return 'Withdrawal';
    case TransactionType.entryFee:
      return 'Tournament Entry Fee';
    case TransactionType.prizePayout:
      return 'Prize Winnings';
    case TransactionType.refund:
      return 'Entry Fee Refund';
  }
}

IconData transactionIcon(TransactionType type) {
  switch (type) {
    case TransactionType.deposit:
      return Icons.south_west_rounded;
    case TransactionType.withdrawal:
      return Icons.north_east_rounded;
    case TransactionType.entryFee:
      return Icons.sports_esports_outlined;
    case TransactionType.prizePayout:
      return Icons.emoji_events_outlined;
    case TransactionType.refund:
      return Icons.replay_rounded;
  }
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "27 Oct 2026, 9:41 AM"
String formatDateTime(DateTime d) {
  final hour12 = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final minute = d.minute.toString().padLeft(2, '0');
  final suffix = d.hour < 12 ? 'AM' : 'PM';
  return '${d.day} ${_months[d.month - 1]} ${d.year}, $hour12:$minute $suffix';
}

// ------------------------------------------------------------------ filter

enum TransactionFilter { all, successful, pending, failed }

extension TransactionFilterX on TransactionFilter {
  String get label {
    switch (this) {
      case TransactionFilter.all:
        return 'All';
      case TransactionFilter.successful:
        return 'Successful';
      case TransactionFilter.pending:
        return 'Pending';
      case TransactionFilter.failed:
        return 'Failed';
    }
  }

  List<WalletTransaction> apply(List<WalletTransaction> all) {
    switch (this) {
      case TransactionFilter.all:
        return all;
      case TransactionFilter.successful:
        return all.where((t) => t.state == TransactionStatus.successful).toList();
      case TransactionFilter.pending:
        return all.where((t) => t.state == TransactionStatus.pending).toList();
      case TransactionFilter.failed:
        return all.where((t) => t.state == TransactionStatus.failed).toList();
    }
  }
}

class TransactionFilterBar extends StatelessWidget {
  final TransactionFilter selected;
  final ValueChanged<TransactionFilter> onChanged;
  const TransactionFilterBar({super.key, required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final f in TransactionFilter.values)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(f.label),
                selected: f == selected,
                onSelected: (_) => onChanged(f),
                showCheckmark: false,
                labelStyle: TextStyle(
                  color: f == selected ? Colors.white : AppColors.textSecondary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
                backgroundColor: AppColors.chip,
                selectedColor: AppColors.pink.withOpacity(0.85),
                side: BorderSide(color: f == selected ? Colors.transparent : AppColors.hairline),
              ),
            ),
        ],
      ),
    );
  }
}

// -------------------------------------------------------------------- tile

class WalletTransactionTile extends StatelessWidget {
  final WalletTransaction transaction;
  const WalletTransactionTile(this.transaction, {super.key});

  @override
  Widget build(BuildContext context) {
    final t = transaction;
    final state = t.state;
    final failed = state == TransactionStatus.failed;

    // Money in is green, money out is red, a held/pending amount is gold, and a
    // failed one is greyed out and struck through (it never moved).
    final Color amountColor = failed
        ? AppColors.textSecondary
        : state == TransactionStatus.pending
        ? AppColors.gold
        : (t.isCredit ? AppColors.green : AppColors.pink);
    final String amountText = failed ? t.money.formatted : (t.isCredit ? '+' : '-') + t.money.formatted;
    final iconColor = failed ? AppColors.textSecondary : (t.isCredit ? AppColors.green : AppColors.pink);

    return Semantics(
      label: '${transactionLabel(t.type)}, ${t.money.formatted}, ${statusLabel(state)}',
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.hairline),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: iconColor.withOpacity(0.14), shape: BoxShape.circle),
              child: Icon(transactionIcon(t.type), color: iconColor, size: 19),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(transactionLabel(t.type),
                      style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w600)),
                  if (t.description.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(t.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: AppColors.textSecondary, fontSize: 11.5)),
                  ],
                  const SizedBox(height: 2),
                  Text(formatDateTime(t.createdAt),
                      style: const TextStyle(color: AppColors.textSecondary, fontSize: 10.5)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  amountText,
                  style: TextStyle(
                    color: amountColor,
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                    decoration: failed ? TextDecoration.lineThrough : null,
                  ),
                ),
                const SizedBox(height: 4),
                WalletStatusChip(state),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ----------------------------------------------------- loading / error views

/// Grey placeholder rows shown while the first data arrives.
class WalletSkeletonList extends StatelessWidget {
  final int count;
  const WalletSkeletonList({super.key, this.count = 4});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < count; i++)
          Container(
            height: 66,
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.hairline),
            ),
          ),
      ],
    );
  }
}

/// A friendly message for a failed stream, instead of a raw exception.
String friendlyWalletError(Object error) {
  if (error is FirebaseException) {
    switch (error.code) {
      case 'permission-denied':
        return 'You don’t have access to this data. Please sign in again.';
      case 'unavailable':
      case 'deadline-exceeded':
        return 'Can’t reach the server. Check your internet connection.';
    }
  }
  return 'Something went wrong while loading your wallet.';
}

class WalletErrorView extends StatelessWidget {
  final Object error;
  final VoidCallback onRetry;
  const WalletErrorView({super.key, required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.hairline),
      ),
      child: Column(
        children: [
          const Icon(Icons.cloud_off_rounded, color: AppColors.textSecondary, size: 28),
          const SizedBox(height: 8),
          Text(friendlyWalletError(error),
              textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 13)),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded, size: 18, color: Colors.white),
            label: const Text('Retry', style: TextStyle(color: Colors.white)),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Colors.white38),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ],
      ),
    );
  }
}

class WalletEmptyView extends StatelessWidget {
  final String message;
  final IconData icon;
  const WalletEmptyView({super.key, required this.message, this.icon = Icons.receipt_long_outlined});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Column(
        children: [
          Icon(icon, color: AppColors.textSecondary, size: 30),
          const SizedBox(height: 8),
          Text(message, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
        ],
      ),
    );
  }
}