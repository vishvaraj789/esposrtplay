
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/provider/auth_provider.dart';
import '../repository/join_request_repository.dart';

final joinRequestRepositoryProvider = Provider<JoinRequestRepository>((ref) => JoinRequestRepository());

final myJoinRequestsProvider = StreamProvider.autoDispose<List<JoinRequest>>((ref) {
  final uid = ref.watch(authStateProvider).value?.uid;
  if (uid == null) return Stream.value(const []);
  return ref.watch(joinRequestRepositoryProvider).watchMine(uid);
});

final teamJoinRequestsProvider = StreamProvider.autoDispose.family<List<JoinRequest>, String>((ref, teamId) {
  return ref.watch(joinRequestRepositoryProvider).watchForTeam(teamId);
});