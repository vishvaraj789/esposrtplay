import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/user_service.dart';
import '../../auth/provider/auth_provider.dart';

/// Keys under `users/{uid}.notificationPrefs`. A missing key means "on".
/// The Cloud Function `pushOnNotification` (functions/index.js) reads the same
/// keys, so keep both lists in sync.
abstract final class NotificationPrefKey {
  static const matchReminders = 'matchReminders';
  static const tournaments = 'tournaments';
  static const team = 'team';
}

/// Keys under `users/{uid}.privacy`. A missing key means "on" (today's
/// behaviour), so existing accounts see no change until they opt out.
abstract final class PrivacyKey {
  static const showStats = 'showStats';
  static const showFreeFireUid = 'showFreeFireUid';
}

class UserSettings {
  const UserSettings({this.notificationPrefs = const {}, this.privacy = const {}});

  final Map<String, bool> notificationPrefs;
  final Map<String, bool> privacy;

  bool notificationOn(String key) => notificationPrefs[key] ?? true;
  bool privacyOn(String key) => privacy[key] ?? true;

  factory UserSettings.fromUserDoc(Map<String, dynamic>? data) {
    Map<String, bool> read(dynamic raw) {
      if (raw is! Map) return const {};
      return {
        for (final e in raw.entries)
          if (e.value is bool) e.key.toString(): e.value as bool,
      };
    }

    return UserSettings(
      notificationPrefs: read(data?['notificationPrefs']),
      privacy: read(data?['privacy']),
    );
  }
}

/// Live settings for the signed-in user (defaults when signed out).
final userSettingsProvider = StreamProvider<UserSettings>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return Stream.value(const UserSettings());
  return UserService.instance.watchUserProfile(user.uid).map(UserSettings.fromUserDoc);
});

class SettingsActions {
  SettingsActions(this._ref);

  final Ref _ref;

  Future<void> setNotification(String key, bool value) => _write('notificationPrefs.$key', value);

  Future<void> setPrivacy(String key, bool value) => _write('privacy.$key', value);

  // Dotted field paths update one nested key without touching its siblings.
  Future<void> _write(String field, bool value) async {
    final uid = _ref.read(authStateProvider).value?.uid;
    if (uid == null) throw StateError('You are signed out.');
    await UserService.instance.updateUserProfile(uid, {field: value});
  }
}

final settingsActionsProvider = Provider<SettingsActions>((ref) => SettingsActions(ref));