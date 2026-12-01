// ABOUTME: Checks readable pollen labels while preserving semantic status colors.
// ABOUTME: Covers contrast on status gradients and larger text in allergen rows.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:udahni/core/theme/app_theme.dart';
import 'package:udahni/presentation/widgets/top_allergens_card.dart';
import 'package:udahni/presentation/widgets/weekly_summary_card.dart';

double _contrast(Color a, Color b) {
  final first = a.computeLuminance() + 0.05;
  final second = b.computeLuminance() + 0.05;
  return first > second ? first / second : second / first;
}

void main() {
  testWidgets('status copy has normal-text contrast across each gradient', (
    tester,
  ) async {
    final theme = AppTheme.lightTheme;
    for (final color in [
      Colors.lightGreen,
      Colors.green,
      Colors.orange,
      Colors.redAccent,
      Colors.red,
      Colors.grey,
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: WeeklySummaryCard(
              locationName: 'Beograd',
              overallStatus: 'Visok',
              statusColor: color,
              weekOrDateLabel: 'Nedelja 20',
              isShowingHistoricalData: true,
              isWeeklySummary: true,
            ),
          ),
        ),
      );
      final card = find.byType(WeeklySummaryCard);
      final container = tester.widget<Container>(
        find.descendant(
          of: card,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Container &&
                widget.decoration is BoxDecoration &&
                (widget.decoration! as BoxDecoration).gradient != null,
          ),
        ),
      );
      final gradient =
          (container.decoration! as BoxDecoration).gradient! as LinearGradient;
      for (final label in [
        'Nedeljni pregled',
        'Beograd',
        'Nedelja 20',
        'Istorijski podaci',
        'Ukupna kategorija rizika: Visok',
      ]) {
        final text = tester.widget<Text>(find.text(label));
        for (final stop in gradient.colors) {
          final background = Color.alphaBlend(
            stop,
            theme.scaffoldBackgroundColor,
          );
          expect(
            _contrast(text.style!.color!, background),
            greaterThanOrEqualTo(4.5),
            reason: '$label on $color',
          );
        }
      }
    }
  });

  testWidgets(
    'top allergen labels remain readable on narrow enlarged layouts',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(1.5)),
            child: child!,
          ),
          home: const Scaffold(
            body: Padding(
              padding: EdgeInsets.all(16),
              child: TopAllergensCard(
                maxValue: 50,
                items: [
                  TopAllergenItem(
                    index: 1,
                    name: 'Ambrozija',
                    allergenicityLabel: 'Srednji',
                    color: Colors.orange,
                    value: 50,
                    severityLabel: 'Srednja',
                    isPersonal: true,
                    trendIcon: Icons.arrow_upward,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      for (final label in ['1. Ambrozija', 'Srednji', '50', 'Srednja']) {
        expect(
          tester.widget<Text>(find.text(label)).style!.fontSize,
          greaterThanOrEqualTo(12),
          reason: label,
        );
      }
    },
  );
}
