import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/app_top_bar.dart';
import '../../../routes/route_names.dart';
import '../provider/settings_provider.dart';
import '../widgets/settings_widgets.dart';

/// Switches stored under `users/{uid}.privacy`.
///
/// NOTE: these are saved, but nothing in the app reads them yet because there
/// is no player-facing profile screen. When one is built, gate the stats block
/// on [PrivacyKey.showStats] and the UID line on [PrivacyKey.showFreeFireUid].
class PrivacySettingsScreen extends ConsumerWidget {
  const PrivacySettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(userSettingsProvider).value ?? const UserSettings();
    final actions = ref.read(settingsActionsProvider);
    final messenger = ScaffoldMessenger.of(context);

    Future<void> toggle(String key, bool value) async {
      try {
        await actions.setPrivacy(key, value);
      } catch (e) {
        messenger.showSnackBar(SnackBar(content: Text("Couldn't update: $e")));
      }
    }

    return Scaffold(
      appBar: const AppTopBar(title: 'Privacy settings'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          SettingsSection(
            title: 'Visibility',
            children: [
              SettingsSwitchTile(
                icon: Icons.bar_chart,
                title: 'Show my stats',
                subtitle: 'Matches, wins and rank on your public profile',
                value: settings.privacyOn(PrivacyKey.showStats),
                onChanged: (v) => toggle(PrivacyKey.showStats, v),
              ),
              SettingsSwitchTile(
                icon: Icons.badge_outlined,
                title: 'Show my Free Fire UID',
                subtitle: 'Let other players see your in-game UID',
                value: settings.privacyOn(PrivacyKey.showFreeFireUid),
                onChanged: (v) => toggle(PrivacyKey.showFreeFireUid, v),
              ),
            ],
          ),
          const SizedBox(height: 24),
          SettingsSection(
            title: 'Your data',
            children: [
              SettingsTile(
                icon: Icons.shield_outlined,
                title: 'Privacy Policy',
                subtitle: 'What we collect and why',
                onTap: () => context.push(Routes.legalPrivacy),
              ),
              SettingsTile(
                icon: Icons.delete_outline,
                title: 'Request account deletion',
                onTap: () => context.push(Routes.settingsDeleteAccount),
              ),
            ],
          ),
        ],
      ),
    );
  }
}