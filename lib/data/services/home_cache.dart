// ABOUTME: Stores the Home station list, allergen labels, and last readings on the device.
// ABOUTME: Keeps each station reading in its own preference with the original measurement date.

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:udahni/data/models/allergen.dart';
import 'package:udahni/data/models/concentrations.dart';
import 'package:udahni/data/models/locations.dart';
import 'package:udahni/data/models/pollens.dart';

class HomeCache {
  const HomeCache();

  static const _locationsKey = 'home_locations';
  static const _allergensKey = 'home_allergens';

  Future<List<Locations>?> readLocations() =>
      _read(_locationsKey, (json) => _decodeList(json, Locations.fromJson));

  Future<void> saveLocations(List<Locations> locations) =>
      _write(_locationsKey, locations.map((item) => item.toJson()).toList());

  Future<List<Allergen>?> readAllergens() =>
      _read(_allergensKey, (json) => _decodeList(json, Allergen.fromJson));

  Future<void> saveAllergens(List<Allergen> allergens) =>
      _write(_allergensKey, allergens.map((item) => item.toJson()).toList());

  Future<PollenReading?> readReading(int locationId) =>
      _read('home_reading_$locationId', (json) {
        final data = json as Map<String, dynamic>;
        final pollen = Pollens.fromJson(data['pollen'] as Map<String, dynamic>);
        if (pollen.locationId != locationId) return null;
        final concentrations = _decodeList(
          data['concentrations'],
          Concentrations.fromJson,
        );
        if (concentrations.isEmpty ||
            concentrations.any(
              (item) => item.pollenId != pollen.id || item.value < 0,
            )) {
          return null;
        }
        return PollenReading(pollen: pollen, concentrations: concentrations);
      });

  Future<void> saveReading(PollenReading reading) =>
      _write('home_reading_${reading.pollen.locationId}', {
        'pollen': reading.pollen.toJson(),
        'concentrations': reading.concentrations
            .map((item) => item.toJson())
            .toList(),
      });

  static List<T> _decodeList<T>(
    Object? json,
    T Function(Map<String, dynamic>) fromJson,
  ) => (json as List)
      .map((item) => fromJson(item as Map<String, dynamic>))
      .toList();

  Future<T?> _read<T>(String key, T? Function(Object?) decode) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(key);
      return raw == null ? null : decode(jsonDecode(raw));
    } catch (_) {
      return null;
    }
  }

  Future<void> _write(String key, Object data) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, jsonEncode(data));
    } catch (_) {
      // Home can still display a live response if local storage is unavailable.
    }
  }
}

class PollenReading {
  const PollenReading({required this.pollen, required this.concentrations});

  final Pollens pollen;
  final List<Concentrations> concentrations;
}
