import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../routes/route_names.dart';
import '../auth/provider/auth_provider.dart';
import '../home/presentation/home_screen.dart';
import '../profile/presentation/profile_screen.dart';
import '../teams/presentation/teams_screen.dart';
import '../teams/provider/invite_provider.dart';
import '../teams/provider/join_request_provider.dart';
import '../teams/provider/team_provider.dart';
import '../tournaments/presentation/tournaments_screen.dart';
import '../wallet/presentation/wallet_screen.dart';

const _kAccent = Color(0xFF9B2CFF);

/// Bottom-nav scaffold for the five main tabs.
///
/// The router builds this one widget for every tab route, all under the SAME
/// page key, so switching tab only changes [index]: this State (and every tab
/// already opened) stays alive. It has no GlobalKey of its own, unlike
/// go_router's StatefulShellRoute, whose shell key could end up mounted twice
/// and crash with "Duplicate GlobalKey".
class MainNavigation extends ConsumerStatefulWidget {
  /// 0 Home, 1 Teams, 2 Tournaments, 3 Wallet, 4 Profile.
  final int index;

  const MainNavigation({super.key, required this.index});

  @override
  ConsumerState<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends ConsumerState<MainNavigation> {
  static const _routes = [Routes.home, Routes.teams, Routes.tournaments, Routes.wallet, Routes.profile];

  static const _screens = <Widget>[
    HomeScreen(),
    TeamsScreen(),
    TournamentsScreen(),
    WalletScreen(),
    ProfileScreen(),
  ];

  /// Tabs opened so far. A tab is built the first time it is shown, then kept
  /// alive (scroll position and state stay) by the IndexedStack.
  final Set<int> _opened = {};

  /// One per tab, so tapping the current tab again can scroll it to the top.
  final _scrollers = List.generate(_routes.length, (_) => ScrollController());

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

  @override
  void dispose() {
    for (final c in _scrollers) {
      c.dispose();
    }
    super.dispose();
  }

  void _onTap(int i) {
    if (i != widget.index) {
      HapticFeedback.selectionClick();
      context.go(_routes[i]);
      return;
    }
    final scroller = _scrollers[i];
    if (scroller.hasClients) {
      for (final position in scroller.positions) {
        position.animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
      }
    }
  }

  /// Requests waiting for this player: join requests for a captain, team
  /// invites for a player without a team.
  int _pendingTeamRequests() {
    final uid = ref.watch(authStateProvider).value?.uid;
    if (uid == null) return 0;
    final teamAsync = ref.watch(userTeamProvider(uid));
    if (!teamAsync.hasValue) return 0;
    final team = teamAsync.value;
    if (team == null) return ref.watch(receivedInvitesProvider).value?.length ?? 0;
    if (team.captainUid != uid) return 0;
    return ref.watch(teamJoinRequestsProvider(team.id)).value?.length ?? 0;
  }

  @override
  Widget build(BuildContext context) {
    final pending = _pendingTeamRequests();
    Widget teamsIcon(IconData icon) => Badge.count(
      count: pending,
      isLabelVisible: pending > 0,
      child: Icon(icon),
    );

    return PopScope(
      // Back from any other tab goes to Home first; back on Home leaves the app.
      canPop: widget.index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.go(Routes.home);
      },
      child: Scaffold(
        body: IndexedStack(
          index: widget.index,
          children: [
            for (var i = 0; i < _routes.length; i++)
              _opened.contains(i)
                  ? PrimaryScrollController(controller: _scrollers[i], child: _screens[i])
                  : const SizedBox.shrink(),
          ],
        ),
        bottomNavigationBar: NavigationBarTheme(
          data: NavigationBarThemeData(
            backgroundColor: AppColors.surfaceDark,
            indicatorColor: _kAccent.withValues(alpha: 0.24),
            labelTextStyle: WidgetStateProperty.resolveWith((states) {
              final selected = states.contains(WidgetState.selected);
              return TextStyle(
                fontSize: 11,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? Colors.white : Colors.grey,
              );
            }),
            iconTheme: WidgetStateProperty.resolveWith(
                  (states) => IconThemeData(
                color: states.contains(WidgetState.selected) ? _kAccent : Colors.grey,
              ),
            ),
          ),
          child: NavigationBar(
            height: 68,
            selectedIndex: widget.index,
            onDestinationSelected: _onTap,
            destinations: [
              const NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home),
                label: 'Home',
              ),
              NavigationDestination(
                icon: teamsIcon(Icons.groups_outlined),
                selectedIcon: teamsIcon(Icons.groups),
                label: 'Teams',
              ),
              // "Events" is shorter than "Tournaments", so it fits small phones.
              const NavigationDestination(
                icon: Icon(Icons.emoji_events_outlined),
                selectedIcon: Icon(Icons.emoji_events),
                label: 'Events',
                tooltip: 'Tournaments',
              ),
              const NavigationDestination(
                icon: Icon(Icons.account_balance_wallet_outlined),
                selectedIcon: Icon(Icons.account_balance_wallet),
                label: 'Wallet',
              ),
              const NavigationDestination(
                icon: Icon(Icons.person_outline),
                selectedIcon: Icon(Icons.person),
                label: 'Profile',
              ),
            ],
          ),
        ),
      ),
    );
  }
}