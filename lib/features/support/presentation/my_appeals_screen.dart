import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../routes/route_names.dart';
import '../models/support_models.dart';
import '../provider/support_provider.dart';
import '../widgets/support_widgets.dart';

class MyAppealsScreen extends ConsumerWidget {
  const MyAppealsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(myAppealsProvider);

    return Scaffold(
      backgroundColor: AppColors.backgroundDeep,
      appBar: supportAppBar('My appeals'),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator(strokeWidth: 2)),
        error: (e, _) => SupportEmpty(icon: Icons.cloud_off, title: 'Could not load appeals', subtitle: cleanError(e)),
        data: (appeals) {
          if (appeals.isEmpty) {
            return const SupportEmpty(
              icon: Icons.gavel_outlined,
              title: 'No appeals yet',
              subtitle: 'If a report of yours is closed, or your account or team is suspended, you can appeal from there.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: appeals.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              final a = appeals[i];
              return SupportCard(
                onTap: () => context.push(Routes.appealPath(a.id)),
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
                    Text('${a.type.label} · ${supportDateTime(a.createdAt)}',
                        style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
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
