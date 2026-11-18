import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../routes/route_names.dart';
import '../models/match_admin_model.dart';
import '../provider/match_admin_provider.dart';
import '../provider/tournament_admin_provider.dart';
import '../widgets/match_admin_widgets.dart';

class AdminMatchManageScreen extends ConsumerStatefulWidget {
  final String matchId;
  const AdminMatchManageScreen({super.key, required this.matchId});

  @override
  ConsumerState<AdminMatchManageScreen> createState() => _AdminMatchManageScreenState();
}

class _AdminMatchManageScreenState extends ConsumerState<AdminMatchManageScreen> {
  final _roomId = TextEditingController();
  final _password = TextEditingController();
  bool _showPassword = false;
  bool _roomLoaded = false;

  @override
  void dispose() {
    _roomId.dispose();
    _password.dispose();
    super.dispose();
  }

  MatchAdminActionsController get _actions => ref.read(matchAdminActionsControllerProvider.notifier);

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  /// Runs an action that returns an error message (null = success).
  Future<void> _run(Future<String?> Function() action, {required String success}) async {
    final error = await action();
    if (!mounted) return;
    _snack(error ?? success);
  }

  Future<bool> _confirm(String title, String message, String confirmLabel, {bool danger = false}) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(title, style: const TextStyle(color: Colors.white)),
        content: Text(message, style: TextStyle(color: AppColors.textSecondary)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Back')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: danger ? AppColors.danger : AppColors.primary),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _assignTeams(ManagedMatch m) async {
    final options = await ref.read(approvedTeamsProvider(m.tournamentId).future);
    if (!mounted) return;

    var selected = m.teams.map((t) => t.teamId).toSet();
    // Keep already-assigned teams visible even if their registration changed.
    final known = options.map((t) => t.teamId).toSet();
    final all = [...options, ...m.teams.where((t) => !known.contains(t.teamId))];

    final saved = await showModalBottomSheet<Set<String>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Assign teams',
                    style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text('Only approved registrations can be assigned.',
                    style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                const SizedBox(height: 8),
                Flexible(
                  child: SingleChildScrollView(
                    child: TeamSelector(
                      options: all,
                      selected: selected,
                      onChanged: (s) => setSheet(() => selected = s),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, selected),
                  style: FilledButton.styleFrom(backgroundColor: AppColors.primary, minimumSize: const Size.fromHeight(46)),
                  child: Text('Save (${selected.length} selected)'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (saved == null || !mounted) return;
    final teams = all.where((t) => saved.contains(t.teamId)).toList();
    await _run(() => _actions.assignTeams(m.id, teams), success: 'Teams updated');
  }

  Future<void> _publish(ManagedMatch m, RoomCredentials? creds) async {
    final id = _roomId.text.trim();
    final pw = _password.text.trim();
    if (id.isEmpty || pw.isEmpty) return _snack('Enter both a room ID and a password.');
    if (m.teams.isEmpty) return _snack('Assign at least one team first.');

    final again = creds?.published == true;
    final ok = await _confirm(
      again ? 'Re-publish room details?' : 'Publish room details?',
      'The room ID and password will be visible to the members of the ${m.teams.length} assigned '
          'team${m.teams.length == 1 ? '' : 's'}, and to nobody else.',
      again ? 'Re-publish' : 'Publish',
    );
    if (!ok) return;
    await _run(() => _actions.saveAndPublish(m.id, id, pw), success: 'Room details published');
  }

  Future<void> _changeStatus(ManagedMatch m, MatchStatus to) async {
    final (title, message, label, danger) = switch (to) {
      MatchStatus.live => ('Start match?', 'The match will be marked live.', 'Start', false),
      MatchStatus.completed => (
      'End match?',
      'The match will be marked completed and players lose access to the room details.',
      'End match',
      false
      ),
      _ => (
      'Cancel match?',
      'This cannot be undone. Players lose access to the room details.',
      'Cancel match',
      true
      ),
    };
    if (!await _confirm(title, message, label, danger: danger)) return;
    await _run(() => _actions.changeStatus(m.id, to), success: 'Match ${to.name}');
  }

  @override
  Widget build(BuildContext context) {
    final matchAsync = ref.watch(managedMatchProvider(widget.matchId));
    final roomAsync = ref.watch(matchRoomAdminProvider(widget.matchId));
    final busy = ref.watch(matchAdminActionsControllerProvider).isLoading;
    final tournaments = ref.watch(allTournamentsAdminProvider).value ?? const [];

    // Fill the credential fields once from what is saved.
    final creds = roomAsync.value;
    if (!_roomLoaded && roomAsync.hasValue) {
      _roomLoaded = true;
      if (creds != null) {
        _roomId.text = creds.roomId;
        _password.text = creds.roomPassword;
      }
    }

    return Scaffold(
      backgroundColor: AppColors.backgroundDark,
      appBar: AppBar(backgroundColor: AppColors.backgroundDark, elevation: 0, title: const Text('Manage Match')),
      body: matchAsync.when(
        loading: () => const Center(child: CircularProgressIndicator(color: AppColors.secondary)),
        error: (e, _) => Center(child: Text('Could not load match: $e', style: const TextStyle(color: Colors.redAccent))),
        data: (m) {
          if (m == null) {
            return Center(child: Text('Match not found', style: TextStyle(color: AppColors.textSecondary)));
          }
          final tournamentName = tournaments.where((t) => t.id == m.tournamentId).firstOrNull?.name ?? 'Unknown tournament';
          final roomEditable = m.isUpcoming || m.isLive;
          final transitions = kMatchTransitions[m.status] ?? const <MatchStatus>{};

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (m.hasLegacyCredentials) _legacyWarning(),
              _card([
                Row(children: [
                  Expanded(
                    child: Text(tournamentName,
                        style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
                  ),
                  MatchStatusBadge(status: m.status),
                ]),
                const SizedBox(height: 10),
                _info('Match', m.label),
                _info('Map', m.map.isEmpty ? 'TBA' : m.map),
                _info('Type', m.matchType),
                _info('Mode', modeLabel(m.mode)),
                _info('Starts', formatMatchTime(m.scheduledAt)),
                if (m.isUpcoming) ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: busy ? null : () => context.push(Routes.adminMatchEditPath(m.id)),
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: const Text('Edit details'),
                  ),
                ],
              ]),
              const SizedBox(height: 12),
              _card([
                Row(children: [
                  Expanded(
                    child: Text('Teams (${m.teams.length})',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                  ),
                  if (m.isUpcoming)
                    TextButton.icon(
                      onPressed: busy ? null : () => _assignTeams(m),
                      icon: const Icon(Icons.group_add_outlined, size: 18),
                      label: const Text('Assign'),
                    ),
                ]),
                if (m.teams.isEmpty)
                  Text('No teams assigned yet.', style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5))
                else
                  ...m.teams.map((t) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(children: [
                      Icon(Icons.shield_outlined, size: 15, color: AppColors.textSecondary),
                      const SizedBox(width: 8),
                      Expanded(child: Text(t.teamName, style: const TextStyle(color: Colors.white, fontSize: 13))),
                    ]),
                  )),
              ]),
              const SizedBox(height: 12),
              _roomCard(m, creds, roomEditable, busy),
              if (m.status == MatchStatus.completed) ...[
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: busy ? null : () => context.push(Routes.adminMatchResultsPath(m.id)),
                  style: FilledButton.styleFrom(backgroundColor: AppColors.primary, minimumSize: const Size.fromHeight(46)),
                  icon: const Icon(Icons.leaderboard_outlined),
                  label: const Text('Enter / edit results'),
                ),
              ],
              if (transitions.isNotEmpty) ...[
                const SizedBox(height: 16),
                if (transitions.contains(MatchStatus.live))
                  FilledButton.icon(
                    onPressed: busy ? null : () => _changeStatus(m, MatchStatus.live),
                    style: FilledButton.styleFrom(backgroundColor: AppColors.success, minimumSize: const Size.fromHeight(46)),
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Start match'),
                  ),
                if (transitions.contains(MatchStatus.completed))
                  FilledButton.icon(
                    onPressed: busy ? null : () => _changeStatus(m, MatchStatus.completed),
                    style: FilledButton.styleFrom(backgroundColor: AppColors.primary, minimumSize: const Size.fromHeight(46)),
                    icon: const Icon(Icons.flag_outlined),
                    label: const Text('End match'),
                  ),
                if (transitions.contains(MatchStatus.cancelled)) ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: busy ? null : () => _changeStatus(m, MatchStatus.cancelled),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.danger,
                      side: const BorderSide(color: AppColors.danger),
                      minimumSize: const Size.fromHeight(46),
                    ),
                    icon: const Icon(Icons.block),
                    label: const Text('Cancel match'),
                  ),
                ],
              ],
              const SizedBox(height: 24),
            ],
          );
        },
      ),
    );
  }

  Widget _roomCard(ManagedMatch m, RoomCredentials? creds, bool editable, bool busy) {
    if (!editable) {
      return _card([
        const Text('Room details', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Text(
          'Room details are removed from player access once a match ends or is cancelled.',
          style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
        ),
      ]);
    }

    final published = creds?.published == true;
    return _card([
      Row(children: [
        const Expanded(child: Text('Room details', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
        Icon(published ? Icons.lock_open : Icons.lock_outline,
            size: 16, color: published ? AppColors.green : AppColors.textSecondary),
        const SizedBox(width: 4),
        Text(
          published ? 'Published to ${creds!.recipientCount} players' : 'Hidden from players',
          style: TextStyle(color: published ? AppColors.green : AppColors.textSecondary, fontSize: 11.5),
        ),
      ]),
      const SizedBox(height: 12),
      _field(_roomId, 'Room ID'),
      const SizedBox(height: 10),
      _field(
        _password,
        'Room password',
        obscure: !_showPassword,
        suffix: IconButton(
          icon: Icon(_showPassword ? Icons.visibility_off : Icons.visibility, color: AppColors.textSecondary),
          onPressed: () => setState(() => _showPassword = !_showPassword),
        ),
      ),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(
          child: OutlinedButton(
            onPressed: busy
                ? null
                : () => _run(() => _actions.saveRoom(m.id, _roomId.text, _password.text), success: 'Room details saved'),
            child: const Text('Save'),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 2,
          child: FilledButton.icon(
            onPressed: busy ? null : () => _publish(m, creds),
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            icon: const Icon(Icons.send, size: 16),
            label: Text(published ? 'Re-publish' : 'Publish to teams'),
          ),
        ),
      ]),
      const SizedBox(height: 8),
      Text(
        published
            ? 'Saving changes updates what players see. Re-publish after team rosters change.'
            : 'Saved details stay private until you publish. Only members of assigned teams can see them.',
        style: TextStyle(color: AppColors.textSecondary, fontSize: 11.5),
      ),
    ]);
  }

  Widget _legacyWarning() {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.danger.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.danger.withValues(alpha: 0.5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.warning_amber_rounded, color: AppColors.danger, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'This match still has a room ID or password stored in its public document, readable by any signed-in user. '
                  'Run the credential migration once (see the integration notes).',
              style: const TextStyle(color: Colors.white, fontSize: 12.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _card(List<Widget> children) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.hairline),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
    );
  }

  Widget _info(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 80, child: Text(label, style: TextStyle(color: AppColors.textSecondary, fontSize: 13))),
          Expanded(child: Text(value, style: const TextStyle(color: Colors.white, fontSize: 13))),
        ],
      ),
    );
  }

  Widget _field(TextEditingController controller, String label, {bool obscure = false, Widget? suffix}) {
    return TextField(
      controller: controller,
      obscureText: obscure,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Colors.white70),
        filled: true,
        fillColor: AppColors.surfaceDark,
        suffixIcon: suffix,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
      ),
    );
  }
}