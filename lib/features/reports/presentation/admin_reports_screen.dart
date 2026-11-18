import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../routes/route_names.dart';
import '../models/report_model.dart';
import '../provider/report_provider.dart';
import '../widgets/report_widgets.dart';

/// Admin inbox for player/team reports, cheating complaints and result disputes.
class AdminReportsScreen extends ConsumerWidget {
  const AdminReportsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reportsAsync = ref.watch(filteredReportsProvider);
    final filter = ref.watch(reportFilterProvider);
    final typeFilter = ref.watch(reportTypeFilterProvider);
    final all = ref.watch(allReportsProvider).value ?? const <Report>[];

    int countFor(ReportFilter f) => switch (f) {
      ReportFilter.all => all.length,
      ReportFilter.pending => all.where((r) => r.status == ReportStatus.pending).length,
      ReportFilter.underReview => all.where((r) => r.status == ReportStatus.underReview).length,
      ReportFilter.resolved => all.where((r) => r.status == ReportStatus.resolved).length,
      ReportFilter.rejected => all.where((r) => r.status == ReportStatus.rejected).length,
      ReportFilter.escalated => all.where((r) => r.escalated && r.isOpen).length,
      ReportFilter.unassigned => all.where((r) => !r.isAssigned && r.isOpen).length,
    };

    return Scaffold(
      backgroundColor: AppColors.backgroundDark,
      appBar: AppBar(backgroundColor: AppColors.backgroundDark, elevation: 0, title: const Text('Reports & Complaints')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Search title, player, team or reporter',
                hintStyle: const TextStyle(color: AppColors.textSecondary),
                prefixIcon: const Icon(Icons.search, color: AppColors.textSecondary),
                filled: true,
                fillColor: AppColors.card,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
              onChanged: (v) => ref.read(reportSearchProvider.notifier).setQuery(v),
            ),
          ),

          // ---- Status filters ----
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final f in ReportFilter.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text('${f.label} (${countFor(f)})'),
                      selected: filter == f,
                      onSelected: (_) => ref.read(reportFilterProvider.notifier).setFilter(f),
                      selectedColor: AppColors.primary,
                      backgroundColor: AppColors.card,
                      showCheckmark: false,
                      side: BorderSide.none,
                      labelStyle: TextStyle(
                        color: filter == f ? Colors.white : AppColors.textSecondary,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),

          // ---- Type filters ----
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: const Text('All types'),
                    selected: typeFilter == null,
                    onSelected: (_) => ref.read(reportTypeFilterProvider.notifier).setType(null),
                    selectedColor: AppColors.secondary.withValues(alpha: 0.25),
                    backgroundColor: AppColors.card,
                    showCheckmark: false,
                    side: BorderSide.none,
                    labelStyle: TextStyle(
                      color: typeFilter == null ? Colors.white : AppColors.textSecondary,
                      fontSize: 12.5,
                    ),
                  ),
                ),
                for (final t in ReportType.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      avatar: Icon(reportTypeIcon(t), size: 16, color: reportTypeColor(t)),
                      label: Text(t.shortLabel),
                      selected: typeFilter == t,
                      onSelected: (_) => ref.read(reportTypeFilterProvider.notifier).setType(typeFilter == t ? null : t),
                      selectedColor: reportTypeColor(t).withValues(alpha: 0.25),
                      backgroundColor: AppColors.card,
                      showCheckmark: false,
                      side: BorderSide.none,
                      labelStyle: TextStyle(
                        color: typeFilter == t ? Colors.white : AppColors.textSecondary,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          Expanded(
            child: reportsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator(color: AppColors.secondary)),
              error: (e, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text('Could not load reports: $e',
                      textAlign: TextAlign.center, style: const TextStyle(color: Colors.redAccent)),
                ),
              ),
              data: (reports) {
                if (reports.isEmpty) {
                  return const Center(
                    child: Text('No reports found', style: TextStyle(color: AppColors.textSecondary)),
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  itemCount: reports.length,
                  itemBuilder: (context, i) => ReportCard(
                    report: reports[i],
                    showReporter: true,
                    onTap: () => context.push(Routes.adminReportDetailsPath(reports[i].id)),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}