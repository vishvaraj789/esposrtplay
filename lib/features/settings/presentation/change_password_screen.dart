import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/auth_error_mapper.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_textfield.dart';
import '../../../core/widgets/app_top_bar.dart';
import '../../auth/provider/auth_provider.dart';

/// Re-authenticates with the current password, then sets a new one.
/// Only reachable for email + password accounts.
class ChangePasswordScreen extends ConsumerStatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  ConsumerState<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();

  bool _showCurrent = false;
  bool _showNew = false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Widget _eye(bool visible, VoidCallback onTap) => IconButton(
    icon: Icon(visible ? Icons.visibility_off_outlined : Icons.visibility_outlined),
    onPressed: onTap,
  );

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });

    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);

    try {
      await ref.read(authRepositoryProvider).changePassword(
        currentPassword: _current.text,
        newPassword: _new.text,
      );
      messenger.showSnackBar(const SnackBar(content: Text('Password updated')));
      if (router.canPop()) router.pop();
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      final wrongCurrent = e.code == 'wrong-password' || e.code == 'invalid-credential';
      setState(() => _error = wrongCurrent ? 'Your current password is incorrect.' : friendlyAuthError(e));
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = friendlyAuthError(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // The login-only /forgot-password screen redirects signed-in users away, so
  // send the reset email directly to the account's address instead.
  Future<void> _sendResetEmail() async {
    final messenger = ScaffoldMessenger.of(context);
    final email = ref.read(authRepositoryProvider).currentUser?.email;
    if (email == null || email.isEmpty) return;
    try {
      await ref.read(authRepositoryProvider).sendPasswordResetEmail(email);
      messenger.showSnackBar(SnackBar(content: Text('Reset link sent to $email')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(friendlyAuthError(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final canChange = ref.watch(authRepositoryProvider).canChangePassword;

    if (!canChange) {
      return Scaffold(
        appBar: const AppTopBar(title: 'Change password'),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(32),
            child: Text(
              "Your account signs in with Google or your phone number, so there's no password to change.",
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: const AppTopBar(title: 'Change password'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppTextField(
                controller: _current,
                label: 'Current password',
                icon: Icons.lock_outline,
                obscureText: !_showCurrent,
                suffixIcon: _eye(_showCurrent, () => setState(() => _showCurrent = !_showCurrent)),
                validator: (v) => (v == null || v.isEmpty) ? 'Enter your current password' : null,
              ),
              const SizedBox(height: 16),
              AppTextField(
                controller: _new,
                label: 'New password',
                icon: Icons.lock_reset,
                obscureText: !_showNew,
                suffixIcon: _eye(_showNew, () => setState(() => _showNew = !_showNew)),
                validator: (v) {
                  if (v == null || v.isEmpty) return 'Enter a new password';
                  if (v.length < 6) return 'Password must be at least 6 characters';
                  if (v == _current.text) return 'New password must be different from the current one';
                  return null;
                },
              ),
              const SizedBox(height: 16),
              AppTextField(
                controller: _confirm,
                label: 'Confirm new password',
                icon: Icons.lock_reset,
                obscureText: !_showNew,
                validator: (v) => v != _new.text ? 'Passwords do not match' : null,
              ),
              if (_error != null) ...[
                const SizedBox(height: 16),
                Text(_error!, style: TextStyle(color: scheme.error)),
              ],
              const SizedBox(height: 28),
              AppButton(text: 'Update password', isLoading: _saving, onPressed: _submit),
              const SizedBox(height: 12),
              TextButton(
                onPressed: _saving ? null : _sendResetEmail,
                child: const Text('Forgot your current password? Email me a reset link'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}