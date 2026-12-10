import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/app_dialog.dart';
import '../../../routes/route_names.dart';
import '../../auth/provider/auth_provider.dart';
import '../../support/models/support_models.dart';
import '../model/tournament_model.dart';
import '../provider/tournament_provider.dart';
import '../widgets/tournament_list_card.dart';

const _kBg = Color(0xFF0B0C12);
const _kCard = Color(0xFF171821);
const _kHairline = Color(0xFF2A2C38);
const _kTextSecondary = Color(0xFF9CA0AF);
const _kGreen = Color(0xFF3DDC84);
const _kRed = Color(0xFFE23744);

String _clean(Object? e) => (e?.toString() ?? 'Something went wrong').replaceFirst('Exception: ', '');

/// Confirmation and tracking for one registration: status, what happens next,
/// the entry's details and roster, and cancelling while the window allows.
class RegistrationDetailsScreen extends ConsumerWidget {
  final String tournamentId;
  final String registrationId;

  /// True right after registering: shows a "submitted" confirmation header.
  final bool isNew;

  const RegistrationDetailsScreen({
    super.key,
    required this.tournamentId,
    required this.registrationId,
    this.isNew = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = (tournamentId: tournamentId, regId: registrationId);
    final tournament = ref.watch(tournamentDetailProvider(tournamentId)).value;
    final regAsync = ref.watch(registrationProvider(key));
    final roster = ref.watch(rosterProvider(key)).value ?? const <RosterMember>[];

    return Scaffold(
      backgroundColor: _kBg,
      appBar: AppBar(
        backgroundColor: _kBg,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text('Registration', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: regAsync.when(
        loading: () => const Center(child: CircularProgressIndicator(strokeWidth: 2)),
        error: (e, _) => Center(child: Text(_clean(e), style: const TextStyle(color: _kTextSecondary))),
        data: (reg) {
          if (reg == null) {
            return const Center(
              child: Text('Registration not found', style: TextStyle(color: _kTextSecondary)),
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
            children: [
              _StatusBanner(reg: reg, isNew: isNew),
              const SizedBox(height: 14),
              _Timeline(reg: reg),
              const SizedBox(height: 14),
              _DetailsCard(reg: reg, tournament: tournament, tournamentId: tournamentId),
              if (roster.isNotEmpty) ...[
                const SizedBox(height: 14),
                _RosterCard(tournamentId: tournamentId, reg: reg, roster: roster),
              ],
              if (tournament != null) ...[
                const SizedBox(height: 14),
                _CancelSection(reg: reg, tournament: tournament),
              ],
              if (reg.status == RegistrationStatus.rejected) ...[
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: () => context.push(Routes.supportTicketCreatePath(
                    category: TicketCategory.tournament.name,
                    subject: 'Rejected registration: ${tournament?.name ?? tournamentId}',
                  )),
                  icon: const Icon(Icons.support_agent, size: 18),
                  label: const Text('Contact support about this'),
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  final TeamRegistration reg;
  final bool isNew;
  const _StatusBanner({required this.reg, required this.isNew});

  @override
  Widget build(BuildContext context) {
    final style = registrationStatusStyle(reg);

    IconData icon;
    String title;
    String body;
    switch (reg.status) {
      case RegistrationStatus.pending:
        icon = isNew ? Icons.check_circle : Icons.hourglass_top;
        title = isNew ? 'Registration submitted' : 'Awaiting approval';
        body = 'The organisers are reviewing your entry. This page updates by itself, '
            'so you can come back any time to check.';
      case RegistrationStatus.approved:
        icon = Icons.verified;
        title = "You're in!";
        body = 'Your entry is approved. Room details appear closer to the start time.';
      case RegistrationStatus.rejected:
        icon = Icons.cancel;
        title = 'Registration rejected';
        body = '${(reg.statusReason ?? '').trim().isEmpty ? 'The organisers did not accept this entry.' : reg.statusReason!.trim()}';
      case RegistrationStatus.cancelled:
        icon = Icons.do_not_disturb_on;
        title = 'Registration cancelled';
        body = '${(reg.statusReason ?? '').trim().isEmpty ? 'This entry was cancelled.' : reg.statusReason!.trim()}';
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: style.color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: style.color.withValues(alpha: 0.5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: style.color, size: 30),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(body, style: const TextStyle(color: _kTextSecondary, fontSize: 13, height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Timeline extends StatelessWidget {
  final TeamRegistration reg;
  const _Timeline({required this.reg});

  @override
  Widget build(BuildContext context) {
    final status = reg.status;
    final decided = status != RegistrationStatus.pending;

    final steps = <({String title, String subtitle, bool done, Color color})>[
      (title: 'Registered', subtitle: formatDateTime(reg.registeredAt), done: true, color: _kGreen),
      (
      title: decided ? 'Reviewed' : 'Under review',
      subtitle: decided ? 'The organisers made a decision' : 'Waiting for the organisers',
      done: decided,
      color: decided ? _kGreen : _kTextSecondary,
      ),
      switch (status) {
        RegistrationStatus.approved => (title: 'Approved', subtitle: 'You are in the tournament', done: true, color: _kGreen),
        RegistrationStatus.rejected => (title: 'Rejected', subtitle: 'Not accepted', done: true, color: _kRed),
        RegistrationStatus.cancelled => (title: 'Cancelled', subtitle: 'Entry withdrawn', done: true, color: _kTextSecondary),
        RegistrationStatus.pending => (title: 'Decision', subtitle: 'Not decided yet', done: false, color: _kTextSecondary),
      },
    ];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _kCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _kHairline),
      ),
      child: Column(
        children: [
          for (var i = 0; i < steps.length; i++)
            Padding(
              padding: EdgeInsets.only(bottom: i == steps.length - 1 ? 0 : 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(steps[i].done ? Icons.check_circle : Icons.radio_button_unchecked,
                      color: steps[i].color, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(steps[i].title,
                            style: TextStyle(
                              color: steps[i].done ? Colors.white : _kTextSecondary,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            )),
                        Text(steps[i].subtitle, style: const TextStyle(color: _kTextSecondary, fontSize: 12)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _DetailsCard extends StatelessWidget {
  final TeamRegistration reg;
  final Tournament? tournament;
  final String tournamentId;
  const _DetailsCard({required this.reg, required this.tournament, required this.tournamentId});

  @override
  Widget build(BuildContext context) {
    final ref = reg.teamId.length > 8 ? reg.teamId.substring(0, 8) : reg.teamId;

    final rows = <(String, String)>[
      ('Reference', ref.toUpperCase()),
      ('Tournament', tournament?.name ?? '—'),
      if (tournament != null) ('Mode', modeLabel(tournament!.mode)),
      if (tournament != null) ('Starts', formatDateTime(tournament!.startTime)),
      (reg.isSolo ? 'Player' : 'Team', reg.teamName),
      ('Entry fee', reg.entryFee > 0 ? '\u20B9${reg.entryFee % 1 == 0 ? reg.entryFee.toInt() : reg.entryFee}' : 'Free'),
    ];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _kCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _kHairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Details', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          for (final (label, value) in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(label, style: const TextStyle(color: _kTextSecondary, fontSize: 12.5)),
                  const SizedBox(width: 16),
                  Flexible(
                    child: Text(value,
                        textAlign: TextAlign.right,
                        style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _RosterCard extends ConsumerStatefulWidget {
  final String tournamentId;
  final TeamRegistration reg;
  final List<RosterMember> roster;
  const _RosterCard({required this.tournamentId, required this.reg, required this.roster});

  @override
  ConsumerState<_RosterCard> createState() => _RosterCardState();
}

class _RosterCardState extends ConsumerState<_RosterCard> {
  static const _kAmber = Color(0xFFFFC24B);
  bool _refreshing = false;

  bool get _missing => widget.roster.any((m) => m.freeFireUid.trim().isEmpty);

  bool get _isOwner {
    final uid = ref.read(authStateProvider).value?.uid;
    return widget.reg.captainUid == null || widget.reg.captainUid == uid;
  }

  @override
  void initState() {
    super.initState();
    // Teammates may have added their UID since registering: pick it up once.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _missing && _isOwner) _refresh(auto: true);
    });
  }

  Future<void> _refresh({bool auto = false}) async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    try {
      await ref.read(tournamentRepositoryProvider).refreshRoster(
        tournamentId: widget.tournamentId,
        registrationId: widget.reg.teamId,
      );
    } catch (e) {
      if (!auto && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_clean(e))));
      }
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _kCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _kHairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Players', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          for (final m in widget.roster)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(m.nickname.isEmpty ? m.name : m.nickname,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
                  ),
                  const SizedBox(width: 12),
                  m.freeFireUid.trim().isEmpty
                      ? const Text('UID not added', style: TextStyle(color: _kAmber, fontSize: 12.5))
                      : Text('UID ${m.freeFireUid}',
                      style: const TextStyle(color: _kTextSecondary, fontSize: 12.5)),
                ],
              ),
            ),
          if (_missing && _isOwner) ...[
            const SizedBox(height: 8),
            const Text(
              'Some players have not added their Free Fire UID to their profile. '
                  'Ask them to add it, then refresh.',
              style: TextStyle(color: _kTextSecondary, fontSize: 12, height: 1.4),
            ),
            const SizedBox(height: 6),
            TextButton.icon(
              onPressed: _refreshing ? null : () => _refresh(),
              icon: _refreshing
                  ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.refresh, size: 16),
              label: const Text('Refresh UIDs'),
              style: TextButton.styleFrom(foregroundColor: _kGreen, padding: EdgeInsets.zero),
            ),
          ],
        ],
      ),
    );
  }
}

class _CancelSection extends ConsumerWidget {
  final TeamRegistration reg;
  final Tournament tournament;
  const _CancelSection({required this.reg, required this.tournament});

  Future<void> _cancel(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);

    final confirmed = await AppDialog.confirm(
      context,
      title: 'Cancel this registration?',
      message: 'Your slot is released. You can register again while registration is still open.',
      confirmText: 'Cancel registration',
    );
    if (confirmed != true) return;

    final ok = await ref
        .read(cancelRegistrationControllerProvider.notifier)
        .cancel(tournamentId: tournament.id, registrationId: reg.teamId);

    messenger.showSnackBar(SnackBar(
      content: Text(ok
          ? 'Registration cancelled.'
          : _clean(ref.read(cancelRegistrationControllerProvider).error)),
    ));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(authStateProvider).value?.uid;
    final active = reg.status == RegistrationStatus.pending || reg.status == RegistrationStatus.approved;
    final isOwner = reg.captainUid == null || reg.captainUid == uid;
    if (!active || !isOwner || tournament.status != TournamentStatus.upcoming) return const SizedBox.shrink();

    final cancelling = ref.watch(cancelRegistrationControllerProvider).isLoading;
    final deadline = formatDateTime(tournament.cancelDeadline);

    if (!tournament.canCancelNow) {
      return Text('Cancellation closed on $deadline.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: _kTextSecondary, fontSize: 12.5));
    }

    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          height: 48,
          child: OutlinedButton.icon(
            onPressed: cancelling ? null : () => _cancel(context, ref),
            icon: cancelling
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.close, size: 18),
            label: const Text('Cancel registration'),
            style: OutlinedButton.styleFrom(
              foregroundColor: _kRed,
              side: const BorderSide(color: _kRed),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'You can cancel until $deadline.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: _kTextSecondary, fontSize: 12),
        ),
      ],
    );
  }
}