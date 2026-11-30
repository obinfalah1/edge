// How big the sun and the moon are drawn on Today and Sleep (owner,
// 2026-11-30): the three sizes shown, Large by default (the owner's pick for
// Sleep). One choice, both screens.

import 'package:flutter/foundation.dart';

import '../../state/prefs.dart';

enum SkyBodySize {
  small('Small'),
  medium('Medium'),
  large('Large');

  final String label;
  const SkyBodySize(this.label);

  /// Today's arc: the sun and moon at 1x are the old 52 and 46 pt.
  double get today => switch (this) { small => 1.0, medium => 1.35, large => 1.7 };

  /// Sleep: Large is the 110 pt moon the owner chose.
  double get sleep => switch (this) { small => .46, medium => .77, large => 1.0 };
}

const String kSkyBodySizeKey = 'sky_body_size';

/// The choice, live: both screens listen to it.
final ValueNotifier<SkyBodySize> skyBodySize = _SkyBodySizeNotifier();

class _SkyBodySizeNotifier extends ValueNotifier<SkyBodySize> {
  _SkyBodySizeNotifier() : super(SkyBodySize.large);
  bool _loaded = false;

  @override
  SkyBodySize get value {
    if (!_loaded) {
      _loaded = true;
      final i = Prefs.getInt(kSkyBodySizeKey, SkyBodySize.large.index);
      super.value = SkyBodySize.values[i.clamp(0, SkyBodySize.values.length - 1)];
    }
    return super.value;
  }

  @override
  set value(SkyBodySize v) {
    _loaded = true;
    if (v == super.value) return;
    super.value = v;
    Prefs.setInt(kSkyBodySizeKey, v.index);
  }
}

/// Tap through Small → Medium → Large.
void cycleSkyBodySize() =>
    skyBodySize.value = SkyBodySize.values[(skyBodySize.value.index + 1) % SkyBodySize.values.length];


const String kMoonPhaseKey = 'sky_moon_phase';

/// Whether the moon shows tonight's real phase, dark side and all, or is
/// always full (owner, 2026-11-30: full by default, with a switch).
final ValueNotifier<bool> moonPhaseShown = _MoonPhaseNotifier();

class _MoonPhaseNotifier extends ValueNotifier<bool> {
  _MoonPhaseNotifier() : super(false);
  bool _loaded = false;

  @override
  bool get value {
    if (!_loaded) {
      _loaded = true;
      super.value = Prefs.getBool(kMoonPhaseKey, false);
    }
    return super.value;
  }

  @override
  set value(bool v) {
    _loaded = true;
    if (v == super.value) return;
    super.value = v;
    Prefs.setBool(kMoonPhaseKey, v);
  }
}

/// The moon picture for [phaseIndex] (0..29): tonight's when the phase is
/// shown, else the full moon.
String moonAsset(int phaseIndex) =>
    'assets/sky/moon-${(moonPhaseShown.value ? phaseIndex : 15).toString().padLeft(2, '0')}.png';
