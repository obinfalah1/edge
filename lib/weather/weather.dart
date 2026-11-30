// The weather right now, for Today's sky: the temperature, what is falling
// and how cloudy it is (owner, 2026-11-30). From Open-Meteo, a free service
// with no account; the only thing sent is the location the prayer times
// already use (the Fajr alarm's last stored coordinates, 4 decimals). Cached
// on the phone and fetched again at most every 30 minutes while it is shown.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../state/prefs.dart';

/// What the sky should do with it.
enum WeatherKind { clear, partly, cloudy, fog, drizzle, rain, storm, snow }

class WeatherNow {
  final double tempC;
  final int code; // WMO weather code
  final double cloud; // 0..1
  final DateTime at;
  const WeatherNow({required this.tempC, required this.code, required this.cloud, required this.at});

  WeatherKind get kind => switch (code) {
        0 || 1 => WeatherKind.clear,
        2 => WeatherKind.partly,
        3 => WeatherKind.cloudy,
        45 || 48 => WeatherKind.fog,
        51 || 53 || 55 || 56 || 57 => WeatherKind.drizzle,
        61 || 63 || 65 || 66 || 67 || 80 || 81 || 82 => WeatherKind.rain,
        95 || 96 || 99 => WeatherKind.storm,
        71 || 73 || 75 || 77 || 85 || 86 => WeatherKind.snow,
        _ => WeatherKind.partly,
      };

  bool get raining => kind == WeatherKind.drizzle || kind == WeatherKind.rain || kind == WeatherKind.storm;

  /// 0..1: how hard it rains, for the drops and the sea's rings.
  double get rainStrength => switch (code) {
        51 || 56 || 61 || 80 => .35,
        53 || 63 || 66 || 81 => .65,
        55 || 57 || 65 || 67 || 82 || 95 || 96 || 99 => 1,
        _ => 0,
      };

  /// The condition in plain words, for the tap on the temperature.
  String get words => switch (kind) {
        WeatherKind.clear => 'Clear',
        WeatherKind.partly => 'Partly cloudy',
        WeatherKind.cloudy => 'Cloudy',
        WeatherKind.fog => 'Fog',
        WeatherKind.drizzle => 'Drizzle',
        WeatherKind.rain => rainStrength >= 1 ? 'Heavy rain' : rainStrength >= .6 ? 'Rain' : 'Light rain',
        WeatherKind.storm => 'Thunderstorm',
        WeatherKind.snow => 'Snow',
      };

  Map<String, Object> toJson() => {'t': tempC, 'c': code, 'k': cloud, 'at': at.millisecondsSinceEpoch};

  static WeatherNow? fromJson(Object? j) {
    if (j is! Map) return null;
    final t = j['t'], c = j['c'], k = j['k'], at = j['at'];
    if (t is! num || c is! num || k is! num || at is! num) return null;
    return WeatherNow(tempC: t.toDouble(), code: c.toInt(), cloud: k.toDouble().clamp(0, 1),
        at: DateTime.fromMillisecondsSinceEpoch(at.toInt()));
  }

  /// Parse Open-Meteo's `current` block.
  static WeatherNow? parse(String body, DateTime at) {
    try {
      final cur = (jsonDecode(body) as Map)['current'] as Map;
      return WeatherNow(
        tempC: (cur['temperature_2m'] as num).toDouble(),
        code: (cur['weather_code'] as num).toInt(),
        cloud: ((cur['cloud_cover'] as num?) ?? 30).toDouble() / 100,
        at: at,
      );
    } catch (_) {
      return null;
    }
  }
}

/// Device-local cache keys (not backed up: they are re-fetched).
const String kWeatherCacheKey = 'weather_now_v1';
const String _kCoords = 'fajr_alarm_coords_v1';

/// The current weather, shared by everything that draws it. Listen to it;
/// [refresh] fetches when the cache is older than 30 minutes.
class Weather extends ChangeNotifier {
  Weather._();
  static final Weather instance = Weather._();

  /// Tests and screenshots set the weather.
  static WeatherNow? override;

  WeatherNow? _now;
  bool _busy = false;

  WeatherNow? get now {
    if (override != null) return override;
    if (_now != null) return _now;
    final raw = Prefs.getString(kWeatherCacheKey, '');
    if (raw.isEmpty) return null;
    try {
      return _now = WeatherNow.fromJson(jsonDecode(raw));
    } catch (_) {
      return null;
    }
  }

  /// Fetch again when the last reading is older than [maxAge]. Never throws;
  /// with no location yet (prayer times never fetched) it does nothing.
  Future<void> refresh({Duration maxAge = const Duration(minutes: 30), http.Client? client}) async {
    if (override != null || _busy) return;
    final last = now;
    if (last != null && DateTime.now().difference(last.at) < maxAge) return;
    final coords = Prefs.getString(_kCoords, '').split(',');
    if (coords.length != 2) return;
    final lat = double.tryParse(coords[0]), lon = double.tryParse(coords[1]);
    if (lat == null || lon == null) return;
    _busy = true;
    final cl = client ?? http.Client();
    try {
      final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
        'latitude': lat.toStringAsFixed(2),
        'longitude': lon.toStringAsFixed(2),
        'current': 'temperature_2m,weather_code,cloud_cover',
      });
      final r = await cl.get(uri).timeout(const Duration(seconds: 10));
      if (r.statusCode != 200) return;
      final w = WeatherNow.parse(r.body, DateTime.now());
      if (w == null) return;
      _now = w;
      Prefs.setString(kWeatherCacheKey, jsonEncode(w.toJson()));
      notifyListeners();
    } catch (e) {
      debugPrint('[weather] fetch failed: $e');
    } finally {
      _busy = false;
      if (client == null) cl.close();
    }
  }
}
