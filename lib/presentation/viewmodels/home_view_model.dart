// ABOUTME: Manages home screen state including locations, allergens, concentrations, and severity.
// ABOUTME: Coordinates data loading, location selection, and pollen data aggregation.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:udahni/core/constants/severity_thresholds.dart';
import 'package:udahni/data/models/allergen.dart';
import 'package:udahni/data/models/allergen_types.dart';
import 'package:udahni/data/models/concentrations.dart';
import 'package:udahni/data/models/locations.dart';
import 'package:udahni/data/models/pollens.dart';
import 'package:udahni/data/models/site.dart';
import 'package:udahni/core/helpers/level_helper.dart';
import 'package:udahni/core/helpers/severity_helper.dart';
import 'package:udahni/core/errors/app_error.dart';
import 'package:udahni/data/repositories/pollen_repository.dart';
import 'package:udahni/data/services/home_cache.dart';

class HomeViewModel extends ChangeNotifier {
  final PollenRepository _pollenRepository;
  final _cache = const HomeCache();
  static const String _selectedLocationIdKey = 'selected_location_id';

  List<Locations>? _locations;
  AppError? _locationsError;
  AppError? _allergensError;
  AppError? _allergenTypesError;
  AppError? _pollenDataError;
  Locations? _selectedLocation;
  List<Allergen>? _allergens;
  List<AllergenTypes>? _allergenTypes;
  List<Concentrations>? _concentrations;
  List<Site>? _siteData;
  bool _isLoadingInitialData = false;
  bool _isLoadingPollenData = false;
  bool _isShowingSavedReading = false;
  bool _isLocatingNearestLocation = false;
  String? selectedDate;
  bool _hasShownOffSeasonMessage = false;
  DateTime? _pollenDate;
  int _pollenRequestId = 0;

  int _lowCount = 0;
  int _mediumCount = 0;
  int _highCount = 0;

  bool _isLoadingLocations = false;
  bool _isLoadingAllergens = false;
  bool _isLoadingAllergenTypes = false;

  bool get isLoading =>
      _isLoadingInitialData ||
      _isLoadingLocations ||
      _isLoadingAllergens ||
      _isLoadingAllergenTypes;

  //--------------------------------------------------------------------------
  bool get isShowingHistoricalData {
    if (_pollenDate == null) return false;
    final now = DateTime.now();
    final difference = now.difference(_pollenDate!).inDays;
    return difference > 7;
  }

  //--------------------------------------------------------------------------
  AppError? get error =>
      _locationsError ??
      _allergensError ??
      _allergenTypesError ??
      _pollenDataError;
  AppError? get allergensError => _allergensError;
  int get lowCount => _lowCount;
  int get mediumCount => _mediumCount;
  int get highCount => _highCount;
  List<Locations>? get locations => _locations;
  Locations? get selectedLocation => _selectedLocation;
  List<Allergen>? get allergens => _allergens;
  List<AllergenTypes>? get allergenTypes => _allergenTypes;
  List<Site>? get siteData => _siteData;
  List<Concentrations>? get concentrations => _concentrations;
  bool get isShowingSavedReading => _isShowingSavedReading;
  bool get isLoadingPollenData => _isLoadingPollenData;
  bool get isLocatingNearestLocation => _isLocatingNearestLocation;
  bool get hasShownOffSeasonMessage => _hasShownOffSeasonMessage;

  //--------------------------------------------------------------------------
  set hasShownOffSeasonMessage(bool value) {
    _hasShownOffSeasonMessage = value;
    notifyListeners();
  }

  //--------------------------------------------------------------------------
  HomeViewModel({required PollenRepository pollenRepository})
    : _pollenRepository = pollenRepository;

  //--------------------------------------------------------------------------
  Future<void> loadInitialData() async {
    if (_isLoadingInitialData) return;
    _isLoadingInitialData = true;
    notifyListeners();
    try {
      await _restoreHomeData();
      await Future.wait([
        fetchLocations(),
        fetchAllergens(),
        fetchAllergenTypes(),
      ]);

      _updateOffSeasonState();
    } finally {
      _isLoadingInitialData = false;
    }
    // If we preselect a location on startup, load its pollen data as well.
    if (_selectedLocation != null && !_isLoadingPollenData) {
      await fetchPollenData();
    } else {
      notifyListeners();
    }
  }

  Future<void> _restoreHomeData() async {
    _allergens ??= await _cache.readAllergens();
    if (_locations != null) return;
    final locations = await _cache.readLocations();
    if (locations == null || locations.isEmpty) return;

    _applyLocations(locations, await _readSavedLocationId());
    await _restorePollenReading(_selectedLocation!.id, _pollenRequestId);
  }

  //--------------------------------------------------------------------------
  Future<void> fetchLocations() async {
    try {
      _isLoadingLocations = true;
      _locationsError = null;
      notifyListeners();

      final locations = await _pollenRepository.fetchLocations();
      if (locations.isEmpty && (_locations?.isNotEmpty ?? false)) return;
      final savedLocationId = _selectedLocation == null
          ? await _readSavedLocationId()
          : null;
      _applyLocations(locations, savedLocationId);

      if (_selectedLocation != null) {
        unawaited(_saveSelectedLocationId(_selectedLocation!.id));
        await _cache.saveLocations(locations);
      }
    } catch (e) {
      _locationsError = e is AppError ? e : AppError.fromException(e);
    } finally {
      _isLoadingLocations = false;
      notifyListeners();
    }
  }

  void _applyLocations(List<Locations> locations, int? savedLocationId) {
    _locations = locations;
    final preferredId = _selectedLocation?.id ?? savedLocationId;
    final preferredLocation = preferredId == null
        ? null
        : _findLocationById(locations, preferredId);
    _setSelectedLocation(preferredLocation ?? locations.firstOrNull);
  }

  //--------------------------------------------------------------------------
  Future<List<Allergen>> fetchAllergens() async {
    try {
      _isLoadingAllergens = true;
      _allergensError = null;
      notifyListeners();

      final allergens = await _pollenRepository.fetchAllergens();
      if (allergens.isNotEmpty) {
        _allergens = allergens;
        await _cache.saveAllergens(allergens);
      } else {
        _allergens ??= allergens;
      }
    } catch (e) {
      _allergensError = e is AppError ? e : AppError.fromException(e);
    } finally {
      _isLoadingAllergens = false;
      notifyListeners();
    }
    return _allergens ?? [];
  }

  //--------------------------------------------------------------------------
  Future<void> fetchAllergenTypes() async {
    try {
      _isLoadingAllergenTypes = true;
      _allergenTypesError = null;
      notifyListeners();

      final allergenTypes = await _pollenRepository.fetchAllergenTypes();

      _allergenTypes = allergenTypes;
      _isLoadingAllergenTypes = false;
      notifyListeners();
    } catch (e) {
      _allergenTypesError = e is AppError ? e : AppError.fromException(e);
      _isLoadingAllergenTypes = false;
      notifyListeners();
    }
  }

  //--------------------------------------------------------------------------
  bool get shouldShowOffSeasonDialog {
    return _isOffSeason() && !_hasShownOffSeasonMessage;
  }

  //--------------------------------------------------------------------------
  bool _isOffSeason() {
    final now = DateTime.now();
    return (now.month >= 10 || now.month <= 1);
  }

  //--------------------------------------------------------------------------
  void _updateOffSeasonState() {
    final isOffSeason = _isOffSeason();
    if (!isOffSeason && _hasShownOffSeasonMessage) {
      _hasShownOffSeasonMessage = false;
      notifyListeners();
    }
  }

  //--------------------------------------------------------------------------
  bool checkOffSeason() {
    return _isOffSeason();
  }

  //--------------------------------------------------------------------------
  Future<void> _fetchSiteData(int locationId, int requestId) async {
    List<Site>? siteData;
    try {
      final sites = await _pollenRepository.fetchSites(locationId: locationId);
      siteData = sites.where((site) => site.locationId == locationId).toList();
    } catch (_) {
      siteData = null;
    }
    if (requestId != _pollenRequestId) return;

    _siteData = siteData;
    notifyListeners();
  }

  //--------------------------------------------------------------------------
  Future<void> fetchPollenData() async {
    final locationId = _selectedLocation?.id;
    if (locationId == null) return;
    final requestId = ++_pollenRequestId;

    _isLoadingPollenData = true;
    _pollenDataError = null;
    _isShowingSavedReading = _concentrations != null;
    notifyListeners();
    final restoreReading = _restorePollenReading(locationId, requestId);
    try {
      await Future.wait([
        restoreReading,
        _fetchPollenConcentrationData(locationId, requestId, restoreReading),
        _fetchSiteData(locationId, requestId),
      ]);
    } catch (e) {
      if (requestId == _pollenRequestId) {
        _pollenDataError = e is AppError ? e : AppError.fromException(e);
      }
    } finally {
      if (requestId == _pollenRequestId) {
        _isLoadingPollenData = false;
        notifyListeners();
      }
    }
  }

  //--------------------------------------------------------------------------
  Future<void> _fetchPollenConcentrationData(
    int locationId,
    int requestId,
    Future<void> restoreReading,
  ) async {
    final snapshot = await _fetchPreferredSnapshotForLocation(
      locationId: locationId,
      today: DateTime.now(),
    );
    await restoreReading;
    if (requestId != _pollenRequestId) return;

    if (snapshot == null ||
        (_pollenDate?.isAfter(snapshot.pollen.date) ?? false)) {
      return;
    }

    _showPollenReading(snapshot, isSaved: false);
    await _cache.saveReading(snapshot);
  }

  Future<void> _restorePollenReading(int locationId, int requestId) async {
    if (_concentrations != null) return;
    final reading = await _cache.readReading(locationId);
    if (requestId != _pollenRequestId || reading == null) return;
    _showPollenReading(reading, isSaved: true);
  }

  //--------------------------------------------------------------------------
  Future<PollenReading?> _fetchPreferredSnapshotForLocation({
    required int locationId,
    required DateTime today,
  }) async {
    final todayResponse = await _pollenRepository.fetchPollensByLocationAndDate(
      locationId,
      _formatApiDate(today),
    );
    final todaySnapshot = await _selectLatestMeasuredSnapshot(
      todayResponse.results,
      locationId,
    );
    if (todaySnapshot != null) return todaySnapshot;

    return await _fetchRecentSnapshot(locationId, '${today.year - 1}-01-01') ??
        await _fetchRecentSnapshot(locationId, '${today.year - 2}-01-01');
  }

  //--------------------------------------------------------------------------
  Future<PollenReading?> _fetchRecentSnapshot(
    int locationId,
    String dateAfter,
  ) async {
    // The API sorts from oldest to newest across pages.
    var page = 'last';
    final requestedPages = <String>{};
    while (requestedPages.add(page)) {
      final response = await _pollenRepository.fetchRecentPollensByLocation(
        locationId,
        dateAfter: dateAfter,
        page: page,
      );
      final snapshot = await _selectLatestMeasuredSnapshot(
        response.results,
        locationId,
      );
      if (snapshot != null) return snapshot;

      final previous = response.previous;
      if (previous == null) break;
      page = Uri.parse(previous).queryParameters['page'] ?? '1';
    }

    return null;
  }

  //--------------------------------------------------------------------------
  Future<PollenReading?> _selectLatestMeasuredSnapshot(
    List<Pollens> pollens,
    int locationId,
  ) async {
    final sortedPollens =
        pollens.where((pollen) => pollen.locationId == locationId).toList()
          ..sort((a, b) => b.date.compareTo(a.date));

    for (final pollen in sortedPollens) {
      if (pollen.concentrationIds.isEmpty) continue;

      final response = await _pollenRepository.fetchConcentrationsByIds(
        pollen.concentrationIds,
      );
      final concentrations = response
          .where(
            (concentration) =>
                concentration.pollenId == pollen.id && concentration.value >= 0,
          )
          .toList();
      if (concentrations.isNotEmpty) {
        return PollenReading(pollen: pollen, concentrations: concentrations);
      }
    }

    return null;
  }

  //--------------------------------------------------------------------------
  void _clearSelectedPollenState() {
    _concentrations = null;
    selectedDate = null;
    _pollenDate = null;
    _isShowingSavedReading = false;
    _updateSeverityCounts(const []);
  }

  //--------------------------------------------------------------------------
  void _showPollenReading(PollenReading reading, {required bool isSaved}) {
    _concentrations = reading.concentrations;
    _pollenDate = reading.pollen.date;
    selectedDate = _formatDisplayDate(reading.pollen.date);
    _isShowingSavedReading = isSaved;
    _updateSeverityCounts(reading.concentrations);
    notifyListeners();
  }

  //--------------------------------------------------------------------------
  void _updateSeverityCounts(List<Concentrations> concentrations) {
    _lowCount = 0;
    _mediumCount = 0;
    _highCount = 0;

    for (final conc in concentrations) {
      if (conc.value >= SeverityThresholds.lowMin &&
          conc.value <= SeverityThresholds.lowMax) {
        _lowCount++;
      } else if (conc.value >= SeverityThresholds.mediumMin &&
          conc.value <= SeverityThresholds.mediumMax) {
        _mediumCount++;
      } else if (conc.value >= SeverityThresholds.highMin) {
        _highCount++;
      }
    }
  }

  //--------------------------------------------------------------------------
  String _formatApiDate(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  //--------------------------------------------------------------------------
  String _formatDisplayDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}.';
  }

  //--------------------------------------------------------------------------
  void selectLocation(Locations location) {
    _setSelectedLocation(location);
    unawaited(_saveSelectedLocationId(location.id));
    unawaited(fetchPollenData());
  }

  //--------------------------------------------------------------------------
  void _setSelectedLocation(Locations? location) {
    final stationChanged = _selectedLocation?.id != location?.id;
    _selectedLocation = location;
    if (!stationChanged) return;

    _pollenRequestId++;
    _isLoadingPollenData = false;
    _pollenDataError = null;
    _siteData = null;
    _clearSelectedPollenState();
  }

  //--------------------------------------------------------------------------
  void refreshPollenData() {
    fetchPollenData();
  }

  //--------------------------------------------------------------------------
  Locations? _findLocationById(List<Locations> locations, int id) {
    for (final location in locations) {
      if (location.id == id) {
        return location;
      }
    }
    return null;
  }

  //--------------------------------------------------------------------------
  Future<void> _saveSelectedLocationId(int locationId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_selectedLocationIdKey, locationId);
    } catch (_) {
      // Persistence failure should not block core app flow.
    }
  }

  //--------------------------------------------------------------------------
  Future<int?> _readSavedLocationId() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getInt(_selectedLocationIdKey);
    } catch (_) {
      return null;
    }
  }

  //--------------------------------------------------------------------------
  String getOverallStatus() {
    if (_highCount > 0) {
      return 'Visok';
    } else if (_mediumCount > 0) {
      return 'Srednji';
    } else if (_lowCount > 0) {
      return 'Nizak';
    } else {
      return 'Nema koncentracije';
    }
  }

  //--------------------------------------------------------------------------
  Color getOverallStatusColor() {
    if (_highCount > 0) {
      return Colors.red;
    } else if (_mediumCount > 0) {
      return Colors.orange;
    } else if (_lowCount > 0) {
      return Colors.green;
    } else {
      return Colors.grey;
    }
  }

  //--------------------------------------------------------------------------
  String get fiveTierLevel {
    if (_siteData == null || _siteData!.isEmpty) return getOverallStatus();

    final maxLevel = _siteData!
        .map((s) => s.level)
        .reduce((a, b) => a > b ? a : b);

    return LevelHelper.levelToLabel(maxLevel);
  }

  //--------------------------------------------------------------------------
  Color getFiveTierColor() {
    if (_siteData == null || _siteData!.isEmpty) return getOverallStatusColor();

    final maxLevel = _siteData!
        .map((s) => s.level)
        .reduce((a, b) => a > b ? a : b);

    return LevelHelper.levelToColor(maxLevel);
  }

  //--------------------------------------------------------------------------
  Map<int, TypeSeverityData> get typeDataMap {
    final result = <int, TypeSeverityData>{};

    if (_allergens == null || _concentrations == null) return result;

    for (var typeId in [1, 2, 3]) {
      final allergensForType = <AllergenWithConcentration>[];

      for (var conc in _concentrations!) {
        final allergen = _allergens!.cast<Allergen?>().firstWhere(
          (a) => a!.id == conc.allergenId,
          orElse: () => null,
        );
        if (allergen != null && allergen.type == typeId) {
          allergensForType.add(AllergenWithConcentration(allergen, conc.value));
        }
      }

      if (allergensForType.isEmpty) continue;

      allergensForType.sort((a, b) {
        final dangerA = a.concentration * a.allergen.allergenicityIndex;
        final dangerB = b.concentration * b.allergen.allergenicityIndex;
        final byDanger = dangerB.compareTo(dangerA);
        return byDanger == 0
            ? b.concentration.compareTo(a.concentration)
            : byDanger;
      });

      final mostDangerous = allergensForType.first;
      final concentration = mostDangerous.concentration;
      final allergenicityIndex = mostDangerous.allergen.allergenicityIndex;
      result[typeId] = TypeSeverityData(
        concentration: concentration,
        severity: SeverityHelper.concentrationLabel(concentration),
        color: concentration == 0
            ? Colors.grey
            : SeverityHelper.allergenicityColorForConcentration(
                allergenicityIndex: allergenicityIndex,
                concentration: concentration,
              ),
        allergenicityLabel: concentration == 0
            ? ''
            : SeverityHelper.allergenicityLabel(allergenicityIndex),
      );
    }

    return result;
  }

  //--------------------------------------------------------------------------
  Future<Locations> selectNearestLocationFromDevice() async {
    if (_isLocatingNearestLocation) {
      throw Exception('Lociranje najbliže stanice je već u toku.');
    }

    _isLocatingNearestLocation = true;
    notifyListeners();

    try {
      final currentLocations = _locations;
      if (currentLocations == null || currentLocations.isEmpty) {
        throw Exception('Nema dostupnih lokacija za izbor.');
      }

      final isServiceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!isServiceEnabled) {
        throw Exception('Uključite geolokaciju na uređaju.');
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        throw Exception(
          'Dozvolite pristup geolokaciji da bismo našli najbližu stanicu.',
        );
      }

      if (permission == LocationPermission.deniedForever) {
        throw Exception(
          'Pristup geolokaciji je trajno odbijen. Omogućite ga u podešavanjima aplikacije.',
        );
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 10),
        ),
      );

      var minDistanceMeters = double.infinity;
      Locations? nearestLocation;
      for (final location in currentLocations) {
        final distanceMeters = Geolocator.distanceBetween(
          position.latitude,
          position.longitude,
          location.latitude,
          location.longitude,
        );
        if (distanceMeters < minDistanceMeters) {
          minDistanceMeters = distanceMeters;
          nearestLocation = location;
        }
      }

      if (nearestLocation == null) {
        throw Exception('Najbliža lokacija nije pronađena.');
      }

      _setSelectedLocation(nearestLocation);
      await Future.wait([
        _saveSelectedLocationId(nearestLocation.id),
        fetchPollenData(),
      ]);
      return nearestLocation;
    } finally {
      _isLocatingNearestLocation = false;
      notifyListeners();
    }
  }
}

class AllergenWithConcentration {
  final Allergen allergen;
  final int concentration;

  AllergenWithConcentration(this.allergen, this.concentration);
}

class TypeSeverityData {
  final int concentration;
  final String severity;
  final Color color;
  final String allergenicityLabel;

  const TypeSeverityData({
    required this.concentration,
    required this.severity,
    required this.color,
    required this.allergenicityLabel,
  });
}
