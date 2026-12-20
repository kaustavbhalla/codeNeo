import 'package:flutter/material.dart';
import 'app_colors.dart';

/// Typography system pairing Space Grotesk (headlines/labels) with system font (body).
/// Space Grotesk: utilitarian, technical, dot-matrix aesthetic.
/// system font: neutral clarity, maximum readability.
class AppTypography {
  AppTypography._();

  // ─── Display (Space Grotesk) ───
  static TextStyle displayLarge = const TextStyle(
    fontFamily: 'Space Grotesk',
    fontSize: 56,
    fontWeight: FontWeight.w700,
    letterSpacing: -1.12,
    height: 1.1,
    color: AppColors.primary,
  );

  static TextStyle displayMedium = const TextStyle(
    fontFamily: 'Space Grotesk',
    fontSize: 44,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.88,
    height: 1.1,
    color: AppColors.primary,
  );

  static TextStyle displaySmall = const TextStyle(
    fontFamily: 'Space Grotesk',
    fontSize: 36,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.72,
    height: 1.15,
    color: AppColors.primary,
  );

  // ─── Headline (Space Grotesk) ───
  static TextStyle headlineLarge = const TextStyle(
    fontFamily: 'Space Grotesk',
    fontSize: 32,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.64,
    height: 1.2,
    color: AppColors.primary,
  );

  static TextStyle headlineMedium = const TextStyle(
    fontFamily: 'Space Grotesk',
    fontSize: 28,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.56,
    height: 1.25,
    color: AppColors.primary,
  );

  static TextStyle headlineSmall = const TextStyle(
    fontFamily: 'Space Grotesk',
    fontSize: 24,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.48,
    height: 1.3,
    color: AppColors.primary,
  );

  // ─── Title (Space Grotesk) ───
  static TextStyle titleLarge = const TextStyle(
    fontFamily: 'Space Grotesk',
    fontSize: 22,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
    height: 1.3,
    color: AppColors.onSurface,
  );

  static TextStyle titleMedium = const TextStyle(
    fontFamily: 'Space Grotesk',
    fontSize: 16,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.15,
    height: 1.4,
    color: AppColors.onSurface,
  );

  static TextStyle titleSmall = const TextStyle(
    fontFamily: 'Space Grotesk',
    fontSize: 14,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.1,
    height: 1.4,
    color: AppColors.onSurface,
  );

  // ─── Label (Space Grotesk — Dot-Matrix Aesthetic) ───
  static TextStyle labelLarge = const TextStyle(
    fontFamily: 'Space Grotesk',
    fontSize: 14,
    fontWeight: FontWeight.w600,
    letterSpacing: 1.4,
    height: 1.4,
    color: AppColors.onSurface,
  );

  static TextStyle labelMedium = const TextStyle(
    fontFamily: 'Space Grotesk',
    fontSize: 12,
    fontWeight: FontWeight.w500,
    letterSpacing: 1.2,
    height: 1.4,
    color: AppColors.onSurfaceVariant,
  );

  static TextStyle labelSmall = const TextStyle(
    fontFamily: 'Space Grotesk',
    fontSize: 11,
    fontWeight: FontWeight.w500,
    letterSpacing: 1.1,
    height: 1.4,
    color: AppColors.onSurfaceVariant,
  );

  // ─── Body (system font — Readability) ───
  static TextStyle bodyLarge = const TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.5,
    height: 1.5,
    color: AppColors.onSurface,
  );

  static TextStyle bodyMedium = const TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.25,
    height: 1.5,
    color: AppColors.onSurface,
  );

  static TextStyle bodySmall = const TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.4,
    height: 1.5,
    color: AppColors.onSurfaceVariant,
  );

  // ─── Specialized Styles ───

  /// Giant number display (e.g., "742 SOLVED", "2,482")
  static TextStyle statNumber = const TextStyle(
    fontFamily: 'Space Grotesk',
    fontSize: 48,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.96,
    height: 1.0,
    color: AppColors.primary,
  );

  /// Medium stat number (e.g., "1,204" in cards)
  static TextStyle statNumberMedium = const TextStyle(
    fontFamily: 'Space Grotesk',
    fontSize: 32,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.64,
    height: 1.1,
    color: AppColors.primary,
  );

  /// Small stat label (e.g., "MAX RATING", "GLOBAL RANK")
  static TextStyle statLabel = const TextStyle(
    fontFamily: 'Space Grotesk',
    fontSize: 10,
    fontWeight: FontWeight.w500,
    letterSpacing: 1.5,
    height: 1.4,
    color: AppColors.onSurfaceVariant,
  );

  /// Navigation bar label
  static TextStyle navLabel = const TextStyle(
    fontFamily: 'Space Grotesk',
    fontSize: 10,
    fontWeight: FontWeight.w600,
    letterSpacing: 1.0,
    height: 1.2,
    color: AppColors.outline,
  );

  /// Version/footer text
  static TextStyle versionText = const TextStyle(
    fontFamily: 'Space Grotesk',
    fontSize: 14,
    fontWeight: FontWeight.w600,
    letterSpacing: 2.0,
    height: 1.4,
    color: AppColors.outlineVariant,
  );
}
