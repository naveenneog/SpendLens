import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../domain/models/transaction.dart';

abstract final class AppTheme {
  static const _primary = Color(0xFFB31413);
  static const _accent = Color(0xFF008FAF);
  static const _success = Color(0xFF0D844C);
  static const _error = Color(0xFFBE241F);

  static ThemeData get light {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: _primary,
          brightness: Brightness.light,
          dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
        ).copyWith(
          primary: _primary,
          onPrimary: Colors.white,
          secondary: _accent,
          onSecondary: Colors.white,
          surface: const Color(0xFFFFFFFF),
          onSurface: const Color(0xFF211817),
          surfaceContainer: const Color(0xFFF1EBEA),
          surfaceContainerLow: const Color(0xFFF9F6F6),
          outline: const Color(0xFF80716F),
          outlineVariant: const Color(0xFFD8CECC),
          error: _error,
        );
    return _base(scheme);
  }

  static ThemeData get dark {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: const Color(0xFFEF7466),
          brightness: Brightness.dark,
          dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
        ).copyWith(
          primary: const Color(0xFFEF7466),
          onPrimary: const Color(0xFF310303),
          secondary: const Color(0xFF5FC0DD),
          onSecondary: const Color(0xFF001F27),
          surface: const Color(0xFF020202),
          onSurface: const Color(0xFFEFEAE9),
          surfaceContainer: const Color(0xFF171212),
          surfaceContainerLow: const Color(0xFF0D0909),
          outline: const Color(0xFF8A7E7C),
          outlineVariant: const Color(0xFF3E3534),
          error: const Color(0xFFEF7466),
        );
    return _base(scheme);
  }

  static ThemeData _base(ColorScheme scheme) {
    final textTheme = Typography.material2021().black.apply(
      bodyColor: scheme.onSurface,
      displayColor: scheme.onSurface,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      textTheme: textTheme.copyWith(
        headlineMedium: textTheme.headlineMedium?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
        titleLarge: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        titleMedium: textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w600,
        ),
        labelLarge: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surfaceContainerLow,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerLow,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 72,
        backgroundColor: scheme.surfaceContainerLow,
        indicatorColor: scheme.primary.withValues(alpha: 0.12),
        labelTextStyle: WidgetStatePropertyAll(
          textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        indicatorColor: scheme.primary.withValues(alpha: 0.12),
        selectedIconTheme: IconThemeData(color: scheme.primary),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: scheme.brightness == Brightness.dark
              ? _primary
              : scheme.primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: scheme.surfaceContainer,
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
    );
  }

  static Color categoryColor(SpendCategory category, Brightness brightness) {
    const light = <SpendCategory, Color>{
      SpendCategory.transfers: Color(0xFF0072B2),
      SpendCategory.loansAndEmi: Color(0xFF9A4E00),
      SpendCategory.rentAndHousing: Color(0xFF6F4E7C),
      SpendCategory.cashWithdrawal: Color(0xFF6B5B95),
      SpendCategory.homeAndHardware: Color(0xFF8A5A00),
      SpendCategory.foodAndDining: Color(0xFFD55E00),
      SpendCategory.groceries: Color(0xFF009E73),
      SpendCategory.creditCardPayment: Color(0xFF8C3E74),
      SpendCategory.utilities: Color(0xFF277DA1),
      SpendCategory.medical: Color(0xFFB53B56),
      SpendCategory.fuel: Color(0xFFE06C00),
      SpendCategory.transport: Color(0xFF4477AA),
      SpendCategory.shopping: Color(0xFFAA3377),
      SpendCategory.entertainment: Color(0xFF7A5195),
      SpendCategory.education: Color(0xFF3366AA),
      SpendCategory.insurance: Color(0xFF228833),
      SpendCategory.governmentAndFees: Color(0xFF666666),
      SpendCategory.income: _success,
      SpendCategory.interest: Color(0xFF187C65),
      SpendCategory.refund: Color(0xFF3B7E57),
      SpendCategory.other: Color(0xFF777777),
    };
    final color = light[category]!;
    if (brightness == Brightness.light) return color;
    return Color.lerp(color, Colors.white, 0.28)!;
  }

  static Color successFor(Brightness brightness) =>
      brightness == Brightness.dark
      ? const Color(0xFF73DDA4)
      : const Color(0xFF0A6E3E);

  static Color warningFor(Brightness brightness) =>
      brightness == Brightness.dark
      ? const Color(0xFFFFD27A)
      : const Color(0xFF744800);
}

const tabularFigures = [FontFeature.tabularFigures()];
