import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../provider/auth_provider.dart';
import '../widgets/auth_button.dart';

/// Shown to email + password users until they confirm their address.
/// The router sends them here and moves them on automatically once verified.
class VerifyEmailScreen extends ConsumerStatefulWidget {
  const VerifyEmailScreen({super.key});

  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen> {
  static const _resendCooldown = 60;

  Timer? _pollTimer;
  Timer? _cooldownTimer;
  int _secondsLeft = _resendCooldown; // a mail was just sent at sign-up
  bool _checking = false;
  bool _resending = false;

  @override
  void initState() {
    super.initState();
    _startCooldown();
    // Check quietly every few seconds so the screen moves on by itself.
    _pollTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      ref.read(authControllerProvider.notifier).checkEmailVerified();
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _cooldownTimer?.cancel();
    super.dispose();
  }

  void _startCooldown() {
    _cooldownTimer?.cancel();
    setState(() => _secondsLeft = _resendCooldown);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (_secondsLeft <= 1) {
        timer.cancel();
        setState(() => _secondsLeft = 0);
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _checkNow() async {
    setState(() => _checking = true);
    final verified = await ref.read(authControllerProvider.notifier).checkEmailVerified();
    if (!mounted) return;
    setState(() => _checking = false);
    if (!verified) _snack('Not verified yet. Open the link in the email, then try again.');
  }

  Future<void> _resend() async {
    setState(() => _resending = true);
    final error = await ref.read(authControllerProvider.notifier).resendVerificationEmail();
    if (!mounted) return;
    setState(() => _resending = false);
    if (error == null) {
      _startCooldown();
      _snack('Verification email sent.');
    } else {
      _snack(error);
    }
  }

  Future<void> _useAnotherAccount() async {
    await ref.read(authRepositoryProvider).signOut();
    // The router redirects to the login screen once the session ends.
  }

  @override
  Widget build(BuildContext context) {
    final email = ref.watch(authRepositoryProvider).currentUser?.email ?? 'your email';

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(Icons.mark_email_unread_outlined, size: 72, color: Color(0xFFFF3D5A)),
              const SizedBox(height: 16),
              const Text(
                'Verify your email',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                'We sent a verification link to\n$email\n\nOpen it, then come back here. Check your spam folder if you cannot find it.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey[600], height: 1.4),
              ),
              const SizedBox(height: 28),
              AuthButton(
                text: "I've verified my email",
                isLoading: _checking,
                onPressed: _checkNow,
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: (_secondsLeft > 0 || _resending) ? null : _resend,
                child: Text(
                  _secondsLeft > 0 ? 'Resend email in ${_secondsLeft}s' : 'Resend verification email',
                ),
              ),
              TextButton(
                onPressed: _useAnotherAccount,
                child: const Text('Use a different account'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}