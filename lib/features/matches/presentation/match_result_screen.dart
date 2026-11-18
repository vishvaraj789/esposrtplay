import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../results/models/match_result.dart';
import '../../results/provider/results_provider.dart';
import '../models/match_model.dart';
import '../provider/match_provider.dart';

class MatchResultScreen extends ConsumerWidget {
  final String matchId;
  const MatchResultScreen({super.key, required this.matchId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final match = ref.watch(matchDetailProvider(matchId));
    return Scaffold(
      backgroundColor: AppColors.backgroundDark,
      appBar: AppBar(backgroundColor: AppColors.backgroundDark, title: const Text('Match Result')),
      body: match.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(child: Text('Could not load result: $error', style: const TextStyle(color: Colors.redAccent))),
        data: (item) => item == null
            ? const Center(child: Text('Match not found', style: TextStyle(color: Colors.white70)))
            : ListView(padding: const EdgeInsets.all(16), children: [
          _WinnerCard(match: item),
          if (item.resultPublished) ...[
            const SizedBox(height: 16),
            _ResultsTable(matchId: item.id),
          ],
        ]),
      ),
    );
  }
}

class _WinnerCard extends StatelessWidget {
  final MatchModel match;
  const _WinnerCard({required this.match});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: const Color(0xFF171821),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFFFC24B)),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.emoji_events, size: 58, color: Color(0xFFFFC24B)),
        const SizedBox(height: 16),
        Text(match.hasWinner ? 'Winner' : 'Result pending', style: const TextStyle(color: Colors.white54)),
        const SizedBox(height: 6),
        Text(match.winnerName ?? 'The result will be posted soon',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 22),
        Text(match.title, style: const TextStyle(color: Colors.white60)),
      ]),
    );
  }
}

/// Standings for the match. Only built once the public match document says the
/// result is published (drafts aren't readable by players).
class _ResultsTable extends ConsumerWidget {
  final String matchId;
  const _ResultsTable({required this.matchId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final result = ref.watch(matchResultProvider(matchId));
    return result.when(
      loading: () => const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
      error: (_, __) => const SizedBox.shrink(),
      data: (r) => r == null || !r.published ? const SizedBox.shrink() : _card(r),
    );
  }

  Widget _card(MatchResult r) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.hairline),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Standings', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        for (final e in r.entries) _row(e),
      ]),
    );
  }

  Widget _row(ResultEntry e) {
    final top = e.placement == 1;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(children: [
        SizedBox(
          width: 30,
          child: Text('#${e.placement}',
              style: TextStyle(color: top ? AppColors.gold : AppColors.textSecondary, fontWeight: FontWeight.w800)),
        ),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(e.teamName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text(
              'Placement ${e.placementPoints} + Kills ${e.killPoints} (${e.kills})'
                  '${e.bonusPoints != 0 ? ' + Bonus ${e.bonusPoints}' : ''}',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 11.5),
            ),
          ]),
        ),
        Text('${e.totalPoints} pts',
            style: TextStyle(color: top ? AppColors.gold : Colors.white, fontWeight: FontWeight.w800)),
      ]),
    );
  }
}