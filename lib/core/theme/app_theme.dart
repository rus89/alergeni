// ABOUTME: Defines the green brand palette and shared Material component roles.
// ABOUTME: Keeps semantic pollen colors distinct from content and navigation surfaces.

import 'package:flutter/material.dart';

//--------------------------------------------------------------------------
class AppTheme {
  // Private constructor - this class only has static members
  AppTheme._();

  // Brand colors
  static const Color primaryGreen = Color(0xFF4CAF50); // Main green
  static const Color primaryGreenDark = Color(0xFF388E3C); // Darker green
  static const Color primaryGreenLight = Color(
    0xFFC8E6C9,
  ); // Light green background

  // Severity colors (for allergen levels)
  static const Color severityLow = Color(0xFF4CAF50); // Green - mild
  static const Color severityMedium = Color(0xFFFF9800); // Orange - moderate
  static const Color severityHigh = Color(0xFFF44336); // Red - high

  // Neutral colors
  static const Color textPrimary = Color(0xFF212121); // Almost black
  static const Color textSecondary = Color(0xFF757575); // Gray
  static const Color background = Color(0xFFFAFAFA); // Off-white
  static const Color surface = Color(0xFFFFFFFF); // White

  //--------------------------------------------------------------------------
  static ThemeData get lightTheme {
    final colors = ColorScheme.fromSeed(
      seedColor: primaryGreen,
      brightness: Brightness.light,
    );
    final base = ThemeData(useMaterial3: true, colorScheme: colors);
    final text = base.textTheme.copyWith(
      bodyLarge: base.textTheme.bodyLarge?.copyWith(fontSize: 16),
      bodyMedium: base.textTheme.bodyMedium?.copyWith(fontSize: 14),
      bodySmall: base.textTheme.bodySmall?.copyWith(fontSize: 12),
      titleMedium: base.textTheme.titleMedium?.copyWith(
        fontSize: 16,
        fontWeight: FontWeight.w600,
      ),
      labelSmall: base.textTheme.labelSmall?.copyWith(fontSize: 12),
    );
    return base.copyWith(
      textTheme: text,
      scaffoldBackgroundColor: background,
      appBarTheme: AppBarTheme(
        backgroundColor: colors.surface,
        foregroundColor: colors.onSurface,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: text.titleLarge?.copyWith(
          color: colors.onSurface,
          fontSize: 22,
          fontWeight: FontWeight.w500,
        ),
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: colors.primaryContainer,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return text.labelMedium?.copyWith(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? colors.primary : colors.onSurfaceVariant,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          return IconThemeData(
            color: states.contains(WidgetState.selected)
                ? colors.onPrimaryContainer
                : colors.onSurfaceVariant,
          );
        }),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 1,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        inputDecorationTheme: InputDecorationTheme(
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
    );
  }
}
