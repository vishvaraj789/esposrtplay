import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../routes/route_names.dart';
import '../../home/provider/home_dashboard_provider.dart';
import '../model/tournament_model.dart';
import '../provider/tournament_provider.dart';
import '../widgets/tournament_list_card.dart';

const kBg = Color(0xFF0B0C12);
const kChip = Color(0xFF1D1E29);
const kHairline = Color(0xFF2A2C38);
const kTextSecondary = Color(0xFF9CA0AF);
const kPurple = Color(0xFF8B5CF6);

/// Browse tournaments: tabs by status, a Solo / Duo / Squad filter, and search.
class TournamentsScreen extends ConsumerStatefulWidget {
  const TournamentsScreen({super.key});

  @override
  ConsumerState<TournamentsScreen> createState() => _TournamentsScreenState();
}

class _TournamentsScreenState extends ConsumerState<TournamentsScreen> {
  static const _tabs = ['Live', 'Upcoming', 'Completed', 'Mine'];
  static const _tabStatus = [TournamentStatus.live, TournamentStatus.upcoming, TournamentStatus.completed];

  static const _filters = <(String, TournamentMode?, IconData?)>[
    ('All', null, null),
    ('Solo', TournamentMode.solo, Icons.person),
    ('Duo', TournamentMode.duo, Icons.person_outline),
    ('Squad', TournamentMode.squad, Icons.groups),
    ('Clash Squad', TournamentMode.clashSquad, Icons.gps_fixed),
  ];

  int _tab = 1; // open on Upcoming: that is where players can join
  int _filter = 0;
  bool _searching = false;
  String _query = '';
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _matchesSearch(Tournament t) {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return t.name.toLowerCase().contains(q) ||
        t.map.toLowerCase().contains(q) ||
        t.game.toLowerCase().contains(q) ||
        t.matchType.toLowerCase().contains(q) ||
        modeLabel(t.mode).toLowerCase().contains(q);
  }

  /// True once the registration deadline has passed.
  bool _registrationEnded(Tournament t) => t.registrationEnd != null && DateTime.now().isAfter(t.registrationEnd!);

  List<Tournament> _apply(List<Tournament> source, Set<String> registeredIds) {
    final mode = _filters[_filter].$2;
    final list = source.where((t) {
      if (t.isExpired) return false;
      if (mode != null && t.mode != mode) return false;
      if (!_matchesSearch(t)) return false;
      // Upcoming tab: hide tournaments whose registration has closed, unless
      // the player is already registered (they still need to find it).
      if (_tab == 1 && _registrationEnded(t) && !registeredIds.contains(t.id)) return false;
      return true;
    }).toList();
    if (_tab == 2) list.sort((a, b) => b.startTime.compareTo(a.startTime)); // newest finished first
    return list;
  }

  void _toggleSearch() {
    setState(() {
      _searching = !_searching;
      if (!_searching) {
        _query = '';
        _searchController.clear();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final mine = ref.watch(myRegistrationsProvider);
    final registrationByTournament = {for (final r in mine) r.tournament.id: r.registration};

    // The "Mine" tab reuses the registrations already loaded for the home screen.
    final AsyncValue<List<Tournament>> listAsync = _tab == 3
        ? AsyncData(mine.map((r) => r.tournament).toList())
        : ref.watch(tournamentsProvider(_tabStatus[_tab]));

    return Scaffold(
      backgroundColor: kBg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 0), child: _header()),
            const SizedBox(height: 14),
            _tabBar(),
            const SizedBox(height: 14),
            _filterChips(),
            const SizedBox(height: 14),
            Expanded(
              child: listAsync.when(
                loading: () => const Center(child: CircularProgressIndicator(strokeWidth: 2, color: kPurple)),
                error: (e, _) {
                  debugPrint('[tournaments] load failed: $e');
                  final detail = e.toString();
                  return _message(
                    Icons.cloud_off,
                    'Could not load tournaments',
                    'Pull down to try again.\n${detail.length > 220 ? detail.substring(0, 220) : detail}',
                  );
                },
                data: (source) {
                  final visible = _apply(source, registrationByTournament.keys.toSet());
                  return RefreshIndicator(
                    onRefresh: () async => ref.invalidate(tournamentsProvider),
                    child: visible.isEmpty
                        ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [SizedBox(height: 260, child: _emptyState())],
                    )
                        : ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                      itemCount: visible.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 14),
                      itemBuilder: (context, i) {
                        final t = visible[i];
                        return TournamentListCard(
                          tournament: t,
                          registration: registrationByTournament[t.id],
                          onTap: () => context.push(Routes.tournamentDetailsPath(t.id)),
                        );
                      },
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header() {
    if (_searching) {
      return Row(
        children: [
          Expanded(
            child: TextField(
              controller: _searchController,
              autofocus: true,
              style: const TextStyle(color: Colors.white),
              cursorColor: kPurple,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'Search name, map or mode',
                hintStyle: const TextStyle(color: kTextSecondary),
                prefixIcon: const Icon(Icons.search, color: kTextSecondary),
                filled: true,
                fillColor: kChip,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
          ),
          const SizedBox(width: 6),
          IconButton(onPressed: _toggleSearch, icon: const Icon(Icons.close, color: Colors.white)),
        ],
      );
    }
    return Row(
      children: [
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Tournaments', style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800)),
              SizedBox(height: 2),
              Text('Compete. Dominate. Win.', style: TextStyle(color: kTextSecondary, fontSize: 13)),
            ],
          ),
        ),
        IconButton(onPressed: _toggleSearch, icon: const Icon(Icons.search, color: Colors.white, size: 24)),
      ],
    );
  }

  Widget _tabBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: List.generate(_tabs.length, (i) {
          final active = i == _tab;
          return Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => _tab = i),
              child: Column(
                children: [
                  Text(
                    _tabs[i].toUpperCase(),
                    style: TextStyle(
                      color: active ? kPurple : kTextSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.4,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(height: 2, color: active ? kPurple : Colors.transparent),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _filterChips() {
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: _filters.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final (label, _, icon) = _filters[i];
          final active = i == _filter;
          return GestureDetector(
            onTap: () => setState(() => _filter = i),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: active ? kPurple.withValues(alpha: 0.18) : kChip,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: active ? kPurple : kHairline),
              ),
              child: Row(
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 15, color: active ? kPurple : kTextSecondary),
                    const SizedBox(width: 6),
                  ],
                  Text(label,
                      style: TextStyle(
                        color: active ? Colors.white : kTextSecondary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      )),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _emptyState() {
    final filtering = _filter != 0 || _query.trim().isNotEmpty;
    if (_tab == 3) {
      return _message(Icons.emoji_events_outlined, 'No registered tournaments',
          'Join an upcoming tournament and it will show up here.');
    }
    return _message(
      Icons.search_off,
      filtering ? 'No tournaments match' : 'No ${_tabs[_tab].toLowerCase()} tournaments',
      filtering ? 'Try a different mode or search.' : 'Check back soon.',
    );
  }

  Widget _message(IconData icon, String title, String subtitle) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 44, color: kTextSecondary),
          const SizedBox(height: 12),
          Text(title, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(subtitle, style: const TextStyle(color: kTextSecondary, fontSize: 12.5)),
        ],
      ),
    );
  }
}