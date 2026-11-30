// ABOUTME: Tests for MapViewModel state management, summary building, and cache behavior.
// ABOUTME: Covers loadLocations, getLocationSummary, trend logic, and pin color.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:udahni/data/models/site.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:udahni/core/errors/app_error.dart';
import 'package:udahni/presentation/viewmodels/map_view_model.dart';

import '../../helpers/fake_pollen_repository.dart';
import '../../helpers/test_data.dart';

void main() {
  late FakePollenRepository fakeRepo;
  late MapViewModel vm;

  setUp(() {
    fakeRepo = FakePollenRepository();
    vm = MapViewModel(pollenRepository: fakeRepo);
  });

  // ------------------------------------------------------------------
  // loadLocations
  // ------------------------------------------------------------------

  group('loadLocations', () {
    test('sets locations on success', () async {
      fakeRepo.locationsResult = [makeLocations(id: 1), makeLocations(id: 2)];
      fakeRepo.sitesResult = [];

      await vm.loadLocations();

      expect(vm.locations?.length, 2);
    });

    test('clears loading flag after success', () async {
      fakeRepo.locationsResult = [makeLocations(id: 1)];
      fakeRepo.sitesResult = [];
      await vm.loadLocations();
      await Future.delayed(Duration.zero);

      expect(vm.isLoading, isFalse);
    });

    test('sets error on failure', () async {
      fakeRepo.locationsError = const NoInternetError();
      await vm.loadLocations();

      expect(vm.error, isA<NoInternetError>());
      expect(vm.isLoading, isFalse);
    });

    test('wraps non-AppError exceptions as UnexpectedError', () async {
      fakeRepo.locationsError = Exception('unknown');
      await vm.loadLocations();
      expect(vm.error, isA<UnexpectedError>());
    });
  });

  // ------------------------------------------------------------------
  // getLocationSummary — building from sites
  // ------------------------------------------------------------------

  group('getLocationSummary', () {
    test('empty sites returns no-data summary', () async {
      fakeRepo.sitesResult = [];
      final summary = await vm.getLocationSummary(locationId: 1);

      expect(summary.hasData, isFalse);
      expect(summary.riskLabel, 'Nema podataka');
    });

    test('computes max level across all sites', () async {
      fakeRepo.sitesResult = [
        makeSite(level: 2),
        makeSite(level: 4),
        makeSite(level: 1),
      ];
      final summary = await vm.getLocationSummary(locationId: 1);

      // levelToLabel(4) == 'Visoka'
      expect(summary.riskLabel, 'Visoka');
    });

    test('has correct hasData flag when sites are present', () async {
      fakeRepo.sitesResult = [makeSite(level: 3)];
      final summary = await vm.getLocationSummary(locationId: 1);

      expect(summary.hasData, isTrue);
    });

    test('includes week from first site', () async {
      fakeRepo.sitesResult = [makeSite(week: 17)];
      final summary = await vm.getLocationSummary(locationId: 1);

      expect(summary.week, 17);
    });
  });

  // ------------------------------------------------------------------
  // _mostCommonTrend (tested via getLocationSummary)
  // ------------------------------------------------------------------

  group('_mostCommonTrend', () {
    test('returns the single trend when only one value present', () async {
      fakeRepo.sitesResult = [makeSite(trend: 2), makeSite(trend: 2)];
      final summary = await vm.getLocationSummary(locationId: 1);

      expect(summary.trendValue, 2);
    });

    test('returns dominant trend when one appears more frequently', () async {
      fakeRepo.sitesResult = [
        makeSite(trend: 1),
        makeSite(trend: 2),
        makeSite(trend: 2),
      ];
      final summary = await vm.getLocationSummary(locationId: 1);

      expect(summary.trendValue, 2);
    });

    test('breaks ties by returning the higher trend value', () async {
      fakeRepo.sitesResult = [makeSite(trend: 1), makeSite(trend: 3)];
      final summary = await vm.getLocationSummary(locationId: 1);

      // Both appear once — tie broken by higher trend (more pessimistic)
      expect(summary.trendValue, 3);
    });
  });

  // ------------------------------------------------------------------
  // Cache behavior
  // ------------------------------------------------------------------

  group('cache behavior', () {
    test(
      'getLocationSummary caches result — second call skips fetchSites',
      () async {
        fakeRepo.sitesResult = [makeSite(level: 3)];
        await vm.getLocationSummary(locationId: 1);
        await vm.getLocationSummary(locationId: 1);

        expect(fakeRepo.fetchSitesCallCount, 1);
      },
    );

    test('getLocationSummaryIfCached returns null for uncached location', () {
      expect(vm.getLocationSummaryIfCached(locationId: 99), isNull);
    });

    test('getLocationSummaryIfCached returns cached summary', () async {
      fakeRepo.sitesResult = [makeSite(level: 2)];
      await vm.getLocationSummary(locationId: 1);

      expect(vm.getLocationSummaryIfCached(locationId: 1), isNotNull);
    });

    test('getPinColorForLocation returns grey for uncached location', () {
      final color = vm.getPinColorForLocation(99);
      expect(color, Colors.grey.shade600);
    });

    test(
      'getPinColorForLocation returns non-grey for cached location',
      () async {
        fakeRepo.sitesResult = [makeSite(trend: 2)];
        await vm.getLocationSummary(locationId: 1);

        final color = vm.getPinColorForLocation(1);
        // trendToPinColor(2) is not grey
        expect(color, isNot(Colors.grey.shade600));
      },
    );
  });

  // ------------------------------------------------------------------
  // refreshLocations
  // ------------------------------------------------------------------

  group('refreshLocations', () {
    test('reloads locations', () async {
      fakeRepo.locationsResult = [makeLocations(id: 1)];
      fakeRepo.sitesResult = [];
      await vm.loadLocations();
      await Future.delayed(Duration.zero);

      fakeRepo.locationsResult = [makeLocations(id: 1), makeLocations(id: 2)];
      await vm.refreshLocations();
      await Future.delayed(Duration.zero);

      expect(vm.locations?.length, 2);
    });

    test('clears summary cache on refresh', () async {
      fakeRepo.locationsResult = [makeLocations(id: 1)];
      fakeRepo.sitesResult = [makeSite(level: 3)];
      await vm.loadLocations();
      await Future.delayed(Duration.zero);

      await vm.getLocationSummary(locationId: 1);
      final cached = vm.getLocationSummaryIfCached(locationId: 1);
      expect(cached, isNotNull);

      fakeRepo.sitesResult = [];
      await vm.refreshLocations();
      await Future.delayed(Duration.zero);

      expect(vm.getLocationSummaryIfCached(locationId: 1), isNull);
      expect(fakeRepo.fetchLocationsCallCount, 2);
    });
  });

  group('summary scheduling', () {
    late _ControlledRepository repo;

    setUp(() {
      repo = _ControlledRepository()
        ..locationsResult = [
          for (var id = 1; id <= 8; id++) makeLocations(id: id),
        ];
      vm = MapViewModel(pollenRepository: repo);
    });

    tearDown(() => vm.dispose());

    test(
      'waits for the viewport then loads preferred and visible stations first',
      () async {
        await vm.loadLocations();
        expect(repo.requestedIds, isEmpty);

        vm.updateViewport(
          visibleLocationIds: [6, 5, 4],
          preferredLocationId: 8,
        );
        expect(repo.requestedIds, [8, 6, 5, 4]);

        repo.complete(8, [makeSite(trend: 2)]);
        await Future<void>.delayed(Duration.zero);
        expect(repo.requestedIds, [8, 6, 5, 4, 1]);
      },
    );

    test(
      'publishes each summary while other requests are still pending',
      () async {
        await vm.loadLocations();
        var updates = 0;
        vm.addListener(() => updates++);
        vm.updateViewport(visibleLocationIds: [1, 2]);

        repo.complete(2, [makeSite(trend: 2)]);
        await Future<void>.delayed(Duration.zero);

        expect(updates, 1);
        expect(vm.getLocationSummaryIfCached(locationId: 2)?.hasData, isTrue);
        expect(vm.getPinColorForLocation(2), isNot(Colors.grey.shade600));
        expect(vm.getLocationSummaryIfCached(locationId: 1), isNull);
      },
    );

    test(
      'deduplicates open requests and moves an opened station ahead of queued work',
      () async {
        await vm.loadLocations();
        vm.updateViewport(visibleLocationIds: [1, 2, 3, 4]);
        final opened = vm.getLocationSummary(locationId: 8);
        final duplicate = vm.getLocationSummary(locationId: 8);
        repo.complete(1, []);
        await Future<void>.delayed(Duration.zero);
        expect(repo.requestedIds, [1, 2, 3, 4, 8]);

        repo.complete(8, [makeSite(trend: 3)]);
        expect(await opened, same(await duplicate));
        expect(repo.requestedIds.where((id) => id == 8), hasLength(1));
      },
    );

    test('reprioritizes queued work after the viewport changes', () async {
      await vm.loadLocations();
      vm.updateViewport(visibleLocationIds: [1, 2, 3, 4]);
      vm.updateViewport(visibleLocationIds: [7, 6]);
      repo.complete(1, []);
      await Future<void>.delayed(Duration.zero);
      expect(repo.requestedIds.last, 7);
    });

    test(
      'leaves failures uncached without retrying on viewport notifications',
      () async {
        await vm.loadLocations();
        vm.updateViewport(visibleLocationIds: [1]);
        repo.fail(1, const NoInternetError());
        await Future<void>.delayed(Duration.zero);
        vm.updateViewport(visibleLocationIds: [1]);
        expect(vm.getLocationSummaryIfCached(locationId: 1), isNull);
        expect(repo.requestedIds.where((id) => id == 1), hasLength(1));

        final retried = vm.getLocationSummary(locationId: 1);
        repo.complete(2, []);
        await Future<void>.delayed(Duration.zero);
        expect(repo.requestedIds.where((id) => id == 1), hasLength(2));
        repo.complete(1, []);
        expect((await retried).hasData, isFalse);
        expect(vm.getLocationSummaryIfCached(locationId: 1)?.hasData, isFalse);
      },
    );

    test('returns explicit errors and allows another attempt', () async {
      final first = vm.getLocationSummary(locationId: 1);
      final failed = expectLater(first, throwsA(isA<NoInternetError>()));
      repo.fail(1, const NoInternetError());
      await failed;
      expect(vm.getLocationSummaryIfCached(locationId: 1), isNull);

      final second = vm.getLocationSummary(locationId: 1);
      repo.complete(1, [makeSite()]);
      expect((await second).hasData, isTrue);
    });

    test(
      'ignores stale summaries during refresh and keeps concurrency bounded',
      () async {
        await vm.loadLocations();
        vm.updateViewport(visibleLocationIds: [1]);
        await vm.refreshLocations();
        expect(repo.requestedIds, hasLength(4));
        repo.complete(1, [makeSite(trend: 3)]);
        await Future<void>.delayed(Duration.zero);
        expect(vm.getLocationSummaryIfCached(locationId: 1), isNull);
        expect(repo.requestedIds, [1, 2, 3, 4, 1]);
        repo.complete(1, []);
        await Future<void>.delayed(Duration.zero);
        expect(vm.getLocationSummaryIfCached(locationId: 1)?.hasData, isFalse);
      },
    );

    test('ignores completions and stops queued work after disposal', () async {
      await vm.loadLocations();
      vm.updateViewport(visibleLocationIds: [1]);
      vm.dispose();
      repo.complete(1, [makeSite()]);
      await Future<void>.delayed(Duration.zero);
      expect(vm.getLocationSummaryIfCached(locationId: 1), isNull);
      expect(repo.requestedIds, hasLength(4));
      // The instance has already been disposed in this test.
      vm = MapViewModel(pollenRepository: repo);
    });
  });
}

class _ControlledRepository extends FakePollenRepository {
  final List<int> requestedIds = [];
  final Map<int, List<Completer<List<Site>>>> _requests = {};

  @override
  Future<List<Site>> fetchSites({required int locationId}) {
    requestedIds.add(locationId);
    final request = Completer<List<Site>>();
    _requests.putIfAbsent(locationId, () => []).add(request);
    return request.future;
  }

  void complete(int id, List<Site> sites) {
    _requests[id]!.removeAt(0).complete(sites);
  }

  void fail(int id, Object error) {
    _requests[id]!.removeAt(0).completeError(error);
  }
}
