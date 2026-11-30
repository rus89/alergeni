// ABOUTME: Tests Map's viewport loading and station navigation.
// ABOUTME: Controls summary responses so pin updates and retries are observable.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:udahni/core/errors/app_error.dart';
import 'package:udahni/core/helpers/level_helper.dart';
import 'package:udahni/core/services/onboarding_service.dart';
import 'package:udahni/data/models/site.dart';
import 'package:udahni/presentation/screens/map_screen.dart';
import 'package:udahni/presentation/viewmodels/home_view_model.dart';
import 'package:udahni/presentation/viewmodels/map_view_model.dart';

import '../../helpers/fake_onboarding_service.dart';
import '../../helpers/fake_pollen_repository.dart';
import '../../helpers/test_data.dart';

class _MapRepository extends FakePollenRepository {
  final requests = <int>[];
  final responses = <int, Completer<List<Site>>>{};

  @override
  Future<List<Site>> fetchSites({required int locationId}) {
    requests.add(locationId);
    return (responses[locationId] = Completer<List<Site>>()).future;
  }
}

Future<void> _openMap(
  WidgetTester tester,
  _MapRepository repository,
  HomeViewModel home,
) async {
  final onboarding = FakeOnboardingService();
  await onboarding.markScreenVisited(OnboardingService.mapKey);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<OnboardingService>.value(value: onboarding),
        ChangeNotifierProvider<HomeViewModel>.value(value: home),
        ChangeNotifierProvider<MapViewModel>(
          create: (_) =>
              MapViewModel(pollenRepository: repository)..loadLocations(),
        ),
      ],
      child: const MaterialApp(home: Scaffold(body: MapScreen())),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('station summary loading fits a narrow screen at 200% text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final home = HomeViewModel(pollenRepository: FakePollenRepository());
    addTearDown(home.dispose);
    final repository = _MapRepository()
      ..locationsResult = [makeLocations(name: 'Čačak')];
    await _openMap(tester, repository, home);

    await tester.tap(find.widgetWithText(FilledButton, 'Stanice'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Čačak'));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('Učitavanje sažetka za stanicu...'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('prioritizes the preferred station and current map viewport', (
    tester,
  ) async {
    final repository = _MapRepository();
    final home = HomeViewModel(pollenRepository: FakePollenRepository());
    addTearDown(home.dispose);
    final preferred = makeLocations(id: 2, latitude: 0, longitude: 0);
    repository.locationsResult = [
      makeLocations(id: 1, latitude: 0, longitude: 0),
      preferred,
      makeLocations(id: 3, latitude: 0, longitude: 0),
      makeLocations(id: 4),
      makeLocations(id: 5, latitude: 0, longitude: 0),
      makeLocations(id: 6, latitude: 0, longitude: 0),
      makeLocations(id: 7, latitude: 1, longitude: 100),
    ];
    home.selectLocation(preferred);

    await _openMap(tester, repository, home);

    expect(repository.requests.take(2), [2, 4]);
    final pin = find.byIcon(Icons.location_on);
    expect(tester.widget<Icon>(pin).color, Colors.grey.shade600);

    repository.responses[4]!.complete([makeSite(trend: 3)]);
    await tester.pumpAndSettle();
    expect(tester.widget<Icon>(pin).color, LevelHelper.trendToPinColor(3));

    final map = tester.widget<FlutterMap>(find.byType(FlutterMap));
    map.mapController!.move(const LatLng(1, 100), 7);
    await tester.pumpAndSettle();
    repository.responses[1]!.complete([]);
    await tester.pumpAndSettle();

    expect(repository.requests.last, 7);
    expect(repository.responses[6], isNull);
  });

  testWidgets(
    'station list opens details and a failed summary can be retried',
    (tester) async {
      final home = HomeViewModel(pollenRepository: FakePollenRepository());
      addTearDown(home.dispose);
      final repository = _MapRepository()
        ..locationsResult = [makeLocations(name: 'Čačak')];
      await _openMap(tester, repository, home);
      repository.responses[1]!.completeError(const NoInternetError());
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilledButton, 'Stanice'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'cacak');
      await tester.tap(find.text('Čačak'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(repository.requests, [1, 1]);

      repository.responses[1]!.completeError(const NoInternetError());
      await tester.pumpAndSettle();
      expect(find.text('Sažetak trenutno nije dostupan.'), findsOneWidget);
      await tester.tap(find.text('Pokušaj ponovo'));
      repository.responses[1]!.complete([makeSite()]);
      await tester.pumpAndSettle();

      expect(find.textContaining('Rizik:'), findsOneWidget);
      expect(home.selectedLocation, isNull);
    },
  );
}
