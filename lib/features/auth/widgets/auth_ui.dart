import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

// Shared building blocks for Sign Up, matching the Sign In screen.
class AuthColors {
  static const bg = Colors.black;
  static const field = Color(0xD916110F);
  static const border = Color(0xFF4A3A32);
  static const muted = Color(0xFFD6CCC6);
}

/// Full-screen photo, darkened so the form stays readable.
class AuthBackground extends StatelessWidget {
  final Widget child;
  const AuthBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          'assets/images/signin_background.jpeg',
          fit: BoxFit.cover,
          alignment: Alignment.bottomCenter,
          errorBuilder: (_, __, ___) => const ColoredBox(color: AuthColors.bg),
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

/// EsportPlay logo.
class AuthBrandHeader extends StatelessWidget {
  const AuthBrandHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/images/esportplay_logo.png',
      height: 130,
      fit: BoxFit.contain,
      semanticLabel: 'EsportPlay',
    );
  }
}

/// Label above a field, plus the dark rounded input with icon and (for
/// passwords) a show/hide eye.
class AuthField extends StatefulWidget {
  final String label;
  final String hint;
  final IconData icon;
  final TextEditingController controller;
  final bool isPassword;
  final bool enabled;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onSubmitted;

  const AuthField({
    super.key,
    required this.label,
    required this.hint,
    required this.icon,
    required this.controller,
    this.isPassword = false,
    this.enabled = true,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.validator,
    this.onSubmitted,
  });

  @override
  State<AuthField> createState() => _AuthFieldState();
}

class _AuthFieldState extends State<AuthField> {
  bool _hidden = true;

  OutlineInputBorder _border(Color color, [double width = 1]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: color, width: width),
  );

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: widget.controller,
      enabled: widget.enabled,
      obscureText: widget.isPassword && _hidden,
      keyboardType: widget.keyboardType,
      textInputAction: widget.textInputAction,
      autofillHints: widget.autofillHints,
      onFieldSubmitted: widget.onSubmitted,
      validator: widget.validator,
      cursorColor: AppColors.gold,
      style: const TextStyle(color: Colors.white, fontSize: 15),
      decoration: InputDecoration(
        labelText: widget.label,
        labelStyle: const TextStyle(color: AuthColors.muted),
        floatingLabelStyle: const TextStyle(color: AppColors.gold),
        helperText: widget.isPassword ? widget.hint : null,
        helperStyle: const TextStyle(color: AuthColors.muted),
        prefixIcon: Icon(widget.icon, size: 20, color: AuthColors.muted),
        suffixIcon: widget.isPassword
            ? IconButton(
          tooltip: _hidden ? 'Show password' : 'Hide password',
          onPressed: () => setState(() => _hidden = !_hidden),
          icon: Icon(
            _hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
            size: 20,
            color: AuthColors.muted,
          ),
        )
            : null,
        filled: true,
        fillColor: AuthColors.field,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
        enabledBorder: _border(AuthColors.border),
        disabledBorder: _border(AuthColors.border),
        focusedBorder: _border(AppColors.gold, 1.5),
        errorBorder: _border(AppColors.danger),
        focusedErrorBorder: _border(AppColors.danger, 1.4),
        errorStyle: const TextStyle(color: AppColors.danger, fontSize: 12),
      ),
    );
  }
}

/// Primary button.
class AuthPrimaryButton extends StatelessWidget {
  final String text;
  final bool isLoading;
  final VoidCallback? onPressed;

  const AuthPrimaryButton({super.key, required this.text, required this.isLoading, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: FilledButton(
        onPressed: isLoading ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.orange,
          foregroundColor: Colors.black,
          disabledBackgroundColor: AppColors.orange.withValues(alpha: 0.45),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        child: isLoading
            ? const SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.black),
        )
            : Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      ),
    );
  }
}

/// Divider between Google and email sign-up.
class AuthDivider extends StatelessWidget {
  const AuthDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return const Row(
      children: [
        Expanded(child: Divider(color: AuthColors.border)),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 12),
          child: Text('or use email', style: TextStyle(fontSize: 12, color: AuthColors.muted)),
        ),
        Expanded(child: Divider(color: AuthColors.border)),
      ],
    );
  }
}

class AuthGoogleButton extends StatelessWidget {
  final String text;
  final bool isLoading;
  final bool disabled;
  final VoidCallback onPressed;

  const AuthGoogleButton({
    super.key,
    required this.text,
    required this.isLoading,
    required this.disabled,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: FilledButton(
        onPressed: (isLoading || disabled) ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: const Color(0xFF1F1F1F),
          disabledBackgroundColor: Colors.white70,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        child: isLoading
            ? const SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(strokeWidth: 2.2, color: AppColors.orange),
        )
            : Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const _GoogleLogo(size: 20),
            const SizedBox(width: 10),
            Text(text, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

/// Google's "G", drawn locally so it never flickers or fails to load.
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
    final strokeWidth = size.width * 0.22;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt;
    final rect = Rect.fromCircle(radius: radius - strokeWidth / 2, center: Offset(radius, radius));

    paint.color = const Color(0xFF4285F4);
    canvas.drawArc(rect, -0.45, 1.55, false, paint);
    paint.color = const Color(0xFF34A853);
    canvas.drawArc(rect, 1.15, 1.55, false, paint);
    paint.color = const Color(0xFFFBBC05);
    canvas.drawArc(rect, 2.75, 1.1, false, paint);
    paint.color = const Color(0xFFEA4335);
    canvas.drawArc(rect, 3.9, 1.9, false, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}