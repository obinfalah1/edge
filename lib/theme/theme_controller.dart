// Theme controller — owns the user's appearance choice (System / Light / Dark),
// tracks the OS brightness, and resolves the two into the *effective* mode that
// MaterialApp paints. It keeps [AppColors.active] in lockstep (set synchronously
// before notifying) so the 546 `AppColors.x` call sites always resolve to the
// mode being rendered, and it drives the system status-bar icon brightness.
//
// First launch follows the OS: if the phone is in dark mode, OpenStrap opens in
// "Ember on Char" from the login/signup screen onward. The choice is persisted
// and editable later from onboarding and Profile; UI updates live on change.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../sky/sky_clock.dart';
import '../sky/sky_model.dart';
import '../widget/widget_service.dart';
import 'tokens.dart';
import 'theme.dart';

/// What the user picked. `system` follows the time of day (owner,
/// 2026-11-30: no dark mode; light from dawn to sunset, dark at night). The
/// app always runs on `system`; light/dark remain only for tests and imports.
enum AppThemeChoice { system, light, dark }

extension AppThemeChoiceLabel on AppThemeChoice {
  String get label => switch (this) {
        AppThemeChoice.system => 'System',
        AppThemeChoice.light => 'Light',
        AppThemeChoice.dark => 'Dark',
      };
}

class ThemeController extends ChangeNotifier {
  static const String _kChoice = 'theme_choice'; // 'system' | 'light' | 'dark'

  AppThemeChoice _choice;
  Brightness _platform;

  ThemeController._(this._choice, this._platform) {
    _applyActive(); // make AppColors.active correct immediately
  }

  /// Build synchronously from already-loaded inputs (used by [bootstrap]).
  factory ThemeController.seed(AppThemeChoice choice, Brightness platform) =>
      ThemeController._(choice, platform);

  /// Load the persisted choice + current OS brightness and set [AppColors.active]
  /// BEFORE the first frame. Call from main() before runApp so login/signup
  /// already render in the right mode.
  static Future<ThemeController> bootstrap() async {
    // The appearance follows the sky; an old Light/Dark pick is ignored.
    final c = ThemeController._(AppThemeChoice.system, skyBrightness());
    c._applySystemChrome();
    c._followSky();
    return c;
  }

  /// The sky's brightness now: light from dawn to sunset, dark at night.
  static Brightness skyBrightness([DateTime? at]) {
    final now = at ?? DateTime.now();
    return SkyModel.state(now, SkyDays.on(now), dark: false).light ? Brightness.light : Brightness.dark;
  }

  Timer? _skyTimer;
  void _followSky() {
    _skyTimer?.cancel();
    _skyTimer = Timer.periodic(const Duration(minutes: 1), (_) => skyChanged());
  }

  /// Re-read the sky; repaints when day turns to night or back.
  void skyChanged() {
    final b = skyBrightness();
    if (b == _platform) return;
    _platform = b;
    if (_choice == AppThemeChoice.system) {
      _applyActive();
      _applySystemChrome();
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _skyTimer?.cancel();
    super.dispose();
  }

  static AppThemeChoice _parse(String? s) => switch (s) {
        'light' => AppThemeChoice.light,
        'dark' => AppThemeChoice.dark,
        _ => AppThemeChoice.system,
      };

  AppThemeChoice get choice => _choice;

  /// The brightness actually being rendered.
  Brightness get effective => switch (_choice) {
        AppThemeChoice.light => Brightness.light,
        AppThemeChoice.dark => Brightness.dark,
        AppThemeChoice.system => _platform,
      };

  bool get isDark => effective == Brightness.dark;

  /// We resolve `system` ourselves and hand MaterialApp an explicit mode, so the
  /// rendered brightness can never drift from [AppColors.active].
  ThemeMode get materialThemeMode =>
      isDark ? ThemeMode.dark : ThemeMode.light;

  ThemeData get lightTheme => buildOpenStrapTheme(kLightPalette);
  ThemeData get darkTheme => buildOpenStrapTheme(kDarkPalette);

  /// User picked a mode (onboarding / profile). Updates live + persists.
  Future<void> setChoice(AppThemeChoice choice) async {
    if (_choice == choice) return;
    _choice = choice;
    _applyActive();
    _applySystemChrome();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kChoice, choice.name);
  }

  /// Adopt an imported choice without writing it back.
  Future<void> reloadFromPrefs() async {
    // The app follows the sky; a restored Light/Dark pick is ignored.
    if (_skyTimer != null) return;
    final prefs = await SharedPreferences.getInstance();
    final next = _parse(prefs.getString(_kChoice));
    if (next == _choice) return;
    _choice = next;
    _applyActive();
    _applySystemChrome();
    notifyListeners();
  }

  /// Called when the OS brightness changes. The app follows the sky instead,
  /// so this only re-checks the sky (a resume is a good moment to).
  void updatePlatformBrightness(Brightness b) {
    if (_skyTimer != null) return skyChanged();
    if (_platform == b) return;
    _platform = b;
    if (_choice == AppThemeChoice.system) {
      _applyActive();
      _applySystemChrome();
      notifyListeners();
    }
  }

  void _applyActive() {
    AppColors.active = isDark ? kDarkPalette : kLightPalette;
    // Keep the iOS widget + Live Activity in the same mode (best-effort).
    WidgetService.setThemeDark(isDark);
  }

  void _applySystemChrome() {
    // Status-bar (and Android nav-bar) icon brightness must oppose the surface.
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: AppColors.bg,
      systemNavigationBarIconBrightness:
          isDark ? Brightness.light : Brightness.dark,
    ));
  }
}
