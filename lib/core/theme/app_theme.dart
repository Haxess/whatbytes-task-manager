import 'package:material_ui/material_ui.dart';

/// Design tokens aligned with the Stitch "Gig Tasks Editorial Productivity"
/// design system.
abstract final class AppColors {
  static const primary = Color(0xFF4F46E5);
  static const primaryDeep = Color(0xFF3525CD);
  static const primaryDark = Color(0xFF3323CC);
  static const primarySoft = Color(0xFFE2DFFF);
  static const onPrimaryContainer = Color(0xFFDAD7FF);

  static const secondary = Color(0xFF006A61);
  static const secondaryBright = Color(0xFF89F5E7);
  static const secondarySoft = Color(0xFF86F2E4);
  static const onSecondaryContainer = Color(0xFF006F66);

  static const background = Color(0xFFF7F9FB);
  static const surface = Color(0xFFFFFFFF);
  static const field = Color(0xFFF2F4F6);
  static const surfaceContainer = Color(0xFFECEEF0);

  static const ink = Color(0xFF191C1E);
  static const muted = Color(0xFF464555);
  static const subtle = Color(0xFF777587);
  static const border = Color(0xFFC7C4D8);
  static const hairline = Color(0xFFE2E8F0);

  static const danger = Color(0xFFC20038);
  static const dangerInk = Color(0xFF950029);
  static const dangerSoft = Color(0xFFFFDADA);

  static const priorityHigh = Color(0xFFC20038);
  static const priorityHighInk = Color(0xFF950029);
  static const priorityHighBg = Color(0xFFFFDADA);

  static const priorityMedium = Color(0xFFD97706);
  static const priorityMediumInk = Color(0xFFB45309);
  static const priorityMediumBg = Color(0xFFFEF3C7);

  static const priorityLow = Color(0xFF4F46E5);
  static const priorityLowInk = Color(0xFF3525CD);
  static const priorityLowBg = Color(0xFFE2DFFF);
}

abstract final class AppSpacing {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;
}

abstract final class AppTheme {
  static ThemeData get light {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          brightness: Brightness.light,
        ).copyWith(
          primary: AppColors.primary,
          onPrimary: Colors.white,
          primaryContainer: AppColors.primarySoft,
          secondary: AppColors.secondary,
          onSecondary: Colors.white,
          secondaryContainer: AppColors.secondarySoft,
          surface: AppColors.surface,
          onSurface: AppColors.ink,
          onSurfaceVariant: AppColors.muted,
          outline: AppColors.subtle,
          outlineVariant: AppColors.border,
          error: AppColors.danger,
        );

    OutlineInputBorder border([Color? color, double width = 1.4]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: color == null
              ? BorderSide.none
              : BorderSide(color: color, width: width),
        );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.background,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          color: AppColors.ink,
          fontSize: 18,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
        ),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: AppColors.field,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: border(),
        enabledBorder: border(),
        focusedBorder: border(AppColors.primary, 1.6),
        errorBorder: border(AppColors.danger, 1.4),
        focusedErrorBorder: border(AppColors.danger, 1.6),
        hintStyle: const TextStyle(color: AppColors.subtle, fontSize: 14.5),
        prefixIconColor: AppColors.muted,
        suffixIconColor: AppColors.muted,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(54),
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.1,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 48),
          foregroundColor: AppColors.ink,
          side: const BorderSide(color: AppColors.border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primary,
          textStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 14.5,
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.ink,
        contentTextStyle: const TextStyle(color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}
