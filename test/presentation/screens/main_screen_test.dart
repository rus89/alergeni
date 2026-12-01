// ABOUTME: Verifies the shared overview label and navigation destinations.
// ABOUTME: Keeps About reachable from the navigation bar while data is unavailable.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:udahni/core/services/onboarding_service.dart';
import 'package:udahni/presentation/screens/main_screen.dart';
import 'package:udahni/presentation/viewmodels/home_view_model.dart';

import '../../helpers/fake_onboarding_service.dart';
import '../../helpers/fake_pollen_repository.dart';

void main() {
  testWidgets('labels overview consistently and opens About without data', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final onboarding = FakeOnboardingService();
    await onboarding.markScreenVisited(OnboardingService.homeKey);
    final home = HomeViewModel(pollenRepository: FakePollenRepository())
      ..hasShownOffSeasonMessage = true;
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<HomeViewModel>.value(value: home),
          Provider<OnboardingService>.value(value: onboarding),
        ],
        child: const MaterialApp(home: MainScreen()),
      ),
    );
    await tester.pump();

    final destination = tester.widget<NavigationDestination>(
      find.byType(NavigationDestination).first,
    );
    expect(destination.label, 'Pregled');
    expect(destination.tooltip, 'Pregled');
    expect(
      find.descendant(of: find.byType(AppBar), matching: find.text('Pregled')),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel(RegExp('Pregled')), findsWidgets);

    await tester.tap(find.byTooltip('Informacije o aplikaciji'));
    await tester.pump();
    expect(find.text('Serbia Open Data'), findsOneWidget);
    expect(find.text('Sve aplikacije'), findsOneWidget);
    await tester.tap(find.byTooltip('Pregled'));
    await tester.pump();
    expect(
      find.descendant(of: find.byType(AppBar), matching: find.text('Pregled')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });
}
