import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../routes/route_names.dart';
import '../models/support_models.dart';
import '../provider/support_provider.dart';
import '../widgets/support_widgets.dart';

/// One appeal: what was appealed, the explanation and evidence, and the
/// outcome. Admins ([staff]) also get the Accept / Deny controls.
class AppealDetailsScreen extends ConsumerStatefulWidget {
  final String appealId;
  final bool staff;
  const AppealDetailsScreen({super.key, required this.appealId, this.staff = false});

  @override
  ConsumerState<AppealDetailsScreen> createState() => _AppealDetailsScreenState();
}

class _AppealDetailsScreenState extends ConsumerState<AppealDetailsScreen> {
  bool _deciding = false;

  Future<void> _decide(Appeal appeal, {required bool uphold}) async {
    final note = await showDialog<String>(
      context: context,
      builder: (_) => _NoteDialog(
        title: uphold ? 'Accept this appeal' : 'Deny this appeal',
        hint: uphold
            ? 'Shown to the player. The suspension is lifted, or the report is reopened.'
            : 'Shown to the player. Explain why the decision stands.',
        confirm: uphold ? 'Accept appeal' : 'Deny appeal',
      ),
    );
    if (note == null || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    setState(() => _deciding = true);
    try {
      await ref.read(supportRepositoryProvider).decideAppeal(appealId: appeal.id, uphold: uphold, note: note);
      messenger.showSnackBar(SnackBar(content: Text(uphold ? 'Appeal accepted.' : 'Appeal denied.')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(cleanError(e))));
    }
    if (mounted) setState(() => _deciding = false);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(appealProvider(widget.appealId));

    return Scaffold(
      backgroundColor: AppColors.backgroundDeep,
      appBar: supportAppBar('Appeal'),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator(strokeWidth: 2)),
        error: (e, _) => SupportEmpty(icon: Icons.cloud_off, title: 'Could not load the appeal', subtitle: cleanError(e)),
        data: (appeal) {
          if (appeal == null) {
            return const SupportEmpty(icon: Icons.search_off, title: 'Appeal not found', subtitle: '');
          }
          final color = appeal.status.color;
          final outcomeText = switch (appeal.status) {
            AppealStatus.pending => 'Your appeal was received. A moderator will review it.',
            AppealStatus.underReview => 'A moderator is reviewing your appeal.',
            AppealStatus.upheld => switch (appeal.type) {
              AppealType.reportDecision => 'Your appeal was accepted. The report has been reopened.',
              AppealType.accountSuspension => 'Your appeal was accepted. Your account is active again.',
              AppealType.teamSuspension => 'Your appeal was accepted. The team is active again.',
            },
            AppealStatus.denied => 'Your appeal was denied. This decision is final.',
          };

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: color.withValues(alpha: 0.5)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    StatusPill(appeal.status.label, color),
                    const SizedBox(height: 10),
                    Text(widget.staff ? 'Appeal from ${appeal.appellantName}' : outcomeText,
                        style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.4)),
                  ],
                ),
              ),
              if ((appeal.decisionNote ?? '').isNotEmpty) ...[
                const SizedBox(height: 12),
                SupportCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Decision note',
                          style: TextStyle(color: AppColors.textSecondary, fontSize: 12, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 6),
                      Text(appeal.decisionNote!,
                          style: const TextStyle(color: Colors.white, fontSize: 13.5, height: 1.4)),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              SupportCard(
                child: Column(
                  children: [
                    _Row('Decision appealed', appeal.targetLabel),
                    _Row('Type', appeal.type.label),
                    if (widget.staff) _Row('Player', appeal.appellantName),
                    _Row('Filed', supportDateTime(appeal.createdAt)),
                  ],
                ),
              ),
              if (appeal.type == AppealType.reportDecision) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => context.push(widget.staff
                        ? Routes.adminReportDetailsPath(appeal.targetId)
                        : Routes.reportDetailsPath(appeal.targetId)),
                    icon: const Icon(Icons.flag_outlined, size: 18),
                    label: const Text('View the report'),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              const Text('Explanation',
                  style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              SupportCard(
                child: Text(appeal.reason,
                    style: const TextStyle(color: Colors.white, fontSize: 13.5, height: 1.45)),
              ),
              if (appeal.evidenceUrls.isNotEmpty) ...[
                const SizedBox(height: 16),
                const Text('Evidence',
                    style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final url in appeal.evidenceUrls)
                      GestureDetector(
                        onTap: () => showDialog<void>(
                          context: context,
                          builder: (_) => Dialog(
                            backgroundColor: Colors.black,
                            insetPadding: const EdgeInsets.all(12),
                            child: InteractiveViewer(child: Image.network(url, fit: BoxFit.contain)),
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.network(
                            url,
                            width: 92,
                            height: 92,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Container(
                              width: 92,
                              height: 92,
                              color: AppColors.card,
                              child: const Icon(Icons.broken_image_outlined, color: AppColors.textSecondary),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
              if (widget.staff && appeal.status.isOpen) ...[
                const SizedBox(height: 22),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _deciding ? null : () => _decide(appeal, uphold: false),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.liveRed,
                          side: const BorderSide(color: AppColors.liveRed),
                          minimumSize: const Size.fromHeight(48),
                        ),
                        child: const Text('Deny'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: _deciding ? null : () => _decide(appeal, uphold: true),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.green,
                          foregroundColor: Colors.black,
                          minimumSize: const Size.fromHeight(48),
                        ),
                        child: _deciding
                            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Text('Accept appeal'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Accepting lifts the suspension, or reopens the report for review. Denying is final for this decision.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                ),
              ],
            ],
          );
        },
      ),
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
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12.5)),
          const SizedBox(width: 16),
          Flexible(
            child: Text(value,
                textAlign: TextAlign.right,
                style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}

class _NoteDialog extends StatefulWidget {
  final String title;
  final String hint;
  final String confirm;
  const _NoteDialog({required this.title, required this.hint, required this.confirm});

  @override
  State<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<_NoteDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final valid = _controller.text.trim().length >= 3;
    return AlertDialog(
      backgroundColor: AppColors.surfaceDark,
      title: Text(widget.title, style: const TextStyle(color: Colors.white)),
      content: TextField(
        controller: _controller,
        autofocus: true,
        minLines: 3,
        maxLines: 6,
        maxLength: 1000,
        style: const TextStyle(color: Colors.white),
        onChanged: (_) => setState(() {}),
        decoration: supportField('Note', hint: widget.hint),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
        FilledButton(
          onPressed: valid ? () => Navigator.of(context).pop(_controller.text.trim()) : null,
          child: Text(widget.confirm),
        ),
      ],
    );
  }
}
