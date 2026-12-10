import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../routes/route_names.dart';
import '../../admin/provider/admin_provider.dart';
import '../../matches/provider/match_provider.dart';
import '../../matches/widgets/match_card.dart';
import '../../profile/provider/profile_provider.dart';
import '../../tournaments/model/tournament_model.dart';
import '../../tournaments/provider/tournament_provider.dart';
import '../provider/home_provider.dart';
import '../widgets/banner_slider.dart';
import '../widgets/game_card.dart';
import '../widgets/home_sections.dart';
import '../widgets/home_style.dart';
import '../widgets/home_wallet.dart';

const _kMonths = ['JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', 'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'];

/// How many tournaments the home feed lists before "View all".
const _kFeedLimit = 4;

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  Future<void> _reload(WidgetRef ref) async {
    ref.invalidate(bannersProvider);
    ref.invalidate(gamesProvider);
    ref.invalidate(tournamentsProvider);
    try {
      await Future.wait([
        ref.read(bannersProvider.future),
        ref.read(gamesProvider.future),
        ref.read(tournamentsProvider(TournamentStatus.live).future),
        ref.read(tournamentsProvider(TournamentStatus.upcoming).future),
      ]);
    } catch (_) {
      // Every block renders its own error state with a Retry button.
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nickname = ref.watch(currentUserProfileProvider).value?.nickname;
    final isAdmin = ref.watch(isAdminProvider);
    final banners = ref.watch(bannersProvider);
    final feed = ref.watch(liveAndUpcomingTournamentsProvider);
    final games = ref.watch(gamesProvider);
    final liveMatches = ref.watch(liveMatchesProvider).value ?? const [];

    final shortcuts = ref.watch(quickActionsProvider);

    return Scaffold(
      backgroundColor: AppColors.backgroundDark,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.secondary,
          backgroundColor: AppColors.card,
          onRefresh: () => _reload(ref),
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              // Plain header that scrolls with the content (no floating/snap
              // animation, which is fragile inside a tab shell).
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
                  child: _TopBar(
                    nickname: nickname,
                    onBell: () => context.push(Routes.notifications),
                    onAdmin: isAdmin ? () => context.push(Routes.adminDashboard) : null,
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    const HomeWalletCard(),
                    _ShortcutRow(
                      items: shortcuts,
                      onTap: (a) => _openShortcut(context, a),
                    ),
                    const SizedBox(height: 24),

                    banners.when(
                      loading: () => const _Shimmer(height: 176, radius: 18),
                      error: (e, _) => _Notice(
                        icon: Icons.cloud_off_rounded,
                        text: "Couldn't load featured events",
                        actionLabel: 'Retry',
                        onAction: () => ref.invalidate(bannersProvider),
                      ),
                      data: (items) => BannerSlider(
                        banners: items,
                        onJoin: (b) => b.tournamentId != null
                            ? context.push(Routes.tournamentDetailsPath(b.tournamentId!))
                            : context.go(Routes.tournaments),
                      ),
                    ),
                    const SizedBox(height: 20),

                    if (liveMatches.isNotEmpty) ...[
                      _BlockTitle(
                        key: const ValueKey('live-title'),
                        title: 'Live now',
                        pulse: true,
                        onMore: () => context.push(Routes.matches),
                      ),
                      SizedBox(
                        key: const ValueKey('live-strip'),
                        height: 124,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: liveMatches.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 12),
                          itemBuilder: (context, i) => SizedBox(
                            width: 280,
                            child: MatchCard(
                              match: liveMatches[i],
                              onTap: () => context.push(Routes.matchDetailsPath(liveMatches[i].id)),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(key: ValueKey('live-gap'), height: 24),
                    ],

                    const MyTournamentsSection(key: ValueKey('my-tournaments')),
                    const MyMatchesSection(key: ValueKey('my-matches')),

                    _BlockTitle(
                      key: const ValueKey('tournaments-title'),
                      title: 'Tournaments',
                      onMore: () => context.go(Routes.tournaments),
                    ),
                    feed.when(
                      loading: () => const Column(
                        children: [
                          _Shimmer(height: 84, radius: 16),
                          SizedBox(height: 10),
                          _Shimmer(height: 84, radius: 16),
                          SizedBox(height: 10),
                          _Shimmer(height: 84, radius: 16),
                        ],
                      ),
                      error: (e, _) => _Notice(
                        icon: Icons.cloud_off_rounded,
                        text: "Couldn't load tournaments",
                        actionLabel: 'Retry',
                        onAction: () => ref.invalidate(tournamentsProvider),
                      ),
                      data: (all) {
                        // Hide upcoming tournaments whose registration has closed.
                        // Live ones stay visible; players already registered still
                        // see theirs under "My Tournaments".
                        final now = DateTime.now();
                        final list = all
                            .where((t) =>
                        t.status != TournamentStatus.upcoming ||
                            t.registrationEnd == null ||
                            !now.isAfter(t.registrationEnd!))
                            .toList();
                        if (list.isEmpty) {
                          return const _Notice(
                            icon: Icons.emoji_events_outlined,
                            text: 'No tournaments yet. Check back soon.',
                          );
                        }
                        final shown = list.take(_kFeedLimit).toList();
                        return Column(
                          children: [
                            for (final t in shown) ...[
                              _TournamentTile(
                                t: t,
                                onTap: () => context.push(Routes.tournamentDetailsPath(t.id)),
                              ),
                              const SizedBox(height: 12),
                            ],
                            if (list.length > shown.length)
                              TextButton(
                                onPressed: () => context.go(Routes.tournaments),
                                style: TextButton.styleFrom(foregroundColor: AppColors.secondary),
                                child: Text('View all ${list.length} tournaments'),
                              ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 24),

                    const RecommendedSection(key: ValueKey('recommended')),
                    const RecentResultsSection(key: ValueKey('recent-results')),
                    const UpdatesSection(key: ValueKey('updates')),

                    const _BlockTitle(key: ValueKey('games-title'), title: 'Choose your game'),
                    games.when(
                      loading: () => const _Shimmer(height: 140, radius: 16),
                      error: (e, _) => _Notice(
                        icon: Icons.cloud_off_rounded,
                        text: "Couldn't load games",
                        actionLabel: 'Retry',
                        onAction: () => ref.invalidate(gamesProvider),
                      ),
                      data: (items) => items.isEmpty
                          ? const SizedBox.shrink()
                          : SizedBox(
                        height: 140,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: items.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 10),
                          itemBuilder: (context, i) => GameCard(game: items[i]),
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openShortcut(BuildContext context, QuickAction a) {
    final route = a.route;
    if (route == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('${a.label} is coming soon')));
      return;
    }
    if (Routes.tabRoutes.contains(route)) {
      context.go(route);
    } else {
      context.push(route);
    }
  }
}

// ===========================================================================
// Top bar
// ===========================================================================

class _TopBar extends StatelessWidget {
  final String? nickname;
  final VoidCallback onBell;
  final VoidCallback? onAdmin;

  const _TopBar({required this.nickname, required this.onBell, this.onAdmin});

  String get _hello {
    final h = DateTime.now().hour;
    return h < 12 ? 'Good morning' : (h < 17 ? 'Good afternoon' : 'Good evening');
  }

  @override
  Widget build(BuildContext context) {
    final name = (nickname != null && nickname!.isNotEmpty) ? nickname! : 'Player';

    return Row(
      children: [
        Container(
          width: 48,
          height: 48,
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: AppColors.brandGradient,
            boxShadow: [
              BoxShadow(
                color: AppColors.pink.withValues(alpha: 0.35),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Container(
            alignment: Alignment.center,
            decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.card),
            child: Text(
              name.characters.first.toUpperCase(),
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18),
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_hello, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12.5)),
              const SizedBox(height: 1),
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: -0.3),
              ),
            ],
          ),
        ),
        if (onAdmin != null)
          IconButton(
            tooltip: 'Admin dashboard',
            onPressed: onAdmin,
            icon: const Icon(Icons.admin_panel_settings_outlined, color: AppColors.secondary),
          ),
        IconButton(
          tooltip: 'Notifications',
          onPressed: onBell,
          style: IconButton.styleFrom(
            backgroundColor: AppColors.card,
            side: const BorderSide(color: AppColors.hairline),
            padding: const EdgeInsets.all(10),
          ),
          icon: const Icon(Icons.notifications_none_rounded, color: Colors.white, size: 22),
        ),
        const SizedBox(width: 8),
      ],
    );
  }
}

// ===========================================================================
// Shortcut pills (one scrollable row instead of a grid)
// ===========================================================================

class _ShortcutRow extends StatelessWidget {
  final List<QuickAction> items;
  final ValueChanged<QuickAction> onTap;

  const _ShortcutRow({required this.items, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, i) {
          final a = items[i];
          return DecoratedBox(
            decoration: BoxDecoration(
              gradient: HomeStyle.cardGradient,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppColors.hairline),
              boxShadow: HomeStyle.softShadow,
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: () => onTap(a),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(9, 0, 16, 0),
                  child: Row(
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: a.color.withValues(alpha: 0.16),
                        ),
                        child: Icon(a.icon, size: 16, color: a.color),
                      ),
                      const SizedBox(width: 9),
                      Text(a.label,
                          style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

// ===========================================================================
// Tournament tile (compact, scannable)
// ===========================================================================

class _TournamentTile extends StatelessWidget {
  final Tournament t;
  final VoidCallback onTap;

  const _TournamentTile({required this.t, required this.onTap});

  (String, Color) get _status {
    switch (t.status) {
      case TournamentStatus.live:
        return ('LIVE', AppColors.liveRed);
      case TournamentStatus.upcoming:
        return t.isFull ? ('FULL', AppColors.orange) : ('OPEN', AppColors.green);
      case TournamentStatus.completed:
        return ('ENDED', AppColors.textSecondary);
      case TournamentStatus.cancelled:
        return ('CANCELLED', AppColors.textSecondary);
    }
  }

  String get _mode {
    switch (t.mode) {
      case TournamentMode.solo:
        return 'Solo';
      case TournamentMode.duo:
        return 'Duo';
      case TournamentMode.squad:
        return 'Squad';
      case TournamentMode.clashSquad:
        return 'Clash Squad';
    }
  }

  String get _time {
    final l = t.startTime.toLocal();
    final h = l.hour % 12 == 0 ? 12 : l.hour % 12;
    return '$h:${l.minute.toString().padLeft(2, '0')} ${l.hour >= 12 ? 'PM' : 'AM'}';
  }

  @override
  Widget build(BuildContext context) {
    final local = t.startTime.toLocal();
    final (statusText, statusColor) = _status;
    final fill = t.maxParticipants == 0 ? 0.0 : (t.currentParticipants / t.maxParticipants).clamp(0.0, 1.0);
    final isLive = t.status == TournamentStatus.live;

    return Container(
      decoration: HomeStyle.card(glow: isLive ? AppColors.liveRed : null,
          border: isLive ? AppColors.liveRed.withValues(alpha: 0.45) : null),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(HomeStyle.radius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                // Date block
                Container(
                  width: 56,
                  height: 66,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [AppColors.chip, AppColors.chip.withValues(alpha: 0.6)],
                    ),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.secondary.withValues(alpha: 0.25)),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('${local.day}',
                          style: const TextStyle(
                              color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800, height: 1)),
                      const SizedBox(height: 4),
                      Text(_kMonths[local.month - 1],
                          style: const TextStyle(
                              color: AppColors.secondary,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8)),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              t.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700, letterSpacing: -0.1),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 5,
                                  height: 5,
                                  decoration: BoxDecoration(color: statusColor, shape: BoxShape.circle),
                                ),
                                const SizedBox(width: 5),
                                Text(statusText,
                                    style: TextStyle(
                                        color: statusColor,
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.5)),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$_mode${t.map.isEmpty ? '' : ' · ${t.map}'} · $_time',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          _Pill(
                              icon: Icons.emoji_events_rounded,
                              text: '₹${t.prizePool.toStringAsFixed(0)}',
                              color: AppColors.gold),
                          const SizedBox(width: 8),
                          _Pill(
                            icon: Icons.confirmation_number_outlined,
                            text: t.entryFee == 0 ? 'FREE' : '₹${t.entryFee.toStringAsFixed(0)}',
                            color: t.entryFee == 0 ? AppColors.green : Colors.white,
                          ),
                          const Spacer(),
                          SizedBox(
                            width: 48,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: fill,
                                minHeight: 5,
                                backgroundColor: AppColors.chip,
                                color: fill >= 1 ? AppColors.orange : AppColors.secondary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 7),
                          Text('${t.currentParticipants}/${t.maxParticipants}',
                              style: const TextStyle(color: AppColors.textSecondary, fontSize: 11)),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;

  const _Pill({required this.icon, required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(text, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

// ===========================================================================
// Shared bits
// ===========================================================================

class _BlockTitle extends StatefulWidget {
  final String title;
  final bool pulse;
  final VoidCallback? onMore;

  const _BlockTitle({super.key, required this.title, this.pulse = false, this.onMore});

  @override
  State<_BlockTitle> createState() => _BlockTitleState();
}

class _BlockTitleState extends State<_BlockTitle> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void initState() {
    super.initState();
    if (widget.pulse) _c.repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          if (widget.pulse)
            FadeTransition(
              opacity: Tween<double>(begin: 0.3, end: 1).animate(_c),
              child: Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: AppColors.liveRed,
                  shape: BoxShape.circle,
                  boxShadow: [BoxShadow(color: AppColors.liveRed.withValues(alpha: 0.6), blurRadius: 8)],
                ),
              ),
            )
          else
            Container(
              width: 4,
              height: 18,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [AppColors.orange, AppColors.pink],
                ),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          const SizedBox(width: 10),
          Expanded(
            child: Semantics(
              header: true,
              child: Text(widget.title,
                  style: const TextStyle(
                      color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800, letterSpacing: -0.2)),
            ),
          ),
          if (widget.onMore != null)
            InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: widget.onMore,
              child: Container(
                padding: const EdgeInsets.fromLTRB(11, 5, 6, 5),
                decoration: BoxDecoration(
                  color: AppColors.secondary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('See all',
                        style: TextStyle(color: AppColors.secondary, fontSize: 12, fontWeight: FontWeight.w700)),
                    Icon(Icons.chevron_right_rounded, size: 16, color: AppColors.secondary),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Shimmer extends StatefulWidget {
  final double height;
  final double radius;

  const _Shimmer({required this.height, required this.radius});

  @override
  State<_Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<_Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
  AnimationController(vsync: this, duration: const Duration(milliseconds: 1000))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 0.4, end: 0.9).animate(_c),
      child: Container(
        height: widget.height,
        width: double.infinity,
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(widget.radius),
          border: Border.all(color: AppColors.hairline),
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  final IconData icon;
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _Notice({required this.icon, required this.text, this.actionLabel, this.onAction});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: HomeStyle.card(r: 18),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.chip),
            child: Icon(icon, color: AppColors.textSecondary, size: 19),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13))),
          if (actionLabel != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(foregroundColor: AppColors.secondary),
              child: Text(actionLabel!, style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
        ],
      ),
    );
  }
}