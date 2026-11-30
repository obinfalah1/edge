// The token boundary. Nothing below this file defines a colour, a size, a
// radius or a duration — everything else in lib/ui2 spends what is declared
// here, and `test/ui2_tokens_test.dart` fails the build if it doesn't.
//
// Three things this file owns that the previous design system did not:
//
//   1. CONTRAST IS SOLVED, NOT ASSERTED. Muted ink and every accent used as
//      text or as a fill are pushed to a WCAG AA (4.5:1) floor by `P.on` /
//      `P.fill`, against the worst surface they can legally land on. The old
//      caption token measured 2.20–2.71:1 across 223 call sites; a token that
//      *can* be misused eventually is. `test/ui2_contrast_test.dart` proves
//      the floor holds in both themes for every accent.
//   2. MOTION IS GATED ONCE. `motion()` and `animate()` are the only way to
//      get a non-zero duration, and they return `Duration.zero` when the
//      platform asks for reduced motion. No call site can opt out, and the
//      tokens test forbids `.repeat(` anywhere in lib/ui2 so an infinite loop
//      can never survive the gate. That gate reaches the NAVIGATOR too:
//      `buildTheme` installs a `pageTransitionsTheme` that returns the page
//      unanimated (22 routes were sliding at full duration under Reduce
//      Motion), and `sheetMotion()` does the same for the four modal sheets,
//      which do not consult a theme at all. Dialogs still use Flutter's own
//      fade-and-scale — small, centred, and the least nauseogenic of the
//      three — so they are deliberately left alone.
//   3. BOTH THEMES ARE DESIGNED. Every colour is defined for light and dark in
//      the same expression. There is no token that exists only inside a
//      dark-mode branch.

import 'dart:math' as math;
import 'package:flutter/material.dart';

/// ── COLOUR ────────────────────────────────────────────────────────────────
///
/// Raw pigment. These are *not* safe to paint text with directly — most of
/// them fail AA on white. Run them through [P.on] (accent as text) or
/// [P.fill] (accent as a filled surface under [P.inkOnFill]) first.
class C {
  // primary
  static const green = Color(0xFF7FE0C2); // Observatory: recovery mint
  static const greenD = Color(0xFF4FC4A2);
  static const blue = Color(0xFF9AA8FF); // Observatory: sleep periwinkle
  static const purple = Color(0xFFF5B75A); // Observatory: strain / effort amber

  // secondary
  static const orange = Color(0xFFFF9A4A); // Observatory: ember
  static const red = Color(0xFFF48FA6); // Observatory: heart rose
  static const teal = Color(0xFF6FD3E0);
  static const yellow = Color(0xFFE8CFA0);
  static const pink = Color(0xFFF7A8C0);
  static const indigo = Color(0xFF6E76E6); // Observatory: deep night

  /// Two light blues the ramps need and nothing else does: the light-sleep
  /// lane sits between REM and deep, and zone 1 sits below `blue`. They live
  /// here rather than inside the painters because a palette that is partly in
  /// theme.dart and partly in charts.dart is two palettes.
  static const sky = Color(0xFFB7C0FF);
  static const blueSoft = Color(0xFFA6C1E0);

  /// The route ramp, and only the route ramp.
  ///
  /// Brighter and more saturated than the UI accents on purpose: this is the
  /// one mark in the app that is drawn over an arbitrary photograph and a
  /// darkened basemap rather than over a known surface, and the UI greens and
  /// reds — tuned to clear 4.5:1 as TEXT on a card — go muddy there.
  ///
  /// Deliberately NOT in [all]. `all` is the set the contrast sweep measures
  /// as ink and as fill, and these are neither: they are a line on a picture.
  /// Putting them in would be asking the wrong question of them.
  ///
  /// Slow to fast it runs blue, sky, amber, orange: the same direction as the
  /// in-app route (blue slower, orange faster), and no red against green for
  /// a colour-blind reader to lose.
  static const routeFast = Color(0xFFFF8A30);
  static const routeMid = Color(0xFFFFC83D);
  static const routeHard = Color(0xFF7DD3FC);
  static const routeSlow = Color(0xFF3D9BFF);

  /// The basemap's two ends, which is the whole of the map's styling: every
  /// tile pixel is mapped onto the line between them by `_themeFilter`.
  ///
  /// What makes the map READABLE is the distance between these two, not how
  /// low either one is. Both ends have been wrong once:
  ///
  ///   · ceiling `#4A5568` — OSM's land polygon is near-white and lands on
  ///     the ceiling, so the whole card became a mid-grey slab.
  ///   · ceiling `#232B39` — dark enough that land, water and roads all
  ///     collapsed into each other and the map vanished entirely. On a card
  ///     with no photo the map IS the content, so that is worse.
  ///
  /// This pair keeps the card unmistakably dark while leaving enough range
  /// between water, land and roads to read as a place. It is also the only
  /// lever there is on the labels and street names, which are rendered into
  /// the raster and cannot be asked for separately — they sit near the
  /// ceiling, so a ceiling this far down leaves them as texture, not type.
  static const mapFloor = Color(0xFF0A1018);
  static const mapCeil = Color(0xFF44536D);

  // neutrals
  static const n900 = Color(0xFF0F172A);
  static const n800 = Color(0xFF1E293B);
  static const n600 = Color(0xFF475569);
  static const n500 = Color(0xFF64748B);
  static const n400 = Color(0xFF94A3B8);
  static const n300 = Color(0xFFCBD5E1);
  static const n200 = Color(0xFFE2E8F0);
  static const n100 = Color(0xFFF1F5F9);
  static const n50 = Color(0xFFF8FAFC);

  static const white = Color(0xFFFFFFFF);

  /// Sukun's brand: champagne (the accent), its light and deep ends, sage, ivory.
  static const champagne = Color(0xFFE8CFA0);
  static const champagneLight = Color(0xFFF6E2B8);
  static const champagneDeep = Color(0xFFC9A46A);
  static const sage = Color(0xFF9DBBA4);
  static const ivory = Color(0xFFF3ECDF);

  /// Each domain owns an accent — the mental map is colour-coded, and the map
  /// is the point. Today, Sleep, Activity and Health are the four tabs; food
  /// and mind keep their accents as sections inside Activity and Health.
  static const domHome = champagne;
  static const domSleep = blue;
  static const domHealth = red;
  static const domFood = orange;
  static const domMove = purple;
  /// Recovery's own accent (mint), the Observatory pages' fourth sky.
  static const domRecovery = green;
  static const domMind = teal;

  /// Every accent the contrast test sweeps. Adding a colour above without
  /// adding it here means it ships unverified.
  static const all = <Color>[
    green, greenD, blue, purple, orange, red, teal, yellow, pink, indigo,
    sky, blueSoft, champagne, champagneDeep, sage,
    domHome, domSleep, domHealth, domFood, domMove, domMind, domRecovery,
  ];
}

/// ── SURFACES + LEGIBLE INK ────────────────────────────────────────────────
///
/// Brightness-resolved. `P.of(context)` in every build method.
class P {
  final bool dark;
  const P(this.dark);

  static P of(BuildContext c) => P(Theme.of(c).brightness == Brightness.dark);

  Color get bg => dark ? const Color(0xFF05070D) : const Color(0xFFF4EFE6);
  Color get card => dark ? const Color(0xFF13161F) : const Color(0xFFFFFFFF);
  Color get card2 => dark ? const Color(0xFF1B1E29) : const Color(0xFFEAE4D8);
  Color get line => dark ? const Color(0xFF242733) : const Color(0xFFDCD5C8);
  Color get track => dark ? const Color(0xFF242733) : const Color(0xFFDCD5C8);

  /// Sukun's glass rim: the hairline around a card, lit a little from above.
  Color get rim => dark ? const Color(0x24FFFFFF) : const Color(0x141B2233);

  /// The colour an elevated surface casts. Black in the dark theme: a navy
  /// shadow is lighter than the dark page and reads as a glow, not a shadow.
  Color get shadow => dark ? const Color(0xFF000000) : C.n900;

  Color get ink => dark ? const Color(0xFFF3EDE2) : const Color(0xFF1B2233);
  // Dark (dusk and night): golden, not grey — grey sank into the sunset sky
  // (owner, 2026-11-30, at 5:38 PM).
  Color get ink2 => dark ? const Color(0xFFDCC394) : const Color(0xFF414A5C);

  /// The muted caption ink. Hand-solved to clear 4.5:1 on [card2], the darkest
  /// (light theme) / lightest (dark theme) surface it can sit on — so it is
  /// legible on every surface, not just the one it was eyeballed against.
  /// The values it replaces measured 4.34:1 and 3.21:1 respectively.
  Color get ink3 => dark ? const Color(0xFFC9AD7C) : const Color(0xFF59606E); // dark: golden (owner)

  /// The ink that goes on top of a [fill]. White by construction — [fill]
  /// darkens the accent until white clears AA on it.
  Color get inkOnFill => C.white;

  /// [accent] rendered as TEXT on one of this brightness' surfaces, nudged
  /// toward the page ink until it clears [_aa] against the worst legal
  /// surface ([card2]). `C.green` on white measures 2.28:1 raw; `on(C.green)`
  /// measures 4.53:1 and still reads unmistakably green.
  ///
  /// Solved TWICE, against the two worst surfaces it can land on. `card2` is
  /// the flat one; the other is `wash(accent)` over it — the Pill and the
  /// active SubTabs chip put this ink on a tinted background nothing was
  /// solving against, and five of six accents measured 4.30–4.49 there. The
  /// solver only ever nudges toward the page ink, so clearing the second
  /// surface cannot un-clear the first.
  Color on(Color accent) {
    final toward = dark ? ink : C.n900;
    final flat = _solve(accent, toward, card2, dark);
    return _solve(flat, toward, Color.alphaBlend(wash(accent), card2), dark);
  }

  /// [accent] rendered as a FILLED surface under [inkOnFill], darkened until
  /// white text on it clears [_aa]. Buttons, chips, CTA badges.
  Color fill(Color accent) => _solve(accent, const Color(0xFF000000), C.white, false);

  /// A tinted wash of [accent] — the InsightCard / Pill / active-tab
  /// background. Never carries text of its own colour; pair it with [on].
  ///
  /// [strength] is capped at 1: full strength is the tint [on] and [ink3] were
  /// solved against, and a caller asking for 1.6 was pushing muted ink to
  /// 2.99:1 on its own card. A wash darker than a wash is a fill.
  Color wash(Color accent, {double strength = 1}) =>
      accent.withValues(alpha: (dark ? .18 : .11) * strength.clamp(0.0, 1.0));

  List<BoxShadow> el(int level) {
    if (level <= 0) return const [];
    if (dark) {
      return [
        BoxShadow(
          color: const Color(0xFF000000).withValues(alpha: .32 + level * .06),
          blurRadius: 6.0 * level,
          offset: Offset(0, level.toDouble()),
        ),
      ];
    }
    return [
      BoxShadow(
        color: C.n900.withValues(alpha: .04 + level * .015),
        blurRadius: 5.0 * level,
        offset: Offset(0, level * 1.2),
      ),
    ];
  }

  // ── the solver ──────────────────────────────────────────────────────────
  // WCAG 2.1 AA for body text. Non-text UI is allowed 3:1, but a caption that
  // is "technically an indicator" is how the 2.20:1 tokens got shipped, so
  // there is one floor here and it is the strict one.
  static const _aa = 4.5;

  static final _cache = <int, Color>{};

  /// Binary-search the lerp from [c] toward [toward] for the first colour that
  /// clears [_aa] against [against]. 24 steps is well past 8-bit resolution.
  static Color _solve(Color c, Color toward, Color against, bool dark) {
    final key = Object.hash(c.toARGB32(), toward.toARGB32(),
        against.toARGB32(), dark);
    final hit = _cache[key];
    if (hit != null) return hit;
    var out = c;
    if (contrast(c, against) < _aa) {
      var lo = 0.0, hi = 1.0;
      for (var i = 0; i < 24; i++) {
        final mid = (lo + hi) / 2;
        if (contrast(Color.lerp(c, toward, mid)!, against) >= _aa) {
          hi = mid;
        } else {
          lo = mid;
        }
      }
      out = Color.lerp(c, toward, hi)!;
    }
    // Bounded: one entry per (accent, brightness) pair actually used, and the
    // accent set is a compile-time constant.
    _cache[key] = out;
    return out;
  }

  /// WCAG 2.1 contrast ratio, 1.0 … 21.0. Public so the contrast test and any
  /// future palette work measure with exactly the same function the tokens do.
  /// Luminance is `Color.computeLuminance()` — same WCAG formula, no need to
  /// carry our own copy of it.
  static double contrast(Color a, Color b) {
    final la = a.computeLuminance(), lb = b.computeLuminance();
    final hi = math.max(la, lb), lo = math.min(la, lb);
    return (hi + 0.05) / (lo + 0.05);
  }
}

/// ── TYPE ── 7 steps, 3 weights, tabular figures on anything that changes ──
///
/// The family is the platform's own text face where it exists, falling back to
/// the bundled Manrope (assets/fonts/Manrope) everywhere else — so Android and
/// the golden tests render the same shapes the design was drawn in rather than
/// silently landing on Roboto.
/// The app's chosen display font and small-text size (owner, 2026-11-30).
/// [apply] swaps Bodoni for the chosen face (titles and numbers keep their
/// sizes) and scales only small text (20 pt and under), so the big numbers
/// stay as they are.
class Typo {
  Typo._();
  static const bodoni = 'Bodoni 72';
  /// Fonts that ship with every iPhone, so nothing is downloaded.
  static const fonts = [
    'Bodoni 72', 'Didot', 'Baskerville', 'Hoefler Text', 'Iowan Old Style',
    'Charter', 'Palatino', 'Optima', 'Avenir Next', 'Futura',
  ];
  static const scales = [0.9, 1.0, 1.1, 1.2, 1.3];
  static String serif = bodoni;
  static double smallScale = 1.0;

  static TextStyle apply(TextStyle s) {
    var out = s;
    if (serif != bodoni && s.fontFamily == bodoni) out = out.copyWith(fontFamily: serif);
    final size = s.fontSize;
    if (smallScale != 1 && size != null && size <= 20) out = out.copyWith(fontSize: size * smallScale);
    return out;
  }
}

class F {
  static const _f = '.SF Pro Text';
  static const _fb = ['Manrope'];
  /// Sukun's serif (titles and numerals): Bodoni 72, which ships with iOS
  /// (owner's pick, 2026-11-30); the bundled Newsreader ('Sukun Serif') is
  /// the fallback where it is missing.
  static const _sf = 'Bodoni 72';
  static const _sfb = ['Sukun Serif', '.SF Pro Text', 'Manrope'];
  static const _tab = [FontFeature.tabularFigures()];

  // The 7 steps.
  static const _display = TextStyle(
      fontVariations: [FontVariation('wght', 400), FontVariation('opsz', 34)],
      fontFamily: _sf,
      fontFamilyFallback: _sfb,
      fontSize: 34,
      height: 40 / 34,
      fontWeight: FontWeight.w400,
      letterSpacing: -.4);
  static const _t1 = TextStyle(
      fontVariations: [FontVariation('wght', 400), FontVariation('opsz', 28)],
      fontFamily: _sf,
      fontFamilyFallback: _sfb,
      fontSize: 28,
      height: 34 / 28,
      fontWeight: FontWeight.w400,
      letterSpacing: -.3);
  static const _t2 = TextStyle(
      fontVariations: [FontVariation('wght', 400), FontVariation('opsz', 22)],
      fontFamily: _sf,
      fontFamilyFallback: _sfb,
      fontSize: 22,
      height: 28 / 22,
      fontWeight: FontWeight.w400,
      letterSpacing: -.2);
  static const _head = TextStyle(
      fontFamily: _f,
      fontFamilyFallback: _fb,
      fontSize: 17,
      height: 24 / 17,
      fontWeight: FontWeight.w600,
      letterSpacing: -.2);
  static const _body = TextStyle(
      fontFamily: _f,
      fontFamilyFallback: _fb,
      fontSize: 15,
      height: 22 / 15,
      letterSpacing: -.1);
  static const _cap = TextStyle(
      fontFamily: _f, fontFamilyFallback: _fb, fontSize: 13, height: 18 / 13);
  static const _over = TextStyle(
      fontFamily: _f,
      fontFamilyFallback: _fb,
      fontSize: 11,
      height: 14 / 11,
      fontWeight: FontWeight.w600,
      letterSpacing: .5);

  // Numerals — a parallel display ramp. Tabular, so a live value never jitters
  // its own layout as digits change.
  static const _n48 = TextStyle(
      fontVariations: [FontVariation('wght', 300), FontVariation('opsz', 48)],
      fontFamily: _sf,
      fontFamilyFallback: _sfb,
      fontSize: 48,
      height: 1,
      fontWeight: FontWeight.w300,
      letterSpacing: -1.2,
      fontFeatures: _tab);
  static const _n34 = TextStyle(
      fontVariations: [FontVariation('wght', 300), FontVariation('opsz', 34)],
      fontFamily: _sf,
      fontFamilyFallback: _sfb,
      fontSize: 34,
      height: 1,
      fontWeight: FontWeight.w300,
      letterSpacing: -.8,
      fontFeatures: _tab);
  static const _n24 = TextStyle(
      fontVariations: [FontVariation('wght', 400), FontVariation('opsz', 24)],
      fontFamily: _sf,
      fontFamilyFallback: _sfb,
      fontSize: 24,
      height: 1,
      fontWeight: FontWeight.w400,
      letterSpacing: -.4,
      fontFeatures: _tab);
  /// Sukun's hero countdown numerals (light serif).
  static const _hero = TextStyle(
      fontVariations: [FontVariation('wght', 300), FontVariation('opsz', 72)],
      fontFamily: _sf,
      fontFamilyFallback: _sfb,
      fontSize: 76,
      height: 1,
      fontWeight: FontWeight.w300,
      letterSpacing: -1.5,
      fontFeatures: _tab);
  /// The units beside the hero numerals (h, m).
  static const _heroUnit = TextStyle(
      fontVariations: [FontVariation('wght', 300), FontVariation('opsz', 30)],
      fontFamily: _sf, fontFamilyFallback: _sfb, fontSize: 30, height: 1,
      fontWeight: FontWeight.w300);
  /// Sukun's serif title (the Hijri date, card titles on the sky).
  static const _title = TextStyle(
      fontVariations: [FontVariation('wght', 400), FontVariation('opsz', 17)],
      fontFamily: _sf, fontFamilyFallback: _sfb, fontSize: 17, height: 22 / 17,
      fontWeight: FontWeight.w400);
  /// A prayer time in the strip.
  static const _time = TextStyle(
      fontVariations: [FontVariation('wght', 400), FontVariation('opsz', 16)],
      fontFamily: _sf, fontFamilyFallback: _sfb, fontSize: 16, height: 1.2,
      fontWeight: FontWeight.w400, fontFeatures: _tab);
  /// Small spaced capitals over a section (FAJR, LAST NIGHT).
  static const _eyebrow = TextStyle(
      fontFamily: _f, fontFamilyFallback: _fb, fontSize: 11, height: 14 / 11,
      fontWeight: FontWeight.w600, letterSpacing: 2.2);
  static const _n17 = TextStyle(
      fontFamily: _f,
      fontFamilyFallback: _fb,
      fontSize: 17,
      height: 1,
      fontWeight: FontWeight.w600,
      letterSpacing: -.3,
      fontFeatures: _tab);

  // Live: the chosen font and small-text size (Settings → Font).
  static TextStyle get display => Typo.apply(_display);
  static TextStyle get t1 => Typo.apply(_t1);
  static TextStyle get t2 => Typo.apply(_t2);
  static TextStyle get head => Typo.apply(_head);
  static TextStyle get body => Typo.apply(_body);
  static TextStyle get cap => Typo.apply(_cap);
  static TextStyle get over => Typo.apply(_over);
  static TextStyle get n48 => Typo.apply(_n48);
  static TextStyle get n34 => Typo.apply(_n34);
  static TextStyle get n24 => Typo.apply(_n24);
  static TextStyle get hero => Typo.apply(_hero);
  static TextStyle get heroUnit => Typo.apply(_heroUnit);
  static TextStyle get title => Typo.apply(_title);
  static TextStyle get time => Typo.apply(_time);
  static TextStyle get eyebrow => Typo.apply(_eyebrow);
  static TextStyle get n17 => Typo.apply(_n17);
}

/// ── SPACING ── 4pt base ───────────────────────────────────────────────────
class S {
  static const x1 = 4.0;
  static const x2 = 8.0;
  static const x3 = 12.0;
  static const x4 = 16.0;
  static const x5 = 20.0;
  static const x6 = 24.0;
  static const x8 = 32.0;
  static const x10 = 40.0;
  static const x12 = 48.0;
  static const x16 = 64.0;

  /// The minimum comfortable target, enforced inside `Pressable`. Apple HIG
  /// and WCAG 2.5.5 both land here.
  static const tap = 44.0;
}

/// ── RADII ─────────────────────────────────────────────────────────────────
class R {
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;
  static const pill = 999.0;

  static const rSm = BorderRadius.all(Radius.circular(sm));
  static const rMd = BorderRadius.all(Radius.circular(md));
  static const rLg = BorderRadius.all(Radius.circular(lg));
  static const rXl = BorderRadius.all(Radius.circular(xl));
  static const rXxl = BorderRadius.all(Radius.circular(xxl));
  static const rPill = BorderRadius.all(Radius.circular(pill));
}

/// ── MOTION ── one gate, no exceptions ─────────────────────────────────────
///
/// The audit found zero reduced-motion support and 13 infinite `.repeat()`
/// loops. Both are structural problems, so both get structural answers: these
/// are the only durations in the system, and `test/ui2_tokens_test.dart`
/// forbids `.repeat(` in lib/ui2 outright. Ambient motion that genuinely needs
/// to loop takes its phase from a caller-owned value (see `BreathRing.t`), so
/// the screen owns the ticker and the same gate stops it.
class Motion {
  /// True when the platform is NOT asking for reduced motion.
  static bool enabled(BuildContext c) =>
      MediaQuery.maybeDisableAnimationsOf(c) != true;

  static const fast = Duration(milliseconds: 120);
  static const base = Duration(milliseconds: 180);
  static const slow = Duration(milliseconds: 280);

  /// A page of content giving way to the next (the Sleep page's nights).
  static const page = Duration(milliseconds: 420);

  /// A number counting from one night's value to the next.
  static const count = Duration(milliseconds: 700);

  /// A chart drawing itself in from the left.
  static const grow = Duration(milliseconds: 650);

  /// The Today sea's frame step: ~15 fps is plenty for slow water. Ambient,
  /// so it stops under reduced motion (see SukunSea).
  static const seaFrame = Duration(milliseconds: 66);

  /// One live-guide step's dim fading in, linearly (owner, 2026-11-14: 800 ms). The
  /// placeholders are there at once; only the dim ramps. Gated by reduced motion
  /// like the rest (the guide then shows the finished state at once).
  static const reveal = Duration(milliseconds: 800);

  /// Minimum interval between live-guide plans during page animations.
  /// Reduced motion removes the throttle as well as the reveal animation.
  static const guidePulse = Duration(milliseconds: 1600);
  static void configureGuidePulse(AnimationController clock, {required bool enabled}) {
    clock.duration = guidePulse;
    if (enabled) {
      if (!clock.isAnimating) clock.repeat();
    } else {
      clock.stop();
      clock.value = .25; // value 1, without a visible pulse
    }
  }

  static const guidePlanInterval = Duration(milliseconds: 50);

  /// The guide's auto-scroll to a target that is off screen (owner, round 4: ~600 ms,
  /// ease-in-out). Passed through [motion], so reduced motion jumps.
  static const guideScroll = Duration(milliseconds: 600);

  static const guideOpenSettle = Duration(milliseconds: 380);

  /// The longest a pulse-only frame (nothing but the placeholder pulse asked for it) goes
  /// without the guide re-reading the page. Anything the guide hears about (a scroll, a
  /// pointer, a run or route change, another animation) re-reads at once; this only
  /// bounds how late a silent change (late data landing) is noticed while the pulse runs.
  static const guidePulsePlanInterval = Duration(milliseconds: 150);

  /// The session clock. A live workout counts REAL seconds, so this is the one
  /// duration that must NOT pass through [motion] — reduced motion silences
  /// animation, it does not stop time. It lives here because theme.dart is the
  /// only file allowed to write a `Duration(…)`, and a screen inventing its own
  /// tick is how thirteen ungated tickers happened last time.
  static const tick = Duration(seconds: 1);

  /// One full breath cycle for the paced-breathing ring — 5 s in, 5 s out is
  /// the pace the breathing session already uses. The PHASE is still owned by
  /// the screen (see `BreathRing.t`); this is only how long a cycle lasts, and
  /// the screen must not start it at all when [enabled] is false.
  static const breath = Duration(seconds: 5);

  /// One pulse of the ECG capture screen's contact rings. Phase is owned by
  /// the screen (like [breath]); nothing runs when [enabled] is false.
  static const ecgPulse = Duration(seconds: 2);

  /// The ECG live-preview repaint cadence: incoming packets only mark the
  /// ring dirty, and the screen's clock repaints at most this often.
  static const ecgPreviewTick = Duration(milliseconds: 100);
}

/// Collapse [d] to zero when the user has asked for reduced motion. Every
/// `AnimatedFoo`, `AnimationController` and implicit transition in lib/ui2
/// takes its duration from here.
Duration motion(BuildContext c, Duration d) =>
    Motion.enabled(c) ? d : Duration.zero;

/// The animated-progress form: returns `1` (finished) instead of `t` when
/// motion is off, so a chart that draws itself in still ends up fully drawn.
double animate(BuildContext c, double t) => Motion.enabled(c) ? t : 1;

/// The motion gate for `showModalBottomSheet`, which takes an [AnimationStyle]
/// rather than reading [ThemeData.pageTransitionsTheme] like a route does.
/// Null keeps the platform default; [AnimationStyle.noAnimation] cuts straight
/// to the open sheet.
AnimationStyle? sheetMotion(BuildContext c) =>
    Motion.enabled(c) ? null : AnimationStyle.noAnimation;

/// True once the user's text scale has passed the point where a card's header
/// can no longer be one line. The number is not a device class — it is where
/// `label · value · unit` stops fitting a phone's width — and it is shared so
/// that every card that has to restack does it at the same moment.
bool bigText(BuildContext c) => MediaQuery.textScalerOf(c).scale(1) > 1.3;

/// Reduced motion has to reach the NAVIGATOR, not only the widgets inside it.
/// `TransitionRoute` builds its controller straight from `transitionDuration`
/// and never asks whether animations are disabled, so before this every push
/// slid at full duration for exactly the people who turned the setting on —
/// and a full-screen slide is the most nauseogenic thing the app does.
///
/// Sheets and dialogs do not consult a theme at all; those pass
/// `AnimationStyle.noAnimation` at their call sites.
class _Gated extends PageTransitionsBuilder {
  /// Whatever the SDK ships for this platform — taken from the default theme
  /// rather than named here, so the app keeps the native transition and this
  /// gate does not quietly become a second opinion about what it should be.
  final PageTransitionsBuilder inner;
  const _Gated(this.inner);

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext c,
      Animation<double> animation, Animation<double> secondary, Widget child) {
    if (!Motion.enabled(c)) return child;
    return inner.buildTransitions(route, c, animation, secondary, child);
  }
}

ThemeData buildTheme(Brightness b) {
  final p = P(b == Brightness.dark);
  return ThemeData(
    brightness: b,
    scaffoldBackgroundColor: p.bg,
    colorScheme:
        ColorScheme.fromSeed(seedColor: C.champagne, brightness: b, surface: p.card),
    fontFamily: '.SF Pro Text',
    fontFamilyFallback: const ['Manrope'],
    splashFactory: NoSplash.splashFactory,
    highlightColor: const Color(0x00000000),
    // FigCraft: text actions are small heavy chips in the champagne accent.
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: p.on(C.champagne),
        backgroundColor: p.wash(C.champagne, strength: .9),
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: S.x4, vertical: S.x2),
        textStyle: const TextStyle(
            fontFamily: '.SF Pro Text', fontFamilyFallback: ['Manrope'], fontSize: 12.5,
            fontWeight: FontWeight.w800),
      ),
    ),
    pageTransitionsTheme: PageTransitionsTheme(builders: {
      for (final e in const PageTransitionsTheme().builders.entries)
        e.key: _Gated(e.value),
    }),
  );
}

/// ── OBSERVATORY ── the night-sky instrument look (FigCraft design, 2026-11-30)
///
/// Every page is lit by the part of the sky it is about: a soft aurora of the
/// page's accent at the top over deep ink, stars, and frosted glass panels with
/// a bright top rim. These are the only pigments and radii the Observatory
/// widgets in observatory.dart spend.
class O {
  static const ink0 = Color(0xFF05070D);
  static const night = Color(0xFF0A1020);
  static const pearl = Color(0xFFF3EDE2);
  static const ember = Color(0xFFFF9A4A);
  static const emberDeep = Color(0xFFFF7A3A);
  static const emberLight = Color(0xFFFFB36B);
  static const onGold = Color(0xFF1A1408);
  static const onEmber = Color(0xFF1A0E05);
  static const star = Color(0xFFFFFFFF);
  // Real star colours, by their temperature (owner: stars like real ones).
  static const starBlue = Color(0xFFCFDBFF);
  static const starWarm = Color(0xFFFFF1DC);
  static const starOrange = Color(0xFFFFD3A6);
  static const starGlow = Color(0xFFBFD4FF);
  static const clear = Color(0x00000000);
  static const lightGlassFill = Color(0x9EFFFFFF);
  static const lightGlassRim = Color(0xFFFFFFFF);
  static const lightGlassStrong = Color(0xCCFFFFFF);
  static const lightGlassEdge = Color(0x1A1B2233);
  static const clearLightTop = Color(0x52FFFFFF);
  static const clearLightBottom = Color(0x2EFFFFFF);
  static const clearLightEdge = Color(0x80FFFFFF);
  static const clearDarkTop = Color(0x24FFFFFF);
  static const clearDarkBottom = Color(0x0FFFFFFF);
  static const clearDarkEdge = Color(0x33FFFFFF);
  /// The selected tab's pill: white 12 % by night, ink 7 % by day.
  static const tabPill = Color(0x2EFFFFFF);
  /// The App Store-style tab bar glass: a clear tint over a real blur.
  static const barTop = Color(0x29FFFFFF);
  static const barBottom = Color(0x12FFFFFF);
  static const barTopLight = Color(0xD9FFFFFF);
  static const barBottomLight = Color(0xB3FFFFFF);
  /// Night water below the horizon on Today (FigCraft: #1A1830 → #080A14).
  static const waterTop = Color(0xEB1A1830);
  static const waterBottom = Color(0xF5080A14);
  /// The sea's deep colour by day and at dawn or sunset, and the glint of the
  /// sun on it (the moon's is [pearl]).
  static const seaDay = Color(0xFF3B78AE);
  static const seaDusk = Color(0xFF223052);
  static const sunGlint = Color(0xFFFFDCA6);
  static const sunsetRed = Color(0xFFFF8A5C);
  // The sun high in the sky: white-hot core, pale gold edge, warm halo.
  static const sunCore = Color(0xFFFFFBEE);
  static const sunEdge = Color(0xFFFFE3A0);
  static const sunHalo = Color(0xFFFFE7B8);
  // The low sun on the sea: gold top, deep orange body, red-orange foot.
  static const sunLowTop = Color(0xFFFFD36B);
  static const sunLowMid = Color(0xFFFFA23A);
  static const sunLowFoot = Color(0xFFFF6A1F);
  // The original Sukun's sleep pills: soft sage, lit from above.
  /// A rainy day's grey over the sky.
  static const rainGrey = Color(0xFF6E7A8A);
  static const sageTop = Color(0xFFC6D6C4);
  static const sageBottom = Color(0xFF7F9A86);
  static const cloudRose = Color(0xFFE59A9A);
  // A real sunset over the sea, top to bottom.
  static const duskZenith = Color(0xFF1E2A5A);
  static const duskViolet = Color(0xFF5E4A84);
  static const duskRose = Color(0xFFC46E7E);
  static const duskOrange = Color(0xFFF08A52);
  static const duskGold = Color(0xFFFFC46E);
  static const tabPillLight = Color(0x141B2233);
  /// The selected tab by day (FigCraft #B07A2E).
  static const goldInk = Color(0xFFB07A2E);
  /// The Awake lane: a pale rose, the lightest of the four sleep lanes.
  static const awake = Color(0xFFFFC9D6);

  /// Page backgrounds, top → bottom, per page accent.
  static List<Color> pageGradient(Color accent, bool dark) => dark
      ? [Color.lerp(night, accent, .10)!, ink0, ink0]
      : const [Color(0xFFF7F2EA), Color(0xFFF4EFE6), Color(0xFFF1ECE2)];

  // Glass: white 10 % → 3.5 %, a rim bright at the top, a soft drop shadow.
  static const glassTop = Color(0x1AFFFFFF);
  static const glassBottom = Color(0x09FFFFFF);
  static const glassTopStrong = Color(0x24FFFFFF);
  static const rimTop = Color(0x4DFFFFFF);
  static const rimMid = Color(0x0FFFFFFF);
  static const rimBottom = Color(0x1FFFFFFF);

  static const r20 = BorderRadius.all(Radius.circular(20));
  static const r22 = BorderRadius.all(Radius.circular(22));
  static const r26 = BorderRadius.all(Radius.circular(26));
  static const r30 = BorderRadius.all(Radius.circular(30));
  static const r14 = BorderRadius.all(Radius.circular(14));
  static const r10 = BorderRadius.all(Radius.circular(10));

  /// The frosted panel. [tint] lights it from the top-left with an accent.
  static BoxDecoration glass(bool dark,
      {Color? tint, BorderRadius radius = R.rXl, bool strong = false, bool clear = false}) {
    if (clear) {
      // Today's cards over the sea: clear glass, so the water shows through;
      // a light frost behind it and a bright rim carry the edge.
      return BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark ? const [clearDarkTop, clearDarkBottom] : const [clearLightTop, clearLightBottom],
        ),
        border: Border.all(color: dark ? clearDarkEdge : clearLightEdge, width: 1),
      );
    }
    if (!dark) {
      // No drop shadow: under a see-through panel it shows through as a
      // dark slab. The rim and the fill carry the edge.
      return BoxDecoration(
        color: strong ? lightGlassStrong : lightGlassFill,
        borderRadius: radius,
        // A faint ink hairline: a white rim vanishes on the cream page.
        border: Border.all(color: lightGlassEdge, width: 1),
      );
    }
    return BoxDecoration(
      borderRadius: radius,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          if (tint != null) Color.alphaBlend(tint.withValues(alpha: .13), strong ? glassTopStrong : glassTop)
          else strong ? glassTopStrong : glassTop,
          glassBottom,
        ],
      ),
      border: const GradientBoxBorder(),
    );
  }

  /// The champagne and ember fills used by primary actions and the lit chip.
  static const gold = LinearGradient(
      begin: Alignment.topLeft, end: Alignment.bottomRight,
      colors: [Color(0xFFF6E2B8), Color(0xFFD4A866)]);
  static const emberFill = LinearGradient(
      begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [emberLight, emberDeep]);
  static const sunset = LinearGradient(
      begin: Alignment.topLeft, end: Alignment.bottomRight,
      colors: [Color(0xFFFFB866), Color(0xFFFF7F45), Color(0xFFC94B6A)], stops: [0, .55, 1]);

  static List<BoxShadow> glow(Color c, {double a = .45, double r = 16}) =>
      [BoxShadow(color: c.withValues(alpha: a), blurRadius: r)];
}

/// The glass rim: a hairline that is bright at the top and fades down.
class GradientBoxBorder extends BoxBorder {
  const GradientBoxBorder();
  @override
  BorderSide get top => BorderSide.none;
  @override
  BorderSide get bottom => BorderSide.none;
  @override
  bool get isUniform => true;
  @override
  EdgeInsetsGeometry get dimensions => const EdgeInsets.all(1);
  @override
  ShapeBorder scale(double t) => this;
  @override
  void paint(Canvas canvas, Rect rect,
      {TextDirection? textDirection, BoxShape shape = BoxShape.rectangle, BorderRadius? borderRadius}) {
    final rr = (borderRadius ?? BorderRadius.zero).toRRect(rect).deflate(.5);
    canvas.drawRRect(
        rr,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [O.rimTop, O.rimMid, O.rimBottom],
            stops: [0, .45, 1],
          ).createShader(rect));
  }
}

/// Observatory type: the big serif page titles and numerals.
class FO {
  static const _sf = 'Bodoni 72';
  static const _sfb = ['Sukun Serif', '.SF Pro Text', 'Manrope'];
  static const _tab = [FontFeature.tabularFigures()];
  static const _page = TextStyle(
      fontVariations: [FontVariation('wght', 400), FontVariation('opsz', 40)],
      fontFamily: _sf, fontFamilyFallback: _sfb, fontSize: 40, height: 46 / 40, letterSpacing: -.8);
  static const _pushed = TextStyle(
      fontVariations: [FontVariation('wght', 400), FontVariation('opsz', 30)],
      fontFamily: _sf, fontFamilyFallback: _sfb, fontSize: 30, height: 36 / 30, letterSpacing: -.4);
  static const _section = TextStyle(
      fontVariations: [FontVariation('wght', 400), FontVariation('opsz', 22)],
      fontFamily: _sf, fontFamilyFallback: _sfb, fontSize: 22, height: 26 / 22);
  static const _giant = TextStyle(
      fontVariations: [FontVariation('wght', 300), FontVariation('opsz', 144)],
      fontFamily: _sf, fontFamilyFallback: _sfb, fontSize: 168, height: 1.05,
      fontWeight: FontWeight.w300, letterSpacing: -7, fontFeatures: _tab);
  static const _big = TextStyle(
      fontVariations: [FontVariation('wght', 300), FontVariation('opsz', 112)],
      fontFamily: _sf, fontFamilyFallback: _sfb, fontSize: 112, height: 1.05,
      fontWeight: FontWeight.w300, letterSpacing: -4, fontFeatures: _tab);
  static const _large = TextStyle(
      fontVariations: [FontVariation('wght', 300), FontVariation('opsz', 56)],
      fontFamily: _sf, fontFamilyFallback: _sfb, fontSize: 56, height: 1.1,
      fontWeight: FontWeight.w300, letterSpacing: -1, fontFeatures: _tab);
  static const _mid = TextStyle(
      fontVariations: [FontVariation('wght', 400), FontVariation('opsz', 34)],
      fontFamily: _sf, fontFamilyFallback: _sfb, fontSize: 34, height: 40 / 34,
      letterSpacing: -.4, fontFeatures: _tab);
  static const _unit = TextStyle(
      fontVariations: [FontVariation('wght', 400), FontVariation('opsz', 30)],
      fontFamily: _sf, fontFamilyFallback: _sfb, fontSize: 30, height: 1);
  static const _ui = TextStyle(fontFamily: '.SF Pro Text', fontFamilyFallback: ['Manrope']);
  /// Today, as drawn in FigCraft: the date line, the countdown unit, the
  /// prayer names and times, the Fajr card's title and time.
  static const _date = TextStyle(fontFamily: '.SF Pro Text', fontFamilyFallback: ['Manrope'],
      fontSize: 15, height: 20 / 15, fontWeight: FontWeight.w600);
  static const _unitLg = TextStyle(
      fontVariations: [FontVariation('wght', 400), FontVariation('opsz', 34)],
      fontFamily: _sf, fontFamilyFallback: _sfb, fontSize: 34, height: 1);
  /// The h / m beside a two-part countdown (FigCraft: 28, italic, medium).
  static const _unitSm = TextStyle(
      fontVariations: [FontVariation('wght', 500), FontVariation('opsz', 28)],
      fontFamily: _sf, fontFamilyFallback: _sfb, fontSize: 28, height: 1,
      fontWeight: FontWeight.w500);
  /// A two-part countdown's numerals (FigCraft: 132).
  static const _giantSm = TextStyle(
      fontVariations: [FontVariation('wght', 300), FontVariation('opsz', 132)],
      fontFamily: _sf, fontFamilyFallback: _sfb, fontSize: 132, height: 1.05,
      fontWeight: FontWeight.w300, letterSpacing: -6, fontFeatures: _tab);
  static const _railName = TextStyle(fontFamily: '.SF Pro Text', fontFamilyFallback: ['Manrope'],
      fontSize: 12, height: 16 / 12, fontWeight: FontWeight.w700);
  static const _railTime = TextStyle(
      fontVariations: [FontVariation('wght', 500), FontVariation('opsz', 17)],
      fontFamily: _sf, fontFamilyFallback: _sfb, fontSize: 17, height: 22 / 17,
      fontWeight: FontWeight.w500, fontFeatures: _tab);
  static const _cardTitle = TextStyle(
      fontVariations: [FontVariation('wght', 500), FontVariation('opsz', 19)],
      fontFamily: _sf, fontFamilyFallback: _sfb, fontSize: 19, height: 24 / 19, fontWeight: FontWeight.w500);
  static const _cardTime = TextStyle(
      fontVariations: [FontVariation('wght', 400), FontVariation('opsz', 30)],
      fontFamily: _sf, fontFamilyFallback: _sfb, fontSize: 30, height: 34 / 30, fontFeatures: _tab);
  // The FigCraft component scale.
  static const _rowValue = TextStyle(fontFamily: '.SF Pro Text', fontFamilyFallback: ['Manrope'],
      fontSize: 14, height: 20 / 14, fontWeight: FontWeight.w600);
  static const _rowSub = TextStyle(fontFamily: '.SF Pro Text', fontFamilyFallback: ['Manrope'],
      fontSize: 12, height: 16 / 12, fontWeight: FontWeight.w500);
  static const _cardHead = TextStyle(fontFamily: '.SF Pro Text', fontFamilyFallback: ['Manrope'],
      fontSize: 14, height: 20 / 14, fontWeight: FontWeight.w700);
  static const _cardBody = TextStyle(fontFamily: '.SF Pro Text', fontFamilyFallback: ['Manrope'],
      fontSize: 12.5, height: 18 / 12.5, fontWeight: FontWeight.w500);
  static const _tileLabel = TextStyle(fontFamily: '.SF Pro Text', fontFamilyFallback: ['Manrope'],
      fontSize: 12.5, height: 18 / 12.5, fontWeight: FontWeight.w700);
  static const _tileSub = TextStyle(fontFamily: '.SF Pro Text', fontFamilyFallback: ['Manrope'],
      fontSize: 11.5, height: 16 / 11.5, fontWeight: FontWeight.w600);
  static const _unitBold = TextStyle(fontFamily: '.SF Pro Text', fontFamilyFallback: ['Manrope'],
      fontSize: 12, height: 16 / 12, fontWeight: FontWeight.w700);
  static const _button = TextStyle(fontFamily: '.SF Pro Text', fontFamilyFallback: ['Manrope'],
      fontSize: 14.5, height: 20 / 14.5, fontWeight: FontWeight.w800);
  static const _buttonSoft = TextStyle(fontFamily: '.SF Pro Text', fontFamilyFallback: ['Manrope'],
      fontSize: 13.5, height: 18 / 13.5, fontWeight: FontWeight.w800);
  static const _chip = TextStyle(fontFamily: '.SF Pro Text', fontFamilyFallback: ['Manrope'],
      fontSize: 13, height: 18 / 13, fontWeight: FontWeight.w800);
  static const _chartTitle = TextStyle(fontFamily: '.SF Pro Text', fontFamilyFallback: ['Manrope'],
      fontSize: 15, height: 20 / 15, fontWeight: FontWeight.w700);
  static const _axis = TextStyle(fontFamily: '.SF Pro Text', fontFamilyFallback: ['Manrope'],
      fontSize: 10.5, height: 14 / 10.5, fontWeight: FontWeight.w700);
  static const _tile = TextStyle(
      fontVariations: [FontVariation('wght', 400), FontVariation('opsz', 34)],
      fontFamily: _sf, fontFamilyFallback: _sfb, fontSize: 34, height: 40 / 34, fontFeatures: _tab);
  static const _ringValue = TextStyle(
      fontVariations: [FontVariation('wght', 400), FontVariation('opsz', 26)],
      fontFamily: _sf, fontFamilyFallback: _sfb, fontSize: 26, height: 32 / 26, fontFeatures: _tab);
  static const _vital = TextStyle(
      fontVariations: [FontVariation('wght', 300), FontVariation('opsz', 44)],
      fontFamily: _sf, fontFamilyFallback: _sfb, fontSize: 44, height: 50 / 44,
      fontWeight: FontWeight.w300, fontFeatures: _tab);
  static const _ring16 = TextStyle(fontFamily: '.SF Pro Text', fontFamilyFallback: ['Manrope'],
      fontSize: 16, height: 20 / 16, fontWeight: FontWeight.w800);
  static const _watermark = TextStyle(
      fontVariations: [FontVariation('wght', 300), FontVariation('opsz', 144)],
      fontFamily: _sf, fontFamilyFallback: _sfb, fontSize: 190, height: 1.05,
      fontWeight: FontWeight.w300, letterSpacing: -6, fontFeatures: _tab);
  static const _heroTitle = TextStyle(
      fontVariations: [FontVariation('wght', 400), FontVariation('opsz', 24)],
      fontFamily: _sf, fontFamilyFallback: _sfb, fontSize: 24, height: 30 / 24);
  static const _mon = TextStyle(
      fontVariations: [FontVariation('wght', 400), FontVariation('opsz', 36)],
      fontFamily: _sf, fontFamilyFallback: _sfb, fontSize: 36, height: 42 / 36);
  static const _amLg = TextStyle(fontFamily: '.SF Pro Text', fontFamilyFallback: ['Manrope'],
      fontSize: 18, height: 22 / 18, fontWeight: FontWeight.w800);
  static const _startTitle = TextStyle(
      fontVariations: [FontVariation('wght', 400), FontVariation('opsz', 36)],
      fontFamily: _sf, fontFamilyFallback: _sfb, fontSize: 36, height: 42 / 36);
  static const _small = TextStyle(fontFamily: '.SF Pro Text', fontFamilyFallback: ['Manrope'],
      fontSize: 12, height: 16 / 12, fontWeight: FontWeight.w600);
  static const _tiny11 = TextStyle(fontFamily: '.SF Pro Text', fontFamilyFallback: ['Manrope'],
      fontSize: 11, height: 14 / 11, fontWeight: FontWeight.w700);
  static const _tiny = TextStyle(
      fontFamily: '.SF Pro Text', fontFamilyFallback: ['Manrope'], fontSize: 10.5,
      height: 14 / 10.5, fontWeight: FontWeight.w700, letterSpacing: 1.4);
  /// The stone labels under the Today rings (FigCraft: 9 pt, heavy, spaced).
  static const _micro = TextStyle(
      fontFamily: '.SF Pro Text', fontFamilyFallback: ['Manrope'], fontSize: 9,
      height: 12 / 9, fontWeight: FontWeight.w800, letterSpacing: 1.4);
  static const _tabLabel = TextStyle(
      fontFamily: '.SF Pro Text', fontFamilyFallback: ['Manrope'], fontSize: 10.5,
      height: 14 / 10.5, fontWeight: FontWeight.w600);

  // Live: the chosen font and small-text size (Settings → Font).
  static TextStyle get page => Typo.apply(_page);
  static TextStyle get pushed => Typo.apply(_pushed);
  static TextStyle get section => Typo.apply(_section);
  static TextStyle get giant => Typo.apply(_giant);
  static TextStyle get big => Typo.apply(_big);
  static TextStyle get large => Typo.apply(_large);
  static TextStyle get mid => Typo.apply(_mid);
  static TextStyle get unit => Typo.apply(_unit);
  static TextStyle get ui => Typo.apply(_ui);
  static TextStyle get date => Typo.apply(_date);
  static TextStyle get unitLg => Typo.apply(_unitLg);
  static TextStyle get unitSm => Typo.apply(_unitSm);
  static TextStyle get giantSm => Typo.apply(_giantSm);
  static TextStyle get railName => Typo.apply(_railName);
  static TextStyle get railTime => Typo.apply(_railTime);
  static TextStyle get cardTitle => Typo.apply(_cardTitle);
  static TextStyle get cardTime => Typo.apply(_cardTime);
  static TextStyle get rowValue => Typo.apply(_rowValue);
  static TextStyle get rowSub => Typo.apply(_rowSub);
  static TextStyle get cardHead => Typo.apply(_cardHead);
  static TextStyle get cardBody => Typo.apply(_cardBody);
  static TextStyle get tileLabel => Typo.apply(_tileLabel);
  static TextStyle get tileSub => Typo.apply(_tileSub);
  static TextStyle get unitBold => Typo.apply(_unitBold);
  static TextStyle get button => Typo.apply(_button);
  static TextStyle get buttonSoft => Typo.apply(_buttonSoft);
  static TextStyle get chip => Typo.apply(_chip);
  static TextStyle get chartTitle => Typo.apply(_chartTitle);
  static TextStyle get axis => Typo.apply(_axis);
  static TextStyle get tile => Typo.apply(_tile);
  static TextStyle get ringValue => Typo.apply(_ringValue);
  static TextStyle get vital => Typo.apply(_vital);
  static TextStyle get ring16 => Typo.apply(_ring16);
  static TextStyle get watermark => Typo.apply(_watermark);
  static TextStyle get heroTitle => Typo.apply(_heroTitle);
  static TextStyle get mon => Typo.apply(_mon);
  static TextStyle get amLg => Typo.apply(_amLg);
  static TextStyle get startTitle => Typo.apply(_startTitle);
  static TextStyle get small => Typo.apply(_small);
  static TextStyle get tiny11 => Typo.apply(_tiny11);
  static TextStyle get tiny => Typo.apply(_tiny);
  static TextStyle get micro => Typo.apply(_micro);
  static TextStyle get tab => Typo.apply(_tabLabel);
}
