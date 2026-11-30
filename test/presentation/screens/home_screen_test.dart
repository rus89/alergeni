// ABOUTME: Verifies Home presents station summaries and measurement units accurately.
// ABOUTME: Covers daily fallback labels and delayed nearest-station feedback.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:udahni/core/services/onboarding_service.dart';
import 'package:udahni/core/errors/app_error.dart';
import 'package:udahni/data/models/paginated_response.dart';
import 'package:udahni/data/models/pollens.dart';
import 'package:udahni/presentation/widgets/today_snapshot_card.dart';
import 'package:udahni/presentation/widgets/top_allergens_card.dart';
import 'package:udahni/data/models/locations.dart';
import 'package:udahni/data/models/site.dart';
import 'package:udahni/presentation/screens/home_screen.dart';
import 'package:udahni/presentation/screens/profile_settings_screen.dart';
import 'package:udahni/presentation/viewmodels/home_view_model.dart';
import 'package:udahni/presentation/viewmodels/personal_allergen_view_model.dart';
import 'package:udahni/presentation/widgets/location_selector_card.dart';
import 'package:udahni/presentation/widgets/weekly_summary_card.dart';

import '../../helpers/fake_onboarding_service.dart';
import '../../helpers/fake_pollen_repository.dart';
import '../../helpers/test_data.dart';

class _HomeViewModelWithLocationResult extends HomeViewModel {
  _HomeViewModelWithLocationResult({required super.pollenRepository});

  final locationResult = Completer<Locations>();

  @override
  Future<Locations> selectNearestLocationFromDevice() => locationResult.future;
}

class _HomeRepository extends FakePollenRepository {
  Future<List<Site>>? secondStationSites;
  Object? measurementError;
  Future<List<Locations>>? pendingLocations;

  @override
  Future<List<Locations>> fetchLocations() =>
      pendingLocations ?? super.fetchLocations();

  @override
  Future<PaginatedResponse<Pollens>> fetchPollensByLocationAndDate(
    int locationId,
    String date, {
    int page = 1,
  }) async {
    if (measurementError != null) throw measurementError!;
    return super.fetchPollensByLocationAndDate(locationId, date, page: page);
  }

  @override
  Future<List<Site>> fetchSites({required int locationId}) {
    if (locationId == 2 && secondStationSites != null) {
      return secondStationSites!;
    }
    return super.fetchSites(locationId: locationId);
  }
}

_HomeRepository _repository({bool hasWeeklySummary = true}) {
  return _HomeRepository()
    ..locationsResult = [
      makeLocations(),
      makeLocations(id: 2, name: 'Novi Sad'),
    ]
    ..allergensResult = [makeAllergen()]
    ..allergenTypesResult = [makeAllergenTypes()]
    ..pollensByLocationAndDateResult = makePaginatedResponse(
      results: [
        makePollens(
          date: DateTime.now().subtract(const Duration(days: 30)),
          concentrationIds: [1],
        ),
      ],
    )
    ..concentrationsByIdsResult = [makeConcentrations(value: 30)]
    ..sitesResult = hasWeeklySummary ? [makeSite()] : [];
}

Future<void> _showHome(WidgetTester tester, HomeViewModel viewModel) async {
  final onboarding = FakeOnboardingService();
  await onboarding.markScreenVisited(OnboardingService.homeKey);
  viewModel.hasShownOffSeasonMessage = true;
  await viewModel.loadInitialData();
  final personalViewModel = PersonalAllergenViewModel();
  await personalViewModel.loadSelections();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<HomeViewModel>.value(value: viewModel),
        ChangeNotifierProvider<PersonalAllergenViewModel>.value(
          value: personalViewModel,
        ),
        Provider<OnboardingService>.value(value: onboarding),
      ],
      child: const MaterialApp(home: Scaffold(body: HomeScreen())),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _personalAllergensCard() =>
    find.ancestor(of: find.text('Moji alergeni'), matching: find.byType(Card));

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets(
    'shows all saved allergens above the top five with dated readings',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'personal_allergen_ids': '[3,4,5,6,7,8,999]',
      });
      final repository = _repository()
        ..allergensResult = [
          for (var id = 1; id <= 8; id++)
            makeAllergen(id: id, localizedName: 'Polen $id'),
        ]
        ..concentrationsByIdsResult = [
          for (var id = 1; id <= 5; id++)
            makeConcentrations(id: id, allergenId: id, value: 70 - id * 10),
          makeConcentrations(id: 6, allergenId: 6, value: 5),
          makeConcentrations(id: 7, allergenId: 7, value: 0),
        ]
        ..pollensByLocationAndDateResult = makePaginatedResponse(
          results: [
            makePollens(
              date: DateTime(2026, 10, 1),
              concentrationIds: [1, 2, 3, 4, 5, 6, 7],
            ),
          ],
        );
      final viewModel = HomeViewModel(pollenRepository: repository);
      await _showHome(tester, viewModel);

      expect(find.text('Moji alergeni'), findsOneWidget);
      final personal = _personalAllergensCard();
      expect(personal, findsOneWidget);
      for (var id = 3; id <= 8; id++) {
        expect(
          find.descendant(of: personal, matching: find.text('Polen $id')),
          findsOneWidget,
        );
      }
      expect(
        find.descendant(of: personal, matching: find.text('Alergen #999')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: personal, matching: find.text('5 zrna/m³')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: personal, matching: find.text('0 zrna/m³')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: personal, matching: find.text('Nema podataka')),
        findsNWidgets(2),
      );
      for (final card in [personal, find.byType(TodaySnapshotCard)]) {
        expect(
          find.descendant(
            of: card,
            matching: find.text('Podaci od 01.10.2026.'),
          ),
          findsOneWidget,
        );
      }
      expect(
        tester.getTopLeft(personal).dy,
        lessThan(tester.getTopLeft(find.byType(TopAllergensCard)).dy),
      );
      expect(
        find.descendant(
          of: find.byType(TopAllergensCard),
          matching: find.textContaining('Polen 6'),
        ),
        findsNothing,
      );
    },
  );

  testWidgets(
    'opens settings from the empty personal list and shows a selection',
    (tester) async {
      await _showHome(tester, HomeViewModel(pollenRepository: _repository()));

      expect(find.text('Moji alergeni'), findsOneWidget);
      final personal = _personalAllergensCard();
      expect(
        find.descendant(
          of: personal,
          matching: find.text('Niste izabrali alergene.'),
        ),
        findsOneWidget,
      );
      final choose = find.descendant(
        of: personal,
        matching: find.widgetWithText(TextButton, 'Izaberi alergene'),
      );
      await tester.ensureVisible(choose);
      await tester.tap(choose);
      await tester.pumpAndSettle();

      expect(find.byType(ProfileSettingsScreen), findsOneWidget);
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();

      expect(find.byType(ProfileSettingsScreen), findsNothing);
      expect(
        find.descendant(
          of: _personalAllergensCard(),
          matching: find.text('Breza'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _personalAllergensCard(),
          matching: find.text('30 zrna/m³'),
        ),
        findsOneWidget,
      );
      expect(find.text('Niste izabrali alergene.'), findsNothing);
      final preferences = await SharedPreferences.getInstance();
      expect(preferences.getString('personal_allergen_ids'), '[1]');
    },
  );

  testWidgets('keeps station and saved reading visible after refresh failure', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'personal_allergen_ids': '[1]'});
    final repository = _repository();
    final viewModel = HomeViewModel(pollenRepository: repository);
    await _showHome(tester, viewModel);
    final date = viewModel.selectedDate;

    repository.measurementError = const NoInternetError();
    await viewModel.fetchPollenData();
    await tester.pumpAndSettle();

    expect(find.byType(LocationSelectorCard), findsOneWidget);
    expect(find.byType(TodaySnapshotCard), findsOneWidget);
    expect(find.byType(TopAllergensCard), findsOneWidget);
    expect(_personalAllergensCard(), findsOneWidget);
    for (final card in [
      _personalAllergensCard(),
      find.byType(TodaySnapshotCard),
    ]) {
      expect(
        find.descendant(of: card, matching: find.text('Podaci od $date')),
        findsOneWidget,
      );
    }
    expect(
      find.descendant(
        of: _personalAllergensCard(),
        matching: find.text('30 zrna/m³'),
      ),
      findsOneWidget,
    );
    expect(find.text('Sačuvano merenje'), findsOneWidget);
    expect(find.text('Pokušaj ponovo'), findsOneWidget);

    repository.measurementError = null;
    await tester.tap(find.text('Pokušaj ponovo'));
    await tester.pumpAndSettle();
    expect(find.text('Pokušaj ponovo'), findsNothing);
  });

  testWidgets('distinguishes measured zero from missing pollen types', (
    tester,
  ) async {
    final repository = _repository()
      ..concentrationsByIdsResult = [makeConcentrations(value: 0)];
    await _showHome(tester, HomeViewModel(pollenRepository: repository));

    expect(find.text('0 zrna/m³'), findsOneWidget);
    expect(find.text('Nema merenja'), findsNWidgets(2));
  });

  testWidgets('keeps saved allergens visible during a metadata refresh', (
    tester,
  ) async {
    final repository = _repository();
    final viewModel = HomeViewModel(pollenRepository: repository);
    await _showHome(tester, viewModel);
    final pendingLocations = Completer<List<Locations>>();
    repository.pendingLocations = pendingLocations.future;
    final refresh = viewModel.loadInitialData();
    await tester.pump();

    expect(find.byType(LocationSelectorCard), findsOneWidget);
    expect(find.byType(TodaySnapshotCard), findsOneWidget);
    expect(find.byType(TopAllergensCard), findsOneWidget);

    pendingLocations.complete(repository.locationsResult);
    await refresh;
    await tester.pumpAndSettle();
  });

  testWidgets('shows missing station readings alongside a weekly summary', (
    tester,
  ) async {
    final repository = _repository()
      ..pollensByLocationAndDateResult = makePaginatedResponse<Pollens>();
    await _showHome(tester, HomeViewModel(pollenRepository: repository));

    expect(find.byType(WeeklySummaryCard), findsOneWidget);
    expect(find.text('Nema merenja za izabranu stanicu.'), findsOneWidget);
    expect(find.byType(TodaySnapshotCard), findsNothing);
  });

  testWidgets('labels measured concentrations in grains per cubic metre', (
    tester,
  ) async {
    await _showHome(tester, HomeViewModel(pollenRepository: _repository()));

    expect(find.text('Koncentracija (zrna/m³)'), findsOneWidget);
    expect(find.text('Koncentracija (µg/m³)'), findsNothing);
  });

  testWidgets('weekly summary shows station and risk without a percentage', (
    tester,
  ) async {
    await _showHome(tester, HomeViewModel(pollenRepository: _repository()));

    final summary = find.byType(WeeklySummaryCard);
    expect(
      find.descendant(of: summary, matching: find.text('Beograd')),
      findsOneWidget,
    );
    expect(find.text('Nedelja 14'), findsOneWidget);
    expect(find.textContaining('Ukupna kategorija rizika'), findsOneWidget);
    expect(find.textContaining('% povišenih nivoa'), findsNothing);
    expect(
      find.text('Udeo dana sa povišenim koncentracijama u ovoj nedelji.'),
      findsNothing,
    );
    expect(
      find.descendant(
        of: summary,
        matching: find.byType(LinearProgressIndicator),
      ),
      findsNothing,
    );
    expect(
      find.descendant(of: summary, matching: find.text('Istorijski podaci')),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.byType(TodaySnapshotCard),
        matching: find.text('Istorijski podaci'),
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'daily fallback identifies the measurement and its historical date',
    (tester) async {
      final viewModel = HomeViewModel(
        pollenRepository: _repository(hasWeeklySummary: false),
      );
      await _showHome(tester, viewModel);

      expect(find.text('Poslednje merenje'), findsOneWidget);
      expect(find.text('Nedeljni pregled'), findsNothing);
      expect(find.text(viewModel.selectedDate!), findsOneWidget);
      expect(find.text('Istorijski podaci'), findsOneWidget);
    },
  );

  testWidgets('omits delayed nearest-station feedback after manual selection', (
    tester,
  ) async {
    final viewModel = _HomeViewModelWithLocationResult(
      pollenRepository: _repository(),
    );
    await _showHome(tester, viewModel);

    await tester.tap(find.byTooltip('Koristi moju lokaciju'));
    final selector = tester.widget<LocationSelectorCard>(
      find.byType(LocationSelectorCard),
    );
    selector.onLocationChanged!(viewModel.locations!.last);
    await tester.pumpAndSettle();
    viewModel.locationResult.complete(viewModel.locations!.first);
    await tester.pumpAndSettle();

    expect(viewModel.selectedLocation!.name, 'Novi Sad');
    expect(find.text('Izabrana je najbliža lokacija: Beograd'), findsNothing);
  });

  testWidgets('keeps the selected station visible while its data loads', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'personal_allergen_ids': '[1]'});
    final pendingSites = Completer<List<Site>>();
    final repository = _repository()..secondStationSites = pendingSites.future;
    final viewModel = HomeViewModel(pollenRepository: repository);
    await _showHome(tester, viewModel);

    viewModel.selectLocation(viewModel.locations!.last);
    await tester.pump();

    expect(find.text('Novi Sad'), findsOneWidget);
    expect(find.text('Beograd'), findsNothing);
    expect(find.byType(WeeklySummaryCard), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Moji alergeni'), findsOneWidget);
    final personal = _personalAllergensCard();
    expect(
      find.descendant(
        of: personal,
        matching: find.text('Učitavanje podataka...'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: personal, matching: find.text('Nema podataka')),
      findsNothing,
    );
    expect(
      find.descendant(of: personal, matching: find.textContaining('Podaci od')),
      findsNothing,
    );
    expect(
      find.descendant(of: personal, matching: find.text('30 zrna/m³')),
      findsNothing,
    );

    pendingSites.complete([]);
    await tester.pumpAndSettle();

    expect(
      find.descendant(of: personal, matching: find.text('Nema podataka')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: personal, matching: find.textContaining('Podaci od')),
      findsNothing,
    );
  });
}
