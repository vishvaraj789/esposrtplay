import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/provider/auth_provider.dart';
import '../repository/invite_repository.dart';

final inviteRepositoryProvider = Provider<InviteRepository>((ref) => InviteRepository());

final publishPlayerCardProvider = FutureProvider<void>((ref) async {
  final uid = ref.watch(authStateProvider).value?.uid;
  if (uid == null) return;
  try {
    await ref.read(inviteRepositoryProvider).publishCard(uid);
  } catch (e) {
    debugPrint('[player card] publish failed: $e');
  }
});

final receivedInvitesProvider = StreamProvider.autoDispose<List<TeamInvite>>((ref) {
  final uid = ref.watch(authStateProvider).value?.uid;
  if (uid == null) return Stream.value(const []);
  return ref.watch(inviteRepositoryProvider).watchReceived(uid);
});

final sentInvitesProvider = StreamProvider.autoDispose<List<TeamInvite>>((ref) {
  final uid = ref.watch(authStateProvider).value?.uid;
  if (uid == null) return Stream.value(const []);
  return ref.watch(inviteRepositoryProvider).watchSent(uid);
});
