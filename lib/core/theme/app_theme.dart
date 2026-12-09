import 'package:material_ui/material_ui.dart';

abstract final class AppColors {
  static const ink = Color(0xFF050A12);
  static const sidebar = Color(0xFF07090D);
  static const panel = Color(0xFF0B111A);
  static const text = Color(0xFFFFFFFF);
  static const muted = Color(0xFF9AA3AD);
  static const border = Color(0x24FFFFFF);
  static const accent = Color(0xFFE07A2E);
  static const accentSoft = Color(0x2EE07A2E);
  static const success = Color(0xFF278451);
  static const danger = Color(0xFFFF777E);
}

abstract final class AppTheme {
  static ThemeData get dark {
    final scheme = const ColorScheme.dark(
      surface: AppColors.ink,
      primary: AppColors.accent,
      onPrimary: AppColors.text,
      secondary: AppColors.success,
      error: AppColors.danger,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.ink,
      fontFamily: 'Roboto',
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.sidebar,
        foregroundColor: AppColors.text,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: AppColors.panel,
        elevation: 0,
        shape: RoundedRectangleBorder(
          side: const BorderSide(color: AppColors.border),
          borderRadius: BorderRadius.circular(4),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.sidebar,
        indicatorColor: AppColors.accentSoft,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            color: states.contains(WidgetState.selected)
                ? AppColors.text
                : AppColors.muted,
            fontSize: 11,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.accent,
          foregroundColor: AppColors.text,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        ),
      ),
      textTheme: const TextTheme(
        headlineSmall: TextStyle(
          color: AppColors.text,
          fontWeight: FontWeight.w700,
        ),
        titleLarge: TextStyle(
          color: AppColors.text,
          fontWeight: FontWeight.w600,
        ),
        bodyMedium: TextStyle(color: AppColors.text),
        bodySmall: TextStyle(color: AppColors.muted),
      ),
      dividerColor: AppColors.border,
    );
  }

  static ThemeData get light {
    const surface = Color(0xFFF4F6F8);
    const panel = Colors.white;
    const foreground = Color(0xFF171B20);
    const muted = Color(0xFF5F6872);
    final scheme = const ColorScheme.light(
      surface: surface,
      primary: AppColors.accent,
      onPrimary: Colors.white,
      secondary: AppColors.success,
      error: Color(0xFFB4232D),
    );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme,
      scaffoldBackgroundColor: surface,
      fontFamily: 'Roboto',
      appBarTheme: const AppBarTheme(
        backgroundColor: panel,
        foregroundColor: foreground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: panel,
        elevation: 0,
        shape: RoundedRectangleBorder(
          side: const BorderSide(color: Color(0xFFD8DDE3)),
          borderRadius: BorderRadius.circular(4),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: panel,
        indicatorColor: AppColors.accentSoft,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            color: states.contains(WidgetState.selected) ? foreground : muted,
            fontSize: 11,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.accent,
          foregroundColor: Colors.white,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        ),
      ),
      textTheme: const TextTheme(
        headlineSmall: TextStyle(
          color: foreground,
          fontWeight: FontWeight.w700,
        ),
        titleLarge: TextStyle(color: foreground, fontWeight: FontWeight.w600),
        bodyMedium: TextStyle(color: foreground),
        bodySmall: TextStyle(color: muted),
      ),
      dividerColor: const Color(0xFFD8DDE3),
    );
  }
}
