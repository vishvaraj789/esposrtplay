import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/constants/admin_config.dart';
import '../features/admin/presentation/admin_teams_screen.dart';

import 'route_names.dart';

import '../core/services/user_service.dart';

import '../features/auth/provider/auth_provider.dart';
import '../features/auth/repository/auth_repository.dart';
import '../features/auth/presentation/verify_email_screen.dart';
import '../features/auth/presentation/login_screen.dart';
import '../features/auth/presentation/register_screen.dart';
import '../features/auth/presentation/forgot_password_screen.dart';
import '../features/auth/presentation/otp_screen.dart';

import '../features/profile/presentation/achievements_screen.dart';
import '../features/profile/widgets/user_form.dart';

import '../features/navigation/main_navigation.dart';
import '../features/settings/presentation/change_password_screen.dart';
import '../features/settings/presentation/delete_account_screen.dart';
import '../features/settings/presentation/edit_profile_screen.dart';
import '../features/settings/presentation/legal_screen.dart';
import '../features/settings/presentation/notification_preferences_screen.dart';
import '../features/settings/presentation/privacy_settings_screen.dart';
import '../features/settings/presentation/settings_screen.dart';
import '../features/splash/presentation/splash_screen.dart';

import '../features/leaderboard/presentation/leaderboard_screen.dart';


import '../features/notifications/presentation/notifications_screen.dart';

import '../features/chat/presentation/chat_screen.dart';
import '../features/chat/presentation/team_chat_screen.dart';
import '../features/chat/presentation/global_chat_screen.dart';

import '../features/admin/presentation/admin_dashboard_screen.dart';
import '../features/admin/presentation/admin_tournaments_screen.dart';
import '../features/admin/presentation/admin_tournament_form_screen.dart';
import '../features/admin/presentation/admin_team_details_screen.dart';
import '../features/admin/presentation/admin_matches_screen.dart';
import '../features/admin/presentation/admin_match_create_screen.dart';
import '../features/admin/presentation/admin_match_manage_screen.dart';
import '../features/results/presentation/admin_match_results_screen.dart';
import '../features/admin/presentation/admin_announcements_screen.dart';
import '../features/admin/presentation/admin_wallet_requests_screen.dart';

import '../features/matches/presentation/matches_screen.dart';
import '../features/matches/presentation/match_details_screen.dart';
import '../features/matches/presentation/match_room_screen.dart';
import '../features/matches/presentation/match_result_screen.dart';

import '../features/tournaments/presentation/tournament_details_screen.dart';
import '../features/teams/presentation/team_create_screen.dart';
import '../features/teams/presentation/team_details_screen.dart';
import '../features/teams/presentation/find_players_screen.dart';
import '../features/teams/presentation/team_invites_screen.dart';
import '../features/teams/presentation/find_teams_screen.dart';
import '../features/teams/presentation/join_requests_screen.dart';

import '../features/tournaments/presentation/create_tournament_screen.dart';
import '../features/tournaments/presentation/bracket_screen.dart';
import '../features/tournaments/presentation/registration_details_screen.dart';

import '../features/admin/presentation/admin_players_screen.dart';
import '../features/admin/presentation/admin_player_details_screen.dart';

import '../features/admin/presentation/admin_registrations_screen.dart';
import '../features/admin/presentation/admin_registration_details_screen.dart';

import '../features/reports/presentation/report_create_screen.dart';
import '../features/reports/presentation/my_reports_screen.dart';
import '../features/reports/presentation/report_details_screen.dart';
import '../features/support/models/support_models.dart';
import '../features/support/presentation/admin_support_screen.dart';
import '../features/support/presentation/appeal_create_screen.dart';
import '../features/support/presentation/appeal_details_screen.dart';
import '../features/support/presentation/my_appeals_screen.dart';
import '../features/support/presentation/my_tickets_screen.dart';
import '../features/support/presentation/support_hub_screen.dart';
import '../features/support/presentation/ticket_chat_screen.dart';
import '../features/support/presentation/ticket_create_screen.dart';
import '../features/reports/presentation/admin_reports_screen.dart';
import '../features/reports/presentation/admin_report_details_screen.dart';

/// One page key for every main tab, so go_router updates the same page
/// instead of stacking or replacing it when the tab changes.
Page<void> _tabPage(int index) => NoTransitionPage<void>(
  key: const ValueKey('main-tabs'),
  child: MainNavigation(index: index),
);

final routerProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _AuthRefreshNotifier();

  ref.listen<AsyncValue<User?>>(authStateProvider, (previous, next) {
    // Token refreshes re-emit the same user; only a real sign-in/out matters.
    if (previous != null && previous.value?.uid == next.value?.uid) return;
    debugPrint('[redirect] authStateProvider changed: ${next.value?.uid}');
    refreshNotifier.notify();
  });
  ref.listen<int>(emailVerificationTickProvider, (previous, next) {
    refreshNotifier.notify();
  });
  ref.onDispose(refreshNotifier.dispose);

  return GoRouter(
    initialLocation: Routes.splash,
    refreshListenable: refreshNotifier,
    redirect: (context, state) => _redirect(ref, state),
    routes: [
      GoRoute(path: Routes.splash, builder: (_, __) => const SplashScreen()),
      GoRoute(path: Routes.login, builder: (_, __) => const LoginScreen()),
      GoRoute(path: Routes.register, builder: (_, __) => const RegisterScreen()),
      GoRoute(path: Routes.forgotPassword, builder: (_, __) => const ForgotPasswordScreen()),
      GoRoute(path: Routes.verifyEmail, builder: (_, __) => const VerifyEmailScreen()),
      GoRoute(
        path: Routes.otp,
        builder: (_, state) {
          final extra = state.extra as Map<String, dynamic>? ?? {};
          return OtpScreen(
            phoneNumber: extra['phoneNumber'] as String? ?? '',
            verificationId: extra['verificationId'] as String? ?? '',
          );
        },
      ),
      GoRoute(path: Routes.completeProfile, builder: (_, __) => const UserForm()),

      // ---- Bottom-nav tabs ----
      // All four tabs share ONE page key, so the router keeps a single
      // MainNavigation alive and only changes which tab it shows. (No
      // StatefulShellRoute: its shell GlobalKey could be mounted twice.)
      // Detail/create routes below stay outside, so they open full-screen over
      // the tab bar.
      GoRoute(path: Routes.home, pageBuilder: (_, __) => _tabPage(0)),
      GoRoute(path: Routes.teams, pageBuilder: (_, __) => _tabPage(1)),
      GoRoute(path: Routes.tournaments, pageBuilder: (_, __) => _tabPage(2)),
      GoRoute(path: Routes.wallet, pageBuilder: (_, __) => _tabPage(3)),
      GoRoute(path: Routes.profile, pageBuilder: (_, __) => _tabPage(4)),

      GoRoute(path: Routes.leaderboard, builder: (_, __) => const LeaderboardScreen()),

      GoRoute(path: Routes.notifications, builder: (_, __) => const NotificationsScreen()),

      GoRoute(
        path: Routes.chat,
        builder: (_, state) {
          final extra = state.extra as Map<String, dynamic>? ?? {};
          return ChatScreen(
            otherUid: extra['otherUid'] as String? ?? '',
            otherUserName: extra['otherUserName'] as String? ?? '',
          );
        },
      ),
      GoRoute(path: Routes.findPlayers, builder: (_, __) => const FindPlayersScreen()),
      GoRoute(path: Routes.teamInvites, builder: (_, __) => const TeamInvitesScreen()),
      GoRoute(path: Routes.findTeams, builder: (_, __) => const FindTeamsScreen()),
      GoRoute(path: Routes.joinRequests, builder: (_, __) => const JoinRequestsScreen()),
      GoRoute(path: Routes.globalChat, builder: (_, __) => const GlobalChatScreen()),
      GoRoute(path: Routes.adminGlobalChat, builder: (_, __) => const GlobalChatScreen()),
      GoRoute(
        path: Routes.teamChat,
        builder: (_, state) {
          final extra = state.extra as Map<String, dynamic>? ?? {};
          return TeamChatScreen(
            teamId: extra['teamId'] as String? ?? '',
            teamName: extra['teamName'] as String? ?? '',
          );
        },
      ),

      // ---- Tournaments (static 'create' before ':id') ----
      GoRoute(path: Routes.tournamentCreate, builder: (_, __) => const CreateTournamentScreen()),
      GoRoute(
        path: Routes.tournamentDetails,
        builder: (_, state) => TournamentDetailsScreen(tournamentId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: Routes.registrationDetails,
        builder: (_, state) => RegistrationDetailsScreen(
          tournamentId: state.pathParameters['id']!,
          registrationId: state.pathParameters['regId']!,
          isNew: state.uri.queryParameters['new'] == '1',
        ),
      ),
      GoRoute(
        path: Routes.tournamentBracket,
        builder: (_, state) => BracketScreen(tournamentId: state.pathParameters['id']!),
      ),

      // ---- Matches ----
      GoRoute(
        path: Routes.matches,
        builder: (_, state) => MatchesScreen(openCompleted: state.uri.queryParameters['tab'] == 'completed'),
      ),
      GoRoute(
        path: Routes.matchDetails,
        builder: (_, state) => MatchDetailsScreen(matchId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: Routes.matchRoom,
        builder: (_, state) => MatchRoomScreen(matchId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: Routes.matchResult,
        builder: (_, state) => MatchResultScreen(matchId: state.pathParameters['id']!),
      ),

      // ---- Teams (static 'create' before ':id') ----
      GoRoute(path: Routes.teamCreate, builder: (_, __) => const TeamCreateScreen()),
      GoRoute(
        path: Routes.teamDetails,
        builder: (_, state) => TeamDetailsScreen(teamId: state.pathParameters['id']!),
      ),

      // ---- Profile ----
      GoRoute(path: Routes.profileEdit, builder: (_, __) => const EditProfileScreen()),
      GoRoute(path: Routes.profileAchievements, builder: (_, __) => const AchievementsScreen()),

      // ---- Settings & account ----
      GoRoute(path: Routes.settings, builder: (_, __) => const SettingsScreen()),
      GoRoute(path: Routes.settingsPassword, builder: (_, __) => const ChangePasswordScreen()),
      GoRoute(path: Routes.settingsNotifications, builder: (_, __) => const NotificationPreferencesScreen()),
      GoRoute(path: Routes.settingsPrivacy, builder: (_, __) => const PrivacySettingsScreen()),
      GoRoute(path: Routes.settingsDeleteAccount, builder: (_, __) => const DeleteAccountScreen()),
      GoRoute(path: Routes.legalTerms, builder: (_, __) => const LegalScreen.terms()),
      GoRoute(path: Routes.legalPrivacy, builder: (_, __) => const LegalScreen.privacy()),

      // ---- Reports & complaints (static 'create' before ':id') ----
      GoRoute(path: Routes.reports, builder: (_, __) => const MyReportsScreen()),
      GoRoute(
        path: Routes.reportCreate,
        builder: (_, state) => ReportCreateScreen(
          prefill: state.extra is ReportPrefill ? state.extra as ReportPrefill : const ReportPrefill(),
        ),
      ),
      GoRoute(
        path: Routes.reportDetails,
        builder: (_, state) => ReportDetailsScreen(reportId: state.pathParameters['id']!),
      ),

      // ---- Admin (guarded by the /admin prefix check in _redirect) ----
      GoRoute(path: Routes.adminDashboard, builder: (_, __) => const AdminDashboardScreen()),
      GoRoute(path: Routes.adminTournaments, builder: (_, __) => const AdminTournamentsScreen()),
      GoRoute(
        path: Routes.adminTournamentEdit,
        builder: (_, state) => AdminTournamentFormScreen(tournamentId: state.pathParameters['id']!),
      ),
      GoRoute(path: Routes.adminTeams, builder: (_, __) => const AdminTeamsScreen()),
      GoRoute(path: Routes.adminMatches, builder: (_, __) => const AdminMatchesScreen()),
      GoRoute(path: Routes.adminMatchCreate, builder: (_, __) => const AdminMatchCreateScreen()),
      GoRoute(
        path: Routes.adminMatchManage,
        builder: (_, state) => AdminMatchManageScreen(matchId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: Routes.adminMatchResults,
        builder: (_, state) => AdminMatchResultsScreen(matchId: state.pathParameters['id']!),
      ),
      GoRoute(path: Routes.adminAnnouncements, builder: (_, __) => const AdminAnnouncementsScreen()),

      GoRoute(path: Routes.adminPlayers, builder: (_, __) => const AdminPlayersScreen()),
      GoRoute(
        path: Routes.adminPlayerDetails,
        builder: (_, state) => AdminPlayerDetailsScreen(uid: state.pathParameters['id']!),
      ),

      GoRoute(path: Routes.adminTeams, builder: (_, __) => const AdminTeamsScreen()),
      GoRoute(
        path: Routes.adminTeamDetails,
        builder: (_, state) => AdminTeamDetailsScreen(teamId: state.pathParameters['id']!),
      ),

      GoRoute(path: Routes.adminRegistrations, builder: (_, __) => const AdminRegistrationsScreen()),

      GoRoute(path: Routes.adminReports, builder: (_, __) => const AdminReportsScreen()),
      GoRoute(path: Routes.adminWalletRequests, builder: (_, __) => const AdminWalletRequestsScreen()),
      // ---- Help & support (player) ----
      GoRoute(path: Routes.support, builder: (_, __) => const SupportHubScreen()),
      GoRoute(path: Routes.supportTickets, builder: (_, __) => const MyTicketsScreen()),
      GoRoute(
        path: Routes.supportTicketCreate,
        builder: (_, state) => TicketCreateScreen(
          initialCategory: ticketCategoryFromString(state.uri.queryParameters['category']),
          initialSubject: state.uri.queryParameters['subject'] ?? '',
        ),
      ),
      GoRoute(
        path: Routes.supportTicketDetails,
        builder: (_, state) => TicketChatScreen(ticketId: state.pathParameters['id']!),
      ),
      GoRoute(path: Routes.appeals, builder: (_, __) => const MyAppealsScreen()),
      GoRoute(
        path: Routes.appealCreate,
        builder: (_, state) => AppealCreateScreen(
          type: appealTypeFromString(state.uri.queryParameters['type']),
          targetId: state.uri.queryParameters['target'] ?? '',
          label: state.uri.queryParameters['label'] ?? '',
        ),
      ),
      GoRoute(
        path: Routes.appealDetails,
        builder: (_, state) => AppealDetailsScreen(appealId: state.pathParameters['id']!),
      ),

      // ---- Help & support (admin) ----
      GoRoute(path: Routes.adminSupport, builder: (_, __) => const AdminSupportScreen()),
      GoRoute(
        path: Routes.adminSupportTicket,
        builder: (_, state) => TicketChatScreen(ticketId: state.pathParameters['id']!, staff: true),
      ),
      GoRoute(
        path: Routes.adminAppeal,
        builder: (_, state) => AppealDetailsScreen(appealId: state.pathParameters['id']!, staff: true),
      ),

      GoRoute(
        path: Routes.adminReportDetails,
        builder: (_, state) => AdminReportDetailsScreen(reportId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: Routes.adminRegistrationDetails,
        builder: (_, state) => AdminRegistrationDetailsScreen(
          tournamentId: state.pathParameters['tournamentId']!,
          teamId: state.pathParameters['teamId']!,
        ),
      ),
    ],
  );
});

const _authRoutes = {
  Routes.login,
  Routes.register,
  Routes.forgotPassword,
  Routes.otp,
};

/// Users whose profile we have already confirmed complete. A finished profile
/// never becomes unfinished, so later redirects skip the Firestore read.
final Set<String> _confirmedProfiles = <String>{};

/// Checks whether the user finished the UserForm step.
/// Returns null when it could not be checked (offline / Firestore error): the
/// caller must not treat that as "no profile", or a signed-in player would be
/// bounced from Home to the profile form and back, rebuilding the tab shell.
Future<bool?> _profileComplete(String uid) async {
  if (_confirmedProfiles.contains(uid)) return true;
  try {
    final result = await UserService.instance.hasProfile(uid);
    debugPrint('[profile] hasProfile($uid) = $result');
    if (result) _confirmedProfiles.add(uid);
    return result;
  } catch (e) {
    debugPrint('[profile] hasProfile($uid) threw: $e');
    return null;
  }
}

/// Where the profile check stands for the signed-in user.
enum _Profile { unchecked, complete, incomplete, failed }

/// Marker: the decision needs the profile check, which is async.
const _needsProfile = '\u0000needs-profile';

/// The router's redirect.
///
/// It answers SYNCHRONOUSLY whenever it already knows everything it needs
/// (signed in, and the profile was confirmed before, or this is the admin
/// account). That is every ordinary navigation after startup, including tab
/// changes. Only the first check after sign-in or a cold start does async work.
///
/// This matters: an `async` redirect always returns a Future, even when no
/// await happens, so go_router resolves the new location a frame later. Two
/// navigations can then interleave and mount the tab shell twice, which
/// Flutter reports as a "Duplicate GlobalKey" error.
FutureOr<String?> _redirect(Ref ref, GoRouterState state) {
  final location = state.matchedLocation;
  debugPrint('[redirect] location: $location');

  if (location == Routes.splash) return null;

  // Read FirebaseAuth directly: currentUser is always live, whereas the
  // provider's cached value can lag behind right after a sign-in.
  final user = FirebaseAuth.instance.currentUser;
  if (user == null) return _redirectWhenNoUser(location); // cold start only

  if (_isAdminAccount(user) || _confirmedProfiles.contains(user.uid)) {
    // Fast path: nothing left to look up, so answer without a Future.
    return _signedInRedirect(user, location, _Profile.complete);
  }
  return _redirectCheckingProfile(user, location);
}

bool _isAdminAccount(User user) => user.email?.toLowerCase() == kAdminEmail.toLowerCase();

/// currentUser is null either because nobody is signed in or because FirebaseAuth
/// has not restored the session yet (cold start). Wait briefly for it.
Future<String?> _redirectWhenNoUser(String location) async {
  User? user;
  try {
    // Emits the current state immediately, so this only waits on cold start.
    user = await FirebaseAuth.instance.authStateChanges().first.timeout(const Duration(seconds: 8));
  } catch (_) {
    user = null;
  }
  debugPrint('[redirect] user: ${user?.uid}');

  if (user == null) {
    // Terms and Privacy can be read before signing in.
    final isLegal = location == Routes.legalTerms || location == Routes.legalPrivacy;
    final target = isLegal || _authRoutes.contains(location) ? null : Routes.login;
    debugPrint('[redirect] not logged in -> $target');
    return target;
  }
  if (_isAdminAccount(user) || _confirmedProfiles.contains(user.uid)) {
    return _signedInRedirect(user, location, _Profile.complete);
  }
  return _redirectCheckingProfile(user, location);
}

/// Signed in, profile not confirmed yet: decide what we can without it, and
/// only then do the one Firestore read.
Future<String?> _redirectCheckingProfile(User user, String location) async {
  final early = _signedInRedirect(user, location, _Profile.unchecked);
  if (early != _needsProfile) return early;

  final done = await _profileComplete(user.uid);
  final profile = done == null
      ? _Profile.failed
      : done
      ? _Profile.complete
      : _Profile.incomplete;
  return _signedInRedirect(user, location, profile);
}

/// All redirect rules for a signed-in user. Pure and synchronous. Returns
/// [_needsProfile] only when [profile] is still unchecked and the rules reach
/// the profile step.
String? _signedInRedirect(User user, String location, _Profile profile) {
  // Email + password accounts must confirm their address before anything else.
  // Read the live user: `reload()` updates it, and the stream value may be stale.
  final liveUser = FirebaseAuth.instance.currentUser ?? user;
  if (AuthRepository.needsEmailVerification(liveUser)) {
    final target = location == Routes.verifyEmail ? null : Routes.verifyEmail;
    debugPrint('[redirect] email not verified -> $target');
    return target;
  }
  if (location == Routes.verifyEmail) {
    debugPrint('[redirect] already verified -> home');
    return Routes.home;
  }

  if (_isAdminAccount(user)) {
    // Admin account: skip profile-completion entirely, never show player screens.
    if (!location.startsWith('/admin')) {
      debugPrint('[redirect] admin account -> admin dashboard');
      return Routes.adminDashboard;
    }
    return null;
  }

  // Non-admin accounts can never reach /admin, regardless of anything else.
  if (location.startsWith('/admin')) {
    debugPrint('[redirect] not admin, blocked from $location -> home');
    return Routes.home;
  }

  switch (profile) {
    case _Profile.unchecked:
      return _needsProfile;
    case _Profile.failed:
    // Could not check (offline / Firestore error). Leave someone on a normal
    // screen where they are; only the sign-in screens fall back to the profile
    // form (it forwards existing users to home instead of overwriting them).
      return _authRoutes.contains(location) ? Routes.completeProfile : null;
    case _Profile.incomplete:
      final target = location == Routes.completeProfile ? null : Routes.completeProfile;
      debugPrint('[redirect] no profile -> $target');
      return target;
    case _Profile.complete:
      if (_authRoutes.contains(location) || location == Routes.completeProfile) {
        debugPrint('[redirect] has profile, on auth/form screen -> home');
        return Routes.home;
      }
      return null;
  }
}

// DELETE the old _isAdmin function entirely — replaced by the inline
// email comparison above, no Firestore round-trip or .timeout() needed.

/// Re-runs the router redirect whenever authStateProvider changes.
/// Deliberately has no stream subscription of its own — it piggybacks on
/// authStateProvider (via ref.listen in routerProvider) rather than
/// building a second, independent FirebaseAuth.authStateChanges() stream,
/// which previously caused the two to desync.
class _AuthRefreshNotifier extends ChangeNotifier {
  late final StreamSubscription<User?> _sub;
  bool _scheduled = false;
  bool _disposed = false;

  _AuthRefreshNotifier() {
    // Listen to FirebaseAuth directly so a sign-in/sign-out always re-runs the
    // redirect, even if authStateProvider has not updated yet.
    _sub = FirebaseAuth.instance.authStateChanges().listen((user) {
      debugPrint('[redirect] FirebaseAuth state changed: ${user?.uid}');
      notify();
    });
  }

  /// Several signals (FirebaseAuth, authStateProvider, the email-verified tick)
  /// often fire together for one sign-in. Merge them into ONE refresh, so the
  /// async redirect never runs several times at once over the tab shell.
  void notify() {
    if (_scheduled || _disposed) return;
    _scheduled = true;
    scheduleMicrotask(() {
      _scheduled = false;
      if (!_disposed) notifyListeners();
    });
  }

  @override
  void dispose() {
    _disposed = true;
    _sub.cancel();
    super.dispose();
  }
}