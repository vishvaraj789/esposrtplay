import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../routes/route_names.dart';
import '../home/presentation/home_screen.dart';
import '../profile/presentation/profile_screen.dart';
import '../teams/presentation/teams_screen.dart';
import '../tournaments/presentation/tournaments_screen.dart';
import '../wallet/presentation/wallet_screen.dart';

/// Bottom-nav scaffold for the four main tabs.
///
/// The router builds this one widget for /home, /teams, /tournaments
/// and /profile, all under the SAME page key, so switching tab only changes
/// [index]: this State (and every tab already opened) stays alive. It has no
/// GlobalKey of its own, unlike go_router's StatefulShellRoute, whose shell key
/// could end up mounted twice and crash with "Duplicate GlobalKey".
class MainNavigation extends StatefulWidget {
  /// 0 Home, 1 Teams, 2 Tournaments, 3 Profile.
  final int index;

  const MainNavigation({super.key, required this.index});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  static const _routes = [Routes.home, Routes.teams, Routes.tournaments, Routes.profile];

  /// Tabs opened so far. A tab is built the first time it is shown, then kept
  /// alive (scroll position and state stay) by the IndexedStack.
  final Set<int> _opened = {};

  @override
  void initState() {
    super.initState();
    _opened.add(widget.index);
  }

  @override
  void didUpdateWidget(MainNavigation oldWidget) {
    super.didUpdateWidget(oldWidget);
    _opened.add(widget.index);
  }

  Widget _tab(int i) {
    if (!_opened.contains(i)) return const SizedBox.shrink();
    switch (i) {
      case 0:
        return const HomeScreen();
      case 1:
        return const TeamsScreen();
      case 2:
        return const TournamentsScreen();
      default:
        return const ProfileScreen();
    }
  }

  // Bar positions: 0 Home, 1 Teams, 2 Tournaments, 3 Wallet, 4 Profile.
  // Wallet is a button that opens the Wallet screen, not a routed tab, so the
  // router and the four tab indexes stay exactly as they were.
  static const _walletSlot = 3;
  int _slotFor(int tab) => tab >= _walletSlot ? tab + 1 : tab;
  int _tabFor(int slot) => slot > _walletSlot ? slot - 1 : slot;

  void _onTap(int slot) {
    if (slot == _walletSlot) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const WalletScreen()));
      return;
    }
    final i = _tabFor(slot);
    if (i == widget.index) return; // already showing
    context.go(_routes[i]);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // Back from any other tab goes to Home first; back on Home leaves the app.
      canPop: widget.index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.go(Routes.home);
      },
      child: Scaffold(
        body: IndexedStack(
          index: widget.index,
          children: [for (var i = 0; i < _routes.length; i++) _tab(i)],
        ),
        bottomNavigationBar: BottomNavigationBar(
          currentIndex: _slotFor(widget.index),
          onTap: _onTap,
          type: BottomNavigationBarType.fixed,
          selectedItemColor: AppColors.primary,
          unselectedItemColor: Colors.grey,
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.home_outlined),
              activeIcon: Icon(Icons.home),
              label: 'Home',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.groups_outlined),
              activeIcon: Icon(Icons.groups),
              label: 'Teams',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.emoji_events_outlined),
              activeIcon: Icon(Icons.emoji_events),
              label: 'Tournaments',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.account_balance_wallet_outlined),
              activeIcon: Icon(Icons.account_balance_wallet),
              label: 'Wallet',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.person_outline),
              activeIcon: Icon(Icons.person),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}