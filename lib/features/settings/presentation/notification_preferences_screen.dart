import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/app_top_bar.dart';
import '../provider/settings_provider.dart';
import '../widgets/settings_widgets.dart';

/// Per-category switches for push notifications. They only gate *push*:
/// every notification still lands in the in-app Notifications inbox.
class NotificationPreferencesScreen extends ConsumerWidget {
  const NotificationPreferencesScreen({super.key});

  static const _items = <({String key, IconData icon, String title, String subtitle})>[
    (
    key: NotificationPrefKey.matchReminders,
    icon: Icons.alarm,
    title: 'Match reminders',
    subtitle: 'A heads-up shortly before your match starts',
    ),
    (
    key: NotificationPrefKey.tournaments,
    icon: Icons.emoji_events_outlined,
    title: 'Tournament updates',
    subtitle: 'Registration decisions, schedules and results',
    ),
    (
    key: NotificationPrefKey.team,
    icon: Icons.groups_outlined,
    title: 'Team activity',
    subtitle: 'Invites and changes to your teams',
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(userSettingsProvider).value ?? const UserSettings();
    final actions = ref.read(settingsActionsProvider);
    final messenger = ScaffoldMessenger.of(context);

    Future<void> toggle(String key, bool value) async {
      try {
        await actions.setNotification(key, value);
      } catch (e) {
        messenger.showSnackBar(SnackBar(content: Text("Couldn't update: $e")));
      }
    }

    return Scaffold(
      appBar: const AppTopBar(title: 'Notification preferences'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 16),
            child: Text(
              'Choose which push notifications you receive. Everything still appears in your '
                  'Notifications inbox, and account and security messages are always sent.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          SettingsSection(
            children: [
              for (final item in _items)
                SettingsSwitchTile(
                  icon: item.icon,
                  title: item.title,
                  subtitle: item.subtitle,
                  value: settings.notificationOn(item.key),
                  onChanged: (v) => toggle(item.key, v),
                ),
            ],
          ),
        ],
      ),
    );
  }
}