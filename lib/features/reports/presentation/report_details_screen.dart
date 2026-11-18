import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../provider/report_provider.dart';
import '../widgets/report_detail_body.dart';

/// Read-only view of one of the player's reports: status, evidence, outcome
/// and the full action history.
class ReportDetailsScreen extends ConsumerWidget {
  final String reportId;
  const ReportDetailsScreen({super.key, required this.reportId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reportAsync = ref.watch(reportProvider(reportId));

    return Scaffold(
      backgroundColor: AppColors.backgroundDark,
      appBar: AppBar(backgroundColor: AppColors.backgroundDark, elevation: 0, title: const Text('Report')),
      body: reportAsync.when(
        loading: () => const Center(child: CircularProgressIndicator(color: AppColors.secondary)),
        error: (e, _) => Center(
          child: Text('Could not load report: $e', style: const TextStyle(color: Colors.redAccent)),
        ),
        data: (report) {
          if (report == null) {
            return const Center(child: Text('Report not found', style: TextStyle(color: Colors.white70)));
          }
          return ReportDetailBody(report: report);
        },
      ),
    );
  }
}