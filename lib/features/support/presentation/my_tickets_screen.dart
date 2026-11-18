import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../routes/route_names.dart';
import '../models/support_models.dart';
import '../provider/support_provider.dart';
import '../widgets/support_widgets.dart';

class MyTicketsScreen extends ConsumerWidget {
  const MyTicketsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(myTicketsProvider);

    return Scaffold(
      backgroundColor: AppColors.backgroundDeep,
      appBar: supportAppBar('My support tickets'),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.purple,
        foregroundColor: Colors.white,
        onPressed: () => context.push(Routes.supportTicketCreate),
        icon: const Icon(Icons.add),
        label: const Text('New ticket'),
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator(strokeWidth: 2)),
        error: (e, _) => SupportEmpty(icon: Icons.cloud_off, title: 'Could not load tickets', subtitle: cleanError(e)),
        data: (tickets) {
          if (tickets.isEmpty) {
            return const SupportEmpty(
              icon: Icons.forum_outlined,
              title: 'No support tickets',
              subtitle: 'Tap New ticket if you need help.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
            itemCount: tickets.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              final t = tickets[i];
              return SupportCard(
                onTap: () => context.push(Routes.supportTicketPath(t.id)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(t.category.icon, size: 18, color: AppColors.textSecondary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(t.subject,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
                        ),
                        StatusPill(t.status.label, t.status.color),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(t.lastMessage,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: AppColors.textSecondary, fontSize: 12.5)),
                    const SizedBox(height: 6),
                    Text(supportDateTime(t.updatedAt),
                        style: const TextStyle(color: AppColors.textSecondary, fontSize: 11)),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
