import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../admin/models/announcement_model.dart';
import '../../auth/provider/auth_provider.dart';
import '../../matches/models/match_model.dart';
import '../../matches/provider/match_provider.dart';
import '../../tournaments/model/tournament_model.dart';
import '../../tournaments/provider/tournament_provider.dart';

/// Ids of the teams the signed-in user belongs to.
final myTeamIdsProvider = Provider<Set<String>>((ref) {
  final uid = ref.watch(authStateProvider).value?.uid;
  if (uid == null) return const <String>{};
  final teams = ref.watch(userTeamsProvider(uid)).value ?? const <Team>[];
  // In a Solo tournament the player's own uid is the entry (and match) id.
  return {uid, ...teams.map((t) => t.id)};
});

// --- My upcoming matches ---------------------------------------------------

/// Live and upcoming matches that one of my teams plays in, live first and
/// then soonest first.
final myUpcomingMatchesProvider = Provider<List<MatchModel>>((ref) {
  final teamIds = ref.watch(myTeamIdsProvider);
  if (teamIds.isEmpty) return const <MatchModel>[];

  final live = ref.watch(liveMatchesProvider).value ?? const <MatchModel>[];
  final upcoming = ref.watch(upcomingMatchesProvider).value ?? const <MatchModel>[];

  final mine = [...live, ...upcoming]
      .where((m) => teamIds.contains(m.teamAId) || teamIds.contains(m.teamBId))
      .toList()
    ..sort((a, b) {
      if (a.isLive != b.isLive) return a.isLive ? -1 : 1;
      return a.scheduledAt.compareTo(b.scheduledAt);
    });
  return mine.take(5).toList();
});

// --- Recent results ---------------------------------------------------------

/// The latest completed matches whose results the admin has published.
/// Needs a composite index on matches (status ASC, scheduledAt DESC). If it is
/// missing, Firestore prints a link in the debug console to create it.
final recentResultsProvider = StreamProvider<List<MatchModel>>((ref) {
  return FirebaseFirestore.instance
      .collection('matches')
      .where('status', isEqualTo: MatchStatus.completed.name)
      .orderBy('scheduledAt', descending: true)
      .limit(15)
      .snapshots()
      .map((snap) => snap.docs
      .map((d) => MatchModel.fromFirestore(d.id, d.data()))
      .where((m) => m.resultPublished)
      .take(5)
      .toList());
});

// --- Announcements ----------------------------------------------------------

/// Only the latest few, so the home screen doesn't stream every announcement.
final homeAnnouncementsProvider = StreamProvider<List<AnnouncementModel>>((ref) {
  return FirebaseFirestore.instance
      .collection('announcements')
      .orderBy('createdAt', descending: true)
      .limit(3)
      .snapshots()
      .map((snap) => snap.docs.map((d) => AnnouncementModel.fromFirestore(d.id, d.data())).toList());
});

// --- My registered tournaments ---------------------------------------------

class MyRegistration {
  final Tournament tournament;
  final TeamRegistration registration;
  const MyRegistration(this.tournament, this.registration);
}

typedef _RegKey = ({String tournamentId, String teamId});

/// Watches ONE registration document (tournaments/{t}/registrations/{team}),
/// so the home screen never downloads a tournament's whole registration list.
final _myRegistrationProvider = StreamProvider.family<TeamRegistration?, _RegKey>((ref, key) {
  return FirebaseFirestore.instance
      .collection('tournaments')
      .doc(key.tournamentId)
      .collection('registrations')
      .doc(key.teamId)
      .snapshots()
      .map((doc) {
    final data = doc.data();
    return data == null ? null : TeamRegistration.fromFirestore(doc.id, data);
  });
});

/// Live and upcoming tournaments that one of my teams has registered for.
final myRegistrationsProvider = Provider<List<MyRegistration>>((ref) {
  final teamIds = ref.watch(myTeamIdsProvider);
  if (teamIds.isEmpty) return const <MyRegistration>[];

  final tournaments = ref.watch(liveAndUpcomingTournamentsProvider).value ?? const <Tournament>[];
  final result = <MyRegistration>[];

  for (final t in tournaments) {
    for (final teamId in teamIds) {
      final reg = ref.watch(_myRegistrationProvider((tournamentId: t.id, teamId: teamId))).value;
      if (reg != null && reg.status != RegistrationStatus.cancelled) {
        result.add(MyRegistration(t, reg));
        break; // one entry per tournament even if two of my teams joined
      }
    }
  }
  result.sort((a, b) => a.tournament.startTime.compareTo(b.tournament.startTime));
  return result;
});

// --- Recommended tournaments ------------------------------------------------

class RecommendedTournament {
  final Tournament tournament;
  final String reason;
  const RecommendedTournament(this.tournament, this.reason);
}

/// Open, not full, not already joined. Ranked by: same mode as tournaments I
/// joined before, and free entry; ties
/// go to the bigger prize pool, then the earlier start.
final recommendedTournamentsProvider = Provider<List<RecommendedTournament>>((ref) {
  final upcoming = ref.watch(tournamentsProvider(TournamentStatus.upcoming)).value ?? const <Tournament>[];
  final mine = ref.watch(myRegistrationsProvider);

  final joinedIds = mine.map((r) => r.tournament.id).toSet();
  final usualModes = mine.map((r) => r.tournament.mode).toSet();

  final scored = <({RecommendedTournament item, int score})>[];
  for (final t in upcoming) {
    if (t.isExpired || !t.isPublished || !t.isRegistrationOpen || t.isFull || joinedIds.contains(t.id)) continue;

    var score = 0;
    var reason = 'Open for registration';
    if (t.entryFee == 0) {
      score += 2;
      reason = 'Free to join';
    }
    if (usualModes.contains(t.mode)) {
      score += 3;
      reason = 'Matches the mode you play';
    }
    scored.add((item: RecommendedTournament(t, reason), score: score));
  }

  scored.sort((a, b) {
    if (a.score != b.score) return b.score.compareTo(a.score);
    final prize = b.item.tournament.prizePool.compareTo(a.item.tournament.prizePool);
    if (prize != 0) return prize;
    return a.item.tournament.startTime.compareTo(b.item.tournament.startTime);
  });
  return scored.take(6).map((e) => e.item).toList();
});