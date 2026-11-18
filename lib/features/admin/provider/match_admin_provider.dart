import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/match_admin_model.dart';
import '../repository/match_admin_repository.dart';

final matchAdminRepositoryProvider = Provider<MatchAdminRepository>((ref) => MatchAdminRepository());

final allManagedMatchesProvider = StreamProvider<List<ManagedMatch>>((ref) {
  return ref.watch(matchAdminRepositoryProvider).watchAll();
});

final managedMatchProvider = StreamProvider.autoDispose.family<ManagedMatch?, String>((ref, matchId) {
  return ref.watch(matchAdminRepositoryProvider).watchOne(matchId);
});

final matchRoomAdminProvider = StreamProvider.autoDispose.family<RoomCredentials?, String>((ref, matchId) {
  return ref.watch(matchAdminRepositoryProvider).watchRoom(matchId);
});

final approvedTeamsProvider = StreamProvider.autoDispose.family<List<AssignedTeam>, String>((ref, tournamentId) {
  return ref.watch(matchAdminRepositoryProvider).watchApprovedTeams(tournamentId);
});

// --- Tabs ---

class MatchTabState extends Notifier<MatchStatus> {
  @override
  MatchStatus build() => MatchStatus.upcoming;
  void setTab(MatchStatus s) => state = s;
}

final matchTabProvider = NotifierProvider<MatchTabState, MatchStatus>(MatchTabState.new);

final matchesForTabProvider = Provider<AsyncValue<List<ManagedMatch>>>((ref) {
  final tab = ref.watch(matchTabProvider);
  return ref.watch(allManagedMatchesProvider).whenData((all) {
    final list = all.where((m) => m.status == tab).toList();
    // Upcoming: soonest first. Everything else: most recent first.
    list.sort((a, b) =>
    tab == MatchStatus.upcoming ? a.scheduledAt.compareTo(b.scheduledAt) : b.scheduledAt.compareTo(a.scheduledAt));
    return list;
  });
});

final matchCountsProvider = Provider<Map<MatchStatus, int>>((ref) {
  final all = ref.watch(allManagedMatchesProvider).value ?? const <ManagedMatch>[];
  return {for (final s in MatchStatus.values) s: all.where((m) => m.status == s).length};
});

// --- Actions ---

class MatchAdminActionsController extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() => const AsyncData(null);

  MatchAdminRepository get _repo => ref.read(matchAdminRepositoryProvider);
  String get _uid => FirebaseAuth.instance.currentUser?.uid ?? '';

  /// Runs [action]; returns null on success or a readable error message.
  Future<String?> _run(Future<void> Function() action) async {
    state = const AsyncLoading();
    try {
      await action();
      state = const AsyncData(null);
      return null;
    } catch (e, st) {
      state = AsyncError(e, st);
      return e.toString().replaceFirst('Exception: ', '');
    }
  }

  Future<({String? id, String? error})> create({
    required String tournamentId,
    required int matchNumber,
    required String matchType,
    required String mode,
    required String map,
    required DateTime scheduledAt,
    required List<AssignedTeam> teams,
    String? roomId,
    String? roomPassword,
  }) async {
    String? id;
    final error = await _run(() async {
      id = await _repo.createMatch(
        tournamentId: tournamentId,
        matchNumber: matchNumber,
        matchType: matchType,
        mode: mode,
        map: map,
        scheduledAt: scheduledAt,
        teams: teams,
        roomId: roomId,
        roomPassword: roomPassword,
        actorUid: _uid,
      );
    });
    return (id: id, error: error);
  }

  Future<String?> update({
    required String matchId,
    required int matchNumber,
    required String matchType,
    required String mode,
    required String map,
    required DateTime scheduledAt,
  }) =>
      _run(() => _repo.updateMatch(
        matchId: matchId,
        matchNumber: matchNumber,
        matchType: matchType,
        mode: mode,
        map: map,
        scheduledAt: scheduledAt,
        actorUid: _uid,
      ));

  Future<String?> assignTeams(String matchId, List<AssignedTeam> teams) =>
      _run(() => _repo.assignTeams(matchId: matchId, teams: teams, actorUid: _uid));

  Future<String?> saveRoom(String matchId, String roomId, String roomPassword) => _run(
          () => _repo.saveRoomCredentials(matchId: matchId, roomId: roomId, roomPassword: roomPassword, actorUid: _uid));

  /// Saves the entered credentials, then publishes. Returns an error message,
  /// or null on success.
  Future<String?> saveAndPublish(String matchId, String roomId, String roomPassword) => _run(() async {
    await _repo.saveRoomCredentials(
        matchId: matchId, roomId: roomId, roomPassword: roomPassword, actorUid: _uid);
    await _repo.publishRoom(matchId: matchId, actorUid: _uid);
  });

  Future<String?> changeStatus(String matchId, MatchStatus to) =>
      _run(() => _repo.changeStatus(matchId: matchId, to: to, actorUid: _uid));

  /// Returns the number of cleaned matches as text, or an error message.
  Future<String> migrateLegacy() async {
    int count = 0;
    final error = await _run(() async {
      count = await _repo.migrateLegacyCredentials(actorUid: _uid);
    });
    return error ?? 'Moved credentials out of $count public match document(s).';
  }
}

final matchAdminActionsControllerProvider =
NotifierProvider<MatchAdminActionsController, AsyncValue<void>>(MatchAdminActionsController.new);