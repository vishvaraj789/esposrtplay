import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/auth_error_mapper.dart';
import '../../../routes/route_names.dart';
import '../provider/auth_provider.dart';
import '../widgets/auth_ui.dart';

// Sign Up screen styled after the Figma "EsportPlay Screens" file (node 18:58).
// All sign-up logic is unchanged: Firebase registration, the verification
// email, and the router redirects (verify-email, then complete-profile).
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _agreeToTerms = false;
  bool _isGoogleLoading = false;

  /// Why the last attempt failed, shown above the Create account button.
  String? _errorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_agreeToTerms) {
      setState(() => _errorMessage = 'Please agree to the Terms and Privacy Policy');
      return;
    }
    setState(() => _errorMessage = null);

    final ok = await ref.read(authControllerProvider.notifier).register(
      _emailController.text.trim(),
      _passwordController.text,
    );

    if (!mounted) return;

    if (!ok) {
      final error = ref.read(authControllerProvider).error;
      setState(() => _errorMessage = error ?? "Couldn't create your account. Try again.");
    }
    // Success: a verification email was sent, and GoRouter's redirect sends
    // the user to the verify-email screen. After they confirm, it continues to
    // Routes.completeProfile (new users never have a profile doc yet).
  }

  Future<void> _registerWithGoogle() async {
    setState(() {
      _isGoogleLoading = true;
      _errorMessage = null;
    });
    try {
      await ref.read(authRepositoryProvider).signInWithGoogle();
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = friendlyAuthError(e));
    } finally {
      if (mounted) setState(() => _isGoogleLoading = false);
    }
  }

  Widget _legalLink(String label, String route) {
    return TextButton(
      style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6)),
      onPressed: () => context.push(route),
      child: Text(label, style: const TextStyle(fontSize: 12.5, color: AppColors.gold)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final busy = authState.isLoading || _isGoogleLoading;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AuthColors.bg,
        // Keeps the photo still when the keyboard opens.
        resizeToAvoidBottomInset: false,
        body: AuthBackground(
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(24, 24, 24, 16 + MediaQuery.viewInsetsOf(context).bottom),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Form(
                    key: _formKey,
                    child: AutofillGroup(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const AuthBrandHeader(),
                          const SizedBox(height: 20),
                          Text(
                            'Create your account',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.chakraPetch(fontSize: 28, fontWeight: FontWeight.w700, color: Colors.white),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Join tournaments and manage your squad',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 14, color: AuthColors.muted),
                          ),
                          const SizedBox(height: 24),
                          AuthGoogleButton(
                            text: 'Sign up with Google',
                            isLoading: _isGoogleLoading,
                            disabled: authState.isLoading,
                            onPressed: _registerWithGoogle,
                          ),
                          const SizedBox(height: 20),
                          const AuthDivider(),
                          const SizedBox(height: 20),
                          AuthField(
                            label: 'Email',
                            hint: '',
                            icon: Icons.mail_outline,
                            controller: _emailController,
                            enabled: !busy,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.newUsername, AutofillHints.email],
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) return 'Please enter your email';
                              if (!RegExp(r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$').hasMatch(value.trim())) {
                                return 'Please enter a valid email';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                          AuthField(
                            label: 'Password',
                            hint: 'At least 6 characters, with letters and numbers',
                            icon: Icons.lock_outline,
                            controller: _passwordController,
                            isPassword: true,
                            enabled: !busy,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.newPassword],
                            validator: (value) {
                              if (value == null || value.isEmpty) return 'Please enter a password';
                              if (value.length < 6) return 'Password must be at least 6 characters';
                              if (!RegExp(r'[a-zA-Z]').hasMatch(value)) return 'Password must contain letters';
                              if (!RegExp(r'\d').hasMatch(value)) return 'Password must contain numbers';
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                          AuthField(
                            label: 'Confirm password',
                            hint: 'Enter the same password again',
                            icon: Icons.lock_outline,
                            controller: _confirmPasswordController,
                            isPassword: true,
                            enabled: !busy,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) {
                              if (!busy) _register();
                            },
                            validator: (value) {
                              if (value == null || value.isEmpty) return 'Please confirm your password';
                              if (value != _passwordController.text) return 'Passwords do not match';
                              return null;
                            },
                          ),
                          const SizedBox(height: 8),
                          CheckboxListTile(
                            value: _agreeToTerms,
                            onChanged: busy ? null : (v) => setState(() => _agreeToTerms = v ?? false),
                            controlAffinity: ListTileControlAffinity.leading,
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            activeColor: AppColors.orange,
                            side: const BorderSide(color: AuthColors.muted, width: 1.5),
                            title: const Text(
                              'I agree to the Terms and Privacy Policy',
                              style: TextStyle(fontSize: 13, color: AuthColors.muted),
                            ),
                          ),
                          Wrap(
                            children: [
                              _legalLink('Read Terms', Routes.legalTerms),
                              _legalLink('Read Privacy Policy', Routes.legalPrivacy),
                            ],
                          ),
                          if (_errorMessage != null)
                            Semantics(
                              liveRegion: true,
                              child: Container(
                                margin: const EdgeInsets.only(top: 8),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: AppColors.danger.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.error_outline, size: 20, color: AppColors.danger),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(_errorMessage!, style: const TextStyle(color: Colors.white, fontSize: 13)),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          const SizedBox(height: 14),
                          AuthPrimaryButton(
                            text: 'Create account',
                            isLoading: authState.isLoading,
                            onPressed: busy ? null : _register,
                          ),
                          const SizedBox(height: 16),
                          Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              const Text('Already have an account?', style: TextStyle(color: AuthColors.muted)),
                              TextButton(
                                onPressed: busy
                                    ? null
                                    : () => context.canPop() ? context.pop() : context.go(Routes.login),
                                child: const Text(
                                  'Sign in',
                                  style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.gold),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}