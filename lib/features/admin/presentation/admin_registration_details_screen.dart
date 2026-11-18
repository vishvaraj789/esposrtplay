import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../routes/route_names.dart';
import '../models/registration_admin_model.dart';
import '../provider/registration_admin_provider.dart';
import '../widgets/registration_widgets.dart';

class AdminRegistrationDetailsScreen extends ConsumerWidget {
  final String tournamentId;
  final String teamId;

  const AdminRegistrationDetailsScreen({super.key, required this.tournamentId, required this.teamId});

  /// Registration doc plus tournament name/fee, taken from the merged list so
  /// legacy documents (no stored fee) still show a fee.
  AdminRegistration? _resolve(WidgetRef ref, AdminRegistration? raw) {
    if (raw == null) return null;
    final t = (ref.watch(tournamentLookupsProvider).value ?? const <TournamentLookup>[])
        .where((t) => t.id == raw.tournamentId)
        .firstOrNull;
    return raw.withTournament(name: t?.name ?? 'Unknown tournament', entryFee: t?.entryFee ?? 0);
  }

  Future<void> _approve(BuildContext context, WidgetRef ref, AdminRegistration r) async {
    final unpaid = !r.paymentSettled;
    final ok = await _confirm(
      context,
      title: 'Approve registration?',
      message: unpaid
          ? '${r.teamName} has not paid the ${formatFee(r.entryFee)} entry fee '
          '(payment: ${r.paymentStatus.name}). Approving anyway will be recorded in the audit trail.'
          : '${r.teamName} will be confirmed for ${r.tournamentName}.',
      confirmLabel: unpaid ? 'Approve anyway' : 'Approve',
    );
    if (ok != true || !context.mounted) return;
    await _run(context, ref, r, RegistrationStatus.approved, overrodeUnpaid: unpaid);
  }

  Future<void> _reasonAction(
      BuildContext context,
      WidgetRef ref,
      AdminRegistration r,
      RegistrationStatus to,
      ) async {
    final verb = to == RegistrationStatus.rejected ? 'Reject' : 'Cancel';
    final paidWarning = r.paymentStatus == PaymentStatus.paid
        ? 'This team has paid. Any refund must be handled separately.'
        : null;
    final reason = await _askReason(context, title: '$verb registration', warning: paidWarning, confirmLabel: verb);
    if (reason == null || !context.mounted) return;
    await _run(context, ref, r, to, reason: reason);
  }

  Future<void> _run(
      BuildContext context,
      WidgetRef ref,
      AdminRegistration r,
      RegistrationStatus to, {
        String? reason,
        bool overrodeUnpaid = false,
      }) async {
    final messenger = ScaffoldMessenger.of(context);
    final user = FirebaseAuth.instance.currentUser;
    final error = await ref.read(registrationActionsControllerProvider.notifier).changeStatus(
      registration: r,
      to: to,
      actorUid: user?.uid ?? '',
      actorEmail: user?.email ?? '',
      reason: reason,
      overrodeUnpaid: overrodeUnpaid,
    );
    messenger.showSnackBar(SnackBar(content: Text(error ?? 'Registration ${to.name}')));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = (tournamentId: tournamentId, teamId: teamId);
    final regAsync = ref.watch(registrationProvider(key));
    final auditAsync = ref.watch(registrationAuditProvider(key));
    final busy = ref.watch(registrationActionsControllerProvider).isLoading;

    return Scaffold(
      backgroundColor: AppColors.backgroundDark,
      appBar: AppBar(
        backgroundColor: AppColors.backgroundDark,
        elevation: 0,
        title: const Text('Registration'),
      ),
      body: regAsync.when(
        loading: () => const Center(child: CircularProgressIndicator(color: AppColors.secondary)),
        error: (e, _) => Center(child: Text('Error: $e', style: const TextStyle(color: Colors.white))),
        data: (raw) {
          final r = _resolve(ref, raw);
          if (r == null) {
            return Center(
              child: Text('Registration not found', style: TextStyle(color: AppColors.textSecondary)),
            );
          }
          final allowed = kAllowedTransitions[r.status] ?? const <RegistrationStatus>{};
          final teamAsync = ref.watch(registrationTeamProvider(r.teamId));
          final captainUid = teamAsync.value?['captainUid'] as String?;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _Card(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          r.teamName,
                          style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
                        ),
                      ),
                      StatusBadge(label: r.status.name, color: registrationStatusColor(r.status)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _Row('Tournament', r.tournamentName),
                  _Row('Registered', formatDate(r.registeredAt)),
                  if (r.statusUpdatedAt != null) _Row('Last status change', formatDate(r.statusUpdatedAt)),
                  if (r.statusReason != null && r.statusReason!.isNotEmpty) _Row('Reason', r.statusReason!),
                ],
              ),
              const SizedBox(height: 12),
              _Card(
                children: [
                  const _SectionTitle('Payment'),
                  _Row('Entry fee', formatFee(r.entryFee)),
                  Row(
                    children: [
                      SizedBox(
                        width: 120,
                        child: Text('Payment status', style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                      ),
                      StatusBadge(label: r.paymentStatus.name, color: paymentStatusColor(r.paymentStatus)),
                    ],
                  ),
                  if (!r.paymentSettled && r.entryFee > 0) ...[
                    const SizedBox(height: 10),
                    Text(
                      'Payment has not been confirmed. Entry fees are read-only here and cannot be edited by an admin.',
                      style: TextStyle(color: AppColors.gold, fontSize: 12),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => context.push(Routes.adminTeamDetailsPath(r.teamId)),
                      icon: const Icon(Icons.groups_outlined, size: 18),
                      label: const Text('View team'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: captainUid == null || captainUid.isEmpty
                          ? null
                          : () => context.push(Routes.adminPlayerDetailsPath(captainUid)),
                      icon: const Icon(Icons.person_outline, size: 18),
                      label: const Text('View captain'),
                    ),
                  ),
                ],
              ),
              if (allowed.isNotEmpty) ...[
                const SizedBox(height: 16),
                if (allowed.contains(RegistrationStatus.approved))
                  FilledButton.icon(
                    onPressed: busy ? null : () => _approve(context, ref, r),
                    style: FilledButton.styleFrom(backgroundColor: AppColors.success),
                    icon: const Icon(Icons.check_circle_outline),
                    label: const Text('Approve'),
                  ),
                if (allowed.contains(RegistrationStatus.rejected)) ...[
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    onPressed: busy ? null : () => _reasonAction(context, ref, r, RegistrationStatus.rejected),
                    style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
                    icon: const Icon(Icons.cancel_outlined),
                    label: const Text('Reject'),
                  ),
                ],
                if (allowed.contains(RegistrationStatus.cancelled)) ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: busy ? null : () => _reasonAction(context, ref, r, RegistrationStatus.cancelled),
                    icon: const Icon(Icons.block),
                    label: const Text('Cancel registration'),
                  ),
                ],
              ],
              const SizedBox(height: 20),
              const _SectionTitle('Audit trail'),
              auditAsync.when(
                loading: () => const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator(color: AppColors.secondary)),
                ),
                error: (e, _) => Text('Could not load audit trail: $e', style: const TextStyle(color: Colors.redAccent)),
                data: (entries) {
                  if (entries.isEmpty) {
                    return Text(
                      'No admin actions recorded yet.',
                      style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                    );
                  }
                  return Column(children: entries.map((e) => _AuditTile(entry: e)).toList());
                },
              ),
            ],
          );
        },
      ),
    );
  }
}

Future<bool?> _confirm(
    BuildContext context, {
      required String title,
      required String message,
      required String confirmLabel,
    }) {
  return showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppColors.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text(title, style: const TextStyle(color: Colors.white)),
      content: Text(message, style: TextStyle(color: AppColors.textSecondary)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Back')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(confirmLabel)),
      ],
    ),
  );
}

/// Returns the trimmed reason, or null if the admin backed out.
Future<String?> _askReason(
    BuildContext context, {
      required String title,
      required String confirmLabel,
      String? warning,
    }) {
  final controller = TextEditingController();
  final formKey = GlobalKey<FormState>();

  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppColors.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text(title, style: const TextStyle(color: Colors.white)),
      content: Form(
        key: formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (warning != null) ...[
              Text(warning, style: TextStyle(color: AppColors.gold, fontSize: 12.5)),
              const SizedBox(height: 10),
            ],
            TextFormField(
              controller: controller,
              autofocus: true,
              maxLines: 3,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Reason (required, saved in the audit trail)',
                hintStyle: TextStyle(color: AppColors.textSecondary),
              ),
              validator: (v) => (v == null || v.trim().length < 3) ? 'Enter at least 3 characters' : null,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Back')),
        FilledButton(
          onPressed: () {
            if (formKey.currentState!.validate()) Navigator.pop(ctx, controller.text.trim());
          },
          style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
}

class _Card extends StatelessWidget {
  final List<Widget> children;
  const _Card({required this.children});

  @override
  Widget build(BuildContext context) {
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
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(text, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14)),
    );
  }
}

class _Row extends StatelessWidget {
  final String label;
  final String value;
  const _Row(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 120, child: Text(label, style: TextStyle(color: AppColors.textSecondary, fontSize: 13))),
          Expanded(child: Text(value, style: const TextStyle(color: Colors.white, fontSize: 13))),
        ],
      ),
    );
  }
}

class _AuditTile extends StatelessWidget {
  final RegistrationAuditEntry entry;
  const _AuditTile({required this.entry});

  @override
  Widget build(BuildContext context) {
    final e = entry;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${labelFor(e.from)} → ${labelFor(e.to)}',
            style: TextStyle(
              color: registrationStatusColor(e.to),
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${e.actorEmail.isEmpty ? e.actorUid : e.actorEmail} · ${formatDate(e.at)}',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
          ),
          if (e.reason != null && e.reason!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text('Reason: ${e.reason}', style: const TextStyle(color: Colors.white, fontSize: 12.5)),
          ],
          if (e.overrodeUnpaid) ...[
            const SizedBox(height: 4),
            Text(
              'Approved with payment ${e.paymentStatusAtTime}',
              style: TextStyle(color: AppColors.gold, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }
}