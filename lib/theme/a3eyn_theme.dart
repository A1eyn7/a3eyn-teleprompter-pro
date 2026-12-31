import 'package:material_ui/material_ui.dart';

class A3eynColors {
  static const Color primaryNavy = Color(0xFF14243D);
  static const Color deepStudioBg = Color(0xFF08101E);
  static const Color cardNavy = Color(0xFF182C49);
  static const Color elevatedNavy = Color(0xFF213A5F);
  static const Color secondarySilver = Color(0xFFC5C6C1);
  static const Color accentOrange = Color(0xFFFF741F);
  static const Color accentOrangeDeep = Color(0xFFE05808);
  static const Color burgundy = Color(0xFF7F1D24);
  static const Color crimsonRec = Color(0xFFDC2626);
  static const Color gold = Color(0xFFD4AF37);
  static const Color oledBlack = Color(0xFF000000);
  static const Color emerald = Color(0xFF10B981);
  static const Color skyInfo = Color(0xFF38BDF8);
  static const Color borderSubtle = Color(0xFF29446B);
}

class A3eynTheme {
  static const String uiFont = 'IBMPlexSansArabic';

  static ThemeData buildDarkStudioTheme() {
    const colorScheme = ColorScheme.dark(
      primary: A3eynColors.accentOrange,
      onPrimary: Colors.white,
      secondary: A3eynColors.gold,
      onSecondary: A3eynColors.deepStudioBg,
      surface: A3eynColors.primaryNavy,
      onSurface: Colors.white,
      error: Color(0xFFEF4444),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: uiFont,
      scaffoldBackgroundColor: A3eynColors.deepStudioBg,
      colorScheme: colorScheme,
      appBarTheme: const AppBarTheme(
        backgroundColor: A3eynColors.primaryNavy,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: A3eynColors.primaryNavy,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: A3eynColors.borderSubtle, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: A3eynColors.deepStudioBg,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: A3eynColors.borderSubtle),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: A3eynColors.borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: A3eynColors.accentOrange, width: 1.8),
        ),
        labelStyle: const TextStyle(
          fontFamily: uiFont,
          color: A3eynColors.secondarySilver,
          fontWeight: FontWeight.w500,
        ),
        hintStyle: TextStyle(
          fontFamily: uiFont,
          color: A3eynColors.secondarySilver.withValues(alpha: 0.55),
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: A3eynColors.accentOrange,
        inactiveTrackColor: A3eynColors.borderSubtle,
        thumbColor: A3eynColors.gold,
        overlayColor: A3eynColors.accentOrange.withValues(alpha: 0.22),
        trackHeight: 5.5,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: A3eynColors.cardNavy,
        contentTextStyle: const TextStyle(
          fontFamily: uiFont,
          color: Colors.white,
          fontWeight: FontWeight.w600,
          fontSize: 14,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: A3eynColors.gold, width: 1.2),
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
