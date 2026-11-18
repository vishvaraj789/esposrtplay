import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../routes/route_names.dart';
import '../../auth/provider/auth_provider.dart';
import '../models/support_models.dart';
import '../provider/support_provider.dart';
import '../widgets/support_widgets.dart';

/// Help & Support: contact support, reports, appeals and quick answers.
class SupportHubScreen extends ConsumerWidget {
  const SupportHubScreen({super.key});

  static const _faq = <(String, String)>[
    (
    'Can I cancel a tournament registration?',
    'Yes, until registration closes (or one hour before the start if no closing time is set). '
        'Open the tournament, tap your registration, then Cancel registration.'
    ),
    (
    'Do tournaments cost anything to join?',
    'No. Every tournament on EsportPlay is free to join.'
    ),
    (
    'My Free Fire UID was rejected',
    'A UID is 8 to 12 digits. Fix it in Profile > Edit profile. Every player in a team needs a valid UID before the team can register.'
    ),
    (
    'How do I report a cheater?',
    'Use Report a problem, choose Cheating / hacking, and attach screenshots. You can follow the status under My reports.'
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(authStateProvider).value?.uid;
    final tickets = ref.watch(myTicketsProvider).value ?? const <SupportTicket>[];
    final appeals = ref.watch(myAppealsProvider).value ?? const <Appeal>[];
    final accountStatus = ref.watch(accountStatusProvider).value;
    final suspendedTeams = ref.watch(suspendedTeamsProvider).value ?? const <SuspendedTeam>[];

    final answered = tickets.where((t) => t.status == TicketStatus.answered).length;
    final openAppeals = appeals.where((a) => a.status.isOpen).length;

    Appeal? appealFor(String id) => appeals.where((a) => a.id == id && a.status != AppealStatus.upheld).firstOrNull;

    Widget suspensionCard({required String title, required String appealId, required AppealType type, required String targetId, required String label}) {
      final existing = appealFor(appealId);
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: SupportCard(
          borderColor: AppColors.liveRed.withValues(alpha: 0.6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                const Icon(Icons.gpp_bad_outlined, color: AppColors.liveRed),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(title,
                      style: const TextStyle(color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w800)),
                ),
              ]),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: () => context.push(existing != null
                    ? Routes.appealPath(existing.id)
                    : Routes.appealCreatePath(type: type.name, targetId: targetId, label: label)),
                child: Text(existing != null ? 'View your appeal (${existing.status.label})' : 'Appeal this decision'),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.backgroundDeep,
      appBar: supportAppBar('Help & Support'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          if (accountStatus == 'suspended' && uid != null)
            suspensionCard(
              title: 'Your account is suspended',
              appealId: 'accountSuspension_$uid',
              type: AppealType.accountSuspension,
              targetId: uid,
              label: 'Account suspension',
            ),
          for (final team in suspendedTeams)
            suspensionCard(
              title: '${team.name} is suspended',
              appealId: 'teamSuspension_${team.id}',
              type: AppealType.teamSuspension,
              targetId: team.id,
              label: 'Team suspension: ${team.name}',
            ),

          _Tile(
            icon: Icons.support_agent,
            title: 'Contact support',
            subtitle: 'Ask a question or report a problem with your account',
            onTap: () => context.push(Routes.supportTicketCreate),
          ),
          _Tile(
            icon: Icons.forum_outlined,
            title: 'My support tickets',
            subtitle: tickets.isEmpty ? 'No tickets yet' : '${tickets.length} total',
            badge: answered > 0 ? '$answered new' : null,
            onTap: () => context.push(Routes.supportTickets),
          ),
          _Tile(
            icon: Icons.flag_outlined,
            title: 'Report a player, team or match',
            subtitle: 'Cheating, abuse, rule breaking or a result dispute',
            onTap: () => context.push(Routes.reportCreate),
          ),
          _Tile(
            icon: Icons.fact_check_outlined,
            title: 'My reports',
            subtitle: 'Track the status of reports you filed',
            onTap: () => context.push(Routes.reports),
          ),
          _Tile(
            icon: Icons.gavel_outlined,
            title: 'My appeals',
            subtitle: appeals.isEmpty ? 'Appeal a decision you disagree with' : '${appeals.length} total',
            badge: openAppeals > 0 ? '$openAppeals open' : null,
            onTap: () => context.push(Routes.appeals),
          ),

          const SizedBox(height: 18),
          const Text('Quick answers',
              style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          for (final (q, a) in _faq)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Theme(
                data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.card,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.hairline),
                  ),
                  child: ExpansionTile(
                    iconColor: AppColors.textSecondary,
                    collapsedIconColor: AppColors.textSecondary,
                    title: Text(q, style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w600)),
                    childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                    expandedAlignment: Alignment.centerLeft,
                    children: [
                      Text(a, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13, height: 1.45)),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? badge;
  final VoidCallback onTap;
  const _Tile({required this.icon, required this.title, required this.subtitle, required this.onTap, this.badge});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SupportCard(
        onTap: onTap,
        child: Row(
          children: [
            Icon(icon, color: AppColors.purple, size: 26),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                ],
              ),
            ),
            if (badge != null) StatusPill(badge!, AppColors.green),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right, color: AppColors.textSecondary),
          ],
        ),
      ),
    );
  }
}