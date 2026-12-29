import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

class GoWhereColors {
  static const Color canvas = Color(0xFFFAF8F4);
  static const Color card = Color(0xFFFFFFFF);
  static const Color sand = Color(0xFFF2EEE8);
  static const Color mist = Color(0xFFEDF2FC);

  static const Color primary = Color(0xFF3B6FD8);
  static const Color primaryActive = Color(0xFF2B58B8);
  static const Color primaryDisabled = Color(0xFFB9CEFA);
  static const Color highlight = Color(0xFF6495ED);

  static const Color ink = Color(0xFF1C2029);
  static const Color muted = Color(0xFF5E6678);
  static const Color hairline = Color(0xFFE5E0D8);

  static const Color sageTint = Color(0xFFE8F5EE);
  static const Color amberTint = Color(0xFFFEF3C7);
  static const Color redTint = Color(0xFFFDECEC);
  static const Color onSageTint = Color(0xFF145C3A);
  static const Color onAmberTint = Color(0xFF92400E);
  static const Color onRedTint = Color(0xFF991B1B);

  static const Color sage = Color(0xFF1E8E5A);
  static const Color star = Color(0xFFD97706);
  static const Color error = Color(0xFFC83E37);
}

class GoWhereRadii {
  static const double button = 12;
  static const double thumb = 12;
  static const double card = 16;
  static const double sheet = 24;
  static const double pill = 9999;
}

class GoWhereTheme {
  static TextStyle monoStyle({
    double fontSize = 12,
    Color color = GoWhereColors.muted,
  }) => GoogleFonts.jetBrainsMono(
    fontSize: fontSize,
    color: color,
    fontWeight: FontWeight.w500,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  static const ambientShadow = [
    BoxShadow(color: Color(0x141C2029), offset: Offset(0, 4), blurRadius: 16),
  ];

  static AnimationStyle sheetAnimation(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context)
      ? AnimationStyle.noAnimation
      : const AnimationStyle(
          duration: Duration(milliseconds: 240),
          reverseDuration: Duration(milliseconds: 150),
        );
}

ThemeData buildGoWhereTheme() {
  final bodyStyle = GoogleFonts.plusJakartaSans(
    color: GoWhereColors.ink,
    fontWeight: FontWeight.w400,
  );

  final displayStyle = GoogleFonts.fraunces(
    color: GoWhereColors.ink,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.4,
  );

  final colorScheme = const ColorScheme.light(
    primary: GoWhereColors.primary,
    onPrimary: Colors.white,
    secondary: GoWhereColors.highlight,
    onSecondary: Colors.white,
    error: GoWhereColors.error,
    onError: Colors.white,
    surface: GoWhereColors.card,
    onSurface: GoWhereColors.ink,
    outline: GoWhereColors.hairline,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: GoWhereColors.canvas,
    dividerColor: GoWhereColors.hairline,
    textTheme: TextTheme(
      displayLarge: displayStyle.copyWith(fontSize: 36),
      displayMedium: displayStyle.copyWith(fontSize: 30),
      headlineLarge: displayStyle.copyWith(fontSize: 28),
      headlineMedium: displayStyle.copyWith(fontSize: 24),
      titleLarge: displayStyle.copyWith(fontSize: 20),
      titleMedium: bodyStyle.copyWith(
        fontSize: 16,
        fontWeight: FontWeight.w600,
      ),
      bodyLarge: bodyStyle.copyWith(fontSize: 16),
      bodyMedium: bodyStyle.copyWith(fontSize: 14, color: GoWhereColors.muted),
      bodySmall: bodyStyle.copyWith(fontSize: 12, color: GoWhereColors.muted),
      labelLarge: bodyStyle.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
    ),
    cardTheme: CardThemeData(
      color: GoWhereColors.card,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(GoWhereRadii.card),
        side: const BorderSide(color: GoWhereColors.hairline),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: GoWhereColors.primary,
        foregroundColor: Colors.white,
        disabledBackgroundColor: GoWhereColors.primaryDisabled,
        disabledForegroundColor: Colors.white,
        elevation: 0,
        minimumSize: const Size.fromHeight(48),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(GoWhereRadii.button),
        ),
        textStyle: GoogleFonts.plusJakartaSans(
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: GoWhereColors.ink,
        backgroundColor: GoWhereColors.card,
        side: const BorderSide(color: GoWhereColors.hairline),
        minimumSize: const Size.fromHeight(44),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(GoWhereRadii.button),
        ),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: GoWhereColors.sand,
      selectedColor: GoWhereColors.mist,
      side: const BorderSide(color: GoWhereColors.hairline),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(GoWhereRadii.pill),
      ),
      labelStyle: GoogleFonts.plusJakartaSans(
        color: GoWhereColors.ink,
        fontSize: 13,
        fontWeight: FontWeight.w500,
      ),
    ),
  );
}
