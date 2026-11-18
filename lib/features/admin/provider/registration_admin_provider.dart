import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/registration_admin_model.dart';
import '../repository/registration_admin_repository.dart';

final registrationAdminRepositoryProvider =
Provider<RegistrationAdminRepository>((ref) => RegistrationAdminRepository());

final _rawRegistrationsProvider = StreamProvider<List<AdminRegistration>>((ref) {
  return ref.watch(registrationAdminRepositoryProvider).watchAll();
});

final tournamentLookupsProvider = StreamProvider<List<TournamentLookup>>((ref) {
  return ref.watch(registrationAdminRepositoryProvider).watchTournamentLookups();
});

/// Registrations with tournament name/fee filled in, newest first.
final allRegistrationsProvider = Provider<AsyncValue<List<AdminRegistration>>>((ref) {
  final regs = ref.watch(_rawRegistrationsProvider);
  final tournaments = ref.watch(tournamentLookupsProvider).value ?? const <TournamentLookup>[];
  final byId = {for (final t in tournaments) t.id: t};

  return regs.whenData((list) {
    final merged = list.map((r) {
      final t = byId[r.tournamentId];
      return r.withTournament(name: t?.name ?? 'Unknown tournament', entryFee: t?.entryFee ?? 0);
    }).toList();
    merged.sort((a, b) {
      final ad = a.registeredAt, bd = b.registeredAt;
      if (ad == null && bd == null) return 0;
      if (ad == null) return 1;
      if (bd == null) return -1;
      return bd.compareTo(ad);
    });
    return merged;
  });
});

final registrationProvider =
StreamProvider.autoDispose.family<AdminRegistration?, ({String tournamentId, String teamId})>((ref, k) {
  return ref.watch(registrationAdminRepositoryProvider).watchOne(k.tournamentId, k.teamId);
});

final registrationAuditProvider = StreamProvider.autoDispose
    .family<List<RegistrationAuditEntry>, ({String tournamentId, String teamId})>((ref, k) {
  return ref.watch(registrationAdminRepositoryProvider).watchAudit(k.tournamentId, k.teamId);
});

final registrationTeamProvider =
FutureProvider.autoDispose.family<Map<String, dynamic>?, String>((ref, teamId) {
  return ref.watch(registrationAdminRepositoryProvider).fetchTeam(teamId);
});

// --- Search / filter (local UI state) ---

class RegistrationSearchState extends Notifier<String> {
  @override
  String build() => '';
  void setQuery(String q) => state = q;
}

final registrationSearchProvider =
NotifierProvider<RegistrationSearchState, String>(RegistrationSearchState.new);

/// null = "All".
class RegistrationStatusFilterState extends Notifier<RegistrationStatus?> {
  @override
  RegistrationStatus? build() => null;
  void setFilter(RegistrationStatus? s) => state = s;
}

final registrationStatusFilterProvider =
NotifierProvider<RegistrationStatusFilterState, RegistrationStatus?>(RegistrationStatusFilterState.new);

/// null = all tournaments.
class RegistrationTournamentFilterState extends Notifier<String?> {
  @override
  String? build() => null;
  void setFilter(String? id) => state = id;
}

final registrationTournamentFilterProvider =
NotifierProvider<RegistrationTournamentFilterState, String?>(RegistrationTournamentFilterState.new);

/// null = any payment status.
class RegistrationPaymentFilterState extends Notifier<PaymentStatus?> {
  @override
  PaymentStatus? build() => null;
  void setFilter(PaymentStatus? p) => state = p;
}

final registrationPaymentFilterProvider =
NotifierProvider<RegistrationPaymentFilterState, PaymentStatus?>(RegistrationPaymentFilterState.new);

/// Everything except the status tab: search + tournament + payment. Used both
/// for the visible list and for the per-tab counts.
final _scopedRegistrationsProvider = Provider<AsyncValue<List<AdminRegistration>>>((ref) {
  final all = ref.watch(allRegistrationsProvider);
  final query = ref.watch(registrationSearchProvider).trim().toLowerCase();
  final tournamentId = ref.watch(registrationTournamentFilterProvider);
  final payment = ref.watch(registrationPaymentFilterProvider);

  return all.whenData((list) => list.where((r) {
    if (tournamentId != null && r.tournamentId != tournamentId) return false;
    if (payment != null && r.paymentStatus != payment) return false;
    if (query.isNotEmpty &&
        !r.teamName.toLowerCase().contains(query) &&
        !r.tournamentName.toLowerCase().contains(query)) {
      return false;
    }
    return true;
  }).toList());
});

final filteredRegistrationsProvider = Provider<AsyncValue<List<AdminRegistration>>>((ref) {
  final status = ref.watch(registrationStatusFilterProvider);
  return ref
      .watch(_scopedRegistrationsProvider)
      .whenData((list) => status == null ? list : list.where((r) => r.status == status).toList());
});

/// Tab badge counts. Key null = All.
final registrationCountsProvider = Provider<Map<RegistrationStatus?, int>>((ref) {
  final list = ref.watch(_scopedRegistrationsProvider).value ?? const <AdminRegistration>[];
  final counts = <RegistrationStatus?, int>{null: list.length};
  for (final s in RegistrationStatus.values) {
    counts[s] = list.where((r) => r.status == s).length;
  }
  return counts;
});

// --- Actions ---

class RegistrationActionsController extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() => const AsyncData(null);

  /// Returns null on success, or a readable error message.
  Future<String?> changeStatus({
    required AdminRegistration registration,
    required RegistrationStatus to,
    required String actorUid,
    required String actorEmail,
    String? reason,
    bool overrodeUnpaid = false,
  }) async {
    state = const AsyncLoading();
    try {
      await ref.read(registrationAdminRepositoryProvider).changeStatus(
        tournamentId: registration.tournamentId,
        teamId: registration.teamId,
        to: to,
        actorUid: actorUid,
        actorEmail: actorEmail,
        reason: reason,
        overrodeUnpaid: overrodeUnpaid,
      );
      state = const AsyncData(null);
      return null;
    } catch (e, st) {
      state = AsyncError(e, st);
      return e.toString().replaceFirst('Exception: ', '');
    }
  }
}

final registrationActionsControllerProvider =
NotifierProvider<RegistrationActionsController, AsyncValue<void>>(RegistrationActionsController.new);