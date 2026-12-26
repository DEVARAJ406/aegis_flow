import 'package:flutter/material.dart';

/// AegisFlow Material 3 Cybersecurity Color Palette.
class AppColors {
  AppColors._();

  // Brand & Semantic Core
  static const Color deepNavy = Color(0xFF0F172A);
  static const Color navySurface = Color(0xFF1E293B);
  static const Color navyElevated = Color(0xFF273449);
  static const Color trustBlue = Color(0xFF2563EB);
  static const Color cyberCyan = Color(0xFF06B6D4);
  static const Color safeEmerald = Color(0xFF10B981);
  static const Color warningAmber = Color(0xFFF59E0B);
  static const Color criticalRed = Color(0xFFEF4444);

  // Light Mode Surfaces
  static const Color lightBackground = Color(0xFFF8FAFC);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceAlt = Color(0xFFF1F5F9);
  static const Color lightBorder = Color(0xFFE2E8F0);
  static const Color lightTextPrimary = Color(0xFF0F172A);
  static const Color lightTextSecondary = Color(0xFF475569);
  static const Color lightTextMuted = Color(0xFF64748B);

  // Dark Mode Surfaces
  static const Color darkBackground = Color(0xFF0B1120);
  static const Color darkSurface = Color(0xFF0F172A);
  static const Color darkSurfaceAlt = Color(0xFF1E293B);
  static const Color darkBorder = Color(0xFF334155);
  static const Color darkTextPrimary = Color(0xFFF8FAFC);
  static const Color darkTextSecondary = Color(0xFFCBD5E1);
  static const Color darkTextMuted = Color(0xFF94A3B8);

  // Soft Tints
  static const Color emeraldTint = Color(0xFFECFDF5);
  static const Color amberTint = Color(0xFFFFFBEB);
  static const Color redTint = Color(0xFFFEF2F2);
  static const Color blueTint = Color(0xFFEFF6FF);

  static Color forTrustScore(double score) {
    if (score >= 70.0) return safeEmerald;
    if (score >= 40.0) return warningAmber;
    return criticalRed;
  }

  static Color tintForTrustScore(double score, {bool isDark = false}) {
    final base = forTrustScore(score);
    return base.withValues(alpha: isDark ? 0.18 : 0.12);
  }
}
