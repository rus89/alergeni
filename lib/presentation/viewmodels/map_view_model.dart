// ABOUTME: Manages map screen state with location markers and risk summaries.
// ABOUTME: Prefetches and caches per-location pollen severity for map pin coloring.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:udahni/core/helpers/level_helper.dart';
import 'package:udahni/data/models/locations.dart';
import 'package:udahni/data/models/site.dart';
import 'package:udahni/core/errors/app_error.dart';
import 'package:udahni/data/repositories/pollen_repository.dart';

class MapViewModel extends ChangeNotifier {
  final PollenRepository _pollenRepository;

  List<Locations>? _locations;
  bool _isLoading = true;
  AppError? _error;
  final Map<int, MapLocationSummary> _locationSummaryCache = {};
  final Map<int, _SummaryRequest> _summaryRequests = {};
  final List<_SummaryRequest> _summaryQueue = [];
  final Set<int> _attemptedLocationIds = {};
  List<int> _visibleLocationIds = [];
  int? _preferredLocationId;
  bool _hasViewport = false;
  bool _disposed = false;
  int _generation = 0;
  int _activeSummaryRequests = 0;
  static const _maxConcurrentSummaries = 4;

  List<Locations>? get locations => _locations;
  bool get isLoading => _isLoading;
  AppError? get error => _error;

  //--------------------------------------------------------------------------
  MapViewModel({required PollenRepository pollenRepository})
    : _pollenRepository = pollenRepository;

  //--------------------------------------------------------------------------
  Future<void> loadLocations() async {
    if (_disposed) return;
    final generation = ++_generation;
    _clearSummaryRequests();
    try {
      _isLoading = true;
      _error = null;
      _locationSummaryCache.clear();
      notifyListeners();

      final locations = await _pollenRepository.fetchLocations();

      if (_disposed || generation != _generation) return;
      _locations = locations;
      _isLoading = false;
      notifyListeners();
      _scheduleLocationSummaries();
    } catch (e) {
      if (_disposed || generation != _generation) return;
      _error = e is AppError ? e : AppError.fromException(e);
      _isLoading = false;
      notifyListeners();
    }
  }

  void updateViewport({
    required Iterable<int> visibleLocationIds,
    int? preferredLocationId,
  }) {
    if (_disposed) return;
    _hasViewport = true;
    _visibleLocationIds = visibleLocationIds.toSet().toList();
    _preferredLocationId = preferredLocationId;
    _scheduleLocationSummaries();
  }

  //--------------------------------------------------------------------------
  Future<void> refreshLocations() async {
    await loadLocations();
  }

  //--------------------------------------------------------------------------
  Future<MapLocationSummary> getLocationSummary({
    required int locationId,
  }) async {
    final cached = _locationSummaryCache[locationId];
    if (cached != null) {
      return cached;
    }

    if (_disposed) throw StateError('MapViewModel is disposed');
    final request = _queueSummary(locationId);
    if (_summaryQueue.remove(request)) {
      request.opened = true;
      _summaryQueue.insert(0, request);
    }
    _drainSummaryQueue();
    return request.completer.future;
  }

  //--------------------------------------------------------------------------
  MapLocationSummary? getLocationSummaryIfCached({required int locationId}) {
    return _locationSummaryCache[locationId];
  }

  //--------------------------------------------------------------------------
  Color getPinColorForLocation(int locationId) {
    return _locationSummaryCache[locationId]?.pinColor ?? Colors.grey.shade600;
  }

  //--------------------------------------------------------------------------
  Color getPinColorForTrendValue(int? trend) {
    return LevelHelper.trendToPinColor(trend);
  }

  //--------------------------------------------------------------------------
  MapLocationSummary _buildSummaryFromSites(List<Site> sites) {
    if (sites.isEmpty) {
      return _noDataSummary();
    }

    final maxLevel = sites
        .map((site) => site.level)
        .reduce((a, b) => a > b ? a : b);
    final trend = _mostCommonTrend(sites);

    return MapLocationSummary(
      hasData: true,
      riskLabel: LevelHelper.levelToLabel(maxLevel),
      riskColor: LevelHelper.levelToColor(maxLevel),
      trendLabel: LevelHelper.trendToLabel(trend),
      trendIcon: LevelHelper.trendToIcon(trend),
      trendValue: trend,
      pinColor: LevelHelper.trendToPinColor(trend),
      week: sites.first.week,
    );
  }

  //--------------------------------------------------------------------------
  void _scheduleLocationSummaries() {
    if (_disposed || _isLoading || !_hasViewport) return;
    final locationIds =
        _locations?.map((location) => location.id).toSet() ?? {};
    final preferredId = _preferredLocationId;
    final orderedIds = <int>{
      if (preferredId != null && locationIds.contains(preferredId)) preferredId,
      ..._visibleLocationIds.where(locationIds.contains),
      ...locationIds,
    };
    final openedRequests = _summaryQueue
        .where((request) => request.opened)
        .toList();
    final backgroundRequests = <_SummaryRequest>[];
    for (final id in orderedIds) {
      if (_locationSummaryCache.containsKey(id)) continue;
      final existing = _summaryRequests[id];
      if (existing != null) {
        if (!existing.opened && _summaryQueue.contains(existing)) {
          backgroundRequests.add(existing);
        }
      } else if (!_attemptedLocationIds.contains(id)) {
        backgroundRequests.add(_queueSummary(id));
      }
    }
    _summaryQueue
      ..clear()
      ..addAll(openedRequests)
      ..addAll(backgroundRequests);
    _drainSummaryQueue();
  }

  //--------------------------------------------------------------------------
  _SummaryRequest _queueSummary(int locationId) {
    return _summaryRequests.putIfAbsent(locationId, () {
      final request = _SummaryRequest(locationId, _generation);
      // Background requests have no caller to receive a failure.
      unawaited(
        request.completer.future.then<void>((_) {}, onError: (Object _) {}),
      );
      _summaryQueue.add(request);
      return request;
    });
  }

  //--------------------------------------------------------------------------
  void _drainSummaryQueue() {
    while (!_disposed &&
        _activeSummaryRequests < _maxConcurrentSummaries &&
        _summaryQueue.isNotEmpty) {
      final request = _summaryQueue.removeAt(0);
      _attemptedLocationIds.add(request.locationId);
      _activeSummaryRequests++;
      unawaited(_fetchSummary(request));
    }
  }

  //--------------------------------------------------------------------------
  Future<void> _fetchSummary(_SummaryRequest request) async {
    try {
      final sites = await _pollenRepository.fetchSites(
        locationId: request.locationId,
      );
      final summary = _buildSummaryFromSites(sites);
      if (!_disposed && request.generation == _generation) {
        _locationSummaryCache[request.locationId] = summary;
        notifyListeners();
      }
      request.completer.complete(summary);
    } catch (error, stackTrace) {
      request.completer.completeError(error, stackTrace);
    } finally {
      _activeSummaryRequests--;
      if (identical(_summaryRequests[request.locationId], request)) {
        _summaryRequests.remove(request.locationId);
      }
      _drainSummaryQueue();
    }
  }

  //--------------------------------------------------------------------------
  void _clearSummaryRequests() {
    for (final request in _summaryQueue) {
      request.completer.completeError(StateError('Summary request cancelled'));
    }
    _summaryQueue.clear();
    _summaryRequests.clear();
    _attemptedLocationIds.clear();
  }

  //--------------------------------------------------------------------------
  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _clearSummaryRequests();
    super.dispose();
  }

  //--------------------------------------------------------------------------
  MapLocationSummary _noDataSummary() {
    return MapLocationSummary(
      hasData: false,
      riskLabel: 'Nema podataka',
      riskColor: Colors.grey,
      trendLabel: LevelHelper.trendToLabel(null),
      trendIcon: LevelHelper.trendToIcon(null),
      trendValue: null,
      pinColor: LevelHelper.trendToPinColor(null),
      week: null,
    );
  }

  //--------------------------------------------------------------------------
  int? _mostCommonTrend(List<Site> sites) {
    final counts = <int, int>{};
    for (final site in sites) {
      counts[site.trend] = (counts[site.trend] ?? 0) + 1;
    }
    if (counts.isEmpty) return null;

    return counts.entries
        .reduce(
          (best, current) =>
              current.value > best.value ||
                  (current.value == best.value && current.key > best.key)
              ? current
              : best,
        )
        .key;
  }
}

class _SummaryRequest {
  final int locationId;
  final int generation;
  final Completer<MapLocationSummary> completer =
      Completer<MapLocationSummary>();
  bool opened = false;

  _SummaryRequest(this.locationId, this.generation);
}

class MapLocationSummary {
  final bool hasData;
  final String riskLabel;
  final Color riskColor;
  final String trendLabel;
  final IconData trendIcon;
  final int? trendValue;
  final Color pinColor;
  final int? week;

  const MapLocationSummary({
    required this.hasData,
    required this.riskLabel,
    required this.riskColor,
    required this.trendLabel,
    required this.trendIcon,
    required this.trendValue,
    required this.pinColor,
    required this.week,
  });
}
