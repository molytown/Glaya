import 'package:flutter/material.dart';

/// Glaya color palette — magenta theme, with an automatic Christmas theme
/// (red / white / black) from November 1st through January 5th each year.
///   --magenta: #D6006E (vivid magenta)  --magenta-dark: #880E4F
///   --magenta-light: #F8BBD0  --magenta-bg: #FCE4EC   --magenta-border: #F48FB1
///   --text-dark: #1A1A2E   --text-gray: #6B7280 --text-light: #9CA3AF
///   --off-white: #F9FAFB   --border: #E5E7EB   --star: #F59E0B  --green: #10B981
class GlayaColors {
  GlayaColors._();

  /// Christmas season: Nov 1 → Jan 5 (inclusive) every year.
  static bool get isChristmasSeason {
    final now = DateTime.now();
    return now.month == 11 ||
        now.month == 12 ||
        (now.month == 1 && now.day <= 5);
  }

  // Primary colors — magenta / deep magenta (Christmas: red / deep red)
  static Color get berry =>
      isChristmasSeason ? const Color(0xFFC8102E) : const Color(0xFFD6006E);
  static Color get vibrantPink =>
      isChristmasSeason ? const Color(0xFFE53935) : const Color(0xFFE91E63);
  static Color get accentPink =>
      isChristmasSeason ? const Color(0xFF8B0000) : const Color(0xFF880E4F);
  static Color get pinkDark =>
      isChristmasSeason ? const Color(0xFF8B0000) : const Color(0xFF880E4F);
  static Color get wineDeep =>
      isChristmasSeason ? const Color(0xFF1A1A1A) : const Color(0xFF4A0E2E);

  // Primary gradient — light → deep (Christmas: bright red → red → black)
  static LinearGradient get berryGradient => isChristmasSeason
      ? const LinearGradient(
          colors: [Color(0xFFE53935), Color(0xFFC8102E), Color(0xFF1A1A1A)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        )
      : const LinearGradient(
          colors: [Color(0xFFE91E63), Color(0xFFD6006E), Color(0xFF4A0E2E)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        );

  // Primary tints — light / bg / border (Christmas: white / soft red)
  static Color get pinkLight =>
      isChristmasSeason ? const Color(0xFFFFF5F5) : const Color(0xFFF8BBD0);
  static Color get pinkBg =>
      isChristmasSeason ? const Color(0xFFFFEBEE) : const Color(0xFFFCE4EC);
  static Color get pinkBorder =>
      isChristmasSeason ? const Color(0xFFEF9A9A) : const Color(0xFFF48FB1);

  // Neutrals — React text / surface / border
  static Color get background =>
      isChristmasSeason ? const Color(0xFFFAFAFA) : const Color(0xFFF4F5F7);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color offWhite = Color(0xFFF9FAFB);

  static const Color error = Color(0xFFB3261E);
  static const Color success = Color(0xFF10B981);
  static const Color warning = Color(0xFFF59E0B);
  static const Color star = Color(0xFFF59E0B);

  static Color get textPrimary =>
      isChristmasSeason ? const Color(0xFF111111) : const Color(0xFF1A1A2E);
  static const Color textSecondary = Color(0xFF6B7280);
  static const Color textTertiary = Color(0xFF9CA3AF);
  static const Color textGray = Color(0xFF9CA3AF);

  static const Color divider = Color(0xFFE5E7EB);
  static const Color border = Color(0xFFE5E7EB);

  // Soft shadows — React --shadow-sm/md/lg (neutral black)
  static const Color shadow = Color(0x1F000000);
  static const Color softShadow = Color(0x14000000);
  static const Color mediumShadow = Color(0x1A000000);

  // Decorative accents (magenta tints → Christmas red/gold/white tints)
  static Color get roseGold =>
      isChristmasSeason ? const Color(0xFFD4AF37) : const Color(0xFFF48FB1);
  static Color get softLavender =>
      isChristmasSeason ? const Color(0xFFF5F5F5) : const Color(0xFFE6E6FA);
  static const Color softCoral = Color(0xFFFF7F50);
  static const Color cream = Color(0xFFFFFDD0);
  static Color get blushPink =>
      isChristmasSeason ? const Color(0xFFFFF5F5) : const Color(0xFFFCE4EC);
  static Color get mauve =>
      isChristmasSeason ? const Color(0xFFEF9A9A) : const Color(0xFFE0B0FF);
  static Color get accentPurple =>
      isChristmasSeason ? const Color(0xFF8B0000) : const Color(0xFF7B1FA2);
  static Color get dustyRose =>
      isChristmasSeason ? const Color(0xFFB71C1C) : const Color(0xFFD8A7A0);
  static const Color sageGreen = Color(0xFFBCEAD0);
  static const Color softPeach = Color(0xFFFFDAB9);
}
