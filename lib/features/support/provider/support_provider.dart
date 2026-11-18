import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/provider/auth_provider.dart';
import '../models/support_models.dart';
import '../repository/support_repository.dart';

final supportRepositoryProvider = Provider<SupportRepository>((ref) => SupportRepository());

String? _uid(Ref ref) => ref.watch(authStateProvider).value?.uid;

final myTicketsProvider = StreamProvider<List<SupportTicket>>((ref) {
  final uid = _uid(ref);
  if (uid == null) return Stream.value(const <SupportTicket>[]);
  return ref.watch(supportRepositoryProvider).watchMyTickets(uid);
});

final allTicketsProvider = StreamProvider<List<SupportTicket>>((ref) {
  return ref.watch(supportRepositoryProvider).watchAllTickets();
});

final ticketProvider = StreamProvider.family<SupportTicket?, String>((ref, id) {
  return ref.watch(supportRepositoryProvider).watchTicket(id);
});

final ticketMessagesProvider = StreamProvider.family<List<SupportMessage>, String>((ref, id) {
  return ref.watch(supportRepositoryProvider).watchMessages(id);
});

final myAppealsProvider = StreamProvider<List<Appeal>>((ref) {
  final uid = _uid(ref);
  if (uid == null) return Stream.value(const <Appeal>[]);
  return ref.watch(supportRepositoryProvider).watchMyAppeals(uid);
});

final allAppealsProvider = StreamProvider<List<Appeal>>((ref) {
  return ref.watch(supportRepositoryProvider).watchAllAppeals();
});

final appealProvider = StreamProvider.family<Appeal?, String>((ref, id) {
  return ref.watch(supportRepositoryProvider).watchAppeal(id);
});

/// 'active' / 'suspended' for the signed-in account.
final accountStatusProvider = StreamProvider<String?>((ref) {
  final uid = _uid(ref);
  if (uid == null) return Stream.value(null);
  return ref.watch(supportRepositoryProvider).watchAccountStatus(uid);
});

final suspendedTeamsProvider = StreamProvider<List<SuspendedTeam>>((ref) {
  final uid = _uid(ref);
  if (uid == null) return Stream.value(const <SuspendedTeam>[]);
  return ref.watch(supportRepositoryProvider).watchSuspendedTeams(uid);
});
