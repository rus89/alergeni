// ABOUTME: Verifies the reachable offline About disclosure against pinned requirements.
// ABOUTME: Guards the exact government disclaimer and official SEPA source action.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:udahni/core/errors/app_error.dart';
import 'package:udahni/core/services/external_actions.dart';
import 'package:udahni/core/services/onboarding_service.dart';
import 'package:udahni/main.dart';
import 'package:udahni/presentation/viewmodels/home_view_model.dart';

import 'helpers/fake_external_actions.dart';
import 'helpers/fake_pollen_repository.dart';

void main() {
  testWidgets('offline app reaches the exact disclaimer and official source', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    rootBundle.evict('assets/government_sources.json');
    PackageInfo.setMockInitialValues(
      appName: 'Udahni',
      packageName: 'com.serbiaOpenData.udahni',
      version: '1.1.2',
      buildNumber: '7',
      buildSignature: '',
    );
    final service = OnboardingService();
    await service.markScreenVisited(OnboardingService.homeKey);
    final viewModel = HomeViewModel(
      pollenRepository: FakePollenRepository()
        ..allergensError = const NoInternetError(),
    )..hasShownOffSeasonMessage = true;
    await viewModel.fetchAllergens();
    addTearDown(viewModel.dispose);
    final actions = FakeExternalActions();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<HomeViewModel>.value(value: viewModel),
          Provider<OnboardingService>.value(value: service),
          Provider<ExternalActions>.value(value: actions),
        ],
        child: const AllergenApp(showOnboarding: false),
      ),
    );
    await tester.pump();
    await tester.tap(
      find.widgetWithText(NavigationDestination, 'O aplikaciji'),
    );
    // Let bundled asset I/O finish, then check a bounded number of frames.
    for (var attempt = 0; attempt < 20; attempt++) {
      await tester.runAsync(() => Future<void>(() {}));
      await tester.pump();
      if (find
          .text('Ova aplikacija ne predstavlja nijedan državni organ.')
          .evaluate()
          .isNotEmpty) {
        break;
      }
    }
    await tester.pumpAndSettle();
    final disclaimer = find.text(
      'Ova aplikacija ne predstavlja nijedan državni organ.',
    );
    expect(
      disclaimer.hitTestable(),
      findsOneWidget,
      reason:
          'Show the exact disclaimer in the initial About viewport, directly under the publisher.',
    );
    final source = find.text('SEPA podaci o polenu');
    await tester.ensureVisible(source);
    expect(source.hitTestable(), findsOneWidget);
    await tester.tap(source);
    await tester.pumpAndSettle();
    expect(actions.openedLinks, [
      Uri.parse('https://data.gov.rs/sr/datasets/polen-api/'),
    ]);
  });
}
