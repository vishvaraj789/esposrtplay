import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/app_top_bar.dart';
import '../../profile/provider/profile_provider.dart';
import '../../profile/widgets/edit_profile_form.dart';

/// Hosts the existing [EditProfileForm] and saves through
/// [editProfileControllerProvider].
class EditProfileScreen extends ConsumerWidget {
  const EditProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(currentUserProfileProvider);
    final saveState = ref.watch(editProfileControllerProvider);

    ref.listen<EditProfileState>(editProfileControllerProvider, (previous, next) {
      final messenger = ScaffoldMessenger.of(context);
      if (next.success && !(previous?.success ?? false)) {
        messenger.showSnackBar(const SnackBar(content: Text('Profile updated')));
        if (context.canPop()) context.pop();
      } else if (next.error != null && next.error != previous?.error) {
        messenger.showSnackBar(SnackBar(content: Text("Couldn't save: ${next.error}")));
      }
    });

    return Scaffold(
      appBar: const AppTopBar(title: 'Edit profile'),
      body: profileAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Something went wrong.\n$e', textAlign: TextAlign.center)),
        data: (profile) {
          if (profile == null) return const Center(child: Text('Not signed in'));
          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: EditProfileForm(
              key: ValueKey(profile.uid),
              profile: profile,
              isSaving: saveState.isSaving,
              onSubmit: ({
                required String fullName,
                required String nickname,
                required String freeFireUid,
                required String phone,
                String? inGameRole,
              }) {
                ref.read(editProfileControllerProvider.notifier).save(
                  uid: profile.uid,
                  fullName: fullName,
                  nickname: nickname,
                  freeFireUid: freeFireUid,
                  phone: phone,
                  inGameRole: inGameRole,
                );
              },
            ),
          );
        },
      ),
    );
  }
}