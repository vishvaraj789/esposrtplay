import 'package:flutter/material.dart';

import '../models/match_model.dart';
import 'match_status_chip.dart';

const _kCard = Color(0xFF171821);
const _kHairline = Color(0xFF2A2C38);
const _kTextSecondary = Color(0xFF9CA0AF);
const _kGreen = Color(0xFF3DDC84);
const _kGold = Color(0xFFFFC24B);

class MatchCard extends StatelessWidget {
  final MatchModel match;
  final VoidCallback? onTap;

  const MatchCard({super.key, required this.match, this.onTap});

  String _formatTime(DateTime t) {
    t = t.toLocal();
    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    final m = t.minute.toString().padLeft(2, '0');
    final period = t.hour >= 12 ? 'PM' : 'AM';
    return '${t.day}/${t.month} · $h:$m $period';
  }

  /// One line that tells the player what to look at next.
  ({String text, Color color, IconData icon})? get _footer {
    if (match.isCancelled) return (text: 'Match cancelled', color: _kTextSecondary, icon: Icons.block);
    if (match.isCompleted) {
      if (match.hasWinner) return (text: 'Winner: ${match.winnerName ?? ''}', color: _kGreen, icon: Icons.emoji_events);
      return match.resultPublished
          ? (text: 'Result published', color: _kGreen, icon: Icons.emoji_events)
          : (text: 'Result pending', color: _kTextSecondary, icon: Icons.hourglass_empty);
    }
    if (match.roomPublished || match.hasRoomInfo) {
      return (text: 'Room details released', color: _kGold, icon: Icons.meeting_room_outlined);
    }
    return (text: 'Room details not released yet', color: _kTextSecondary, icon: Icons.lock_clock);
  }

  @override
  Widget build(BuildContext context) {
    final footer = _footer;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: _kCard,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _kHairline),
        ),
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    '${match.label}${match.map.isEmpty ? '' : ' · ${match.map}'}',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: _kTextSecondary, fontSize: 11.5),
                  ),
                ),
                MatchStatusChip(status: match.status),
              ],
            ),
            const SizedBox(height: 10),
            if (match.isHeadToHead)
              Row(
                children: [
                  Expanded(
                    child: Text(
                      match.teamAName,
                      style: TextStyle(
                        color: match.winnerId == match.teamAId ? _kGreen : Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Text('VS', style: TextStyle(color: _kTextSecondary, fontSize: 11, fontWeight: FontWeight.w700)),
                  ),
                  Expanded(
                    child: Text(
                      match.teamBName,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        color: match.winnerId == match.teamBId ? _kGreen : Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              )
            else
              Text(
                '${matchModeLabel(match.mode)} · ${match.matchType} · ${match.teams.length} teams',
                style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700),
              ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.schedule, size: 13, color: _kTextSecondary),
                const SizedBox(width: 4),
                Text(_formatTime(match.scheduledAt), style: const TextStyle(color: _kTextSecondary, fontSize: 11)),
                const Spacer(),
                if (footer != null) ...[
                  Icon(footer.icon, size: 13, color: footer.color),
                  const SizedBox(width: 4),
                  Text(footer.text, style: TextStyle(color: footer.color, fontSize: 11, fontWeight: FontWeight.w600)),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}