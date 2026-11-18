import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/match_result.dart';
import '../models/scoring_rules.dart';
import '../repository/results_repository.dart';

final resultsRepositoryProvider = Provider<ResultsRepository>((ref) => ResultsRepository());

/// The saved result for a match. Admins can read drafts; players can only
/// read published results, so the player screen only watches this once the
/// public match document says `resultPublished` (Firestore ends a listener for
/// good when a read is denied).
final matchResultProvider = StreamProvider.autoDispose.family<MatchResult?, String>((ref, matchId) {
  return ref.watch(resultsRepositoryProvider).watchResult(matchId);
});

/// The tournament's stored scoring rules (Free Fire MAX defaults if unset).
final scoringRulesProvider = FutureProvider.autoDispose.family<ScoringRules, String>((ref, tournamentId) {
  return ref.watch(resultsRepositoryProvider).loadRules(tournamentId);
});

class ResultsActionsController extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() => const AsyncData(null);

  /// Returns null on success or a readable error message.
  Future<String?> save({
    required String matchId,
    required List<ResultInput> inputs,
    required bool publish,
  }) async {
    state = const AsyncLoading();
    try {
      await ref.read(resultsRepositoryProvider).saveResults(
        matchId: matchId,
        inputs: inputs,
        publish: publish,
        actorUid: FirebaseAuth.instance.currentUser?.uid ?? '',
      );
      state = const AsyncData(null);
      return null;
    } catch (e, st) {
      state = AsyncError(e, st);
      return e.toString().replaceFirst('Exception: ', '');
    }
  }
}

final resultsActionsControllerProvider =
NotifierProvider<ResultsActionsController, AsyncValue<void>>(ResultsActionsController.new);