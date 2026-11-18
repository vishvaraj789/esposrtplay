import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _snack(String message, {bool error = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), backgroundColor: error ? AppColors.danger : null));
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_agreeToTerms) {
      _snack('Please agree to the Terms & Conditions');
      return;
    }

    final ok = await ref.read(authControllerProvider.notifier).register(
      _emailController.text.trim(),
      _passwordController.text,
    );

    if (!mounted) return;

    if (!ok) {
      _snack(ref.read(authControllerProvider).error ?? 'Registration failed', error: true);
    }
    // Success: a verification email was sent, and GoRouter's redirect sends
    // the user to the verify-email screen. After they confirm, it continues to
    // Routes.completeProfile (new users never have a profile doc yet).
  }

  Future<void> _registerWithGoogle() async {
    setState(() => _isGoogleLoading = true);
    try {
      await ref.read(authRepositoryProvider).signInWithGoogle();
    } catch (e) {
      if (!mounted) return;
      _snack(friendlyAuthError(e), error: true);
    } finally {
      if (mounted) setState(() => _isGoogleLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final busy = authState.isLoading || _isGoogleLoading;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AuthColors.bg,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const AuthBrandHeader(),
                      const SizedBox(height: 26),
                      const Text(
                        'Create Account',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: Colors.white),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Join tournaments and manage your squad',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13.5, color: AuthColors.muted),
                      ),
                      const SizedBox(height: 28),

                      AuthField(
                        label: 'Email',
                        hint: 'you@email.com',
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
                      const SizedBox(height: 18),

                      AuthField(
                        label: 'Password',
                        hint: 'At least 6 characters',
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
                      const SizedBox(height: 18),

                      AuthField(
                        label: 'Confirm password',
                        hint: 'Re-enter your password',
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
                      const SizedBox(height: 16),

                      // Terms row (required before an account can be created).
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 22,
                            height: 22,
                            child: Checkbox(
                              value: _agreeToTerms,
                              onChanged: busy ? null : (v) => setState(() => _agreeToTerms = v ?? false),
                              activeColor: AppColors.secondary,
                              checkColor: AuthColors.bg,
                              side: const BorderSide(color: AuthColors.hint, width: 1.5),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
                              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: busy ? null : () => setState(() => _agreeToTerms = !_agreeToTerms),
                              child: RichText(
                                text: const TextSpan(
                                  text: 'I agree to the ',
                                  style: TextStyle(fontSize: 12.5, color: AuthColors.label, height: 1.4),
                                  children: [
                                    TextSpan(
                                      text: 'Terms & Conditions',
                                      style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.secondary),
                                    ),
                                    TextSpan(text: ' and '),
                                    TextSpan(
                                      text: 'Privacy Policy',
                                      style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.secondary),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 22),

                      AuthGradientButton(
                        text: 'CREATE ACCOUNT',
                        isLoading: authState.isLoading,
                        onPressed: busy ? null : _register,
                      ),
                      const SizedBox(height: 26),

                      const AuthDivider(),
                      const SizedBox(height: 20),

                      AuthGoogleButton(
                        text: 'Sign up with Google',
                        isLoading: _isGoogleLoading,
                        disabled: authState.isLoading,
                        onPressed: _registerWithGoogle,
                      ),
                      const SizedBox(height: 24),

                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text('Already have an account?',
                              style: TextStyle(color: AuthColors.muted, fontSize: 13.5)),
                          TextButton(
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            onPressed: busy
                                ? null
                                : () => context.canPop() ? context.pop() : context.go(Routes.login),
                            child: const Text(
                              'Sign in',
                              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: AppColors.secondary),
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
    );
  }
}