import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../admin/models/match_admin_model.dart';
import '../../admin/provider/match_admin_provider.dart';
import '../models/match_result.dart';
import '../models/scoring_rules.dart';
import '../provider/results_provider.dart';

class _TeamRow {
  final AssignedTeam team;
  final TextEditingController placement;
  final TextEditingController kills;
  final TextEditingController bonus;

  _TeamRow(this.team, ResultEntry? saved)
      : placement = TextEditingController(text: saved == null ? '' : '${saved.placement}'),
        kills = TextEditingController(text: saved == null ? '' : '${saved.kills}'),
        bonus = TextEditingController(text: saved == null ? '0' : '${saved.bonusPoints}');

  void dispose() {
    placement.dispose();
    kills.dispose();
    bonus.dispose();
  }
}

/// Admin enters placement, kills and any bonus per team. Points shown here are
/// a preview from the tournament's stored rules; the repository recalculates
/// them when saving.
class AdminMatchResultsScreen extends ConsumerStatefulWidget {
  final String matchId;
  const AdminMatchResultsScreen({super.key, required this.matchId});

  @override
  ConsumerState<AdminMatchResultsScreen> createState() => _AdminMatchResultsScreenState();
}

class _AdminMatchResultsScreenState extends ConsumerState<AdminMatchResultsScreen> {
  final Map<String, _TeamRow> _rows = {};
  bool _seeded = false;

  @override
  void dispose() {
    for (final r in _rows.values) {
      r.dispose();
    }
    super.dispose();
  }

  void _seed(ManagedMatch m, MatchResult? saved) {
    if (_seeded) return;
    _seeded = true;
    for (final t in m.teams) {
      final entry = saved?.entries.where((e) => e.teamId == t.teamId).firstOrNull;
      _rows[t.teamId] = _TeamRow(t, entry);
    }
  }

  List<ResultInput> _inputs() => [
    for (final r in _rows.values)
      ResultInput(
        teamId: r.team.teamId,
        teamName: r.team.teamName,
        placement: int.tryParse(r.placement.text.trim()),
        kills: int.tryParse(r.kills.text.trim()),
        bonus: r.bonus.text.trim().isEmpty ? 0 : int.tryParse(r.bonus.text.trim()),
      ),
  ];

  Future<void> _save(bool publish) async {
    final error = await ref.read(resultsActionsControllerProvider.notifier).save(
      matchId: widget.matchId,
      inputs: _inputs(),
      publish: publish,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      backgroundColor: error == null ? AppColors.success : AppColors.danger,
      content: Text(error ?? (publish ? 'Results published and leaderboard updated' : 'Draft saved')),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final matchAsync = ref.watch(managedMatchProvider(widget.matchId));
    final resultAsync = ref.watch(matchResultProvider(widget.matchId));
    final busy = ref.watch(resultsActionsControllerProvider).isLoading;

    return Scaffold(
      backgroundColor: AppColors.backgroundDark,
      appBar: AppBar(backgroundColor: AppColors.backgroundDark, elevation: 0, title: const Text('Match Results')),
      body: matchAsync.when(
        loading: () => const Center(child: CircularProgressIndicator(color: AppColors.secondary)),
        error: (e, _) => _message('Could not load match: $e', error: true),
        data: (m) {
          if (m == null) return _message('Match not found');
          if (m.status != MatchStatus.completed) {
            return _message('Results can be entered once the match is completed.');
          }
          if (resultAsync.isLoading) {
            return const Center(child: CircularProgressIndicator(color: AppColors.secondary));
          }
          if (resultAsync.hasError) return _message('Could not load results: ${resultAsync.error}', error: true);

          final rulesAsync = ref.watch(scoringRulesProvider(m.tournamentId));
          if (rulesAsync.isLoading) {
            return const Center(child: CircularProgressIndicator(color: AppColors.secondary));
          }
          final rules = rulesAsync.value ?? ScoringRules.freeFireMax;

          final saved = resultAsync.value;
          _seed(m, saved);
          final published = saved?.published == true;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _header(m, published),
              const SizedBox(height: 12),
              for (final r in _rows.values) ...[
                _teamCard(r, rules),
                const SizedBox(height: 10),
              ],
              const SizedBox(height: 6),
              OutlinedButton.icon(
                onPressed: busy ? null : () => _save(false),
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
                icon: const Icon(Icons.save_outlined),
                label: Text(published ? 'Unpublish & save as draft' : 'Save draft'),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: busy ? null : () => _save(true),
                style: FilledButton.styleFrom(backgroundColor: AppColors.primary, minimumSize: const Size.fromHeight(46)),
                icon: busy
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.publish),
                label: Text(published ? 'Update published results' : 'Calculate & publish'),
              ),
              const SizedBox(height: 24),
            ],
          );
        },
      ),
    );
  }

  Widget _message(String text, {bool error = false}) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Text(text,
          textAlign: TextAlign.center,
          style: TextStyle(color: error ? Colors.redAccent : AppColors.textSecondary)),
    ),
  );

  Widget _header(ManagedMatch m, bool published) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppColors.hairline),
    ),
    child: Row(children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(m.label, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text('Give each team a unique placement (1 = winner), its kills and any bonus or penalty points.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
        ]),
      ),
      const SizedBox(width: 10),
      Icon(published ? Icons.check_circle : Icons.edit_note,
          color: published ? AppColors.green : AppColors.textSecondary),
    ]),
  );

  Widget _teamCard(_TeamRow r, ScoringRules rules) {
    final placement = int.tryParse(r.placement.text.trim());
    final kills = int.tryParse(r.kills.text.trim());
    final bonus = int.tryParse(r.bonus.text.trim()) ?? 0;
    final score = (placement != null && kills != null)
        ? rules.calculate(placement: placement, kills: kills, bonus: bonus)
        : null;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.hairline),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(r.team.teamName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: _numField(r.placement, 'Placement', digitsOnly: true)),
          const SizedBox(width: 8),
          Expanded(child: _numField(r.kills, 'Kills', digitsOnly: true)),
          const SizedBox(width: 8),
          Expanded(child: _numField(r.bonus, 'Bonus')),
        ]),
        const SizedBox(height: 10),
        Text(
          score == null
              ? 'Enter placement and kills to preview points'
              : 'Placement ${score.placementPoints} + Kills ${score.killPoints} + Bonus ${score.bonusPoints} = ${score.total} pts',
          style: TextStyle(
            color: score == null ? AppColors.textSecondary : AppColors.gold,
            fontSize: 12.5,
            fontWeight: score == null ? FontWeight.w400 : FontWeight.w700,
          ),
        ),
      ]),
    );
  }

  Widget _numField(TextEditingController c, String label, {bool digitsOnly = false}) => TextField(
    controller: c,
    onChanged: (_) => setState(() {}),
    keyboardType: TextInputType.numberWithOptions(signed: !digitsOnly),
    inputFormatters: [FilteringTextInputFormatter.allow(digitsOnly ? RegExp(r'[0-9]') : RegExp(r'[-0-9]'))],
    style: const TextStyle(color: Colors.white),
    decoration: InputDecoration(
      labelText: label,
      labelStyle: TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
      isDense: true,
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: AppColors.hairline)),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.secondary)),
    ),
  );
}