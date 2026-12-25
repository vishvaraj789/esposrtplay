import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../routes/route_names.dart';
import '../../admin/models/announcement_model.dart';
import '../../matches/models/match_model.dart';
import '../../matches/widgets/match_card.dart';
import '../../notifications/provider/notification_provider.dart';
import '../../tournaments/model/tournament_model.dart';
import '../provider/home_dashboard_provider.dart';
import 'home_style.dart';

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String _when(DateTime d) {
  final l = d.toLocal();
  final h = l.hour % 12 == 0 ? 12 : l.hour % 12;
  final m = l.minute.toString().padLeft(2, '0');
  return '${l.day} ${_months[l.month - 1]}, $h:$m ${l.hour >= 12 ? 'PM' : 'AM'}';
}

class _Header extends StatelessWidget {
  final String title;
  final VoidCallback? onSeeAll;
  const _Header({required this.title, this.onSeeAll});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 18,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF9B2CFF), Color(0xFF6D1FD1)],
              ),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(title,
                style: const TextStyle(
                    color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800, letterSpacing: -0.2)),
          ),
          if (onSeeAll != null)
            InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: onSeeAll,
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

class _Chip extends StatelessWidget {
  final String text;
  final Color color;
  const _Chip(this.text, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(text, style: TextStyle(color: color, fontSize: 10.5, fontWeight: FontWeight.w700)),
    );
  }
}

class _CardShell extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final bool highlight;
  const _CardShell({required this.child, this.onTap, this.highlight = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: HomeStyle.card(
        border: highlight ? AppColors.secondary.withValues(alpha: 0.55) : null,
        glow: highlight ? AppColors.secondary : null,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(HomeStyle.radius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: const EdgeInsets.all(14), child: child),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// My registered tournaments (quick access)
// ---------------------------------------------------------------------------

class MyTournamentsSection extends ConsumerWidget {
  const MyTournamentsSection({super.key});

  (String, Color) _status(MyRegistration r) {
    switch (r.registration.status) {
      case RegistrationStatus.rejected:
        return ('Rejected', AppColors.danger);
      case RegistrationStatus.approved:
        final due = r.registration.entryFee > 0 && r.registration.paymentStatus == PaymentStatus.unpaid;
        return due ? ('Payment due', AppColors.orange) : ('Approved', AppColors.green);
      case RegistrationStatus.pending:
      case RegistrationStatus.cancelled:
        return ('Awaiting approval', AppColors.gold);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final regs = ref.watch(myRegistrationsProvider);
    if (regs.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Header(title: 'My Tournaments', onSeeAll: () => context.go(Routes.tournaments)),
        SizedBox(
          height: 104,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: regs.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, i) {
              final r = regs[i];
              final (label, color) = _status(r);
              return SizedBox(
                width: 230,
                child: _CardShell(
                  onTap: () => context.push(Routes.tournamentDetailsPath(r.tournament.id)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(r.tournament.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
                      Text('${r.registration.teamName} · ${_when(r.tournament.startTime)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                      _Chip(label, color),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 18),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// My upcoming matches
// ---------------------------------------------------------------------------

class MyMatchesSection extends ConsumerWidget {
  const MyMatchesSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final teamIds = ref.watch(myTeamIdsProvider);
    final matches = ref.watch(myUpcomingMatchesProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Header(title: 'My Upcoming Matches', onSeeAll: matches.isEmpty ? null : () => context.push(Routes.matches)),
        if (matches.isEmpty)
          _EmptyHint(
            message: teamIds.isEmpty
                ? 'Create or join a team to see your matches here'
                : 'No upcoming matches for your team yet',
            onTap: teamIds.isEmpty ? () => context.go(Routes.teams) : null,
          )
        else
          SizedBox(
            height: 124,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: matches.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (context, i) => SizedBox(
                width: 280,
                child: MatchCard(
                  match: matches[i],
                  onTap: () => context.push(Routes.matchDetailsPath(matches[i].id)),
                ),
              ),
            ),
          ),
        const SizedBox(height: 18),
      ],
    );
  }
}

class _EmptyHint extends StatelessWidget {
  final String message;
  final VoidCallback? onTap;
  const _EmptyHint({required this.message, this.onTap});

  @override
  Widget build(BuildContext context) {
    return _CardShell(
      onTap: onTap,
      child: Row(
        children: [
          Expanded(child: Text(message, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13))),
          if (onTap != null) const Icon(Icons.chevron_right, color: AppColors.textSecondary, size: 18),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Recommended tournaments
// ---------------------------------------------------------------------------

class RecommendedSection extends ConsumerWidget {
  const RecommendedSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(recommendedTournamentsProvider);
    if (items.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Header(title: 'Recommended For You', onSeeAll: () => context.go(Routes.tournaments)),
        SizedBox(
          height: 128,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, i) {
              final t = items[i].tournament;
              return SizedBox(
                width: 250,
                child: _CardShell(
                  onTap: () => context.push(Routes.tournamentDetailsPath(t.id)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(t.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
                      Text('${t.mode.name} · ${t.map.isEmpty ? t.game : t.map} · ${_when(t.startTime)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                      Row(
                        children: [
                          Text('₹${t.prizePool.toStringAsFixed(0)} prize',
                              style: const TextStyle(color: AppColors.gold, fontSize: 12, fontWeight: FontWeight.w700)),
                          const SizedBox(width: 8),
                          Text(t.entryFee == 0 ? 'Free' : '₹${t.entryFee.toStringAsFixed(0)} entry',
                              style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                        ],
                      ),
                      _Chip(items[i].reason, AppColors.secondary),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 18),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Recent results
// ---------------------------------------------------------------------------

class RecentResultsSection extends ConsumerWidget {
  const RecentResultsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final results = ref.watch(recentResultsProvider).value ?? const <MatchModel>[];
    if (results.isEmpty) return const SizedBox.shrink();
    final teamIds = ref.watch(myTeamIdsProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Header(title: 'Recent Results', onSeeAll: () => context.push(Routes.matches)),
        for (final m in results)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _CardShell(
              highlight: teamIds.contains(m.teamAId) || teamIds.contains(m.teamBId),
              onTap: () => context.push(Routes.matchDetailsPath(m.id)),
              child: Row(
                children: [
                  const Icon(Icons.emoji_events, color: AppColors.gold, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(m.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 2),
                        Text(
                          m.hasWinner ? 'Winner: ${m.winnerName ?? 'TBD'}' : 'Result published',
                          style: const TextStyle(color: AppColors.green, fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                  Text(_when(m.scheduledAt),
                      style: const TextStyle(color: AppColors.textSecondary, fontSize: 11)),
                ],
              ),
            ),
          ),
        const SizedBox(height: 14),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Announcements + notifications
// ---------------------------------------------------------------------------

class UpdatesSection extends ConsumerWidget {
  const UpdatesSection({super.key});

  void _openAnnouncement(BuildContext context, AnnouncementModel a) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surfaceDark,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(a.title, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(_when(a.createdAt), style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
            const SizedBox(height: 14),
            Text(a.message, style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.45)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final announcements = ref.watch(homeAnnouncementsProvider).value ?? const <AnnouncementModel>[];
    final notifications = (ref.watch(notificationsProvider).value ?? const <NotificationItem>[]).take(3).toList();
    if (announcements.isEmpty && notifications.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Header(
          title: 'Announcements & Updates',
          onSeeAll: notifications.isEmpty ? null : () => context.push(Routes.notifications),
        ),
        for (final a in announcements)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _CardShell(
              onTap: () => _openAnnouncement(context, a),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.campaign_outlined, color: AppColors.orange, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(a.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 2),
                        Text(a.message,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: AppColors.textSecondary, fontSize: 12.5)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        for (final n in notifications)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _CardShell(
              onTap: () => context.push(Routes.notifications),
              child: Row(
                children: [
                  Icon(iconFor(n.type), color: colorFor(n.type), size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(n.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
                        if (n.body.isNotEmpty)
                          Text(n.body,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 14),
      ],
    );
  }
}