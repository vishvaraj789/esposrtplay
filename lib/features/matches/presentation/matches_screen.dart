import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../routes/route_names.dart';
import '../models/match_model.dart';
import '../provider/match_provider.dart';
import '../widgets/match_card.dart';

enum _MatchTab { upcoming, live, completed }

/// "My Matches": the matches the signed-in player is in, through any of their
/// teams or as a solo entrant, split into Upcoming, Live and Completed.
class MatchesScreen extends ConsumerStatefulWidget {
  /// Opens on the Completed tab (used by the Match History shortcuts).
  final bool openCompleted;

  const MatchesScreen({super.key, this.openCompleted = false});

  @override
  ConsumerState<MatchesScreen> createState() => _MatchesScreenState();
}

class _MatchesScreenState extends ConsumerState<MatchesScreen> {
  late var _tab = widget.openCompleted ? _MatchTab.completed : _MatchTab.live;

  List<MatchModel> _forTab(List<MatchModel> all) {
    switch (_tab) {
      case _MatchTab.upcoming:
        return all.where((m) => m.isUpcoming).toList()..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
      case _MatchTab.live:
        return all.where((m) => m.isLive).toList()..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
      case _MatchTab.completed:
      // Cancelled matches sit here too so nothing disappears from the player's history.
        return all.where((m) => m.isCompleted || m.isCancelled).toList()
          ..sort((a, b) => b.scheduledAt.compareTo(a.scheduledAt));
    }
  }

  @override
  Widget build(BuildContext context) {
    final matches = ref.watch(myMatchesProvider);
    final counts = matches.value;

    String tabLabel(String name, bool Function(MatchModel) test) {
      final n = counts?.where(test).length;
      return n == null || n == 0 ? name : '$name ($n)';
    }

    return Scaffold(
      backgroundColor: AppColors.backgroundDark,
      appBar: AppBar(backgroundColor: AppColors.backgroundDark, title: const Text('My Matches')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: SegmentedButton<_MatchTab>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: _MatchTab.upcoming, label: Text(tabLabel('Upcoming', (m) => m.isUpcoming))),
              ButtonSegment(value: _MatchTab.live, label: Text(tabLabel('Live', (m) => m.isLive))),
              ButtonSegment(
                value: _MatchTab.completed,
                label: Text(tabLabel('Completed', (m) => m.isCompleted || m.isCancelled)),
              ),
            ],
            selected: {_tab},
            onSelectionChanged: (value) => setState(() => _tab = value.first),
          ),
        ),
        Expanded(
          child: matches.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => _Message(icon: Icons.error_outline, text: 'Could not load matches\n$error'),
            data: (all) {
              final items = _forTab(all);
              if (items.isEmpty) {
                return _Message(
                  icon: Icons.sports_esports_outlined,
                  text: switch (_tab) {
                    _MatchTab.upcoming => 'No upcoming matches.\nJoin a tournament to get your schedule.',
                    _MatchTab.live => 'No live matches right now',
                    _MatchTab.completed => 'No completed matches yet',
                  },
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, index) => MatchCard(
                  match: items[index],
                  onTap: () => context.push(Routes.matchDetailsPath(items[index].id)),
                ),
              );
            },
          ),
        ),
      ]),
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