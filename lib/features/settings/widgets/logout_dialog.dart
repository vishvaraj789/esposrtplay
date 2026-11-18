import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../routes/route_names.dart';
import '../../auth/provider/auth_provider.dart';

/// Asks for confirmation, signs out, then sends the user to the login screen.
/// Shared by the Profile and Settings screens so logout behaves identically.
Future<void> confirmAndLogout(BuildContext context, WidgetRef ref) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Text('Logout'),
      content: const Text('Are you sure you want to logout?'),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          style: FilledButton.styleFrom(backgroundColor: Colors.red),
          child: const Text('Logout'),
        ),
      ],
    ),
  );

  if (confirmed != true) return;

  // Grab these before the await: after sign-out this screen is removed,
  // so `context` won't be usable afterwards.
  final messenger = ScaffoldMessenger.of(context);
  final router = GoRouter.of(context);

  try {
    await ref.read(authRepositoryProvider).signOut();
    router.go(Routes.login);
  } catch (e) {
    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: Text('Logout failed: $e'),
      ),
    );
  }
}