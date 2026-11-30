// app_icon.dart — the Dart side of the `openstrap/app_icon` method channel:
// which icon the home screen shows.
//
// iOS only, deliberately. `setAlternateIconName` is a supported API that costs
// the user one unavoidable system alert per change. Android has no equivalent:
// the only way is to enable one `<activity-alias>` and disable another with
// `PackageManager.setComponentEnabledSetting`, which on most launchers removes
// the app from the home screen and back again, drops any user-placed shortcut,
// and kills the running task. That is a worse outcome than not offering the
// choice, so [available] answers false there and the settings row is not drawn
// rather than drawn and dead.
//
// iOS owns the state. Nothing is mirrored into prefs: [current] reads
// `UIApplication.alternateIconName` every time, so the app cannot end up
// disagreeing with the home screen (a change made from a restored backup, or a
// failed set, would leave a stored preference lying).

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The icons compiled into the iOS asset catalog. The wire names are the
/// `.appiconset` names — `null` is the primary icon: Sukun's Orbit ring, gold
/// for the morning above and sage for the night below (owner, 2026-11-30).
///
/// The old Edge icons are gone (owner, 2026-11-30): Sukun is the only one,
/// so there is nothing to choose and the Settings row is not drawn.
enum AppIconChoice {
  sukun(null, 'Sukun');

  const AppIconChoice(this.wireName, this.label);

  /// The alternate-icon name iOS knows it by; null for the primary icon.
  final String? wireName;
  final String label;

  /// The bundled preview of this icon, drawn in the settings row.
  String get asset => 'assets/images/icon_sukun.png';

  static AppIconChoice fromWireName(String? name) => AppIconChoice.values
      .firstWhere((c) => c.wireName == name, orElse: () => AppIconChoice.sukun);
}

class AppIcon {
  static const _ch = MethodChannel('openstrap/app_icon');

  /// The icon on the home screen, for in-app places that show it (the
  /// profile button). Read from iOS once, then kept current by [set].
  static final ValueNotifier<AppIconChoice> shown = () {
    final n = ValueNotifier(AppIconChoice.sukun);
    current().then((c) => n.value = c);
    return n;
  }();

  /// Whether this device can change its home-screen icon at all. False off
  /// iOS, and false on the managed configurations where iOS refuses.
  static Future<bool> available() async {
    if (defaultTargetPlatform != TargetPlatform.iOS) return false;
    try {
      return await _ch.invokeMethod<bool>('available') ?? false;
    } catch (e) {
      debugPrint('[app_icon] available failed: $e');
      return false;
    }
  }

  /// What the home screen is showing right now, straight from iOS.
  static Future<AppIconChoice> current() async {
    if (defaultTargetPlatform != TargetPlatform.iOS) {
      return AppIconChoice.sukun;
    }
    try {
      return AppIconChoice.fromWireName(
          await _ch.invokeMethod<String>('current'));
    } catch (e) {
      debugPrint('[app_icon] current failed: $e');
      return AppIconChoice.sukun;
    }
  }

  /// A phone that had picked one of the old icons goes back to Sukun (they
  /// are no longer in the app). iOS shows its one icon-changed alert.
  static Future<void> resetIfAlternate() async {
    if (defaultTargetPlatform != TargetPlatform.iOS) return;
    try {
      final name = await _ch.invokeMethod<String>('current');
      if (name != null) await _ch.invokeMethod<bool>('set', {'name': null});
    } catch (e) {
      debugPrint('[app_icon] reset failed: $e');
    }
  }

  /// Ask iOS to switch. Returns false if it refused — the caller must not
  /// redraw as if it had worked. iOS shows its own confirmation alert.
  static Future<bool> set(AppIconChoice choice) async {
    if (defaultTargetPlatform != TargetPlatform.iOS) return false;
    try {
      final ok = await _ch.invokeMethod<bool>('set', {'name': choice.wireName}) ??
          false;
      if (ok) shown.value = choice;
      return ok;
    } catch (e) {
      debugPrint('[app_icon] set(${choice.name}) failed: $e');
      return false;
    }
  }
}
