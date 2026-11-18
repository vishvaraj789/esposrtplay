import 'dart:async';

import 'package:flutter/material.dart';

import '../model/tournament_model.dart';

const _kCard = Color(0xFF171821);
const _kHairline = Color(0xFF2A2C38);
const _kTextSecondary = Color(0xFF9CA0AF);
const _kGold = Color(0xFFFFC24B);
const _kGreen = Color(0xFF3DDC84);
const _kPurple = Color(0xFF8B5CF6);
const _kOrange = Color(0xFFFF6A3D);
const _kRed = Color(0xFFE23744);

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String modeLabel(TournamentMode mode) {
  switch (mode) {
    case TournamentMode.solo:
      return 'Solo';
    case TournamentMode.duo:
      return 'Duo';
    case TournamentMode.squad:
      return 'Squad';
    case TournamentMode.clashSquad:
      return 'Clash Squad';
  }
}

String formatDateTime(DateTime date) {
  final d = date.toLocal();
  final hour = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final minute = d.minute.toString().padLeft(2, '0');
  return '${d.day} ${_months[d.month - 1]}, $hour:$minute ${d.hour >= 12 ? 'PM' : 'AM'}';
}

/// Short label for a registration's state, shared by the list and details.
({String label, Color color}) registrationStatusStyle(TeamRegistration r) {
  switch (r.status) {
    case RegistrationStatus.pending:
      return (label: 'Awaiting approval', color: _kGold);
    case RegistrationStatus.approved:
      return (label: 'Approved', color: _kGreen);
    case RegistrationStatus.rejected:
      return (label: 'Rejected', color: _kRed);
    case RegistrationStatus.cancelled:
      return (label: 'Cancelled', color: _kTextSecondary);
  }
}

/// Days / Hr / Min pills counting down to [target]. Ticks every 20 seconds.
class TournamentCountdown extends StatefulWidget {
  final DateTime target;
  const TournamentCountdown({super.key, required this.target});

  @override
  State<TournamentCountdown> createState() => _TournamentCountdownState();
}

class _TournamentCountdownState extends State<TournamentCountdown> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final diff = widget.target.difference(DateTime.now());
    if (diff.isNegative) return const _Pill('Started', Colors.white, Colors.black87);

    final days = diff.inDays;
    final hours = diff.inHours % 24;
    final minutes = diff.inMinutes % 60;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Pill('$days Days', Colors.white, Colors.black87),
        const SizedBox(width: 6),
        _Pill('$hours Hr', Colors.white, Colors.black87),
        const SizedBox(width: 6),
        _Pill('$minutes Min', Colors.white, Colors.black87),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  final String text;
  final Color background;
  final Color foreground;
  const _Pill(this.text, this.background, this.foreground);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(14)),
      child: Text(text, style: TextStyle(color: foreground, fontSize: 11, fontWeight: FontWeight.w800)),
    );
  }
}

/// A tournament in the discovery list: mode and map, countdown, entry fee,
/// prize pool, slots, and the viewer's registration state.
class TournamentListCard extends StatelessWidget {
  final Tournament tournament;

  /// The viewer's registration for this tournament, if any.
  final TeamRegistration? registration;
  final VoidCallback? onTap;

  const TournamentListCard({super.key, required this.tournament, this.registration, this.onTap});

  bool get _canJoin =>
      registration == null &&
          tournament.status == TournamentStatus.upcoming &&
          !tournament.isFull &&
          tournament.isRegistrationOpen;

  String get _cta {
    final r = registration;
    if (r != null) {
      switch (r.status) {
        case RegistrationStatus.pending:
          return 'Registered · Awaiting approval';
        case RegistrationStatus.approved:
          return 'Registered · Approved';
        case RegistrationStatus.rejected:
          return 'Registration rejected';
        case RegistrationStatus.cancelled:
          break;
      }
    }
    switch (tournament.status) {
      case TournamentStatus.live:
        return 'View Live';
      case TournamentStatus.completed:
        return 'View Results';
      case TournamentStatus.cancelled:
        return 'Cancelled';
      case TournamentStatus.upcoming:
        if (tournament.isFull) return 'Tournament Full';
        if (!tournament.isRegistrationOpen) return 'Registration Closed';
        return 'Join Tournament';
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = tournament;
    final fee = t.entryFee <= 0 ? 'Free' : '₹${t.entryFee.toStringAsFixed(0)}';
    final max = t.maxParticipants;
    final left = (max - t.currentParticipants).clamp(0, max <= 0 ? 0 : max);
    final progress = max <= 0 ? 0.0 : (t.currentParticipants / max).clamp(0.0, 1.0);
    final slotsText = t.isFull ? '${t.currentParticipants}/$max joined · Full' : '${t.currentParticipants}/$max joined · $left spots left';

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _kCard,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _kHairline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _Pill(modeLabel(t.mode), _kPurple, Colors.white),
                if (t.map.isNotEmpty) _Pill(t.map, _kOrange, Colors.white),
                if (t.status == TournamentStatus.live)
                  const _Pill('LIVE', _kRed, Colors.white)
                else if (t.status == TournamentStatus.upcoming)
                  TournamentCountdown(target: t.startTime)
                else
                  _Pill(t.status == TournamentStatus.cancelled ? 'Cancelled' : 'Ended', _kHairline, Colors.white),
              ],
            ),
            const SizedBox(height: 12),
            Text(t.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            const Divider(height: 1, color: _kHairline),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(flex: 4, child: _Stat(label: 'Starts', value: formatDateTime(t.startTime))),
                Expanded(
                  flex: 3,
                  child: _Stat(label: 'Prize Pool', value: '₹${t.prizePool.toStringAsFixed(0)}', valueColor: _kGold),
                ),
                Expanded(
                  flex: 3,
                  child: _Stat(label: 'Entry Fee', value: fee, valueColor: t.entryFee <= 0 ? _kGreen : Colors.white),
                ),
              ],
            ),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 6,
                backgroundColor: _kHairline,
                valueColor: AlwaysStoppedAnimation<Color>(t.isFull ? _kRed : _kOrange),
              ),
            ),
            const SizedBox(height: 6),
            Text(slotsText, style: const TextStyle(color: _kTextSecondary, fontSize: 11.5)),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: _canJoin
                      ? const LinearGradient(colors: [Color(0xFFFF6A3D), Color(0xFFFF3D5A)])
                      : null,
                  color: _canJoin ? null : const Color(0xFF1D1E29),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: Text(
                    _cta,
                    style: TextStyle(
                      color: _canJoin ? Colors.white : _kTextSecondary,
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;
  const _Stat({required this.label, required this.value, this.valueColor = Colors.white});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: _kTextSecondary, fontSize: 11)),
        const SizedBox(height: 3),
        Text(value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: valueColor, fontSize: 13.5, fontWeight: FontWeight.w700)),
      ],
    );
  }
}
