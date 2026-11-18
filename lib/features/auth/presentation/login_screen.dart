import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/auth_error_mapper.dart';
import '../../../core/utils/shared_pref_util.dart';
import '../../../routes/route_names.dart';
import '../provider/auth_provider.dart';

// Sign In screen styled after the Figma "EsportPlay" design (node 1:9).
// Colors are estimated from the design screenshot, except the two brand
// colors, which come from AppColors (cyan = secondary, purple = primary).
const _kBg = Color(0xFF0A0E1A);
const _kField = Color(0xFF0E1424);
const _kBorder = Color(0xFF1C2740);
const _kLabel = Color(0xFF9AA6C4);
const _kHint = Color(0xFF5B6886);
const _kMuted = Color(0xFF8B97B5);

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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error ?? 'Login failed'), backgroundColor: AppColors.danger),
      );
    }
    // Success: no manual navigation. GoRouter's redirect sends the user to
    // Routes.home or Routes.completeProfile automatically.
  }

  Future<void> _loginWithGoogle() async {
    setState(() => _isGoogleLoading = true);
    try {
      await ref.read(authRepositoryProvider).signInWithGoogle();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(friendlyAuthError(e)), backgroundColor: AppColors.danger),
      );
    } finally {
      if (mounted) setState(() => _isGoogleLoading = false);
    }
  }

  InputDecoration _decoration({required String hint, required IconData icon, Widget? suffix}) {
    OutlineInputBorder border(Color color, [double width = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: color, width: width),
    );

    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: _kHint, fontSize: 14),
      prefixIcon: Icon(icon, size: 20, color: _kHint),
      suffixIcon: suffix,
      filled: true,
      fillColor: _kField,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
      enabledBorder: border(_kBorder),
      disabledBorder: border(_kBorder),
      focusedBorder: border(AppColors.secondary, 1.4),
      errorBorder: border(AppColors.danger),
      focusedErrorBorder: border(AppColors.danger, 1.4),
      errorStyle: const TextStyle(color: AppColors.danger, fontSize: 12),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final busy = authState.isLoading || _isGoogleLoading;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: _kBg,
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
                      const _BrandHeader(),
                      const SizedBox(height: 26),
                      const Text(
                        'Sign In',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: Colors.white),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Log in with your email or Google account',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13.5, color: _kMuted),
                      ),
                      const SizedBox(height: 30),

                      const _FieldLabel('EMAIL'),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.email],
                        enabled: !busy,
                        cursorColor: AppColors.secondary,
                        style: const TextStyle(color: Colors.white, fontSize: 15),
                        decoration: _decoration(hint: 'you@email.com', icon: Icons.person_outline),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) return 'Please enter your email';
                          if (!RegExp(r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$').hasMatch(value.trim())) {
                            return 'Please enter a valid email';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 18),

                      const _FieldLabel('PASSWORD'),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _passwordController,
                        obscureText: _obscure,
                        textInputAction: TextInputAction.done,
                        autofillHints: const [AutofillHints.password],
                        enabled: !busy,
                        cursorColor: AppColors.secondary,
                        style: const TextStyle(color: Colors.white, fontSize: 15),
                        onFieldSubmitted: (_) {
                          if (!busy) _login();
                        },
                        decoration: _decoration(
                          hint: 'Enter your password',
                          icon: Icons.lock_outline,
                          suffix: IconButton(
                            tooltip: _obscure ? 'Show password' : 'Hide password',
                            onPressed: () => setState(() => _obscure = !_obscure),
                            icon: Icon(
                              _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                              size: 20,
                              color: _kLabel,
                            ),
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) return 'Please enter your password';
                          if (value.length < 6) return 'Password must be at least 6 characters';
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),

                      Row(
                        children: [
                          SizedBox(
                            width: 22,
                            height: 22,
                            child: Checkbox(
                              value: _rememberMe,
                              onChanged: busy ? null : (v) => setState(() => _rememberMe = v ?? false),
                              activeColor: AppColors.secondary,
                              checkColor: _kBg,
                              side: const BorderSide(color: _kHint, width: 1.5),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
                              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Text('Remember me', style: TextStyle(fontSize: 13, color: _kLabel)),
                          const Spacer(),
                          TextButton(
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            onPressed: busy ? null : () => context.push(Routes.forgotPassword),
                            child: const Text(
                              'Forgot password?',
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.secondary),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 22),

                      _GradientButton(
                        text: 'SIGN IN',
                        isLoading: authState.isLoading,
                        onPressed: busy ? null : _login,
                      ),
                      const SizedBox(height: 28),

                      Row(
                        children: [
                          const Expanded(child: Divider(color: _kBorder)),
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 14),
                            child: Text(
                              'OR CONTINUE WITH',
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 1.2, color: _kHint),
                            ),
                          ),
                          const Expanded(child: Divider(color: _kBorder)),
                        ],
                      ),
                      const SizedBox(height: 22),

                      _GoogleButton(
                        isLoading: _isGoogleLoading,
                        disabled: authState.isLoading,
                        onPressed: _loginWithGoogle,
                      ),
                      const SizedBox(height: 26),

                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text("Don't have an account?", style: TextStyle(color: _kMuted, fontSize: 13.5)),
                          TextButton(
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            onPressed: busy ? null : () => context.push(Routes.register),
                            child: const Text(
                              'Sign up',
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

/// Logo block. Uses assets/images/esportplay_logo.png when the file exists
/// (export it from Figma); otherwise falls back to a simple built-in mark so
/// the screen never breaks.
class _BrandHeader extends StatelessWidget {
  const _BrandHeader();

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/images/esportplay_logo.png',
      height: 56,
      errorBuilder: (_, __, ___) => const _FallbackLogo(),
    );
  }
}

class _FallbackLogo extends StatelessWidget {
  const _FallbackLogo();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Stack(
          alignment: Alignment.center,
          children: const [
            Icon(Icons.hexagon_outlined, size: 46, color: AppColors.secondary),
            Icon(Icons.add, size: 22, color: AppColors.secondary),
          ],
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RichText(
              text: const TextSpan(
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: 0.8),
                children: [
                  TextSpan(text: 'ESPORT', style: TextStyle(color: Colors.white)),
                  TextSpan(text: 'PLAY', style: TextStyle(color: AppColors.secondary)),
                ],
              ),
            ),
            const Text(
              'TOURNAMENTS',
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, letterSpacing: 2.2, color: _kMuted),
            ),
          ],
        ),
      ],
    );
  }
}

class _FieldLabel extends StatelessWidget {
  final String text;
  const _FieldLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: 0.9, color: _kLabel),
    );
  }
}

/// Primary button: cyan to purple gradient with a soft cyan glow.
class _GradientButton extends StatelessWidget {
  final String text;
  final bool isLoading;
  final VoidCallback? onPressed;

  const _GradientButton({required this.text, required this.isLoading, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !isLoading;

    return Opacity(
      opacity: onPressed == null && !isLoading ? 0.55 : 1,
      child: Container(
        height: 52,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          gradient: const LinearGradient(colors: [AppColors.secondary, AppColors.primary]),
          boxShadow: [
            BoxShadow(
              color: AppColors.secondary.withValues(alpha: 0.30),
              blurRadius: 24,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: enabled ? onPressed : null,
            child: Center(
              child: isLoading
                  ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.4, color: _kBg),
              )
                  : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    text,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.8,
                      color: _kBg,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Icon(Icons.arrow_forward, size: 18, color: _kBg),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GoogleButton extends StatelessWidget {
  final bool isLoading;
  final bool disabled;
  final VoidCallback onPressed;

  const _GoogleButton({required this.isLoading, required this.disabled, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: OutlinedButton(
        onPressed: (isLoading || disabled) ? null : onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: _kField,
          side: const BorderSide(color: _kBorder),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        child: isLoading
            ? const SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(strokeWidth: 2.2, color: _kLabel),
        )
            : Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: const [
            _GoogleLogo(size: 20),
            SizedBox(width: 10),
            Text(
              'Continue with Google',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Colors.white),
            ),
          ],
        ),
      ),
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