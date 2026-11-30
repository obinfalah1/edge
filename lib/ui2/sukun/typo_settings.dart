// The chosen display font and small-text size, kept and applied (owner,
// 2026-11-30). See [Typo] in theme.dart for what each one changes.

import 'package:flutter/widgets.dart';

import '../../state/prefs.dart';
import '../theme.dart';

const String kFontKey = 'ui_font';
const String kSmallScaleKey = 'ui_small_scale';

/// Read the saved choice into [Typo]. Call once Prefs are loaded.
void loadTypo() {
  final f = Prefs.getString(kFontKey, Typo.bodoni);
  Typo.serif = Typo.fonts.contains(f) ? f : Typo.bodoni;
  final s = Prefs.getInt(kSmallScaleKey, 100) / 100;
  Typo.smallScale = Typo.scales.contains(s) ? s : 1.0;
}

/// Ticks when the font or size changes (the Settings rows listen to it).
final ValueNotifier<int> typoChanged = ValueNotifier(0);

void setFont(String family) {
  if (!Typo.fonts.contains(family) || family == Typo.serif) return;
  Typo.serif = family;
  Prefs.setString(kFontKey, family);
  _redrawAll();
}

void setSmallScale(double scale) {
  if (!Typo.scales.contains(scale) || scale == Typo.smallScale) return;
  Typo.smallScale = scale;
  Prefs.setInt(kSmallScaleKey, (scale * 100).round());
  _redrawAll();
}

/// The size choice in words.
String smallScaleLabel(double s) => switch (s) {
      0.9 => 'Smaller',
      1.0 => 'Default',
      1.1 => 'Large',
      1.2 => 'Larger',
      _ => 'Largest',
    };

/// Every widget builds again (const ones too), so the new font and size show
/// at once without leaving the screen.
void _redrawAll() {
  typoChanged.value++;
  void mark(Element e) {
    e.markNeedsBuild();
    e.visitChildren(mark);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(mark);
}
