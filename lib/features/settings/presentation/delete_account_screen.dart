import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_textfield.dart';
import '../../../core/widgets/app_top_bar.dart';
import '../../../routes/route_names.dart';
import '../../profile/provider/profile_provider.dart';
import '../../support/models/support_models.dart';
import '../../support/provider/support_provider.dart';

/// Subject used for deletion requests. Admins find them in the existing
/// support inbox, and this screen uses it to spot an already-open request.
const kDeletionTicketSubject = 'Account deletion request';

/// Files an account-deletion *request* as a support ticket. Nothing is deleted
/// here: open registrations and other account records need a human to review
/// them first.
class DeleteAccountScreen extends ConsumerStatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  ConsumerState<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends ConsumerState<DeleteAccountScreen> {
  final _reason = TextEditingController();
  final _confirm = TextEditingController();
  bool _submitting = false;

  bool get _confirmed => _confirm.text.trim().toUpperCase() == 'DELETE';

  @override
  void initState() {
    super.initState();
    _confirm.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _reason.dispose();
    _confirm.dispose();
    super.dispose();
  }

  SupportTicket? _openRequest(List<SupportTicket> tickets) {
    for (final t in tickets) {
      if (t.subject == kDeletionTicketSubject && t.status != TicketStatus.closed) return t;
    }
    return null;
  }

  Future<void> _submit(UserProfile profile) async {
    setState(() => _submitting = true);
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);

    var reason = _reason.text.trim();
    if (reason.length > 500) reason = reason.substring(0, 500);

    final message = [
      'I want my EsportPlay account permanently deleted.',
      'Reason: ${reason.isEmpty ? 'Not given' : reason}',
      'Account email: ${profile.email.isEmpty ? 'n/a' : profile.email}',
      'Player ID: ${profile.uid}',
    ].join('\n');

    try {
      final ticketId = await ref.read(supportRepositoryProvider).createTicket(
        category: TicketCategory.account,
        subject: kDeletionTicketSubject,
        message: message,
      );
      messenger.showSnackBar(const SnackBar(content: Text('Deletion request sent')));
      router.pushReplacement(Routes.supportTicketPath(ticketId));
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final profile = ref.watch(currentUserProfileProvider).value;
    final tickets = ref.watch(myTicketsProvider).value ?? const <SupportTicket>[];
    final pending = _openRequest(tickets);

    return Scaffold(
      appBar: const AppTopBar(title: 'Delete account'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
        children: [
          if (pending != null) ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Icon(Icons.hourglass_top, color: scheme.primary),
                    const SizedBox(width: 10),
                    Text('Request submitted',
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  ]),
                  const SizedBox(height: 8),
                  const Text(
                    'Your deletion request is open and waiting for review. Your account stays active '
                        'until it is processed. You can follow up or cancel it by replying on the ticket.',
                  ),
                  const SizedBox(height: 12),
                  AppButton(
                    text: 'View request',
                    variant: AppButtonVariant.outline,
                    onPressed: () => context.push(Routes.supportTicketPath(pending.id)),
                  ),
                ],
              ),
            ),
          ] else ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: scheme.errorContainer.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Before you continue',
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  const Text('• We review each request, so your account stays active until it is processed.'),
                  const SizedBox(height: 4),
                  const Text('• Your profile, team memberships and personal details are removed.'),
                  const SizedBox(height: 4),
                  const Text('• Payment and tournament records may be kept where the law requires.'),
                  const SizedBox(height: 4),
                  const Text('• Deletion cannot be undone.'),
                ],
              ),
            ),
            const SizedBox(height: 20),
            AppTextField(
              controller: _reason,
              label: 'Reason (optional)',
              hint: 'Tell us why you are leaving',
              icon: Icons.chat_bubble_outline,
              maxLines: 3,
            ),
            const SizedBox(height: 16),
            AppTextField(
              controller: _confirm,
              label: 'Type DELETE to confirm',
              icon: Icons.warning_amber_rounded,
            ),
            const SizedBox(height: 24),
            AppButton(
              text: 'Send deletion request',
              variant: AppButtonVariant.danger,
              isLoading: _submitting,
              onPressed: (_confirmed && profile != null) ? () => _submit(profile) : null,
            ),
          ],
        ],
      ),
    );
  }
}