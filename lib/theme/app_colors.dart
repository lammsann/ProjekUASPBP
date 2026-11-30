import 'package:flutter/material.dart';

/// Exact TitikLapar design system color palette.
abstract final class AppColors {
  static const Color canvas = Color(0xFFF7F7F0);
  static const Color surface = Color(0xFFFFFFFF);

  static const Color olive = Color(0xFFE6ECD9);
  static const Color oliveDark = Color(0xFF374B40);

  static const Color teal = Color(0xFF176D70);
  static const Color tealDark = Color(0xFF176154);
  static const Color tealDeep = Color(0xFF20302B);
  static const Color tealHero = Color(0xFF1D3530);
  static const Color tealTint = Color(0xFFE1F1EF);

  static const Color lime = Color(0xFFC8DA73);

  static const Color warningBg = Color(0xFFFFF0D9);
  static const Color warningFg = Color(0xFF9A5915);

  static const Color dangerBg = Color(0xFFFCE8E5);
  static const Color dangerFg = Color(0xFFA33332);

  static const Color textPrimary = Color(0xFF20302B);
  static const Color textSecondary = Color(0xFF52635D);

  static const Color border = Color(0xFFD7DED5);
  static const Color divider = Color(0xFFE6EAE4);

  /// Warm subtle card shadow color (`#20302B` at ~6% opacity).
  static const Color shadow = Color(0x0F20302B);

  static const List<BoxShadow> cardShadow = <BoxShadow>[
    BoxShadow(
      color: shadow,
      blurRadius: 16,
      offset: Offset(0, 4),
    ),
  ];
}
