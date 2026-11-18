import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../routes/route_names.dart';
import '../models/match_admin_model.dart';
import '../provider/match_admin_provider.dart';
import '../provider/tournament_admin_provider.dart';
import '../widgets/match_admin_widgets.dart';

class AdminMatchesScreen extends ConsumerWidget {
  const AdminMatchesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tab = ref.watch(matchTabProvider);
    final counts = ref.watch(matchCountsProvider);
    final matchesAsync = ref.watch(matchesForTabProvider);
    final tournaments = ref.watch(allTournamentsAdminProvider).value ?? const [];
    final names = {for (final t in tournaments) t.id: t.name};

    return Scaffold(
      backgroundColor: AppColors.backgroundDark,
      appBar: AppBar(backgroundColor: AppColors.backgroundDark, elevation: 0, title: const Text('Matches')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(Routes.adminMatchCreate),
        icon: const Icon(Icons.add),
        label: const Text('Create'),
      ),
      body: Column(
        children: [
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              children: MatchStatus.values.map((s) {
                final selected = tab == s;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text('${statusLabel(s)} (${counts[s] ?? 0})'),
                    selected: selected,
                    onSelected: (_) => ref.read(matchTabProvider.notifier).setTab(s),
                    selectedColor: AppColors.primary,
                    backgroundColor: AppColors.card,
                    labelStyle: TextStyle(
                      color: selected ? Colors.white : AppColors.textSecondary,
                      fontSize: 12.5,
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          Expanded(
            child: matchesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator(color: AppColors.secondary)),
              error: (e, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text('Could not load matches: $e',
                      textAlign: TextAlign.center, style: const TextStyle(color: Colors.redAccent)),
                ),
              ),
              data: (matches) {
                if (matches.isEmpty) {
                  return Center(
                    child: Text('No ${tab.name} matches', style: TextStyle(color: AppColors.textSecondary)),
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
                  itemCount: matches.length,
                  itemBuilder: (context, i) {
                    final m = matches[i];
                    return ManagedMatchCard(
                      match: m,
                      tournamentName: names[m.tournamentId] ?? 'Unknown tournament',
                      onTap: () => context.push(Routes.adminMatchManagePath(m.id)),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}