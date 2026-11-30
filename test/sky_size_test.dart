import 'package:flutter_test/flutter_test.dart';
import 'package:openstrap_edge/state/prefs.dart';
import 'package:openstrap_edge/ui2/sukun/sky_size.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('sun and moon size: Large by default, taps through, is saved', () async {
    SharedPreferences.setMockInitialValues({});
    await Prefs.ensureLoaded();
    expect(skyBodySize.value, SkyBodySize.large);
    expect(skyBodySize.value.sleep, 1.0);
    cycleSkyBodySize();
    expect(skyBodySize.value, SkyBodySize.small);
    expect(Prefs.getInt(kSkyBodySizeKey, -1), 0);
    cycleSkyBodySize();
    expect(skyBodySize.value, SkyBodySize.medium);
    expect(SkyBodySize.small.today < SkyBodySize.medium.today, isTrue);
    expect(SkyBodySize.medium.today < SkyBodySize.large.today, isTrue);
  });

  test('the moon is full by default; the switch shows tonight\'s phase', () async {
    SharedPreferences.setMockInitialValues({});
    await Prefs.ensureLoaded();
    expect(moonPhaseShown.value, isFalse);
    expect(moonAsset(3), 'assets/sky/moon-15.png');
    moonPhaseShown.value = true;
    expect(moonAsset(3), 'assets/sky/moon-03.png');
    expect(Prefs.getBool(kMoonPhaseKey, false), isTrue);
  });
}
