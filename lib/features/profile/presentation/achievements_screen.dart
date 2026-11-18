import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../auth/provider/auth_provider.dart';
import '../provider/profile_provider.dart';
import '../widgets/achievement_card.dart';

/// The signed-in player's achievements (users/{uid}/achievements), unlocked
/// ones first. Read-only: the app never writes achievements itself.
class AchievementsScreen extends ConsumerWidget {
  const AchievementsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(authStateProvider).value?.uid;

    return Scaffold(
      backgroundColor: AppColors.backgroundDark,
      appBar: AppBar(backgroundColor: AppColors.backgroundDark, title: const Text('Achievements')),
      body: uid == null
          ? const _Message(icon: Icons.lock_outline, text: 'Sign in to see your achievements')
          : ref.watch(achievementsProvider(uid)).when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => _Message(icon: Icons.error_outline, text: 'Could not load achievements\n$e'),
        data: (items) {
          if (items.isEmpty) {
            return const _Message(
              icon: Icons.emoji_events_outlined,
              text: 'No achievements yet.\nPlay matches and win tournaments to earn them.',
            );
          }
          final sorted = [...items]..sort((a, b) {
            if (a.unlocked != b.unlocked) return a.unlocked ? -1 : 1;
            return a.title.compareTo(b.title);
          });
          final unlocked = sorted.where((a) => a.unlocked).length;
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            itemCount: sorted.length + 1,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (_, i) {
              if (i == 0) {
                return Text(
                  '$unlocked of ${sorted.length} unlocked',
                  style: const TextStyle(color: Colors.white60, fontSize: 13),
                );
              }
              return AchievementCard(achievement: sorted[i - 1]);
            },
          );
        },
      ),
    );
  }
}

class _Message extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Message({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 42, color: Colors.white38),
        const SizedBox(height: 12),
        Text(text, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white60)),
      ]),
    ),
  );
}