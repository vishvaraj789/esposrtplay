import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/app_top_bar.dart';
import '../../../routes/route_names.dart';
import '../../auth/provider/auth_provider.dart';
import '../widgets/logout_dialog.dart';
import '../widgets/settings_widgets.dart';

/// Hub for everything account-related. Each row opens its own screen.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authRepositoryProvider);
    final email = auth.currentUser?.email;

    return Scaffold(
      appBar: const AppTopBar(title: 'Settings'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          SettingsSection(
            title: 'Account',
            children: [
              SettingsTile(
                icon: Icons.edit_outlined,
                title: 'Edit profile',
                subtitle: 'Name, nickname, Free Fire UID and role',
                onTap: () => context.push(Routes.profileEdit),
              ),
              // Google and phone accounts have no password to change.
              if (auth.canChangePassword)
                SettingsTile(
                  icon: Icons.lock_outline,
                  title: 'Change password',
                  onTap: () => context.push(Routes.settingsPassword),
                ),
            ],
          ),
          const SizedBox(height: 24),
          SettingsSection(
            title: 'Preferences',
            children: [
              SettingsTile(
                icon: Icons.notifications_outlined,
                title: 'Notification preferences',
                subtitle: 'Choose which push notifications you get',
                onTap: () => context.push(Routes.settingsNotifications),
              ),
              SettingsTile(
                icon: Icons.privacy_tip_outlined,
                title: 'Privacy settings',
                subtitle: 'Control what other players can see',
                onTap: () => context.push(Routes.settingsPrivacy),
              ),
            ],
          ),
          const SizedBox(height: 24),
          SettingsSection(
            title: 'Legal',
            children: [
              SettingsTile(
                icon: Icons.description_outlined,
                title: 'Terms of Service',
                onTap: () => context.push(Routes.legalTerms),
              ),
              SettingsTile(
                icon: Icons.shield_outlined,
                title: 'Privacy Policy',
                onTap: () => context.push(Routes.legalPrivacy),
              ),
            ],
          ),
          const SizedBox(height: 24),
          SettingsSection(
            title: 'Session',
            children: [
              SettingsTile(
                icon: Icons.delete_outline,
                title: 'Request account deletion',
                subtitle: 'Ask us to permanently delete your account',
                destructive: true,
                onTap: () => context.push(Routes.settingsDeleteAccount),
              ),
              SettingsTile(
                icon: Icons.logout,
                title: 'Log out',
                destructive: true,
                onTap: () => confirmAndLogout(context, ref),
              ),
            ],
          ),
          if (email != null && email.isNotEmpty) ...[
            const SizedBox(height: 24),
            Center(
              child: Text(
                'Signed in as $email',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}