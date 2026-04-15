import 'dart:ui' show lerpDouble;
import 'package:flutter/material.dart';

// Theme tokens as ThemeExtension for spacing and radii
class AppTokens extends ThemeExtension<AppTokens> {
  const AppTokens({
    required this.space,
    required this.radius,
  });

  final _Space space;
  final _Radius radius;

  @override
  AppTokens copyWith({_Space? space, _Radius? radius}) =>
      AppTokens(space: space ?? this.space, radius: radius ?? this.radius);

  @override
  AppTokens lerp(ThemeExtension<AppTokens>? other, double t) {
    if (other is! AppTokens) return this;
    return AppTokens(
      space: _Space.lerp(space, other.space, t),
      radius: _Radius.lerp(radius, other.radius, t),
    );
  }
}

class _Space {
  const _Space(
      {required this.xs,
      required this.sm,
      required this.md,
      required this.lg,
      required this.xl});
  final double xs; // 4
  final double sm; // 8
  final double md; // 12
  final double lg; // 16
  final double xl; // 24

  static _Space lerp(_Space a, _Space b, double t) => _Space(
        xs: lerpDouble(a.xs, b.xs, t)!,
        sm: lerpDouble(a.sm, b.sm, t)!,
        md: lerpDouble(a.md, b.md, t)!,
        lg: lerpDouble(a.lg, b.lg, t)!,
        xl: lerpDouble(a.xl, b.xl, t)!,
      );
}

class _Radius {
  const _Radius({required this.card, required this.sheet, required this.input});
  final double card; // 12
  final double sheet; // 20
  final double input; // 8

  static _Radius lerp(_Radius a, _Radius b, double t) => _Radius(
        card: lerpDouble(a.card, b.card, t)!,
        sheet: lerpDouble(a.sheet, b.sheet, t)!,
        input: lerpDouble(a.input, b.input, t)!,
      );
}

ThemeData buildTheme() {
  // Brand colors
  const primary = Color(0xFF00B8A9);
  const primaryContainer = Color(0xFF35D0C7);
  const secondary = Color(0xFF7C4DFF);

  final lightScheme = ColorScheme.fromSeed(
    seedColor: primary,
    brightness: Brightness.light,
    primary: primary,
    primaryContainer: primaryContainer,
    secondary: secondary,
    surface: Colors.white,
    onSurface: Colors.black87,
    onPrimary: Colors.white,
    onSecondary: Colors.white,
  );
  // Dark scheme can be derived similarly if/when themeMode is used.

  TextTheme textTheme = ThemeData.light().textTheme.apply(
        bodyColor: Colors.black87,
        displayColor: Colors.black87,
      );
  textTheme = textTheme.copyWith(
    headlineSmall: textTheme.headlineSmall
        ?.copyWith(letterSpacing: -0.2, color: Colors.black87),
    titleLarge: textTheme.titleLarge
        ?.copyWith(letterSpacing: -0.1, color: Colors.black87),
    bodyLarge: textTheme.bodyLarge?.copyWith(color: Colors.black87),
    bodyMedium: textTheme.bodyMedium?.copyWith(color: Colors.black87),
    bodySmall: textTheme.bodySmall?.copyWith(color: Colors.black87),
  );

  ThemeData baseLight = ThemeData(
    useMaterial3: true,
    colorScheme: lightScheme,
    textTheme: textTheme,
    scaffoldBackgroundColor: const Color(0xFFF3F4F6),
  );
  // Dark theme can be provided via themeMode if desired.

  final tokens = const AppTokens(
    space: _Space(xs: 4, sm: 8, md: 12, lg: 16, xl: 24),
    radius: _Radius(card: 12, sheet: 20, input: 8),
  );

  ThemeData polish(ThemeData base) {
    final cs = base.colorScheme;
    return base.copyWith(
      appBarTheme: AppBarTheme(
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        iconTheme: const IconThemeData(color: Colors.black87),
        titleTextStyle: const TextStyle(
          color: Colors.black87,
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        labelStyle: const TextStyle(color: Colors.black87),
        hintStyle: TextStyle(color: Colors.black54),
        prefixIconColor: Colors.black54,
        suffixIconColor: Colors.black54,
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 1,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: cs.outlineVariant),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        labelStyle: const TextStyle(fontSize: 12, color: Colors.black87),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        backgroundColor: Colors.grey[200],
        selectedColor: primary.withOpacity(0.2),
        side: BorderSide(color: Colors.grey[400]!),
      ),
      iconTheme: const IconThemeData(color: Colors.black87),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: Colors.black87,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          foregroundColor: Colors.white,
          backgroundColor: primary,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          foregroundColor: Colors.white,
          backgroundColor: primary,
        ),
      ),
      listTileTheme: const ListTileThemeData(
        textColor: Colors.black87,
        iconColor: Colors.black87,
      ),
      extensions: <ThemeExtension<dynamic>>[tokens],
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.linux: FadeUpwardsPageTransitionsBuilder(),
        TargetPlatform.windows: FadeUpwardsPageTransitionsBuilder(),
      }),
    );
  }

  // Return light theme (MaterialApp can apply dark via themeMode if desired)
  return polish(baseLight);
}
