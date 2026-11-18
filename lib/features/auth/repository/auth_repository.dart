import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// Web OAuth client ID (client_type 3 in google-services.json).
/// google_sign_in v7 on Android needs this to return an idToken.
const String _kGoogleServerClientId =
    '340849569885-g5b473tmn858dj78ig7mun19fs7sei4d.apps.googleusercontent.com';

/// Wraps all Firebase Auth + Google Sign-In calls behind a single,
/// testable interface. Screens should call this instead of touching
/// FirebaseAuth.instance directly.
class AuthRepository {
  final FirebaseAuth _auth;
  final GoogleSignIn _googleSignIn;
  bool _googleInitialized = false;

  /// When the last verification email was sent in this app session.
  /// VerifyEmailScreen uses it so the Resend cooldown only applies when a
  /// mail was actually just sent, not every time the screen opens.
  static DateTime? lastVerificationSent;

  AuthRepository({FirebaseAuth? auth, GoogleSignIn? googleSignIn})
      : _auth = auth ?? FirebaseAuth.instance,
        _googleSignIn = googleSignIn ?? GoogleSignIn.instance;

  Stream<User?> get authStateChanges => _auth.authStateChanges();
  User? get currentUser => _auth.currentUser;

  Future<UserCredential> signInWithEmail({
    required String email,
    required String password,
  }) {
    return _auth.signInWithEmailAndPassword(email: email, password: password);
  }

  Future<UserCredential> registerWithEmail({
    required String email,
    required String password,
  }) async {
    final credential = await _auth.createUserWithEmailAndPassword(email: email, password: password);
    // A failed send must not undo a successful registration. The verification
    // screen has a Resend button.
    try {
      await credential.user?.sendEmailVerification();
      lastVerificationSent = DateTime.now();
    } catch (e) {
      debugPrint('[auth] verification email failed: $e');
    }
    return credential;
  }

  // --- Email verification ---

  /// True for accounts that signed up with email + password and have not
  /// confirmed the address yet. Google accounts arrive verified, and phone
  /// accounts have no email, so neither is ever blocked.
  static bool needsEmailVerification(User user) {
    final usesPassword = user.providerData.any((p) => p.providerId == 'password');
    return usesPassword && !user.emailVerified;
  }

  /// Sends (or re-sends) the verification email to the signed-in user.
  Future<void> sendEmailVerification() async {
    final user = _auth.currentUser;
    if (user == null) throw FirebaseAuthException(code: 'no-current-user');
    await user.sendEmailVerification();
    lastVerificationSent = DateTime.now();
  }

  /// Re-reads the account from Firebase and refreshes the ID token so that
  /// Firestore rules see `email_verified == true` straight away.
  /// Returns whether the address is now verified.
  Future<bool> reloadAndCheckVerified() async {
    final user = _auth.currentUser;
    if (user == null) return false;
    await user.reload();
    final fresh = _auth.currentUser;
    if (fresh == null) return false;
    if (fresh.emailVerified) await fresh.getIdToken(true);
    return fresh.emailVerified;
  }

  /// True when the account signs in with an email + password, i.e. there is a
  /// password to change. Google and phone accounts return false.
  bool get canChangePassword =>
      _auth.currentUser?.providerData.any((p) => p.providerId == 'password') ?? false;

  /// Re-authenticates with [currentPassword] (Firebase requires a recent
  /// login for this) and then sets [newPassword].
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = _auth.currentUser;
    final email = user?.email;
    if (user == null || email == null || email.isEmpty) {
      throw FirebaseAuthException(code: 'no-current-user');
    }
    final credential = EmailAuthProvider.credential(email: email, password: currentPassword);
    await user.reauthenticateWithCredential(credential);
    await user.updatePassword(newPassword);
  }

  Future<void> sendPasswordResetEmail(String email) {
    return _auth.sendPasswordResetEmail(email: email);
  }

  // --- Google Sign-In ---

  Future<void> _ensureGoogleInitialized() async {
    if (_googleInitialized) return;
    await _googleSignIn.initialize(serverClientId: _kGoogleServerClientId);
    _googleInitialized = true;
  }

  /// Returns null if the user dismissed the Google account picker.
  Future<UserCredential?> signInWithGoogle() async {
    debugPrint('[google] starting sign-in');
    await _ensureGoogleInitialized();
    debugPrint('[google] initialized');
    await _googleSignIn.signOut();
    debugPrint('[google] signed out cached account');

    final GoogleSignInAccount googleUser;
    try {
      googleUser = await _googleSignIn.authenticate();
    } on GoogleSignInException catch (e) {
      debugPrint('[google] authenticate failed: ${e.code} ${e.description}');
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      rethrow;
    }
    debugPrint('[google] account picked');

    final googleAuth = googleUser.authentication;
    final idToken = googleAuth.idToken;
    if (idToken == null) {
      throw FirebaseAuthException(
        code: 'missing-google-id-token',
        message: 'Google did not return an ID token. Check the SHA-1 fingerprint '
            'and web client ID in Firebase.',
      );
    }
    final credential = GoogleAuthProvider.credential(idToken: idToken);
    final result = await _auth.signInWithCredential(credential);
    debugPrint('[google] firebase sign-in complete');
    return result;
  }

  // --- Phone / OTP ---

  /// Starts phone verification. [onCodeSent] receives the verificationId
  /// needed by [verifyOtp]. [onAutoVerified] fires if Android auto-detects
  /// the SMS and signs in without the user typing the code.
  Future<void> sendOtp({
    required String phoneNumber,
    required void Function(String verificationId) onCodeSent,
    required void Function(UserCredential credential) onAutoVerified,
    required void Function(FirebaseAuthException e) onFailed,
  }) async {
    await _auth.verifyPhoneNumber(
      phoneNumber: phoneNumber,
      verificationCompleted: (PhoneAuthCredential credential) async {
        final result = await _auth.signInWithCredential(credential);
        onAutoVerified(result);
      },
      verificationFailed: onFailed,
      codeSent: (String verificationId, int? resendToken) {
        onCodeSent(verificationId);
      },
      codeAutoRetrievalTimeout: (String verificationId) {},
      timeout: const Duration(seconds: 60),
    );
  }

  Future<UserCredential> verifyOtp({
    required String verificationId,
    required String smsCode,
  }) {
    final credential = PhoneAuthProvider.credential(
      verificationId: verificationId,
      smsCode: smsCode,
    );
    return _auth.signInWithCredential(credential);
  }

  Future<void> signOut() async {
    // Firebase first: this is what actually ends the session and triggers
    // the router redirect to /login.
    await _auth.signOut();
    // Google cleanup is best-effort and must never block logout.
    try {
      await _ensureGoogleInitialized();
      await _googleSignIn.signOut();
    } catch (e) {
      debugPrint('[google] signOut failed (ignored): $e');
    }
  }
}