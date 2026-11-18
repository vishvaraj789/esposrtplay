import 'dart:io';
import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/user_service.dart';
import '../../auth/provider/auth_provider.dart';
import '../models/report_model.dart';
import '../repository/report_repository.dart';

final reportRepositoryProvider = Provider<ReportRepository>((ref) => ReportRepository());

// ---------------------------------------------------------------------------
// Reads
// ---------------------------------------------------------------------------

/// The signed-in player's own reports.
final myReportsProvider = StreamProvider<List<Report>>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return Stream.value(const <Report>[]);
  return ref.watch(reportRepositoryProvider).watchMyReports(user.uid);
});

final reportProvider = StreamProvider.family<Report?, String>((ref, id) {
  return ref.watch(reportRepositoryProvider).watchReport(id);
});

/// The screenshots attached to one report (loaded on demand).
final reportEvidenceProvider = FutureProvider.autoDispose.family<List<Uint8List>, String>((ref, id) {
  return ref.watch(reportRepositoryProvider).fetchEvidence(id);
});

final reportHistoryProvider = StreamProvider.family<List<ReportAction>, String>((ref, id) {
  return ref.watch(reportRepositoryProvider).watchHistory(id);
});

/// Admin: every report.
final allReportsProvider = StreamProvider<List<Report>>((ref) {
  return ref.watch(reportRepositoryProvider).watchAllReports();
});

final moderatorsProvider = StreamProvider<List<Moderator>>((ref) {
  return ref.watch(reportRepositoryProvider).watchModerators();
});

/// Reports that still need attention (pending or under review). Used for the
/// dashboard badge.
final openReportsCountProvider = Provider<int>((ref) {
  final reports = ref.watch(allReportsProvider).value ?? const <Report>[];
  return reports.where((r) => r.isOpen).length;
});

// ---------------------------------------------------------------------------
// Admin list filters (local UI state)
// ---------------------------------------------------------------------------

class ReportSearchState extends Notifier<String> {
  @override
  String build() => '';
  void setQuery(String query) => state = query;
}

final reportSearchProvider = NotifierProvider<ReportSearchState, String>(ReportSearchState.new);

enum ReportFilter { all, pending, underReview, resolved, rejected, escalated, unassigned }

extension ReportFilterX on ReportFilter {
  String get label => switch (this) {
    ReportFilter.all => 'All',
    ReportFilter.pending => 'Pending',
    ReportFilter.underReview => 'Under Review',
    ReportFilter.resolved => 'Resolved',
    ReportFilter.rejected => 'Rejected',
    ReportFilter.escalated => 'Escalated',
    ReportFilter.unassigned => 'Unassigned',
  };
}

class ReportFilterState extends Notifier<ReportFilter> {
  @override
  ReportFilter build() => ReportFilter.all;
  void setFilter(ReportFilter filter) => state = filter;
}

final reportFilterProvider = NotifierProvider<ReportFilterState, ReportFilter>(ReportFilterState.new);

class ReportTypeFilterState extends Notifier<ReportType?> {
  @override
  ReportType? build() => null;
  void setType(ReportType? type) => state = type;
}

final reportTypeFilterProvider = NotifierProvider<ReportTypeFilterState, ReportType?>(ReportTypeFilterState.new);

final filteredReportsProvider = Provider<AsyncValue<List<Report>>>((ref) {
  final reportsAsync = ref.watch(allReportsProvider);
  final query = ref.watch(reportSearchProvider).toLowerCase().trim();
  final filter = ref.watch(reportFilterProvider);
  final type = ref.watch(reportTypeFilterProvider);

  return reportsAsync.whenData((reports) {
    final list = reports.where((r) {
      final matchesQuery = query.isEmpty ||
          r.title.toLowerCase().contains(query) ||
          r.reporterName.toLowerCase().contains(query) ||
          r.subjectLabel.toLowerCase().contains(query) ||
          r.id.toLowerCase().startsWith(query);

      final matchesFilter = switch (filter) {
        ReportFilter.all => true,
        ReportFilter.pending => r.status == ReportStatus.pending,
        ReportFilter.underReview => r.status == ReportStatus.underReview,
        ReportFilter.resolved => r.status == ReportStatus.resolved,
        ReportFilter.rejected => r.status == ReportStatus.rejected,
        ReportFilter.escalated => r.escalated && r.isOpen,
        ReportFilter.unassigned => !r.isAssigned && r.isOpen,
      };

      return matchesQuery && matchesFilter && (type == null || r.type == type);
    }).toList();

    // Open + escalated first, then newest. Closed reports sink to the bottom.
    list.sort((a, b) {
      int rank(Report r) => !r.isOpen ? 2 : (r.escalated ? 0 : 1);
      final byRank = rank(a).compareTo(rank(b));
      return byRank != 0 ? byRank : b.createdAt.compareTo(a.createdAt);
    });
    return list;
  });
});

// ---------------------------------------------------------------------------
// Actions
// ---------------------------------------------------------------------------

/// Player: file a report.
class ReportSubmitController extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() => const AsyncData(null);

  /// Returns the new report id, or null on failure (error is in [state]).
  Future<String?> submit({
    required ReportType type,
    required String title,
    required String description,
    String? reportedUid,
    String? reportedName,
    String? reportedTeamId,
    String? reportedTeamName,
    String? matchId,
    String? matchLabel,
    List<File> evidence = const [],
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      state = AsyncError(StateError('You need to be signed in to report.'), StackTrace.current);
      return null;
    }

    state = const AsyncLoading();
    try {
      final id = await ref.read(reportRepositoryProvider).submitReport(
        reporterUid: user.uid,
        reporterName: await _displayName(user),
        type: type,
        title: title,
        description: description,
        reportedUid: reportedUid,
        reportedName: reportedName,
        reportedTeamId: reportedTeamId,
        reportedTeamName: reportedTeamName,
        matchId: matchId,
        matchLabel: matchLabel,
        evidence: evidence,
      );
      state = const AsyncData(null);
      return id;
    } catch (e, st) {
      state = AsyncError(e, st);
      return null;
    }
  }

  Future<String> _displayName(User user) async {
    try {
      final profile = await UserService.instance.getUserProfile(user.uid);
      final nick = (profile?['nickname'] ?? '') as String;
      if (nick.isNotEmpty) return nick;
      final full = (profile?['fullName'] ?? '') as String;
      if (full.isNotEmpty) return full;
    } catch (_) {
      // Fall through to the auth profile.
    }
    return user.displayName ?? user.email?.split('@').first ?? 'Player';
  }
}

final reportSubmitControllerProvider =
NotifierProvider<ReportSubmitController, AsyncValue<void>>(ReportSubmitController.new);

/// Admin: move a report through the workflow.
class ReportAdminActionsController extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() => const AsyncData(null);

  ReportRepository get _repo => ref.read(reportRepositoryProvider);

  String get _byUid => FirebaseAuth.instance.currentUser?.uid ?? '';
  String get _byName => 'Admin';

  Future<bool> assign(String reportId, Moderator moderator) => _run(() => _repo.assign(
    reportId: reportId,
    moderatorUid: moderator.uid,
    moderatorName: moderator.name,
    byUid: _byUid,
    byName: _byName,
  ));

  /// Assign to the signed-in admin (the "take this one" shortcut).
  Future<bool> assignToMe(String reportId) => assign(reportId, Moderator(uid: _byUid, name: _byName));

  Future<bool> startReview(String reportId) =>
      _run(() => _repo.startReview(reportId: reportId, byUid: _byUid, byName: _byName));

  Future<bool> escalate(String reportId, String reason) =>
      _run(() => _repo.escalate(reportId: reportId, reason: reason, byUid: _byUid, byName: _byName));

  Future<bool> resolve(String reportId, String note) =>
      _run(() => _repo.resolve(reportId: reportId, note: note, byUid: _byUid, byName: _byName));

  Future<bool> reject(String reportId, String note) =>
      _run(() => _repo.reject(reportId: reportId, note: note, byUid: _byUid, byName: _byName));

  Future<bool> _run(Future<void> Function() action) async {
    state = const AsyncLoading();
    try {
      await action();
      state = const AsyncData(null);
      return true;
    } catch (e, st) {
      state = AsyncError(e, st);
      return false;
    }
  }
}

final reportAdminActionsControllerProvider =
NotifierProvider<ReportAdminActionsController, AsyncValue<void>>(ReportAdminActionsController.new);