import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../routes/route_names.dart';
import '../../auth/provider/auth_provider.dart';
import '../../profile/provider/profile_provider.dart';
import '../model/tournament_model.dart';
import '../provider/tournament_provider.dart';
import 'tournament_list_card.dart';

const _kBg = Color(0xFF11121A);
const _kCard = Color(0xFF171821);
const _kHairline = Color(0xFF2A2C38);
const _kTextSecondary = Color(0xFF9CA0AF);
const _kGreen = Color(0xFF3DDC84);
const _kRed = Color(0xFFE23744);
const _kOrange = Color(0xFFFF6A3D);
const _kPurple = Color(0xFF8B5CF6);

String _clean(Object? e) => (e?.toString() ?? 'Something went wrong').replaceFirst('Exception: ', '');

/// Opens the registration sheet: pick the entry (a team, or yourself in Solo),
/// see what would block it, then join.
Future<void> showRegistrationSheet(BuildContext context, Tournament tournament) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: _kBg,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (_) => RegistrationSheet(tournament: tournament),
  );
}

class RegistrationSheet extends ConsumerStatefulWidget {
  final Tournament tournament;
  const RegistrationSheet({super.key, required this.tournament});

  @override
  ConsumerState<RegistrationSheet> createState() => _RegistrationSheetState();
}

class _RegistrationSheetState extends ConsumerState<RegistrationSheet> {
  String? _pickedTeamId;

  Future<void> _join(String? teamId) async {
    final router = GoRouter.of(context);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    final regId = await ref
        .read(registerTeamControllerProvider.notifier)
        .register(tournamentId: widget.tournament.id, teamId: teamId);
    if (!mounted) return;

    if (regId == null) {
      messenger.showSnackBar(SnackBar(content: Text(_clean(ref.read(registerTeamControllerProvider).error))));
      ref.invalidate(registrationCheckProvider);
      return;
    }
    navigator.pop();
    router.push(Routes.registrationDetailsPath(widget.tournament.id, regId, isNew: true));
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.tournament;
    final solo = t.mode == TournamentMode.solo;
    final required = requiredPlayersFor(t.mode);
    final uid = ref.watch(authStateProvider).value?.uid;

    final teamsAsync = (solo || uid == null) ? null : ref.watch(userTeamsProvider(uid));
    final teams = teamsAsync?.value ?? const <Team>[];
    final captainTeams = teams.where((x) => x.captainUid == uid).toList();
    final selectedId = solo ? null : (_pickedTeamId ?? captainTeams.firstOrNull?.id);

    final canCheck = solo || selectedId != null;
    final check = canCheck
        ? ref.watch(registrationCheckProvider((tournamentId: t.id, teamId: selectedId)))
        : null;
    final registering = ref.watch(registerTeamControllerProvider).isLoading;

    final ready = check?.value?.eligible == true && !registering;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(18, 14, 18, 14 + MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(color: _kHairline, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 16),
              Text('Join ${t.name}',
                  style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(
                '${modeLabel(t.mode)} · ${solo ? 'Individual entry' : '$required players per team'}',
                style: const TextStyle(color: _kTextSecondary, fontSize: 12.5),
              ),
              const SizedBox(height: 18),

              if (solo)
                _SoloCard()
              else ...[
                const Text('Choose your team',
                    style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                if (teamsAsync != null && teamsAsync.isLoading && teams.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Center(child: CircularProgressIndicator(strokeWidth: 2, color: _kPurple)),
                  )
                else if (teams.isEmpty)
                  _NoTeam(required: required, onCreate: () {
                    Navigator.of(context).pop();
                    context.push(Routes.teamCreate);
                  })
                else
                  for (final team in teams)
                    _TeamTile(
                      team: team,
                      required: required,
                      isCaptain: team.captainUid == uid,
                      selected: team.id == selectedId,
                      onTap: team.captainUid == uid ? () => setState(() => _pickedTeamId = team.id) : null,
                    ),
              ],

              if (check != null) ...[
                const SizedBox(height: 14),
                _EligibilityPanel(
                  check: check,
                  onRetry: () => ref.invalidate(registrationCheckProvider),
                ),
              ],

              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: ready
                        ? const LinearGradient(colors: [Color(0xFFFF6A3D), Color(0xFFFF3D5A)])
                        : null,
                    color: ready ? null : _kCard,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: TextButton(
                    onPressed: ready ? () => _join(selectedId) : null,
                    child: registering
                        ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white),
                    )
                        : Text(
                      t.entryFee > 0 ? 'Join · ₹${t.entryFee.toStringAsFixed(0)}' : 'Join for free',
                      style: TextStyle(
                        color: ready ? Colors.white : _kTextSecondary,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SoloCard extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentUserProfileProvider).value;
    final nickname = (profile?.nickname ?? '').trim();
    final uid = (profile?.freeFireUid ?? '').trim();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _kCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _kHairline),
      ),
      child: Row(
        children: [
          const Icon(Icons.person, color: _kPurple, size: 26),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(nickname.isEmpty ? 'Add an in-game nickname' : 'You will play as $nickname',
                    style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(uid.isEmpty ? 'Free Fire UID missing' : 'Free Fire UID $uid',
                    style: const TextStyle(color: _kTextSecondary, fontSize: 12)),
              ],
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              context.push(Routes.profileEdit);
            },
            child: const Text('Edit'),
          ),
        ],
      ),
    );
  }
}

class _NoTeam extends StatelessWidget {
  final int required;
  final VoidCallback onCreate;
  const _NoTeam({required this.required, required this.onCreate});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _kCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _kHairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('You are not in a team yet. This tournament needs a team of $required players.',
              style: const TextStyle(color: _kTextSecondary, fontSize: 13, height: 1.4)),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: onCreate,
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Create a team'),
          ),
        ],
      ),
    );
  }
}

class _TeamTile extends StatelessWidget {
  final Team team;
  final int required;
  final bool isCaptain;
  final bool selected;
  final VoidCallback? onTap;

  const _TeamTile({
    required this.team,
    required this.required,
    required this.isCaptain,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final count = team.memberUids.length;
    final sizeOk = count == required;
    final String note;
    final Color noteColor;
    if (!isCaptain) {
      note = 'Only the captain can register this team';
      noteColor = _kTextSecondary;
    } else if (!sizeOk) {
      note = '$count of $required players. Needs exactly $required';
      noteColor = _kOrange;
    } else {
      note = '$count players';
      noteColor = _kTextSecondary;
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Opacity(
        opacity: isCaptain ? 1 : 0.55,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _kCard,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: selected ? _kPurple : _kHairline, width: selected ? 1.6 : 1),
            ),
            child: Row(
              children: [
                Icon(selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                    color: selected ? _kPurple : _kTextSecondary, size: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(team.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 2),
                      Text(note, style: TextStyle(color: noteColor, fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EligibilityPanel extends StatelessWidget {
  final AsyncValue<RegistrationCheck> check;
  final VoidCallback onRetry;
  const _EligibilityPanel({required this.check, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return check.when(
      loading: () => const _Panel(
        color: _kHairline,
        child: Row(
          children: [
            SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: _kPurple)),
            SizedBox(width: 12),
            Text('Checking eligibility…', style: TextStyle(color: _kTextSecondary, fontSize: 13)),
          ],
        ),
      ),
      error: (e, _) => _Panel(
        color: _kRed,
        child: Row(
          children: [
            Expanded(child: Text(_clean(e), style: const TextStyle(color: _kRed, fontSize: 13))),
            TextButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
      data: (c) {
        if (c.eligible) {
          return _Panel(
            color: _kGreen,
            child: Row(
              children: [
                const Icon(Icons.check_circle, color: _kGreen, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Ready to join',
                    style: const TextStyle(color: _kGreen, fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          );
        }
        return _Panel(
          color: _kRed,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Fix these before joining',
                  style: TextStyle(color: _kRed, fontSize: 13, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              for (final issue in c.issues)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 2),
                        child: Icon(Icons.error_outline, color: _kRed, size: 16),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(issue, style: const TextStyle(color: Colors.white, fontSize: 12.5, height: 1.35)),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _Panel extends StatelessWidget {
  final Color color;
  final Widget child;
  const _Panel({required this.color, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: child,
    );
  }
}