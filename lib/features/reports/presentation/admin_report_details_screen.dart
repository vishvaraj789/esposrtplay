import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../routes/route_names.dart';
import '../models/report_model.dart';
import '../provider/report_provider.dart';
import '../widgets/report_detail_body.dart';
import '../widgets/report_widgets.dart';

class AdminReportDetailsScreen extends ConsumerWidget {
  final String reportId;
  const AdminReportDetailsScreen({super.key, required this.reportId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reportAsync = ref.watch(reportProvider(reportId));

    return Scaffold(
      backgroundColor: AppColors.backgroundDark,
      appBar: AppBar(backgroundColor: AppColors.backgroundDark, elevation: 0, title: const Text('Report Review')),
      body: reportAsync.when(
        loading: () => const Center(child: CircularProgressIndicator(color: AppColors.secondary)),
        error: (e, _) => Center(
          child: Text('Could not load report: $e', style: const TextStyle(color: Colors.redAccent)),
        ),
        data: (report) {
          if (report == null) {
            return const Center(child: Text('Report not found', style: TextStyle(color: Colors.white70)));
          }
          return ReportDetailBody(
            report: report,
            adminView: true,
            headerActions: [
              _RelatedLinks(report: report),
              _ActionPanel(report: report),
              const SizedBox(height: 16),
            ],
          );
        },
      ),
    );
  }
}

/// Shortcuts to the player / team / match the report is about.
class _RelatedLinks extends StatelessWidget {
  final Report report;
  const _RelatedLinks({required this.report});

  @override
  Widget build(BuildContext context) {
    final links = <Widget>[
      if (report.reportedUid != null)
        _LinkButton(
          icon: Icons.person_outline,
          label: 'View player',
          onTap: () => context.push(Routes.adminPlayerDetailsPath(report.reportedUid!)),
        ),
      if (report.reportedTeamId != null)
        _LinkButton(
          icon: Icons.groups_outlined,
          label: 'View team',
          onTap: () => context.push(Routes.adminTeamDetailsPath(report.reportedTeamId!)),
        ),
      if (report.matchId != null)
        _LinkButton(
          icon: Icons.sports_esports_outlined,
          label: 'View match',
          onTap: () => context.push(Routes.adminMatchManagePath(report.matchId!)),
        ),
    ];
    if (links.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Wrap(spacing: 8, runSpacing: 8, children: links),
    );
  }
}

class _LinkButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _LinkButton({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 18),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.secondary,
        side: const BorderSide(color: AppColors.hairline),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }
}

class _ActionPanel extends ConsumerWidget {
  final Report report;
  const _ActionPanel({required this.report});

  Future<void> _run(BuildContext context, Future<bool> Function() action, String success) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await action();
    messenger.showSnackBar(SnackBar(content: Text(ok ? success : 'Action failed. Please try again.')));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final busy = ref.watch(reportAdminActionsControllerProvider).isLoading;
    final actions = ref.read(reportAdminActionsControllerProvider.notifier);

    if (!report.isOpen) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.hairline),
        ),
        child: Row(
          children: [
            Icon(Icons.lock_outline, size: 18, color: reportStatusColor(report.status)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'This report is ${report.status.label.toLowerCase()} and can no longer be changed.',
                style: const TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const ReportSectionTitle('Actions'),

        // ---- Review / assignment ----
        Row(
          children: [
            if (report.status == ReportStatus.pending && !report.isAssigned) ...[
              Expanded(
                child: _PanelButton(
                  icon: Icons.manage_search,
                  label: 'Start review',
                  color: AppColors.blue,
                  onPressed: busy
                      ? null
                      : () => _run(context, () => actions.assignToMe(report.id), 'Review started'),
                ),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: _PanelButton(
                icon: Icons.shield_outlined,
                label: report.isAssigned ? 'Reassign' : 'Assign moderator',
                color: AppColors.purple,
                onPressed: busy ? null : () => _assign(context, ref),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // ---- Outcome ----
        Row(
          children: [
            Expanded(
              child: _PanelButton(
                icon: Icons.check_circle_outline,
                label: 'Resolve',
                color: AppColors.green,
                onPressed: busy ? null : () => _resolve(context, ref),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _PanelButton(
                icon: Icons.cancel_outlined,
                label: 'Reject',
                color: AppColors.pink,
                onPressed: busy ? null : () => _reject(context, ref),
              ),
            ),
          ],
        ),
        if (!report.escalated) ...[
          const SizedBox(height: 10),
          _PanelButton(
            icon: Icons.priority_high,
            label: 'Escalate',
            color: AppColors.liveRed,
            onPressed: busy ? null : () => _escalate(context, ref),
          ),
        ],
        if (busy) ...[
          const SizedBox(height: 12),
          const LinearProgressIndicator(color: AppColors.secondary, backgroundColor: AppColors.hairline),
        ],
        const SizedBox(height: 4),
      ],
    );
  }

  // --------------------------------------------------------------------------

  Future<void> _assign(BuildContext context, WidgetRef ref) async {
    final picked = await showModalBottomSheet<Moderator>(
      context: context,
      backgroundColor: AppColors.card,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => _ModeratorSheet(currentUid: report.assignedToUid),
    );
    if (picked == null || !context.mounted) return;
    await _run(
      context,
          () => ref.read(reportAdminActionsControllerProvider.notifier).assign(report.id, picked),
      'Assigned to ${picked.name}',
    );
  }

  Future<void> _resolve(BuildContext context, WidgetRef ref) async {
    final note = await showDialog<String>(
      context: context,
      builder: (_) => const _NoteDialog(
        title: 'Resolve report',
        message: 'Describe the action taken. The reporter will see this.',
        hint: 'e.g. The player was suspended for 7 days.',
        confirmText: 'Resolve',
        color: AppColors.green,
      ),
    );
    if (note == null || !context.mounted) return;
    await _run(
      context,
          () => ref.read(reportAdminActionsControllerProvider.notifier).resolve(report.id, note),
      'Report resolved',
    );
  }

  Future<void> _reject(BuildContext context, WidgetRef ref) async {
    final note = await showDialog<String>(
      context: context,
      builder: (_) => const _NoteDialog(
        title: 'Reject report',
        message: 'Explain why no action will be taken. The reporter will see this.',
        hint: 'e.g. Not enough evidence of cheating.',
        confirmText: 'Reject',
        color: AppColors.pink,
      ),
    );
    if (note == null || !context.mounted) return;
    await _run(
      context,
          () => ref.read(reportAdminActionsControllerProvider.notifier).reject(report.id, note),
      'Report rejected',
    );
  }

  Future<void> _escalate(BuildContext context, WidgetRef ref) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => const _NoteDialog(
        title: 'Escalate report',
        message: 'Flag this for senior attention. The reason appears in the report history, which the reporter can see.',
        hint: 'e.g. Possible organised cheating ring.',
        confirmText: 'Escalate',
        color: AppColors.liveRed,
      ),
    );
    if (reason == null || !context.mounted) return;
    await _run(
      context,
          () => ref.read(reportAdminActionsControllerProvider.notifier).escalate(report.id, reason),
      'Report escalated',
    );
  }
}

class _PanelButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onPressed;
  const _PanelButton({required this.icon, required this.label, required this.color, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 46,
      child: FilledButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 18),
        label: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
        style: FilledButton.styleFrom(
          backgroundColor: color.withValues(alpha: 0.16),
          foregroundColor: color,
          disabledBackgroundColor: AppColors.chip,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }
}

/// Dialog with a required text field. Pops the trimmed text, or null on cancel.
class _NoteDialog extends StatefulWidget {
  final String title;
  final String message;
  final String hint;
  final String confirmText;
  final Color color;

  const _NoteDialog({
    required this.title,
    required this.message,
    required this.hint,
    required this.confirmText,
    required this.color,
  });

  @override
  State<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<_NoteDialog> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _confirm() {
    final text = _controller.text.trim();
    if (text.length < 5) {
      setState(() => _error = 'Please write at least a short sentence');
      return;
    }
    Navigator.of(context).pop(text);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text(widget.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.message, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
          const SizedBox(height: 14),
          TextField(
            controller: _controller,
            autofocus: true,
            minLines: 3,
            maxLines: 5,
            maxLength: 500,
            textCapitalization: TextCapitalization.sentences,
            style: const TextStyle(color: Colors.white),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            decoration: InputDecoration(
              hintText: widget.hint,
              hintStyle: TextStyle(color: AppColors.textSecondary.withValues(alpha: 0.6)),
              errorText: _error,
              filled: true,
              fillColor: AppColors.chip,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            ),
          ),
        ],
      ),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel', style: TextStyle(color: AppColors.textSecondary)),
        ),
        FilledButton(
          onPressed: _confirm,
          style: FilledButton.styleFrom(
            backgroundColor: widget.color,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          child: Text(widget.confirmText),
        ),
      ],
    );
  }
}

class _ModeratorSheet extends ConsumerWidget {
  final String? currentUid;
  const _ModeratorSheet({required this.currentUid});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final modsAsync = ref.watch(moderatorsProvider);

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.7),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 20, 20, 8),
              child: Text('Assign to moderator',
                  style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  _tile(context, name: 'Me (Admin)', uid: _meUid(), icon: Icons.admin_panel_settings_outlined),
                  modsAsync.when(
                    loading: () => const Padding(
                      padding: EdgeInsets.all(20),
                      child: Center(child: CircularProgressIndicator(color: AppColors.secondary)),
                    ),
                    error: (e, _) => Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text("Couldn't load moderators: $e", style: const TextStyle(color: Colors.redAccent)),
                    ),
                    data: (mods) {
                      if (mods.isEmpty) {
                        return const Padding(
                          padding: EdgeInsets.fromLTRB(20, 12, 20, 20),
                          child: Text(
                            'No moderators yet. Set isModerator: true on a user document to list them here.',
                            style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
                          ),
                        );
                      }
                      return Column(
                        children: [
                          for (final m in mods) _tile(context, name: m.name, uid: m.uid, icon: Icons.shield_outlined),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _meUid() => FirebaseAuth.instance.currentUser?.uid ?? '';

  Widget _tile(BuildContext context, {required String name, required String uid, required IconData icon}) {
    final selected = uid == currentUid;
    return ListTile(
      leading: Icon(icon, color: selected ? AppColors.green : AppColors.purple),
      title: Text(name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
      trailing: selected ? const Icon(Icons.check, color: AppColors.green) : null,
      onTap: () => Navigator.of(context).pop(Moderator(uid: uid, name: name == 'Me (Admin)' ? 'Admin' : name)),
    );
  }
}