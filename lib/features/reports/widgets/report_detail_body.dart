import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../routes/route_names.dart';
import '../../auth/provider/auth_provider.dart';
import '../../support/models/support_models.dart';
import '../../support/provider/support_provider.dart';
import '../models/report_model.dart';
import '../provider/report_provider.dart';
import 'report_widgets.dart';

/// The read-only part of a report, shared by the player and admin screens.
/// Admin screens pass [adminView] to also show the reporter and assignee.
class ReportDetailBody extends ConsumerWidget {
  final Report report;
  final bool adminView;

  /// Extra widgets (e.g. admin action buttons) shown between the info card
  /// and the description.
  final List<Widget> headerActions;

  const ReportDetailBody({
    super.key,
    required this.report,
    this.adminView = false,
    this.headerActions = const [],
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyAsync = ref.watch(reportHistoryProvider(report.id));
    final color = reportTypeColor(report.type);

    final rows = <(String, String)>[
      ('Type', report.type.label),
      if (report.reportedName != null) ('Player', report.reportedName!),
      if (report.reportedTeamName != null) ('Team', report.reportedTeamName!),
      if (report.matchLabel != null) ('Match', report.matchLabel!),
      if (adminView) ('Reported by', report.reporterName),
      if (adminView || report.isAssigned) ('Moderator', report.isAssigned ? report.assignedToName ?? '-' : 'Unassigned'),
      ('Filed', reportDateTime(report.createdAt)),
      ('Report ID', report.id),
    ];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // ---- Header --------------------------------------------------------
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: report.escalated && report.isOpen ? AppColors.liveRed : AppColors.hairline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration:
                    BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(12)),
                    child: Icon(reportTypeIcon(report.type), color: color),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(report.title,
                        style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ReportStatusChip(status: report.status),
                  if (report.escalated && report.isOpen) const EscalatedBadge(),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // ---- Closing note --------------------------------------------------
        if (report.status.isClosed && (report.resolutionNote ?? '').isNotEmpty) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: reportStatusColor(report.status).withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: reportStatusColor(report.status).withValues(alpha: 0.5)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  report.status == ReportStatus.resolved ? 'Resolution' : 'Reason for rejection',
                  style: TextStyle(
                      color: reportStatusColor(report.status), fontWeight: FontWeight.w800, fontSize: 13),
                ),
                const SizedBox(height: 6),
                Text(report.resolutionNote!, style: const TextStyle(color: Colors.white, fontSize: 13.5, height: 1.4)),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],

        // ---- Appeal (reporter only, once the report is closed) -------------
        if (!adminView && report.status.isClosed && report.reporterUid == ref.watch(authStateProvider).value?.uid) ...[
          _AppealPrompt(report: report),
          const SizedBox(height: 16),
        ],

        ReportInfoCard(rows: rows),
        const SizedBox(height: 16),

        ...headerActions,

        // ---- Description ---------------------------------------------------
        const ReportSectionTitle('Description'),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.hairline),
          ),
          child: Text(report.description,
              style: const TextStyle(color: Colors.white, fontSize: 13.5, height: 1.45)),
        ),
        const SizedBox(height: 20),

        // ---- Evidence ------------------------------------------------------
        ReportEvidenceSection(report: report),
        const SizedBox(height: 24),

        // ---- History -------------------------------------------------------
        const ReportSectionTitle('Status & action history'),
        historyAsync.when(
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Center(child: CircularProgressIndicator(color: AppColors.secondary)),
          ),
          error: (e, _) => Text("Couldn't load history: $e", style: const TextStyle(color: Colors.redAccent)),
          data: (actions) => ReportHistoryTimeline(actions: actions),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}

/// Lets the reporter appeal a closed report, or follow an appeal already filed.
class _AppealPrompt extends ConsumerWidget {
  final Report report;
  const _AppealPrompt({required this.report});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appealId = 'reportDecision_${report.id}';
    final existing = (ref.watch(myAppealsProvider).value ?? const <Appeal>[])
        .where((a) => a.id == appealId)
        .firstOrNull;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            existing == null
                ? 'Disagree with this decision?'
                : 'You appealed this decision (${existing.status.label}).',
            style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            existing == null
                ? 'You can ask for it to be reviewed again. Each decision can be appealed once.'
                : 'Tap below to see where it stands.',
            style: const TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => context.push(existing != null
                ? Routes.appealPath(existing.id)
                : Routes.appealCreatePath(
              type: AppealType.reportDecision.name,
              targetId: report.id,
              label: report.title,
            )),
            icon: const Icon(Icons.gavel_outlined, size: 18),
            label: Text(existing != null ? 'View appeal' : 'Appeal this decision'),
          ),
        ],
      ),
    );
  }
}