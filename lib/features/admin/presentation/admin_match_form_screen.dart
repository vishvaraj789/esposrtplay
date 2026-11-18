import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../routes/route_names.dart';
import '../models/match_admin_model.dart';
import '../provider/match_admin_provider.dart';
import '../provider/tournament_admin_provider.dart';
import '../widgets/match_admin_widgets.dart';

/// Team limits per match type.
///  - Battle Royale: up to 12 teams
///  - Clash Squad:   exactly 2 teams (4 vs 4)
///  - Lone Wolf:     1 vs 1 (exactly 2 players)
///  - Custom Room:   2 to 12 teams
class _MatchRule {
  final int minTeams;
  final int maxTeams;
  final String? lockedMode; // null = admin may choose
  final String unit; // 'teams' or 'players'
  final String hint;
  const _MatchRule(this.minTeams, this.maxTeams, this.lockedMode, this.unit, this.hint);
  bool get exact => minTeams == maxTeams;
}

const _kMatchRules = <String, _MatchRule>{
  'Battle Royale': _MatchRule(2, 12, null, 'teams', 'Up to 12 teams'),
  'Clash Squad': _MatchRule(2, 2, 'clashSquad', 'teams', '2 teams (4 vs 4)'),
  'Lone Wolf': _MatchRule(2, 2, 'solo', 'players', '1 vs 1 (2 players)'),
  'Custom Room': _MatchRule(2, 12, null, 'teams', '2 to 12 teams'),
};

/// Keeps the existing `AdminMatchCreateScreen` route working.
class AdminMatchCreateScreen extends StatelessWidget {
  const AdminMatchCreateScreen({super.key});

  @override
  Widget build(BuildContext context) => const AdminMatchFormScreen();
}

/// Create (matchId == null) or edit an upcoming match.
class AdminMatchFormScreen extends ConsumerStatefulWidget {
  final String? matchId;
  const AdminMatchFormScreen({super.key, this.matchId});

  @override
  ConsumerState<AdminMatchFormScreen> createState() => _AdminMatchFormScreenState();
}

class _AdminMatchFormScreenState extends ConsumerState<AdminMatchFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _number = TextEditingController();
  final _map = TextEditingController();
  final _roomId = TextEditingController();
  final _password = TextEditingController();

  String? _tournamentId;
  String _matchType = kMatchTypes.first;
  String _mode = 'squad';
  DateTime? _date;
  TimeOfDay? _time;
  Set<String> _selectedTeams = {};
  bool _showPassword = false;
  bool _loadedForEdit = false;

  bool get _editing => widget.matchId != null;

  @override
  void dispose() {
    _number.dispose();
    _map.dispose();
    _roomId.dispose();
    _password.dispose();
    super.dispose();
  }

  DateTime? get _scheduledAt =>
      (_date == null || _time == null) ? null : DateTime(_date!.year, _date!.month, _date!.day, _time!.hour, _time!.minute);

  _MatchRule? get _rule => _kMatchRules[_matchType];

  /// Locks the mode when the match type fixes it, and keeps Clash Squad
  /// mode for the Clash Squad match type only.
  void _normaliseMode() {
    final rule = _rule;
    if (rule == null) return;
    if (rule.lockedMode != null) {
      _mode = rule.lockedMode!;
    } else if (_mode == 'clashSquad') {
      _mode = 'squad';
    }
  }

  void _applyMatchType(String? type) {
    if (type == null) return;
    setState(() {
      _matchType = type;
      _normaliseMode();
      final max = _rule?.maxTeams;
      if (max != null && _selectedTeams.length > max) {
        _selectedTeams = _selectedTeams.take(max).toSet();
      }
    });
  }

  List<String> get _typeOptions => kMatchTypes.contains(_matchType) ? kMatchTypes : [...kMatchTypes, _matchType];

  void _onTournamentChanged(String? id) {
    final tournaments = ref.read(allTournamentsAdminProvider).value ?? const [];
    final t = tournaments.where((x) => x.id == id).firstOrNull;
    final all = ref.read(allManagedMatchesProvider).value ?? const <ManagedMatch>[];
    final existing = all.where((m) => m.tournamentId == id).map((m) => m.matchNumber ?? 0);
    final next = existing.isEmpty ? 1 : existing.reduce((a, b) => a > b ? a : b) + 1;

    setState(() {
      _tournamentId = id;
      _selectedTeams = {};
      _number.text = next.toString();
      if (t != null) {
        _matchType = t.matchType.isEmpty ? kMatchTypes.first : t.matchType;
        _mode = t.mode.name;
        _normaliseMode();
        if (_map.text.trim().isEmpty) _map.text = t.map;
      }
    });
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: _time ?? TimeOfDay.now());
    if (picked != null) setState(() => _time = picked);
  }

  Future<void> _submit(List<AssignedTeam> teamOptions) async {
    if (!_formKey.currentState!.validate()) return;
    final when = _scheduledAt;
    if (when == null) {
      _snack('Pick a date and a start time.');
      return;
    }

    final controller = ref.read(matchAdminActionsControllerProvider.notifier);

    if (_editing) {
      final error = await controller.update(
        matchId: widget.matchId!,
        matchNumber: int.parse(_number.text.trim()),
        matchType: _matchType,
        mode: _mode,
        map: _map.text,
        scheduledAt: when,
      );
      if (!mounted) return;
      if (error != null) return _snack(error);
      _snack('Match updated');
      context.pop();
      return;
    }

    if (_tournamentId == null) return _snack('Choose a tournament.');
    final teams = teamOptions.where((t) => _selectedTeams.contains(t.teamId)).toList();
    final rule = _rule;
    if (rule != null) {
      if (rule.exact && teams.length != rule.maxTeams) {
        return _snack('$_matchType needs exactly ${rule.maxTeams} ${rule.unit}. You picked ${teams.length}.');
      }
      if (!rule.exact && (teams.length < rule.minTeams || teams.length > rule.maxTeams)) {
        return _snack('$_matchType needs ${rule.minTeams} to ${rule.maxTeams} ${rule.unit}. You picked ${teams.length}.');
      }
    }

    final result = await controller.create(
      tournamentId: _tournamentId!,
      matchNumber: int.parse(_number.text.trim()),
      matchType: _matchType,
      mode: _mode,
      map: _map.text,
      scheduledAt: when,
      teams: teams,
      roomId: _roomId.text,
      roomPassword: _password.text,
    );
    if (!mounted) return;
    if (result.error != null) return _snack(result.error!);
    // Replace the form with the manage screen so Back returns to the list.
    context.pushReplacement(Routes.adminMatchManagePath(result.id!));
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final busy = ref.watch(matchAdminActionsControllerProvider).isLoading;
    final tournamentsAsync = ref.watch(allTournamentsAdminProvider);
    final teamsAsync = _tournamentId == null ? null : ref.watch(approvedTeamsProvider(_tournamentId!));
    final teamOptions = teamsAsync?.value ?? const <AssignedTeam>[];

    if (_editing && !_loadedForEdit) {
      final m = ref.watch(managedMatchProvider(widget.matchId!)).value;
      if (m != null) {
        _loadedForEdit = true;
        _tournamentId = m.tournamentId;
        _number.text = (m.matchNumber ?? 1).toString();
        _map.text = m.map;
        _matchType = m.matchType;
        _mode = m.mode;
        _date = DateTime(m.scheduledAt.year, m.scheduledAt.month, m.scheduledAt.day);
        _time = TimeOfDay(hour: m.scheduledAt.hour, minute: m.scheduledAt.minute);
      }
    }

    final lockedMode = _rule?.lockedMode;
    final baseModes = lockedMode != null ? [lockedMode] : kMatchModes.where((m) => m != 'clashSquad').toList();
    final modeOptions = [...baseModes, if (!baseModes.contains(_mode)) _mode];

    final tournamentName =
        (tournamentsAsync.value ?? const []).where((t) => t.id == _tournamentId).firstOrNull?.name ?? '';

    return Scaffold(
      backgroundColor: AppColors.backgroundDark,
      appBar: AppBar(
        backgroundColor: AppColors.backgroundDark,
        elevation: 0,
        title: Text(_editing ? 'Edit Match' : 'Create Match'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_editing)
              _ReadOnlyField(label: 'Tournament', value: tournamentName.isEmpty ? '...' : tournamentName)
            else
              tournamentsAsync.when(
                loading: () => const LinearProgressIndicator(),
                error: (e, _) => Text('Could not load tournaments: $e', style: const TextStyle(color: Colors.redAccent)),
                data: (items) => _dropdown<String>(
                  label: 'Tournament',
                  value: _tournamentId,
                  items: items.map((t) => DropdownMenuItem(value: t.id, child: Text(t.name))).toList(),
                  onChanged: _onTournamentChanged,
                  validator: (v) => v == null ? 'Required' : null,
                ),
              ),
            const SizedBox(height: 14),
            _textField(
              controller: _number,
              label: 'Match number',
              keyboardType: TextInputType.number,
              validator: (v) {
                final n = int.tryParse((v ?? '').trim());
                return (n == null || n < 1) ? 'Enter a number, 1 or higher' : null;
              },
            ),
            const SizedBox(height: 14),
            _dropdown<String>(
              label: 'Match type',
              value: _matchType,
              items: _typeOptions.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
              onChanged: _applyMatchType,
            ),
            if (_rule != null)
              Padding(
                padding: const EdgeInsets.only(top: 6, left: 4),
                child: Text(_rule!.hint, style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
              ),
            const SizedBox(height: 14),
            _dropdown<String>(
              label: 'Mode',
              value: _mode,
              items: modeOptions.map((m) => DropdownMenuItem(value: m, child: Text(modeLabel(m)))).toList(),
              onChanged: (v) => setState(() => _mode = v ?? _mode),
            ),
            const SizedBox(height: 14),
            _textField(
              controller: _map,
              label: 'Map',
              hint: 'Bermuda',
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickDate,
                    icon: const Icon(Icons.calendar_today, size: 16),
                    label: Text(_date == null ? 'Date' : '${_date!.day}/${_date!.month}/${_date!.year}'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickTime,
                    icon: const Icon(Icons.access_time, size: 16),
                    label: Text(_time == null ? 'Start time' : _time!.format(context)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const _ReadOnlyField(label: 'Status', value: 'Upcoming (use Start / End / Cancel on the match screen)'),
            if (!_editing && _tournamentId != null) ...[
              const SizedBox(height: 18),
              Text(
                  'Teams (approved registrations only)${_rule == null ? '' : ' · ${_selectedTeams.length}/${_rule!.maxTeams} selected'}',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              if (teamsAsync != null && teamsAsync.isLoading) const LinearProgressIndicator(),
              TeamSelector(
                options: teamOptions,
                selected: _selectedTeams,
                onChanged: (s) {
                  final max = _rule?.maxTeams;
                  if (max != null && s.length > max) {
                    _snack('$_matchType allows at most $max ${_rule!.unit}.');
                    return;
                  }
                  setState(() => _selectedTeams = s);
                },
              ),
            ],
            if (!_editing) ...[
              const SizedBox(height: 18),
              Text('Room details (optional, hidden until you publish)',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              _textField(controller: _roomId, label: 'Room ID'),
              const SizedBox(height: 12),
              _textField(
                controller: _password,
                label: 'Room password',
                obscure: !_showPassword,
                suffix: IconButton(
                  icon: Icon(_showPassword ? Icons.visibility_off : Icons.visibility, color: AppColors.textSecondary),
                  onPressed: () => setState(() => _showPassword = !_showPassword),
                ),
              ),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: busy ? null : () => _submit(teamOptions),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                minimumSize: const Size.fromHeight(48),
              ),
              child: busy
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(_editing ? 'Save changes' : 'Create match'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dropdown<T>({
    required String label,
    required T? value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
    String? Function(T?)? validator,
  }) {
    return DropdownButtonFormField<T>(
      value: value,
      items: items,
      onChanged: onChanged,
      validator: validator,
      isExpanded: true,
      dropdownColor: AppColors.surfaceDark,
      style: const TextStyle(color: Colors.white),
      decoration: _decoration(label),
    );
  }

  Widget _textField({
    required TextEditingController controller,
    required String label,
    String? hint,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
    bool obscure = false,
    Widget? suffix,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      obscureText: obscure,
      validator: validator,
      style: const TextStyle(color: Colors.white),
      decoration: _decoration(label, hint: hint).copyWith(suffixIcon: suffix),
    );
  }

  InputDecoration _decoration(String label, {String? hint}) => InputDecoration(
    labelText: label,
    hintText: hint,
    labelStyle: const TextStyle(color: Colors.white70),
    hintStyle: TextStyle(color: AppColors.textSecondary),
    filled: true,
    fillColor: AppColors.surfaceDark,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
  );
}

class _ReadOnlyField extends StatelessWidget {
  final String label;
  final String value;
  const _ReadOnlyField({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(color: AppColors.surfaceDark, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: AppColors.textSecondary, fontSize: 11.5)),
          const SizedBox(height: 2),
          Text(value, style: const TextStyle(color: Colors.white)),
        ],
      ),
    );
  }
}