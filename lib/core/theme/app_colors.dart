import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // BRAND & HERO (Figma Wayconet Teal)
  static const Color brandHero = Color(0xFF0B4A58);       // Login left panel dark teal
  static const Color brandHeroAccent = Color(0xFF145E6E); // Feature badge tint on dark hero

  // LATAR
  static const Color bgApp = Color(0xFFF5F8FA);           // Main canvas
  static const Color bgSurface = Color(0xFFFFFFFF);       // Crisp white cards & sidebar
  static const Color bgSubtle = Color(0xFFF8FAFC);        // Table headers & subtle cards
  static const Color bgMuted = Color(0xFFEEF2F6);         // Muted chips & badges
  static const Color bgSelected = Color(0xFFEBF5F7);      // Selected row/card/nav pill
  static const Color bgInverse = Color(0xFF11191E);       // Photo viewer canvas & dark buttons

  // GARIS
  static const Color borderDefault = Color(0xFFE2E8F0);
  static const Color borderSubtle = Color(0xFFEEF2F6);
  static const Color borderStrong = Color(0xFFCBD5E1);
  static const Color borderFocus = Color(0xFF0E5E6F);

  // TEKS
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF475569);
  static const Color textTertiary = Color(0xFF64748B);
  static const Color textDisabled = Color(0xFF94A3B8);
  static const Color textOnPrimary = Color(0xFFFFFFFF);
  static const Color textLink = Color(0xFF0E5E6F);

  // AKSI
  static const Color actionPrimary = Color(0xFF0E5E6F);
  static const Color actionPrimaryHover = Color(0xFF0A4A58);
  static const Color actionPrimarySubtle = Color(0xFFEBF5F7);
  static const Color actionPrimaryText = Color(0xFF0B4E5C);
  static const Color actionPrimaryMuted = Color(0xFFD2E9EE);

  // SEMANTIC STATUS
  static const Color success = Color(0xFF15803D);
  static const Color successDot = Color(0xFF16A34A);
  static const Color successBg = Color(0xFFE8F7EE);

  static const Color warning = Color(0xFFB45309);
  static const Color warningDot = Color(0xFFD97706);
  static const Color warningBg = Color(0xFFFEF3C7);

  static const Color danger = Color(0xFFB91C1C);
  static const Color dangerDot = Color(0xFFDC2626);
  static const Color dangerBg = Color(0xFFFEE2E2);

  static const Color info = Color(0xFF1D4ED8);
  static const Color infoDot = Color(0xFF2563EB);
  static const Color infoBg = Color(0xFFDBEAFE);

  static const Color tealStatus = Color(0xFF0E5E6F);
  static const Color tealStatusBg = Color(0xFFE0F2F5);

  static const Color neutral = Color(0xFF475569);
  static const Color neutralBg = Color(0xFFF1F5F9);
}
