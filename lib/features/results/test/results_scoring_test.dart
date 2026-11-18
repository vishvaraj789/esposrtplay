import 'package:flutter/material.dart';

import '../../tournaments/model/tournament_model.dart';

const _kCard = Color(0xFF171821);
const _kHairline = Color(0xFF2A2C38);
const _kGold = Color(0xFFFFC24B);
const _kSilver = Color(0xFFC0C6D4);
const _kBronze = Color(0xFFCD7F32);
const _kTextSecondary = Color(0xFF9CA0AF);

/// Full standings for a tournament.
///
///   Solo:        Rank | Player | Matches | Wins | Kills | Total Points
///   Duo/Squad:   Rank | Team   | Members | Matches | Wins | Kills | Total Points
///
/// Rows come from the generated leaderboard document, so nothing here is
/// calculated or edited by hand.
class LeaderboardTable extends StatelessWidget {
  final List<LeaderboardEntry> entries;
  final TournamentMode mode;

  const LeaderboardTable({super.key, required this.entries, required this.mode});

  bool get _isSolo => mode == TournamentMode.solo;

  static const double _rankW = 30;
  static const double _statW = 42;
  static const double _pointsW = 50;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: _kCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _kHairline),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Column(
        children: [
          _headerRow(),
          const Divider(color: _kHairline, height: 12),
          for (final e in entries) _row(e),
        ],
      ),
    );
  }

  Widget _headerRow() {
    return Row(children: [
      _cell('Rank', _rankW, header: true),
      Expanded(child: _text(_isSolo ? 'Player' : 'Team', header: true, align: TextAlign.left)),
      if (!_isSolo) _cell('Members', _statW, header: true),
      _cell('Matches', _statW, header: true),
      _cell('Wins', _statW, header: true),
      _cell('Kills', _statW, header: true),
      _cell(_isSolo ? 'Total Points' : 'Points', _pointsW, header: true),
    ]);
  }

  Widget _row(LeaderboardEntry e) {
    final color = switch (e.rank) {
      1 => _kGold,
      2 => _kSilver,
      3 => _kBronze,
      _ => _kTextSecondary,
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(children: [
        SizedBox(
          width: _rankW,
          child: Text('${e.rank}', style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.w800)),
        ),
        Expanded(
          child: Text(e.teamName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w600)),
        ),
        if (!_isSolo) _cell('${e.members}', _statW),
        _cell('${e.matches}', _statW),
        _cell('${e.wins}', _statW),
        _cell('${e.kills}', _statW),
        _cell('${e.points}', _pointsW, bold: true, color: e.rank <= 3 ? color : Colors.white),
      ]),
    );
  }

  Widget _cell(String text, double width, {bool header = false, bool bold = false, Color? color}) {
    return SizedBox(
      width: width,
      child: _text(text, header: header, bold: bold, color: color, align: TextAlign.center),
    );
  }

  /// Scales down instead of wrapping, so full words like "Matches" fit narrow
  /// phones without abbreviating.
  Widget _text(String text, {bool header = false, bool bold = false, Color? color, TextAlign align = TextAlign.center}) {
    final style = header
        ? const TextStyle(color: _kTextSecondary, fontSize: 10.5, fontWeight: FontWeight.w700)
        : TextStyle(color: color ?? Colors.white, fontSize: 13, fontWeight: bold ? FontWeight.w800 : FontWeight.w500);
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: align == TextAlign.left ? Alignment.centerLeft : Alignment.center,
      child: Text(text, maxLines: 1, style: style),
    );
  }
}