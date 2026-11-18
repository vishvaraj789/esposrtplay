import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/auth_error_mapper.dart';
import '../repository/auth_repository.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository();
});

/// Live stream of the current Firebase user (null = signed out).
final authStateProvider = StreamProvider<User?>((ref) {
  return ref.watch(authRepositoryProvider).authStateChanges;
});

/// Bumped whenever the verified status is re-checked. authStateChanges does
/// not fire on `reload()`, so the router listens to this to re-run its redirect.
class EmailVerificationTick extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}

final emailVerificationTickProvider =
NotifierProvider<EmailVerificationTick, int>(EmailVerificationTick.new);

/// UI state for auth actions (login/register/reset), separate from the
/// underlying auth stream so screens can show spinners/errors cleanly.
class AuthState {
  final bool isLoading;
  final String? error;

  const AuthState({this.isLoading = false, this.error});
}

/// Riverpod 3.0 Notifier (manual, non-code-gen). `build()` replaces the
/// old constructor + super(initialState) pattern; dependencies are read
/// via `ref` instead of being passed in.
class AuthController extends Notifier<AuthState> {
  @override
  AuthState build() => const AuthState();

  AuthRepository get _repository => ref.read(authRepositoryProvider);

  Future<bool> login(String email, String password) async {
    state = const AuthState(isLoading: true);
    try {
      await _repository.signInWithEmail(email: email, password: password);
      state = const AuthState(isLoading: false);
      return true;
    } on FirebaseAuthException catch (e) {
      // Shows the real Firebase error code in the debug console.
      debugPrint('[login] code=${e.code} message=${e.message}');
      state = AuthState(isLoading: false, error: friendlyAuthError(e));
      return false;
    } catch (e) {
      debugPrint('[login] unexpected error: $e');
      state = AuthState(isLoading: false, error: friendlyAuthError(e));
      return false;
    }
  }

  Future<bool> register(String email, String password) async {
    state = const AuthState(isLoading: true);
    try {
      await _repository.registerWithEmail(email: email, password: password);
      state = const AuthState(isLoading: false);
      return true;
    } on FirebaseAuthException catch (e) {
      state = AuthState(isLoading: false, error: friendlyAuthError(e));
      return false;
    } catch (e) {
      state = AuthState(isLoading: false, error: friendlyAuthError(e));
      return false;
    }
  }

  Future<bool> sendPasswordReset(String email) async {
    state = const AuthState(isLoading: true);
    try {
      await _repository.sendPasswordResetEmail(email);
      state = const AuthState(isLoading: false);
      return true;
    } on FirebaseAuthException catch (e) {
      state = AuthState(isLoading: false, error: friendlyAuthError(e));
      return false;
    }
  }

  /// Re-checks the verified status. On success the router moves the user on.
  Future<bool> checkEmailVerified() async {
    try {
      final verified = await _repository.reloadAndCheckVerified();
      if (verified) ref.read(emailVerificationTickProvider.notifier).bump();
      return verified;
    } catch (_) {
      return false;
    }
  }

  /// Returns an error message, or null if the email was sent.
  Future<String?> resendVerificationEmail() async {
    try {
      await _repository.sendEmailVerification();
      return null;
    } catch (e) {
      return friendlyAuthError(e);
    }
  }

  void clearError() {
    state = AuthState(isLoading: state.isLoading, error: null);
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);