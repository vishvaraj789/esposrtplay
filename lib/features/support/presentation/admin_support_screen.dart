import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../routes/route_names.dart';
import '../models/support_models.dart';
import '../provider/support_provider.dart';
import '../widgets/support_widgets.dart';

/// Admin inbox: support tickets and appeals, newest activity first.
class AdminSupportScreen extends ConsumerStatefulWidget {
  const AdminSupportScreen({super.key});

  @override
  ConsumerState<AdminSupportScreen> createState() => _AdminSupportScreenState();
}

class _AdminSupportScreenState extends ConsumerState<AdminSupportScreen> {
  bool _openOnly = true;

  @override
  Widget build(BuildContext context) {
    final tickets = ref.watch(allTicketsProvider);
    final appeals = ref.watch(allAppealsProvider);
    final openTickets = (tickets.value ?? const <SupportTicket>[]).where((t) => t.status == TicketStatus.open).length;
    final openAppeals = (appeals.value ?? const <Appeal>[]).where((a) => a.status.isOpen).length;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: AppColors.backgroundDeep,
        appBar: AppBar(
          backgroundColor: AppColors.backgroundDeep,
          foregroundColor: Colors.white,
          elevation: 0,
          title: const Text('Support inbox', style: TextStyle(fontWeight: FontWeight.w700)),
          actions: [
            Row(
              children: [
                const Text('Open only', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                Switch(value: _openOnly, onChanged: (v) => setState(() => _openOnly = v)),
              ],
            ),
          ],
          bottom: TabBar(
            indicatorColor: AppColors.purple,
            tabs: [
              Tab(text: openTickets > 0 ? 'Tickets ($openTickets)' : 'Tickets'),
              Tab(text: openAppeals > 0 ? 'Appeals ($openAppeals)' : 'Appeals'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _TicketList(openOnly: _openOnly),
            _AppealList(openOnly: _openOnly),
          ],
        ),
      ),
    );
  }
}

class _TicketList extends ConsumerWidget {
  final bool openOnly;
  const _TicketList({required this.openOnly});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(allTicketsProvider);
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator(strokeWidth: 2)),
      error: (e, _) => SupportEmpty(icon: Icons.cloud_off, title: 'Could not load tickets', subtitle: cleanError(e)),
      data: (all) {
        // "Open" here means anything that is not closed and is waiting on support.
        final tickets = openOnly ? all.where((t) => t.status == TicketStatus.open).toList() : all;
        if (tickets.isEmpty) {
          return SupportEmpty(
            icon: Icons.inbox_outlined,
            title: openOnly ? 'No tickets waiting' : 'No tickets',
            subtitle: 'Nothing to answer right now.',
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: tickets.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, i) {
            final t = tickets[i];
            return SupportCard(
              onTap: () => context.push(Routes.adminSupportTicketPath(t.id)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(t.subject,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
                      ),
                      StatusPill(t.status.label, t.status.color),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text('${t.userName} · ${t.category.label}',
                      style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                  const SizedBox(height: 4),
                  Text(t.lastMessage,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: AppColors.textSecondary, fontSize: 12.5)),
                  const SizedBox(height: 4),
                  Text(supportDateTime(t.updatedAt),
                      style: const TextStyle(color: AppColors.textSecondary, fontSize: 11)),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _AppealList extends ConsumerWidget {
  final bool openOnly;
  const _AppealList({required this.openOnly});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(allAppealsProvider);
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator(strokeWidth: 2)),
      error: (e, _) => SupportEmpty(icon: Icons.cloud_off, title: 'Could not load appeals', subtitle: cleanError(e)),
      data: (all) {
        final appeals = openOnly ? all.where((a) => a.status.isOpen).toList() : all;
        if (appeals.isEmpty) {
          return SupportEmpty(
            icon: Icons.gavel_outlined,
            title: openOnly ? 'No appeals waiting' : 'No appeals',
            subtitle: 'Nothing to review right now.',
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: appeals.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, i) {
            final a = appeals[i];
            return SupportCard(
              onTap: () => context.push(Routes.adminAppealPath(a.id)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(a.targetLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
                      ),
                      StatusPill(a.status.label, a.status.color),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text('${a.appellantName} · ${a.type.label} · ${supportDateTime(a.createdAt)}',
                      style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
