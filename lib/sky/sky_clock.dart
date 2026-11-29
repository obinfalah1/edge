// The home sky's clock and its prayer day. Kept outside lib/ui2 because it
// owns a timer (the design-system rules keep durations out of the UI layer).

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../state/prefs.dart';
import 'sky_model.dart';

/// Ticks every 20 s while someone listens, so the countdown, the sky colour
/// and the sun or moon on the arc move on their own.
class SkyClock extends ChangeNotifier {
  SkyClock._();
  static final SkyClock instance = SkyClock._();

  /// Tests and screenshots pin the time.
  static DateTime? fixedNow;

  Timer? _timer;
  int _listeners = 0;

  DateTime get now => fixedNow ?? DateTime.now();

  @override
  void addListener(VoidCallback listener) {
    super.addListener(listener);
    if (_listeners++ == 0 && fixedNow == null) {
      _timer = Timer.periodic(const Duration(seconds: 20), (_) => notifyListeners());
    }
  }

  @override
  void removeListener(VoidCallback listener) {
    super.removeListener(listener);
    if (--_listeners == 0) {
      _timer?.cancel();
      _timer = null;
    }
  }
}

/// Today's prayer day (and tomorrow's, for the stretch after Isha) from the
/// cache the Fajr alarm's AlAdhan fetch fills (`prayer_day_cache_v1`).
class SkyDays {
  SkyDays._();

  /// Tests and screenshots can hand in a cache.
  static Map<String, Map<String, int>>? override;

  static String _key(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static Map<String, Map<String, int>> _read() {
    if (override != null) return override!;
    final raw = Prefs.getString('prayer_day_cache_v1', '');
    if (raw.isEmpty) return {};
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      return {
        for (final e in m.entries)
          e.key: {
            for (final f in (e.value as Map<String, dynamic>).entries)
              f.key: (f.value as num).toInt()
          }
      };
    } catch (_) {
      return {};
    }
  }

  static PrayerDay? on(DateTime d) => PrayerDay.fromCache(_read()[_key(d)]);

  /// The next of the five prayers strictly after [now] (today's, else
  /// tomorrow's Fajr).
  static (String, DateTime)? nextPrayer(DateTime now) {
    final today = on(now);
    for (final p in today?.prayers ?? const <(String, DateTime)>[]) {
      if (p.$2.isAfter(now)) return p;
    }
    final tomorrow = on(DateTime(now.year, now.month, now.day + 1));
    return tomorrow == null ? null : ('Fajr', tomorrow.fajr);
  }
}
