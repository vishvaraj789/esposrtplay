import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../auth/provider/auth_provider.dart';
import '../../wallet/presentation/add_money_sheet.dart';
import '../../wallet/presentation/wallet_screen.dart';
import '../../wallet/provider/wallet_provider.dart';

void _openWallet(BuildContext context) {
  Navigator.push(context, MaterialPageRoute(builder: (_) => const WalletScreen()));
}

/// Wallet balance at the top of Home. Tap the card to open the wallet; the
/// "Add money" button opens the Add Money sheet. Hidden when nobody is signed in.
class HomeWalletCard extends ConsumerWidget {
  const HomeWalletCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(authStateProvider).value?.uid;
    if (uid == null) return const SizedBox.shrink();

    final balance = ref.watch(walletMoneyProvider(uid));
    const radius = 24.0;

    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.orange, AppColors.pink],
          ),
          borderRadius: BorderRadius.circular(radius),
          boxShadow: [
            BoxShadow(
              color: AppColors.pink.withValues(alpha: 0.38),
              blurRadius: 28,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: Stack(
            children: [
              // Soft decorative glows (pure shapes, no assets).
              Positioned(right: -34, top: -46, child: _Glow(size: 140, alpha: 0.14)),
              Positioned(right: 54, bottom: -64, child: _Glow(size: 120, alpha: 0.08)),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => _openWallet(context),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 16, 18),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 28,
                                    height: 28,
                                    decoration: const BoxDecoration(color: Colors.white24, shape: BoxShape.circle),
                                    child: const Icon(Icons.account_balance_wallet_rounded,
                                        color: Colors.white, size: 16),
                                  ),
                                  const SizedBox(width: 8),
                                  const Text('Wallet balance',
                                      style: TextStyle(color: Colors.white70, fontSize: 12.5, fontWeight: FontWeight.w500)),
                                ],
                              ),
                              const SizedBox(height: 12),
                              balance.when(
                                data: (m) => Semantics(
                                  label: 'Wallet balance ${m.formatted}',
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      m.formatted,
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 32,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: -0.8,
                                          height: 1.05),
                                    ),
                                  ),
                                ),
                                loading: () => Container(
                                  height: 32,
                                  width: 120,
                                  decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(8)),
                                ),
                                error: (_, _) => GestureDetector(
                                  onTap: () => ref.invalidate(walletBalanceProvider(uid)),
                                  child: const Text('Couldn’t load · Tap to retry',
                                      style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        ElevatedButton.icon(
                          onPressed: () => showAddMoneySheet(context),
                          icon: const Icon(Icons.add_rounded, size: 18, color: AppColors.pink),
                          label: const Text('Add money',
                              style: TextStyle(color: AppColors.pink, fontWeight: FontWeight.w800, fontSize: 13)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            elevation: 6,
                            shadowColor: Colors.black.withValues(alpha: 0.3),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            minimumSize: const Size(0, 40),
                            shape: const StadiumBorder(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  final double size;
  final double alpha;
  const _Glow({required this.size, required this.alpha});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: alpha)),
      ),
    );
  }
}