import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../routes/route_names.dart';
import '../provider/report_provider.dart';
import '../widgets/report_widgets.dart';

/// The signed-in player's own reports and where each one stands.
class MyReportsScreen extends ConsumerWidget {
  const MyReportsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reportsAsync = ref.watch(myReportsProvider);

    return Scaffold(
      backgroundColor: AppColors.backgroundDark,
      appBar: AppBar(backgroundColor: AppColors.backgroundDark, elevation: 0, title: const Text('My Reports')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: () => context.push(Routes.reportCreate),
        icon: const Icon(Icons.flag_outlined),
        label: const Text('New report'),
      ),
      body: reportsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator(color: AppColors.secondary)),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Could not load your reports: $e',
                textAlign: TextAlign.center, style: const TextStyle(color: Colors.redAccent)),
          ),
        ),
        data: (reports) {
          if (reports.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.shield_outlined, size: 56, color: AppColors.textSecondary),
                    SizedBox(height: 14),
                    Text("You haven't filed any reports",
                        style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
                    SizedBox(height: 6),
                    Text(
                      'Saw cheating, abuse or a wrong match result? Tell us and a moderator will look into it.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                    ),
                  ],
                ),
              ),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            itemCount: reports.length,
            itemBuilder: (context, i) => ReportCard(
              report: reports[i],
              onTap: () => context.push(Routes.reportDetailsPath(reports[i].id)),
            ),
          );
        },
      ),
    );
  }
}