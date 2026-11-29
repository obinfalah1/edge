import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:openstrap_edge/sky/sky_model.dart';

void main() {
  final day = PrayerDay(
    fajr: DateTime.utc(2026, 11, 29, 1, 23),
    sunrise: DateTime.utc(2026, 11, 29, 2, 45),
    dhuhr: DateTime.utc(2026, 11, 29, 8, 9),
    asr: DateTime.utc(2026, 11, 29, 11, 8),
    maghrib: DateTime.utc(2026, 11, 29, 13, 30),
    isha: DateTime.utc(2026, 11, 29, 14, 49),
    hijri: (day: 19, month: 6, year: 1448),
  );

  test('moon phase matches the independent table (68% lit, 29 Nov 2026 evening UAE)', () {
    final p = SkyModel.moonPhase(DateTime.utc(2026, 11, 29, 18));
    final lit = (1 - math.cos(2 * math.pi * p)) / 2;
    expect((lit - 0.68).abs(), lessThan(0.04));
    expect(p, greaterThan(0.5)); // waning
  });

  test('sky follows the prayer day', () {
    final noon = SkyModel.state(DateTime.utc(2026, 11, 29, 8, 30), day, dark: false);
    expect(noon.isNight, isFalse);
    expect(noon.light, isTrue);
    expect(noon.ink, SkyModel.darkInk);
    final night = SkyModel.state(DateTime.utc(2026, 11, 29, 17), day, dark: false);
    expect(night.isNight, isTrue);
    expect(night.ink, SkyModel.lightInk);
    expect(night.arcProgress, greaterThan(0.1));
    expect(day.hijriText, '19 Jumada II 1448');
  });

  test('ink and accent stay readable all day, both themes', () {
    for (final dark in [false, true]) {
      for (var m = 0; m < 24 * 60; m += 7) {
        final s = SkyModel.state(DateTime.utc(2026, 11, 28, 20).add(Duration(minutes: m)), day, dark: dark);
        expect(contrast(s.ink, s.colors.middle), greaterThanOrEqualTo(4.5));
        expect(contrast(s.accent, s.colors.middle), greaterThanOrEqualTo(4.5));
      }
    }
  });
}
