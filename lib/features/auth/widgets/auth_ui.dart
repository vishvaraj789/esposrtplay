import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

// Shared building blocks for the dark auth screens, styled after the Figma
// "EsportPlay Screens" file (Login + Sign Up). The two brand colors come from
// AppColors; the rest are estimated from the design.
class AuthColors {
  static const bg = Color(0xFF0A0E1A);
  static const field = Color(0xFF0E1424);
  static const border = Color(0xFF1C2740);
  static const label = Color(0xFF9AA6C4);
  static const hint = Color(0xFF5B6886);
  static const muted = Color(0xFF8B97B5);
}

/// Logo block. Uses assets/images/esportplay_logo.png when it exists,
/// otherwise a built-in hexagon mark, so the screen never breaks.
class AuthBrandHeader extends StatelessWidget {
  const AuthBrandHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/images/esportplay_logo.png',
      height: 56,
      errorBuilder: (_, __, ___) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Stack(
            alignment: Alignment.center,
            children: [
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
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, letterSpacing: 2.2, color: AuthColors.muted),
              ),
            ],
          ),
        ],
      ),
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
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide(color: color, width: width),
  );

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.label.toUpperCase(),
          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: 0.9, color: AuthColors.label),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: widget.controller,
          enabled: widget.enabled,
          obscureText: widget.isPassword && _hidden,
          keyboardType: widget.keyboardType,
          textInputAction: widget.textInputAction,
          autofillHints: widget.autofillHints,
          onFieldSubmitted: widget.onSubmitted,
          validator: widget.validator,
          cursorColor: AppColors.secondary,
          style: const TextStyle(color: Colors.white, fontSize: 15),
          decoration: InputDecoration(
            hintText: widget.hint,
            hintStyle: const TextStyle(color: AuthColors.hint, fontSize: 14),
            prefixIcon: Icon(widget.icon, size: 20, color: AuthColors.hint),
            suffixIcon: widget.isPassword
                ? IconButton(
              tooltip: _hidden ? 'Show password' : 'Hide password',
              onPressed: () => setState(() => _hidden = !_hidden),
              icon: Icon(
                _hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                size: 20,
                color: AuthColors.label,
              ),
            )
                : null,
            filled: true,
            fillColor: AuthColors.field,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
            enabledBorder: _border(AuthColors.border),
            disabledBorder: _border(AuthColors.border),
            focusedBorder: _border(AppColors.secondary, 1.4),
            errorBorder: _border(AppColors.danger),
            focusedErrorBorder: _border(AppColors.danger, 1.4),
            errorStyle: const TextStyle(color: AppColors.danger, fontSize: 12),
          ),
        ),
      ],
    );
  }
}

/// Primary button: cyan to purple gradient with a soft cyan glow.
class AuthGradientButton extends StatelessWidget {
  final String text;
  final bool isLoading;
  final VoidCallback? onPressed;

  const AuthGradientButton({super.key, required this.text, required this.isLoading, required this.onPressed});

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
            BoxShadow(color: AppColors.secondary.withValues(alpha: 0.30), blurRadius: 24, offset: const Offset(0, 6)),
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
                child: CircularProgressIndicator(strokeWidth: 2.4, color: AuthColors.bg),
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
                      color: AuthColors.bg,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Icon(Icons.arrow_forward, size: 18, color: AuthColors.bg),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "OR CONTINUE WITH" divider.
class AuthDivider extends StatelessWidget {
  const AuthDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return const Row(
      children: [
        Expanded(child: Divider(color: AuthColors.border)),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 14),
          child: Text(
            'OR CONTINUE WITH',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 1.2, color: AuthColors.hint),
          ),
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
      child: OutlinedButton(
        onPressed: (isLoading || disabled) ? null : onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: AuthColors.field,
          side: const BorderSide(color: AuthColors.border),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        child: isLoading
            ? const SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(strokeWidth: 2.2, color: AuthColors.label),
        )
            : Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const _GoogleLogo(size: 20),
            const SizedBox(width: 10),
            Text(text, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Colors.white)),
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