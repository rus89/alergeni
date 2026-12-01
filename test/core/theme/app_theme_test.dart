// ABOUTME: Checks shared Material typography, surfaces, and navigation roles.
// ABOUTME: Keeps the green app accent separate from neutral content surfaces.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:udahni/core/theme/app_theme.dart';

void main() {
  test('uses shared toolbar and text roles', () {
    final theme = AppTheme.lightTheme;
    expect(theme.appBarTheme.backgroundColor, theme.colorScheme.surface);
    expect(theme.appBarTheme.foregroundColor, theme.colorScheme.onSurface);
    expect(theme.appBarTheme.centerTitle, isFalse);
    expect(theme.appBarTheme.titleTextStyle?.fontSize, 22);
    expect(theme.appBarTheme.titleTextStyle?.fontWeight, FontWeight.w500);
    expect(theme.textTheme.titleMedium?.fontSize, 16);
    expect(theme.textTheme.titleMedium?.fontWeight, FontWeight.w600);
    expect(theme.textTheme.bodyLarge?.fontSize, 16);
    expect(theme.textTheme.bodyMedium?.fontSize, 14);
    expect(theme.textTheme.labelSmall?.fontSize, 12);
  });

  test('uses tonal navigation with readable selection roles', () {
    final theme = AppTheme.lightTheme;
    final navigation = theme.navigationBarTheme;
    final selected = {WidgetState.selected};
    expect(navigation.backgroundColor, theme.colorScheme.surface);
    expect(navigation.indicatorColor, theme.colorScheme.primaryContainer);
    expect(navigation.labelTextStyle?.resolve(selected)?.fontSize, 12);
    expect(
      navigation.labelTextStyle?.resolve(selected)?.fontWeight,
      FontWeight.w600,
    );
    expect(
      navigation.labelTextStyle?.resolve(selected)?.color,
      theme.colorScheme.primary,
    );
    expect(navigation.labelTextStyle?.resolve({})?.fontWeight, FontWeight.w500);
    expect(
      navigation.labelTextStyle?.resolve({})?.color,
      theme.colorScheme.onSurfaceVariant,
    );
  });
}
