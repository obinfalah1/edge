// Sukun's sky, ported from the Sukun app (SukunKit/Sky/SkyModel.swift and
// Ephemeris.swift). The home screen is the colour the sky has outside at
// this moment (stylised), keyed to the real prayer times of the day.
//
// Pure maths and data: no widgets, so it is testable without Flutter.

import 'dart:math' as math;
import 'dart:ui' show Color;

/// The phase of the day, named by the prayer that frames it.
enum SkyPhase { night, fajr, dawn, morning, noon, afternoon, sunset, dusk }

/// One prayer day as instants. All six times are required.
class PrayerDay {
  final DateTime fajr, sunrise, dhuhr, asr, maghrib, isha;
  final ({int day, int month, int year})? hijri;
  const PrayerDay({
    required this.fajr,
    required this.sunrise,
    required this.dhuhr,
    required this.asr,
    required this.maghrib,
    required this.isha,
    this.hijri,
  });

  /// From the `prayer_day_cache_v1` entry (unix seconds).
  static PrayerDay? fromCache(Map<String, int>? m) {
    if (m == null) return null;
    DateTime? t(String k) => m[k] == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(m[k]! * 1000);
    final f = t('fajr'), r = t('sunrise'), d = t('dhuhr'), a = t('asr'),
        mg = t('maghrib'), i = t('isha');
    if ([f, r, d, a, mg, i].contains(null)) return null;
    final h = (m['hd'] != null && m['hm'] != null && m['hy'] != null)
        ? (day: m['hd']!, month: m['hm']!, year: m['hy']!)
        : null;
    return PrayerDay(
        fajr: f!, sunrise: r!, dhuhr: d!, asr: a!, maghrib: mg!, isha: i!,
        hijri: h);
  }

  /// The five prayers in order, for the strip.
  List<(String, DateTime)> get prayers => [
        ('Fajr', fajr),
        ('Dhuhr', dhuhr),
        ('Asr', asr),
        ('Maghrib', maghrib),
        ('Isha', isha),
      ];

  static const hijriMonths = [
    'Muharram', 'Safar', 'Rabiʿ I', 'Rabiʿ II', 'Jumada I', 'Jumada II',
    'Rajab', 'Shaʿban', 'Ramadan', 'Shawwal', 'Dhu al-Qaʿdah', 'Dhu al-Hijjah',
  ];

  String? get hijriText {
    final h = hijri;
    if (h == null) return null;
    return '${h.day} ${hijriMonths[(h.month - 1).clamp(0, 11)]} ${h.year}';
  }
}

/// Zenith, middle and horizon bands of the sky gradient.
class SkyColors {
  final Color zenith, middle, horizon;
  const SkyColors(this.zenith, this.middle, this.horizon);

  SkyColors mix(SkyColors o, double t) => SkyColors(
      mixLinear(zenith, o.zenith, t),
      mixLinear(middle, o.middle, t),
      mixLinear(horizon, o.horizon, t));
}

/// Mixes in linear light so twilight does not go muddy in the middle.
Color mixLinear(Color a, Color b, double t) {
  t = t.clamp(0.0, 1.0);
  double lin(double c) =>
      c <= 0.04045 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
  double srgb(double c) =>
      c <= 0.0031308 ? c * 12.92 : 1.055 * math.pow(c, 1 / 2.4) - 0.055;
  double ch(double x, double y) => srgb(lin(x) + (lin(y) - lin(x)) * t);
  return Color.from(
      alpha: 1, red: ch(a.r, b.r), green: ch(a.g, b.g), blue: ch(a.b, b.b));
}

double contrast(Color a, Color b) {
  final la = a.computeLuminance() + 0.05, lb = b.computeLuminance() + 0.05;
  return math.max(la, lb) / math.min(la, lb);
}

/// The sky at one moment.
class SkyState {
  final SkyColors colors;
  final SkyPhase phase;

  /// 0 = full night, 1 = full day (stars, ink, the body's light).
  final double daylight;

  /// 0 sunrise … 1 sunset by day; 0 maghrib … 1 next sunrise by night.
  final double arcProgress;
  final bool isNight;

  /// Ink readable on this sky (≥ 4.5:1 on the middle band).
  final Color ink;

  /// Champagne by night, bronze by day, nudged until readable.
  final Color accent;

  /// Strength 0…1 of the sunrise/sunset glow, and where: 0 rising side, 1 setting side.
  final double horizonGlow, glowAt;

  const SkyState({
    required this.colors,
    required this.phase,
    required this.daylight,
    required this.arcProgress,
    required this.isNight,
    required this.ink,
    required this.accent,
    required this.horizonGlow,
    required this.glowAt,
  });

  bool get light => daylight > 0.5;

  /// The same sky as seen by what sits on the sea (Today's rail and cards):
  /// at sunrise and sunset the water is dark even while the sky is bright,
  /// so those get pale ink and dark glass.
  SkyState onSea() {
    if (isNight || horizonGlow <= .25) return this;
    return SkyState(
      colors: colors,
      phase: phase,
      daylight: .4,
      arcProgress: arcProgress,
      isNight: isNight,
      ink: SkyModel.lightInk,
      accent: SkyModel.champagne,
      horizonGlow: horizonGlow,
      glowAt: glowAt,
    );
  }
}

class SkyModel {
  SkyModel._();

  static const darkInk = Color(0xFF1B2233); // Observatory ink
  static const lightInk = Color(0xFFF3EDE2); // Observatory pearl
  static const champagne = Color(0xFFE8CFA0); // Observatory champagne
  static const bronze = Color(0xFF86652B);

  static const _light = {
    SkyPhase.night: SkyColors(Color(0xFF02070A), Color(0xFF061A20), Color(0xFF0D2C33)),
    SkyPhase.fajr: SkyColors(Color(0xFF060C20), Color(0xFF161F45), Color(0xFF4A4570)),
    SkyPhase.dawn: SkyColors(Color(0xFF1F2C52), Color(0xFF6A6386), Color(0xFFE9AD8C)),
    // FigCraft's day sky: clear blue overhead, warm cream at the horizon.
    SkyPhase.morning: SkyColors(Color(0xFF9CC3E6), Color(0xFFC9DFEE), Color(0xFFFBE3BD)),
    SkyPhase.noon: SkyColors(Color(0xFF8FBCE6), Color(0xFFC2DCEF), Color(0xFFF2E9D8)),
    SkyPhase.afternoon: SkyColors(Color(0xFFA7C3DE), Color(0xFFE6DCCB), Color(0xFFF6D3A2)),
    SkyPhase.sunset: SkyColors(Color(0xFF283152), Color(0xFF96696A), Color(0xFFF0A46C)),
    SkyPhase.dusk: SkyColors(Color(0xFF0A1530), Color(0xFF272A50), Color(0xFF775066)),
  };
  static const _dark = {
    SkyPhase.night: SkyColors(Color(0xFF02070A), Color(0xFF061A20), Color(0xFF0D2C33)),
    SkyPhase.fajr: SkyColors(Color(0xFF060C20), Color(0xFF161F45), Color(0xFF4A4570)),
    SkyPhase.dawn: SkyColors(Color(0xFF141F3D), Color(0xFF4B4A6E), Color(0xFFC88E78)),
    SkyPhase.morning: SkyColors(Color(0xFF0B2329), Color(0xFF12333A), Color(0xFF2E4B4B)),
    SkyPhase.noon: SkyColors(Color(0xFF0A2127), Color(0xFF10303A), Color(0xFF21434A)),
    SkyPhase.afternoon: SkyColors(Color(0xFF0D2226), Color(0xFF1A3236), Color(0xFF4C4333)),
    SkyPhase.sunset: SkyColors(Color(0xFF1E2744), Color(0xFF6E5058), Color(0xFFD98A5A)),
    SkyPhase.dusk: SkyColors(Color(0xFF0A1530), Color(0xFF272A50), Color(0xFF775066)),
  };

  static SkyColors colorsOf(SkyPhase p, bool dark) => (dark ? _dark : _light)[p]!;

  /// Keyframes anchored to the day's prayer times.
  static List<(DateTime, SkyPhase)> keyframes(PrayerDay d) {
    DateTime m(DateTime t, int min) => t.add(Duration(minutes: min));
    return [
      (m(d.fajr, -40), SkyPhase.night),
      (d.fajr, SkyPhase.fajr),
      (m(d.sunrise, -12), SkyPhase.dawn),
      (m(d.sunrise, 50), SkyPhase.morning),
      (d.dhuhr, SkyPhase.noon),
      (m(d.asr, 20), SkyPhase.afternoon),
      (m(d.maghrib, -12), SkyPhase.sunset),
      (m(d.maghrib, 18), SkyPhase.dusk),
      (d.isha, SkyPhase.night),
    ];
  }

  /// The sky at [now] for the prayer day containing it, or the night sky when
  /// no prayer times are known.
  static SkyState state(DateTime now, PrayerDay? day, {required bool dark}) {
    if (day == null) {
      return SkyState(
          colors: colorsOf(SkyPhase.night, dark), phase: SkyPhase.night,
          daylight: 0, arcProgress: 0, isNight: true, ink: lightInk,
          accent: champagne, horizonGlow: 0, glowAt: 0);
    }
    final k = keyframes(day);
    var c = colorsOf(SkyPhase.night, dark);
    var phase = SkyPhase.night;
    if (now.isAfter(k.first.$1) && now.isBefore(k.last.$1)) {
      for (var i = 0; i + 1 < k.length; i++) {
        final a = k[i], b = k[i + 1];
        if (!now.isBefore(a.$1) && now.isBefore(b.$1)) {
          final t = now.difference(a.$1).inSeconds /
              b.$1.difference(a.$1).inSeconds;
          final eased = t * t * (3 - 2 * t);
          c = colorsOf(a.$2, dark).mix(colorsOf(b.$2, dark), eased);
          phase = t < 0.5 ? a.$2 : b.$2;
          break;
        }
      }
    }
    final rise = day.sunrise, set = day.maghrib;
    final isNight = now.isBefore(rise) || !now.isBefore(set);
    double arc;
    if (!isNight) {
      arc = now.difference(rise).inSeconds / set.difference(rise).inSeconds;
    } else if (!now.isBefore(set)) {
      final nextRise = rise.add(const Duration(days: 1));
      arc = now.difference(set).inSeconds / nextRise.difference(set).inSeconds;
    } else {
      final prevSet = set.subtract(const Duration(days: 1));
      arc = now.difference(prevSet).inSeconds / rise.difference(prevSet).inSeconds;
    }
    final ink = contrast(darkInk, c.middle) >= contrast(lightInk, c.middle)
        ? darkInk
        : lightInk;
    Color guarded(Color band) {
      var b = band;
      final away = ink == lightInk ? const Color(0xFF000000) : const Color(0xFFFFFFFF);
      for (var s = 0; s < 40 && contrast(ink, b) < 4.6; s++) {
        b = mixLinear(b, away, 0.04);
      }
      return b;
    }

    c = SkyColors(guarded(c.zenith), guarded(c.middle), c.horizon);
    final daylight = ((c.middle.computeLuminance() - 0.01) / 0.8).clamp(0.0, 1.0);
    var glow = 0.0, glowAt = 0.0;
    if (!isNight) {
      final elev = math.sin(math.pi * arc.clamp(0.0, 1.0));
      glow = math.pow(math.max(0, 1 - elev / 0.45), 1.5).toDouble();
      glowAt = arc < 0.5 ? 0 : 1;
    } else if (!now.isBefore(set)) {
      glow = math.max(0, 1 - now.difference(set).inSeconds / (40 * 60));
      glowAt = 1;
    } else {
      glow = math.max(0, 1 - rise.difference(now).inSeconds / (45 * 60));
    }
    var accent = ink == lightInk ? champagne : bronze;
    for (var i = 0;
        i < 40 &&
            (contrast(accent, c.middle) < 4.5 || contrast(accent, c.zenith) < 4.5);
        i++) {
      accent = mixLinear(accent, ink, 0.1);
    }
    if (contrast(accent, c.middle) < 4.5 || contrast(accent, c.zenith) < 4.5) {
      accent = ink;
    }
    return SkyState(
        colors: c, phase: phase, daylight: daylight,
        arcProgress: arc.clamp(0.0, 1.0), isNight: isNight, ink: ink,
        accent: accent, horizonGlow: glow, glowAt: glowAt);
  }

  /// The Moon's phase, 0 new … 0.25 first quarter … 0.5 full … 0.75 last quarter
  /// (Moon's ecliptic longitude ahead of the Sun, low-precision elements).
  static double moonPhase(DateTime when) {
    final d = when.toUtc().millisecondsSinceEpoch / 86400000 + 2440587.5 - 2451543.5;
    double rad(double x) => x * math.pi / 180;
    double deg(double x) => x * 180 / math.pi;
    double norm(double x) {
      final r = x % 360;
      return r < 0 ? r + 360 : r;
    }

    // Sun
    final ws = 282.9404 + 4.70935e-5 * d;
    final es = 0.016709 - 1.151e-9 * d;
    final ms = norm(356.0470 + 0.9856002585 * d);
    final eS = ms + deg(es * math.sin(rad(ms)) * (1 + es * math.cos(rad(ms))));
    final vs = deg(math.atan2(math.sqrt(1 - es * es) * math.sin(rad(eS)), math.cos(rad(eS)) - es));
    final sunLon = norm(vs + ws);
    // Moon
    final n = norm(125.1228 - 0.0529538083 * d);
    const i = 5.1454;
    final w = norm(318.0634 + 0.1643573223 * d);
    const e = 0.054900;
    final m = norm(115.3654 + 13.0649929509 * d);
    var ea = m + deg(e * math.sin(rad(m)) * (1 + e * math.cos(rad(m))));
    for (var k = 0; k < 5; k++) {
      ea = ea - (ea - deg(e * math.sin(rad(ea))) - m) / (1 - e * math.cos(rad(ea)));
    }
    final xv = math.cos(rad(ea)) - e, yv = math.sqrt(1 - e * e) * math.sin(rad(ea));
    final v = deg(math.atan2(yv, xv));
    final xh = math.cos(rad(n)) * math.cos(rad(v + w)) -
        math.sin(rad(n)) * math.sin(rad(v + w)) * math.cos(rad(i));
    final yh = math.sin(rad(n)) * math.cos(rad(v + w)) +
        math.cos(rad(n)) * math.sin(rad(v + w)) * math.cos(rad(i));
    var lon = deg(math.atan2(yh, xh));
    final ls = ms + ws, lm = m + w + n;
    final dd = lm - ls, f = lm - n;
    double sn(double x) => math.sin(rad(x));
    lon += -1.274 * sn(m - 2 * dd) + 0.658 * sn(2 * dd) - 0.186 * sn(ms) -
        0.059 * sn(2 * m - 2 * dd) - 0.057 * sn(m - 2 * dd + ms) +
        0.053 * sn(m + 2 * dd) + 0.046 * sn(2 * dd - ms) + 0.041 * sn(m - ms) -
        0.035 * sn(dd) - 0.031 * sn(m + ms) - 0.015 * sn(2 * f - 2 * dd) +
        0.011 * sn(m - 4 * dd);
    return norm(norm(lon) - sunLon) / 360;
  }

  /// Which of the 30 baked phase images (assets/sky/moon-NN.png) to show.
  static int moonImageIndex(DateTime when) => (moonPhase(when) * 30).round() % 30;
}
