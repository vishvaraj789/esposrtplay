import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

/// Shared surface styling for Home cards. Colours come from [AppColors];
/// only the depth (soft gradient + shadow) is new.
class HomeStyle {
  HomeStyle._();

  static const double radius = 20;

  /// Barely-there diagonal lift so a card reads as a surface, not a flat box.
  static const LinearGradient cardGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF1D1E2B), AppColors.card],
  );

  static List<BoxShadow> get cardShadow => [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.35),
      blurRadius: 18,
      offset: const Offset(0, 8),
    ),
  ];

  static List<BoxShadow> get softShadow => [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.25),
      blurRadius: 10,
      offset: const Offset(0, 4),
    ),
  ];

  /// Standard card decoration. [glow] adds a tinted halo (used to highlight).
  static BoxDecoration card({Color? border, Color? glow, double r = radius}) => BoxDecoration(
    gradient: cardGradient,
    borderRadius: BorderRadius.circular(r),
    border: Border.all(color: border ?? AppColors.hairline),
    boxShadow: glow == null
        ? cardShadow
        : [BoxShadow(color: glow.withValues(alpha: 0.14), blurRadius: 22, offset: const Offset(0, 8))],
  );
}