import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../models/report_model.dart';
import '../provider/report_provider.dart';

String reportTimeAgo(DateTime t) {
  // Documents whose server timestamp hasn't resolved yet read as epoch 0.
  if (t.millisecondsSinceEpoch == 0) return 'Just now';
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return 'Just now';
  if (d.inMinutes < 60) return '${d.inMinutes}m ago';
  if (d.inHours < 24) return '${d.inHours}h ago';
  if (d.inDays < 30) return '${d.inDays}d ago';
  return '${t.day}/${t.month}/${t.year}';
}

String reportDateTime(DateTime t) {
  if (t.millisecondsSinceEpoch == 0) return 'Just now';
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(t.day)}/${two(t.month)}/${t.year}  ${two(t.hour)}:${two(t.minute)}';
}

Color reportStatusColor(ReportStatus s) => switch (s) {
  ReportStatus.pending => AppColors.gold,
  ReportStatus.underReview => AppColors.blue,
  ReportStatus.resolved => AppColors.green,
  ReportStatus.rejected => AppColors.pink,
};

IconData reportTypeIcon(ReportType t) => switch (t) {
  ReportType.player => Icons.person_off_outlined,
  ReportType.team => Icons.groups_2_outlined,
  ReportType.cheating => Icons.gpp_bad_outlined,
  ReportType.matchDispute => Icons.balance_outlined,
};

Color reportTypeColor(ReportType t) => switch (t) {
  ReportType.player => AppColors.orange,
  ReportType.team => AppColors.purple,
  ReportType.cheating => AppColors.liveRed,
  ReportType.matchDispute => AppColors.secondary,
};

class ReportStatusChip extends StatelessWidget {
  final ReportStatus status;
  const ReportStatusChip({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final color = reportStatusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status.label,
        style: TextStyle(color: color, fontSize: 11.5, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class EscalatedBadge extends StatelessWidget {
  const EscalatedBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.liveRed.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.priority_high, size: 12, color: AppColors.liveRed),
          SizedBox(width: 2),
          Text('Escalated',
              style: TextStyle(color: AppColors.liveRed, fontSize: 11.5, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

/// One row in a report list. [showReporter] is for the admin view.
class ReportCard extends StatelessWidget {
  final Report report;
  final bool showReporter;
  final VoidCallback onTap;

  const ReportCard({super.key, required this.report, required this.onTap, this.showReporter = false});

  @override
  Widget build(BuildContext context) {
    final color = reportTypeColor(report.type);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: report.escalated && report.isOpen ? AppColors.liveRed : AppColors.hairline),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(12)),
                child: Icon(reportTypeIcon(report.type), color: color, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      report.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${report.type.shortLabel} • ${report.subjectLabel}'
                          '${showReporter ? '  •  by ${report.reporterName}' : ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        ReportStatusChip(status: report.status),
                        if (report.escalated && report.isOpen) const EscalatedBadge(),
                        if (report.evidenceCount > 0)
                          Row(mainAxisSize: MainAxisSize.min, children: [
                            const Icon(Icons.image_outlined, size: 14, color: AppColors.textSecondary),
                            const SizedBox(width: 3),
                            Text('${report.evidenceCount}',
                                style: const TextStyle(color: AppColors.textSecondary, fontSize: 11.5)),
                          ]),
                        if (showReporter && report.isAssigned)
                          Row(mainAxisSize: MainAxisSize.min, children: [
                            const Icon(Icons.shield_outlined, size: 14, color: AppColors.textSecondary),
                            const SizedBox(width: 3),
                            Text(report.assignedToName ?? '',
                                style: const TextStyle(color: AppColors.textSecondary, fontSize: 11.5)),
                          ]),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(reportTimeAgo(report.createdAt),
                  style: const TextStyle(color: AppColors.textSecondary, fontSize: 11)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Section heading used on the detail screens.
class ReportSectionTitle extends StatelessWidget {
  final String text;
  const ReportSectionTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10, top: 4),
    child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800)),
  );
}

/// Label/value rows inside a dark card.
class ReportInfoCard extends StatelessWidget {
  final List<(String, String)> rows;
  const ReportInfoCard({super.key, required this.rows});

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
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 96,
                  child: Text(rows[i].$1, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12.5)),
                ),
                Expanded(
                  child: Text(rows[i].$2,
                      style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Title + screenshots of a report. Screenshots are loaded on demand from
/// reports/{id}/evidence.
class ReportEvidenceSection extends ConsumerWidget {
  final Report report;
  const ReportEvidenceSection({super.key, required this.report});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ReportSectionTitle('Evidence (${report.evidenceCount})'),
        if (report.evidenceCount == 0)
          const EvidenceGallery(images: [])
        else
          ref.watch(reportEvidenceProvider(report.id)).when(
            loading: () => const SizedBox(
              height: 96,
              child: Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.secondary),
                ),
              ),
            ),
            error: (e, _) => const Text('Could not load evidence',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
            data: (images) => EvidenceGallery(images: images),
          ),
      ],
    );
  }
}

/// Horizontal strip of evidence thumbnails; tap to view full screen.
class EvidenceGallery extends StatelessWidget {
  final List<Uint8List> images;
  const EvidenceGallery({super.key, required this.images});

  @override
  Widget build(BuildContext context) {
    if (images.isEmpty) {
      return const Text('No evidence attached', style: TextStyle(color: AppColors.textSecondary, fontSize: 13));
    }
    return SizedBox(
      height: 96,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: images.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, i) => GestureDetector(
          onTap: () => showEvidenceViewer(context, images, i),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.memory(
              images[i],
              width: 96,
              height: 96,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (_, __, ___) => Container(
                width: 96,
                height: 96,
                color: AppColors.chip,
                child: const Icon(Icons.broken_image_outlined, color: AppColors.textSecondary),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Full-screen pager with pinch-to-zoom.
Future<void> showEvidenceViewer(BuildContext context, List<Uint8List> images, int initial) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => _EvidenceViewer(images: images, initial: initial),
    ),
  );
}

class _EvidenceViewer extends StatefulWidget {
  final List<Uint8List> images;
  final int initial;
  const _EvidenceViewer({required this.images, required this.initial});

  @override
  State<_EvidenceViewer> createState() => _EvidenceViewerState();
}

class _EvidenceViewerState extends State<_EvidenceViewer> {
  late final PageController _controller = PageController(initialPage: widget.initial);
  late int _index = widget.initial;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text('Evidence ${_index + 1} / ${widget.images.length}'),
      ),
      body: PageView.builder(
        controller: _controller,
        itemCount: widget.images.length,
        onPageChanged: (i) => setState(() => _index = i),
        itemBuilder: (_, i) => InteractiveViewer(
          maxScale: 5,
          child: Center(
            child: Image.memory(
              widget.images[i],
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined, color: Colors.white54, size: 48),
            ),
          ),
        ),
      ),
    );
  }
}

/// Audit trail, oldest at the top.
class ReportHistoryTimeline extends StatelessWidget {
  final List<ReportAction> actions;
  const ReportHistoryTimeline({super.key, required this.actions});

  (IconData, Color) _style(ReportActionType t) => switch (t) {
    ReportActionType.submitted => (Icons.flag_outlined, AppColors.gold),
    ReportActionType.assigned => (Icons.shield_outlined, AppColors.purple),
    ReportActionType.reviewStarted => (Icons.manage_search, AppColors.blue),
    ReportActionType.escalated => (Icons.priority_high, AppColors.liveRed),
    ReportActionType.resolved => (Icons.check_circle_outline, AppColors.green),
    ReportActionType.rejected => (Icons.cancel_outlined, AppColors.pink),
    ReportActionType.note => (Icons.sticky_note_2_outlined, AppColors.silver),
  };

  @override
  Widget build(BuildContext context) {
    if (actions.isEmpty) {
      return const Text('No activity yet', style: TextStyle(color: AppColors.textSecondary, fontSize: 13));
    }
    return Column(
      children: [
        for (var i = 0; i < actions.length; i++)
          _row(actions[i], isLast: i == actions.length - 1),
      ],
    );
  }

  Widget _row(ReportAction a, {required bool isLast}) {
    final (icon, color) = _style(a.action);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 32,
            child: Column(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(color: color.withValues(alpha: 0.16), shape: BoxShape.circle),
                  child: Icon(icon, size: 15, color: color),
                ),
                if (!isLast) Expanded(child: Container(width: 1.5, color: AppColors.hairline)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(a.action.label,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13.5)),
                  const SizedBox(height: 2),
                  Text('${a.byName.isEmpty ? 'System' : a.byName} • ${reportDateTime(a.createdAt)}',
                      style: const TextStyle(color: AppColors.textSecondary, fontSize: 11.5)),
                  if (a.note != null && a.note!.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(a.note!, style: const TextStyle(color: Colors.white70, fontSize: 12.5, height: 1.35)),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}