import 'package:flutter/material.dart';

import 'package:mysun_app/core/theme/app_colors.dart';
import 'package:mysun_app/core/theme/app_spacing.dart';

/// Material 3 themes for MySun. One seed (the user's accent colour, MySun
/// amber by default), two brightnesses.
abstract final class AppTheme {
  static ThemeData light([Color seed = AppColors.brandSun]) =>
      _build(Brightness.light, seed);
  static ThemeData dark([Color seed = AppColors.brandSun]) =>
      _build(Brightness.dark, seed);

  static ThemeData _build(Brightness brightness, Color seed) {
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
    );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      visualDensity: VisualDensity.standard,
    );

    final text = base.textTheme.copyWith(
      headlineLarge: base.textTheme.headlineLarge?.copyWith(
          fontWeight: FontWeight.w800, letterSpacing: -1, height: 1.15),
      headlineMedium: base.textTheme.headlineMedium?.copyWith(
          fontWeight: FontWeight.w800, letterSpacing: -0.8, height: 1.2),
      headlineSmall: base.textTheme.headlineSmall?.copyWith(
          fontWeight: FontWeight.w700, letterSpacing: -0.5, height: 1.25),
      titleLarge: base.textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w700, letterSpacing: -0.4, height: 1.3),
      titleMedium: base.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w700, letterSpacing: -0.15, height: 1.35),
      bodyLarge:
          base.textTheme.bodyLarge?.copyWith(height: 1.55, letterSpacing: 0),
      bodyMedium:
          base.textTheme.bodyMedium?.copyWith(height: 1.5, letterSpacing: 0),
      bodySmall: base.textTheme.bodySmall?.copyWith(height: 1.45),
      labelLarge: base.textTheme.labelLarge
          ?.copyWith(fontWeight: FontWeight.w700, letterSpacing: 0.1),
    );
    final button = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
      padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 20, vertical: 14)),
      shape: WidgetStatePropertyAll(RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.control))),
      textStyle: WidgetStatePropertyAll(text.labelLarge),
    );
    return base.copyWith(
      textTheme: text,
      outlinedButtonTheme: OutlinedButtonThemeData(style: button),
      textButtonTheme: TextButtonThemeData(style: button),
      elevatedButtonTheme: ElevatedButtonThemeData(style: button),
      iconButtonTheme: const IconButtonThemeData(
          style:
              ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(48, 48)))),
      bottomSheetTheme: BottomSheetThemeData(
          backgroundColor: scheme.surfaceContainerLow,
          showDragHandle: true,
          shape: const RoundedRectangleBorder(
              borderRadius:
                  BorderRadius.vertical(top: Radius.circular(AppRadii.sheet)))),
      dialogTheme: DialogThemeData(
          backgroundColor: scheme.surfaceContainerLow,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadii.sheet))),
      tabBarTheme: TabBarThemeData(
          labelStyle: text.labelLarge,
          unselectedLabelStyle: text.labelLarge,
          labelColor: scheme.primary,
          unselectedLabelColor: scheme.onSurfaceVariant,
          dividerColor: scheme.outlineVariant),
      switchTheme: SwitchThemeData(
          thumbIcon: WidgetStateProperty.resolveWith((states) => states
                  .contains(WidgetState.selected)
              ? Icon(Icons.check, size: 16, color: scheme.onPrimaryContainer)
              : null)),
      progressIndicatorTheme: ProgressIndicatorThemeData(
          color: scheme.primary,
          linearTrackColor: scheme.surfaceContainerHighest,
          circularTrackColor: scheme.surfaceContainerHighest),
      appBarTheme: AppBarTheme(
        backgroundColor: base.scaffoldBackgroundColor,
        surfaceTintColor: scheme.surface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        toolbarHeight: 64,
        titleSpacing: AppSpacing.page,
        titleTextStyle: text.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
          color: scheme.onSurface,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        color: scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.card),
          side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.5)),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        showCheckmark: false,
        side: BorderSide(color: scheme.outlineVariant),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerLow,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.control),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.control),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.control),
          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),
        errorMaxLines: 3,
        helperMaxLines: 3,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surfaceContainerLowest,
        elevation: 0,
        height: 76,
        labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
        indicatorColor: scheme.secondaryContainer,
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant.withValues(alpha: 0.6),
        space: 1,
        thickness: 1,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.primary,
        minVerticalPadding: 12,
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(50),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.control),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
