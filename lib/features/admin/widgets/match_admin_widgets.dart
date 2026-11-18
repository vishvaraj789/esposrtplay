import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../models/match_admin_model.dart';

Color matchStatusColor(MatchStatus s) => switch (s) {
  MatchStatus.upcoming => AppColors.orange,
  MatchStatus.live => AppColors.liveRed,
  MatchStatus.completed => AppColors.green,
  MatchStatus.cancelled => AppColors.textSecondary,
};

String formatMatchTime(DateTime t) {
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  final m = t.minute.toString().padLeft(2, '0');
  final period = t.hour >= 12 ? 'PM' : 'AM';
  return '${t.day}/${t.month}/${t.year} · $h:$m $period';
}

class MatchStatusBadge extends StatelessWidget {
  final MatchStatus status;
  const MatchStatusBadge({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final color = matchStatusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(6)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (status == MatchStatus.live) ...[
            Container(width: 6, height: 6, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
            const SizedBox(width: 4),
          ],
          Text(
            status.name.toUpperCase(),
            style: TextStyle(color: color, fontSize: 9.5, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

class ManagedMatchCard extends StatelessWidget {
  final ManagedMatch match;
  final String tournamentName;
  final VoidCallback? onTap;

  const ManagedMatchCard({super.key, required this.match, required this.tournamentName, this.onTap});

  @override
  Widget build(BuildContext context) {
    final m = match;
    final roomColor = m.roomPublished ? AppColors.green : AppColors.textSecondary;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.hairline),
      ),
      child: Material(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        tournamentName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14),
                      ),
                    ),
                    const SizedBox(width: 8),
                    MatchStatusBadge(status: m.status),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${m.label} · ${m.map.isEmpty ? 'Map TBA' : m.map} · ${modeLabel(m.mode)}',
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(formatMatchTime(m.scheduledAt), style: TextStyle(color: AppColors.textSecondary, fontSize: 11.5)),
                    Row(
                      children: [
                        Icon(Icons.groups_outlined, size: 14, color: AppColors.textSecondary),
                        const SizedBox(width: 3),
                        Text('${m.teams.length}', style: TextStyle(color: AppColors.textSecondary, fontSize: 11.5)),
                        const SizedBox(width: 10),
                        Icon(m.roomPublished ? Icons.lock_open : Icons.lock_outline, size: 14, color: roomColor),
                        const SizedBox(width: 3),
                        Text(
                          m.roomPublished ? 'Room published' : 'Room hidden',
                          style: TextStyle(color: roomColor, fontSize: 11.5),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Checkbox list of the teams that can be put in a match.
class TeamSelector extends StatelessWidget {
  final List<AssignedTeam> options;
  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;

  const TeamSelector({super.key, required this.options, required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    if (options.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text(
          'No approved teams in this tournament yet. Approve registrations first.',
          style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
        ),
      );
    }
    return Column(
      children: options.map((t) {
        final isSelected = selected.contains(t.teamId);
        return CheckboxListTile(
          value: isSelected,
          dense: true,
          contentPadding: EdgeInsets.zero,
          activeColor: AppColors.primary,
          controlAffinity: ListTileControlAffinity.leading,
          title: Text(t.teamName, style: const TextStyle(color: Colors.white)),
          onChanged: (v) {
            final next = {...selected};
            if (v == true) {
              next.add(t.teamId);
            } else {
              next.remove(t.teamId);
            }
            onChanged(next);
          },
        );
      }).toList(),
    );
  }
}