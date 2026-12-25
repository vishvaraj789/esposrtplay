class Routes {
  static const splash = '/';
  static const login = '/login';
  static const register = '/register';
  static const forgotPassword = '/forgot-password';
  static const otp = '/otp';
  static const verifyEmail = '/verify-email';
  static const completeProfile = '/complete-profile'; // NEW: first-time UserForm step

  // ---- Bottom-nav tabs (all four share one MainNavigation page, see _tabPage in app_router.dart) ----
  static const home = '/home';
  static const teams = '/teams';
  static const tournaments = '/tournaments';
  static const profile = '/profile';

  /// Paths that are bottom-nav tabs. Navigate to these with go(), never push().
  static const wallet = '/wallet';
  static const tabRoutes = {home, teams, tournaments, wallet, profile};

  static const leaderboard = '/leaderboard';

  static const notifications = '/notifications';

  static const chat = '/chat';
  static const teamChat = '/team-chat';
  static const findPlayers = '/find-players';
  static const teamInvites = '/team-invites';
  static const findTeams = '/find-teams';
  static const joinRequests = '/join-requests';
  static const globalChat = '/global-chat';
  static const adminGlobalChat = '/admin/global-chat';

  static const adminDashboard = '/admin';

  // ---- Tournaments ----
  // NOTE: static segments (create) must be registered before ':id' in the router.
  static const tournamentCreate = '/tournaments/create';
  static const tournamentDetails = '/tournaments/:id';
  static const tournamentBracket = '/tournaments/:id/bracket';
  static const registrationDetails = '/tournaments/:id/registration/:regId';

  // ---- Matches ----
  static const matches = '/matches';
  /// My Matches, opened on its Completed tab (the player's match history).
  static const matchHistory = '/matches?tab=completed';
  static const matchDetails = '/matches/:id';
  static const matchRoom = '/matches/:id/room';
  static const matchResult = '/matches/:id/result';

  // ---- Teams ----
  static const teamCreate = '/teams/create';
  static const teamDetails = '/teams/:id';

  // ---- Profile ----
  static const profileEdit = '/profile/edit';
  static const profileAchievements = '/profile/achievements';

  // ---- Settings & account ----
  static const settings = '/settings';
  static const settingsPassword = '/settings/password';
  static const settingsNotifications = '/settings/notifications';
  static const settingsPrivacy = '/settings/privacy';
  static const settingsDeleteAccount = '/settings/delete-account';
  static const legalTerms = '/legal/terms';
  static const legalPrivacy = '/legal/privacy';

  // ---- Admin (all under /admin, so the prefix guard in _redirect covers them) ----
  static const adminTournaments = '/admin/tournaments';
  static const adminTournamentEdit = '/admin/tournaments/:id';
  static const adminTeams = '/admin/teams';
  static const adminMatches = '/admin/matches';
  static const adminMatchCreate = '/admin/matches/create';
  static const adminMatchManage = '/admin/matches/:id';
  static const adminAnnouncements = '/admin/announcements';

  static const adminPlayers = '/admin/players';
  static const adminPlayerDetails = '/admin/players/:id';
  static String adminPlayerDetailsPath(String uid) => '/admin/players/${Uri.encodeComponent(uid)}';

  static const adminTeams1 = '/admin/teams';
  static const adminTeamDetails = '/admin/teams/:id';
  static String adminTeamDetailsPath(String id) => '/admin/teams/${Uri.encodeComponent(id)}';

  static const adminRegistrations = '/admin/registrations';
  static const adminRegistrationDetails = '/admin/registrations/:tournamentId/:teamId';
  static String adminRegistrationDetailsPath(String tournamentId, String teamId) =>
      '/admin/registrations/${Uri.encodeComponent(tournamentId)}/${Uri.encodeComponent(teamId)}';

  static const adminMatchResults = '/admin/matches/:id/results';
  static String adminMatchResultsPath(String id) => '/admin/matches/${Uri.encodeComponent(id)}/results';

  static const adminMatchEdit = '/admin/matches/:id/edit';
  static String adminMatchEditPath(String id) => '/admin/matches/${Uri.encodeComponent(id)}/edit';


  // ---- Reports & complaints ----
  // NOTE: static 'create' must be registered before ':id' in the router.
  static const reports = '/reports';
  static const reportCreate = '/reports/create';
  static const reportDetails = '/reports/:id';
  static String reportDetailsPath(String id) => '/reports/${Uri.encodeComponent(id)}';

  // ---- Help & support ----
  // NOTE: static 'new' must be registered before ':id' in the router.
  static const support = '/support';
  static const supportTickets = '/support/tickets';
  static const supportTicketCreate = '/support/tickets/new';
  static const supportTicketDetails = '/support/tickets/:id';
  static String supportTicketPath(String id) => '/support/tickets/${Uri.encodeComponent(id)}';
  static String supportTicketCreatePath({String? category, String? subject}) => Uri(
    path: supportTicketCreate,
    queryParameters: {
      if (category != null) 'category': category,
      if (subject != null) 'subject': subject,
    },
  ).toString();

  static const appeals = '/support/appeals';
  static const appealCreate = '/support/appeals/new';
  static const appealDetails = '/support/appeals/:id';
  static String appealPath(String id) => '/support/appeals/${Uri.encodeComponent(id)}';
  static String appealCreatePath({required String type, required String targetId, required String label}) => Uri(
    path: appealCreate,
    queryParameters: {'type': type, 'target': targetId, 'label': label},
  ).toString();

  static const adminSupport = '/admin/support';
  static const adminSupportTicket = '/admin/support/tickets/:id';
  static String adminSupportTicketPath(String id) => '/admin/support/tickets/${Uri.encodeComponent(id)}';
  static const adminAppeal = '/admin/support/appeals/:id';
  static String adminAppealPath(String id) => '/admin/support/appeals/${Uri.encodeComponent(id)}';

  static const adminWalletRequests = '/admin/wallet-requests';
  static const adminReports = '/admin/reports';
  static const adminReportDetails = '/admin/reports/:id';
  static String adminReportDetailsPath(String id) => '/admin/reports/${Uri.encodeComponent(id)}';

  // ---- Path builders (use these instead of string-concatenating ids) ----
  static String tournamentDetailsPath(String id) => '/tournaments/${Uri.encodeComponent(id)}';
  static String registrationDetailsPath(String id, String regId, {bool isNew = false}) =>
      '/tournaments/${Uri.encodeComponent(id)}/registration/${Uri.encodeComponent(regId)}${isNew ? '?new=1' : ''}';
  static String tournamentBracketPath(String id) => '/tournaments/${Uri.encodeComponent(id)}/bracket';
  static String matchDetailsPath(String id) => '/matches/${Uri.encodeComponent(id)}';
  static String matchRoomPath(String id) => '/matches/${Uri.encodeComponent(id)}/room';
  static String matchResultPath(String id) => '/matches/${Uri.encodeComponent(id)}/result';
  static String teamDetailsPath(String id) => '/teams/${Uri.encodeComponent(id)}';
  static String adminTournamentEditPath(String id) => '/admin/tournaments/${Uri.encodeComponent(id)}';
  static String adminMatchManagePath(String id) => '/admin/matches/${Uri.encodeComponent(id)}';
}