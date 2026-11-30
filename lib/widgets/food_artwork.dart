import 'package:flutter/material.dart';

import '../models/food_item.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_theme.dart';

/// Editorial botanical/kitchen artwork header for food categories with optional
/// HTTP/HTTPS or normalized Google Drive photo preview and automatic fallback.
class FoodArtwork extends StatelessWidget {
  const FoodArtwork({
    super.key,
    required this.category,
    this.photoUrl,
    this.height = 148,
    this.borderRadius,
    this.badgeText,
  });

  /// Toggle to disable network image fetching during headless widget tests.
  static bool enableNetworkImages = true;

  final FoodCategory category;
  final String? photoUrl;
  final double height;
  final BorderRadius? borderRadius;
  final String? badgeText;

  @override
  Widget build(BuildContext context) {
    final palette = _CategoryArtworkPalette.fromCategory(category);
    final resolvedRadius =
        borderRadius ?? BorderRadius.circular(AppSpacing.radiusLg);
    final normalizedUrl = normalizePhotoUrl(photoUrl);

    final Widget fallbackArtwork = Stack(
      fit: StackFit.expand,
      children: <Widget>[
        CustomPaint(
          painter: _FoodArtworkPainter(palette: palette),
        ),
        Center(
          child: Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              color: AppColors.surface.withValues(alpha: 0.9),
              shape: BoxShape.circle,
              border: Border.all(
                color: palette.accent.withValues(alpha: 0.25),
              ),
              boxShadow: AppColors.cardShadow,
            ),
            child: Icon(
              category.icon,
              size: 34,
              color: palette.accent,
            ),
          ),
        ),
      ],
    );

    return ClipRRect(
      borderRadius: resolvedRadius,
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            fallbackArtwork,
            if (enableNetworkImages && normalizedUrl != null)
              Image.network(
                normalizedUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return const SizedBox.shrink();
                },
              ),
            Positioned(
              left: AppSpacing.md,
              bottom: AppSpacing.md,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surface.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                  border: Border.all(color: AppColors.border),
                ),
                child: Text(
                  category.label,
                  style: AppTheme.bodyStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ),
            if (badgeText != null && badgeText!.trim().isNotEmpty)
              Positioned(
                right: AppSpacing.md,
                top: AppSpacing.md,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.tealHero.withValues(alpha: 0.88),
                    borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                  ),
                  child: Text(
                    badgeText!,
                    style: AppTheme.bodyStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.surface,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CategoryArtworkPalette {
  const _CategoryArtworkPalette({
    required this.background,
    required this.secondaryShape,
    required this.highlightShape,
    required this.accent,
  });

  final Color background;
  final Color secondaryShape;
  final Color highlightShape;
  final Color accent;

  factory _CategoryArtworkPalette.fromCategory(FoodCategory category) {
    return switch (category) {
      FoodCategory.fruit => const _CategoryArtworkPalette(
          background: AppColors.dangerBg,
          secondaryShape: Color(0xFFF6D2CD),
          highlightShape: AppColors.olive,
          accent: AppColors.dangerFg,
        ),
      FoodCategory.vegetable => const _CategoryArtworkPalette(
          background: AppColors.olive,
          secondaryShape: Color(0xFFD5E2BE),
          highlightShape: AppColors.lime,
          accent: AppColors.oliveDark,
        ),
      FoodCategory.meat => const _CategoryArtworkPalette(
          background: Color(0xFFEDF2E3),
          secondaryShape: AppColors.olive,
          highlightShape: AppColors.warningBg,
          accent: AppColors.tealHero,
        ),
      FoodCategory.seafood => const _CategoryArtworkPalette(
          background: AppColors.tealTint,
          secondaryShape: Color(0xFFC8E5E2),
          highlightShape: AppColors.olive,
          accent: AppColors.tealDark,
        ),
      FoodCategory.dairy => const _CategoryArtworkPalette(
          background: AppColors.canvas,
          secondaryShape: AppColors.olive,
          highlightShape: AppColors.tealTint,
          accent: AppColors.teal,
        ),
      FoodCategory.grain => const _CategoryArtworkPalette(
          background: AppColors.warningBg,
          secondaryShape: Color(0xFFF6DFB8),
          highlightShape: AppColors.olive,
          accent: AppColors.warningFg,
        ),
      FoodCategory.beverage => const _CategoryArtworkPalette(
          background: AppColors.tealTint,
          secondaryShape: Color(0xFFC8E5E2),
          highlightShape: AppColors.lime,
          accent: AppColors.teal,
        ),
      FoodCategory.snack => const _CategoryArtworkPalette(
          background: AppColors.warningBg,
          secondaryShape: Color(0xFFF3E2C5),
          highlightShape: AppColors.lime,
          accent: AppColors.warningFg,
        ),
      FoodCategory.other => const _CategoryArtworkPalette(
          background: AppColors.tealTint,
          secondaryShape: AppColors.olive,
          highlightShape: AppColors.lime,
          accent: AppColors.tealDeep,
        ),
    };
  }
}

class _FoodArtworkPainter extends CustomPainter {
  const _FoodArtworkPainter({required this.palette});

  final _CategoryArtworkPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()..color = palette.background;
    canvas.drawRect(Offset.zero & size, bgPaint);

    final secondaryPaint = Paint()..color = palette.secondaryShape;
    canvas.drawCircle(
      Offset(size.width * 0.14, size.height * 0.24),
      size.height * 0.44,
      secondaryPaint,
    );
    canvas.drawCircle(
      Offset(size.width * 0.88, size.height * 0.82),
      size.height * 0.52,
      secondaryPaint,
    );

    final highlightPaint = Paint()
      ..color = palette.highlightShape.withValues(alpha: 0.55);
    canvas.drawCircle(
      Offset(size.width * 0.78, size.height * 0.18),
      size.height * 0.22,
      highlightPaint,
    );

    final ringPaint = Paint()
      ..color = palette.accent.withValues(alpha: 0.12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawCircle(
      Offset(size.width * 0.5, size.height * 0.5),
      size.height * 0.36,
      ringPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _FoodArtworkPainter oldDelegate) {
    return oldDelegate.palette.background != palette.background ||
        oldDelegate.palette.accent != palette.accent;
  }
}
