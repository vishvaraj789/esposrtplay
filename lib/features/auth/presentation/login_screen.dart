import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/auth_error_mapper.dart';
import '../../../core/utils/shared_pref_util.dart';
import '../../../routes/route_names.dart';
import '../provider/auth_provider.dart';

// Sign In: Google first, then email. Errors are shown inside the form.
const _kBg = Colors.black;
const _kField = Color(0xD916110F);
const _kBorder = Color(0xFF4A3A32);
const _kMuted = Color(0xFFD6CCC6);

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _rememberMe = false;
  bool _obscure = true;
  bool _isGoogleLoading = false;

  /// Why the last sign-in attempt failed, shown above the Sign in button.
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadRememberedEmail();
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  /// Prefills the email the user chose to be remembered on this device.
  /// Only the email is stored, never the password.
  Future<void> _loadRememberedEmail() async {
    try {
      await SharedPrefUtil.init();
      final email = SharedPrefUtil.rememberedEmail;
      if (email != null && email.isNotEmpty && mounted) {
        setState(() {
          _emailController.text = email;
          _rememberMe = true;
        });
      }
    } catch (e) {
      debugPrint('[login] could not load remembered email: $e');
    }
  }

  Future<void> _saveRememberedEmail(String email) async {
    try {
      await SharedPrefUtil.init();
      await SharedPrefUtil.setRememberedEmail(_rememberMe ? email : null);
    } catch (e) {
      debugPrint('[login] could not save remembered email: $e');
    }
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;

    final email = _emailController.text.trim();
    setState(() => _errorMessage = null);
    final ok = await ref.read(authControllerProvider.notifier).login(
      email,
      _passwordController.text,
    );

    // Done before the mounted check: on success the router may already have
    // replaced this screen, but the preference must still be saved.
    if (ok) await _saveRememberedEmail(email);

    if (!mounted) return;

    if (!ok) {
      final error = ref.read(authControllerProvider).error;
      setState(() => _errorMessage = error ?? "Couldn't sign in. Try again.");
    }
    // Success: no manual navigation. GoRouter's redirect sends the user to
    // Routes.home or Routes.completeProfile automatically.
  }

  Future<void> _loginWithGoogle() async {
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

  InputDecoration _decoration({required String label, required IconData icon, Widget? suffix}) {
    OutlineInputBorder border(Color color, [double width = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: color, width: width),
    );

    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: _kMuted),
      floatingLabelStyle: const TextStyle(color: AppColors.gold),
      prefixIcon: Icon(icon, size: 20, color: _kMuted),
      suffixIcon: suffix,
      filled: true,
      fillColor: _kField,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      enabledBorder: border(_kBorder),
      disabledBorder: border(_kBorder),
      focusedBorder: border(AppColors.gold, 1.5),
      errorBorder: border(AppColors.danger),
      focusedErrorBorder: border(AppColors.danger, 1.5),
      errorStyle: const TextStyle(color: AppColors.danger, fontSize: 12),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final busy = authState.isLoading || _isGoogleLoading;
    const fieldText = TextStyle(color: Colors.white, fontSize: 15);
    final buttonShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: _kBg,
        // Keeps the photo still when the keyboard opens.
        resizeToAvoidBottomInset: false,
        body: _Background(
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(24, 32, 24, 16 + MediaQuery.viewInsetsOf(context).bottom),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Form(
                    key: _formKey,
                    child: AutofillGroup(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const _Logo(),
                          const SizedBox(height: 20),
                          Text(
                            'Welcome back',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.chakraPetch(fontSize: 28, fontWeight: FontWeight.w700, color: Colors.white),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Sign in to your EsportPlay account',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 14, color: _kMuted),
                          ),
                          const SizedBox(height: 28),

                          // White button, the usual Google sign-in look.
                          SizedBox(
                            height: 52,
                            child: FilledButton(
                              onPressed: busy ? null : _loginWithGoogle,
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: const Color(0xFF1F1F1F),
                                disabledBackgroundColor: Colors.white70,
                                shape: buttonShape,
                              ),
                              child: _isGoogleLoading
                                  ? const _Spinner(color: AppColors.orange)
                                  : const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  _GoogleLogo(size: 20),
                                  SizedBox(width: 12),
                                  Text('Continue with Google', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 22),
                          const Row(
                            children: [
                              Expanded(child: Divider(color: _kBorder)),
                              Padding(
                                padding: EdgeInsets.symmetric(horizontal: 12),
                                child: Text('or use email', style: TextStyle(fontSize: 12, color: _kMuted)),
                              ),
                              Expanded(child: Divider(color: _kBorder)),
                            ],
                          ),
                          const SizedBox(height: 22),

                          TextFormField(
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.email],
                            autocorrect: false,
                            enabled: !busy,
                            cursorColor: AppColors.gold,
                            style: fieldText,
                            decoration: _decoration(label: 'Email', icon: Icons.mail_outline),
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) return 'Please enter your email';
                              if (!RegExp(r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$').hasMatch(value.trim())) {
                                return 'Please enter a valid email';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _passwordController,
                            obscureText: _obscure,
                            textInputAction: TextInputAction.done,
                            autofillHints: const [AutofillHints.password],
                            enabled: !busy,
                            cursorColor: AppColors.gold,
                            style: fieldText,
                            onFieldSubmitted: (_) {
                              if (!busy) _login();
                            },
                            decoration: _decoration(
                              label: 'Password',
                              icon: Icons.lock_outline,
                              suffix: IconButton(
                                tooltip: _obscure ? 'Show password' : 'Hide password',
                                onPressed: () => setState(() => _obscure = !_obscure),
                                icon: Icon(
                                  _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                                  size: 20,
                                  color: _kMuted,
                                ),
                              ),
                            ),
                            validator: (value) {
                              if (value == null || value.isEmpty) return 'Please enter your password';
                              if (value.length < 6) return 'Password must be at least 6 characters';
                              return null;
                            },
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Checkbox(
                                    value: _rememberMe,
                                    onChanged: busy ? null : (v) => setState(() => _rememberMe = v ?? false),
                                    activeColor: AppColors.orange,
                                    side: const BorderSide(color: _kMuted, width: 1.5),
                                  ),
                                  const Text('Remember me', style: TextStyle(fontSize: 13, color: _kMuted)),
                                ],
                              ),
                              TextButton(
                                onPressed: busy ? null : () => context.push(Routes.forgotPassword),
                                child: const Text('Forgot password?', style: TextStyle(color: AppColors.gold)),
                              ),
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
                          SizedBox(
                            height: 52,
                            child: FilledButton(
                              onPressed: busy ? null : _login,
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.orange,
                                foregroundColor: Colors.black,
                                disabledBackgroundColor: AppColors.orange.withValues(alpha: 0.45),
                                shape: buttonShape,
                              ),
                              child: authState.isLoading
                                  ? const _Spinner(color: Colors.black)
                                  : const Text('Sign in', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                            ),
                          ),
                          const SizedBox(height: 20),
                          Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              const Text('New to EsportPlay?', style: TextStyle(color: _kMuted)),
                              TextButton(
                                onPressed: busy ? null : () => context.push(Routes.register),
                                child: const Text(
                                  'Create account',
                                  style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.gold),
                                ),
                              ),
                            ],
                          ),
                          Wrap(
                            alignment: WrapAlignment.center,
                            children: [
                              TextButton(
                                onPressed: () => context.push(Routes.legalTerms),
                                child: const Text('Terms', style: TextStyle(fontSize: 12, color: _kMuted)),
                              ),
                              TextButton(
                                onPressed: () => context.push(Routes.legalPrivacy),
                                child: const Text('Privacy Policy', style: TextStyle(fontSize: 12, color: _kMuted)),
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

class _Spinner extends StatelessWidget {
  final Color color;
  const _Spinner({required this.color});

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 22,
    height: 22,
    child: CircularProgressIndicator(strokeWidth: 2.4, color: color),
  );
}

/// Full-screen photo, darkened so the form stays readable.
class _Background extends StatelessWidget {
  final Widget child;
  const _Background({required this.child});

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          'assets/images/signin_background.jpeg',
          fit: BoxFit.cover,
          alignment: Alignment.bottomCenter,
          errorBuilder: (_, __, ___) => const ColoredBox(color: _kBg),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x66000000), Color(0xA6000000), Color(0xCC000000)],
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// EsportPlay logo (transparent PNG cut from the brand artwork).
class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/images/esportplay_logo.png',
      height: 150,
      fit: BoxFit.contain,
      semanticLabel: 'EsportPlay',
    );
  }
}

/// Google's "G" logo, drawn locally with CustomPaint instead of fetched
/// from the network. Avoids flicker, failed loads on slow connections, or
/// a fallback icon flashing on a sign-in button specifically.
class _GoogleLogo extends StatelessWidget {
  final double size;

  const _GoogleLogo({required this.size});

  @override
  Widget build(BuildContext context) {
    return SizedBox(width: size, height: size, child: CustomPaint(painter: _GoogleLogoPainter()));
  }
}

class _GoogleLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final radius = size.width / 2;
    final center = Offset(radius, radius);
    final strokeWidth = size.width * 0.22;

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt;

    final rect = Rect.fromCircle(radius: radius - strokeWidth / 2, center: center);

    paint.color = const Color(0xFF4285F4); // blue
    canvas.drawArc(rect, -0.45, 1.55, false, paint);

    paint.color = const Color(0xFF34A853); // green
    canvas.drawArc(rect, 1.15, 1.55, false, paint);

    paint.color = const Color(0xFFFBBC05); // yellow
    canvas.drawArc(rect, 2.75, 1.1, false, paint);

    paint.color = const Color(0xFFEA4335); // red
    canvas.drawArc(rect, 3.9, 1.9, false, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}