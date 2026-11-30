// Sukun's Today, inside Edge: the live sky, the next-prayer countdown, the sun
// and moon on their arc, the prayer strip and the Fajr alarm card. Ported from
// the Sukun app (TodayPage.swift / SkyBackdrop.swift); the colours come from
// lib/sky/sky_model.dart, so this file declares no pigment of its own.

import '../skeleton/guide_plot.dart' show GuideDecoration;
import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;
import 'dart:ui' as ui show Image;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../sky/sky_clock.dart' show SkyDays;
import '../../sky/sky_model.dart';
import '../../weather/weather.dart';
import '../theme.dart';
import '../grammar.dart';
import '../observatory.dart';
import 'sky_size.dart';

/// The sky behind the whole Home tab: gradient, stars by night, and the warm
/// glow on the side of the sky where the sun is low.
/// Where the arc's horizon and the sun sit on screen, so the full-page sky
/// can put its brightest colour and the sunset glow exactly on the sea line.
class SkyAnchor {
  final double horizonY, sunX, sunY;
  const SkyAnchor(this.horizonY, this.sunX, this.sunY);
  @override
  bool operator ==(Object other) =>
      other is SkyAnchor && other.horizonY == horizonY && other.sunX == sunX && other.sunY == sunY;
  @override
  int get hashCode => Object.hash(horizonY, sunX, sunY);
}

final skyAnchor = ValueNotifier<SkyAnchor?>(null);

/// How far the page's sky is being swiped sideways (the Sleep page's nights):
/// its clouds sweep by at their own speeds while it moves.
final skyDrift = ValueNotifier<double>(0);

class SukunSkyBackdrop extends StatelessWidget {
  final SkyState sky;
  /// Follow the Today arc's horizon (the full-screen backdrop only).
  final bool anchored;
  /// Paint the sea along the bottom (Today); other pages show sky only.
  final bool sea;
  /// The weather now, for the clouds and a rainy sky; null draws a fair day.
  final WeatherNow? weather;
  const SukunSkyBackdrop({super.key, required this.sky, this.anchored = false, this.sea = true, this.weather});

  @override
  Widget build(BuildContext c) => CustomPaint(
        painter: _SkyPainter(sky, anchored ? skyAnchor : null, sea, weather),
        child: const SizedBox.expand(),
      );
}

class _SkyPainter extends CustomPainter implements GuideDecoration {
  final SkyState sky;
  final ValueNotifier<SkyAnchor?>? anchor;
  final bool sea;
  final WeatherNow? weather;
  _SkyPainter(this.sky, this.anchor, [this.sea = true, this.weather])
      : super(repaint: Listenable.merge([?anchor, skyDrift]));

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    final k = sky.colors;
    final a = anchor?.value;
    final glow = sky.isNight ? 0.0 : sky.horizonGlow;
    if (a == null) {
      canvas.drawRect(
          r,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [k.zenith, k.middle, k.middle, k.horizon.withValues(alpha: 1)],
              stops: const [0, 0.38, 0.62, 1],
            ).createShader(r));
    } else {
      // The horizon colour lands on the sea line; at sunset it runs hot gold.
      final hy = a.horizonY.clamp(80.0, size.height);
      // At sunset the sky runs the real ramp: deep blue overhead, violet,
      // rose, orange, and gold on the sea line.
      Color mix(Color day, Color dusk) => Color.lerp(day, dusk, glow)!;
      final h = size.height;
      canvas.drawRect(
          r,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                mix(k.zenith, O.duskZenith),
                mix(k.middle, O.duskViolet),
                mix(k.middle, O.duskRose),
                mix(k.horizon, O.duskOrange),
                mix(k.horizon, O.duskGold),
                mix(k.horizon, O.duskGold),
              ],
              stops: [0, hy * .3 / h, hy * .58 / h, hy * .82 / h, hy / h, 1],
            ).createShader(r));
    }
    // Stars: fixed positions, fading out as the sky brightens.
    // Stars only at night: a dark-mode morning is dark too, but not starry.
    final starAlpha = sky.isNight ? (1 - sky.daylight * 2.2).clamp(0.0, 1.0) : 0.0;
    if (starAlpha > 0) {
      paintStars(canvas, size, starAlpha, seed: 7, count: 190, bottom: size.height * 0.85);
    }
    // The bottom of the page (behind the tab bar) is the same sea the arc lays
    // from its horizon down.
    // Behind Today the arc draws the sea itself and it moves with the page;
    // a fixed strip here showed as a blue band when the page was pulled.
    if (sea && a == null) {
      final (_, deep) = seaColors(sky);
      final w = Rect.fromLTRB(0, a == null ? size.height * 0.7 : a.horizonY + 40, size.width, size.height);
      canvas.drawRect(w, Paint()..color = deep);
    }
    // Soft clouds at every hour; at sunrise and sunset the lit streaks
    // below take over from them.
    final w = weather;
    // Rain greys the sky a little.
    if (w != null && (w.raining || w.kind == WeatherKind.cloudy || w.kind == WeatherKind.fog)) {
      final grey = w.raining ? .18 + .17 * w.rainStrength : .12;
      canvas.drawRect(r, Paint()..color = (sky.isNight ? O.ink0 : O.rainGrey).withValues(alpha: grey));
    }
    // Clouds follow the real cloud cover (a fair sky without a reading).
    final cover = w?.cloud ?? .45;
    if (glow < .6 || cover > .6) {
      _clouds(canvas, size, a?.horizonY ?? size.height * .62, math.max(1 - glow / .6, cover > .6 ? .7 : 0), cover);
    }
    if (a != null) {
      if (glow > 0.01) _sunset(canvas, size, a, glow);
      return;
    }
    // Sunrise / sunset glow on the low sun's side (rising side on the left).
    if (sky.horizonGlow > 0.01) {
      final glowX = sky.glowAt < 0.5 ? size.width * 0.12 : size.width * 0.88;
      final center = Offset(glowX, size.height * 0.52);
      final g = Paint()
        ..shader = RadialGradient(colors: [
          k.horizon.withValues(alpha: 0.55 * sky.horizonGlow),
          k.horizon.withValues(alpha: 0),
        ]).createShader(Rect.fromCircle(center: center, radius: size.width * 0.75));
      canvas.drawRect(r, g);
    }
  }

  /// Thin drifting clouds above the sea line: white and soft by day, faint
  /// moonlit grey by night. Each is a few blurred puffs, never a hard shape.
  void _clouds(Canvas canvas, Size size, double hy, double k, double cover) {
    if (k <= 0) return;
    final w = size.width;
    final night = sky.isNight;
    final lit = night ? O.pearl : C.white;
    final shade = night ? O.ink0 : sky.colors.middle;
    final rnd = math.Random(41);
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(0, 0, w, hy));
    // More clouds than before, and more again on a cloudy day.
    final count = (5 + 13 * cover).round();
    final drift = skyDrift.value;
    // While swiped, a few more clouds wait off either side to sweep in.
    final extra = drift == 0 ? 0 : 6;
    for (var i = 0; i < count + extra; i++) {
      final cy = hy * (.08 + rnd.nextDouble() * .74);
      final far = rnd.nextDouble();
      final cx = (i < count ? rnd.nextDouble() * w : (i.isEven ? -.6 : 1.1) * w + rnd.nextDouble() * w * .5) +
          drift * (.8 + .9 * far);
      final cw = 110 + rnd.nextDouble() * 170;
      final depth = (cy / hy).clamp(0.0, 1.0); // lower = farther = flatter
      final ch = (14 + rnd.nextDouble() * 16) * (1.2 - depth * .6);
      final alpha = (night ? .10 + .1 * cover : .36 + .3 * cover) * k * (.55 + rnd.nextDouble() * .45);
      for (var j = 0; j < 4; j++) {
        final px = cx + (rnd.nextDouble() - .5) * cw * .7;
        final py = cy + (rnd.nextDouble() - .5) * ch * .5;
        final pw = cw * (.35 + rnd.nextDouble() * .4);
        final ph = ch * (.6 + rnd.nextDouble() * .5);
        // Shaded underside first, then the lit top slightly above it.
        canvas.drawOval(
            Rect.fromCenter(center: Offset(px, py + ph * .25), width: pw, height: ph * .7),
            Paint()
              ..color = shade.withValues(alpha: alpha * (night ? .9 : .35))
              ..maskFilter = MaskFilter.blur(BlurStyle.normal, ph * .45));
        canvas.drawOval(
            Rect.fromCenter(center: Offset(px, py), width: pw, height: ph),
            Paint()
              ..color = lit.withValues(alpha: alpha)
              ..maskFilter = MaskFilter.blur(BlurStyle.normal, ph * .5));
      }
    }
    canvas.restore();
  }

  /// A low sun: a wide warm bloom around it, a hot core, and thin cloud
  /// streaks lit gold on the sun's side and rose further away. Above the sea
  /// line only.
  void _sunset(Canvas canvas, Size size, SkyAnchor a, double glow) {
    final k = sky.colors;
    final hy = a.horizonY;
    final w = size.width;
    final sun = Offset(a.sunX, math.min(a.sunY, hy));
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(0, 0, w, hy + 1));
    void bloom(double rx, double ry, Color col, double alpha) {
      canvas.save();
      canvas.translate(sun.dx, sun.dy);
      canvas.scale(1, ry / rx);
      canvas.drawCircle(
          Offset.zero,
          rx,
          Paint()
            ..blendMode = BlendMode.screen
            ..shader = RadialGradient(colors: [col.withValues(alpha: alpha), col.withValues(alpha: 0)])
                .createShader(Rect.fromCircle(center: Offset.zero, radius: rx)));
      canvas.restore();
    }

    bloom(w * 1.0, w * .42, O.sunsetRed, .55 * glow);
    bloom(w * .5, w * .18, O.sunGlint, .8 * glow);
    bloom(w * .18, w * .07, C.white, .55 * glow);

    final rnd = math.Random(31);
    for (var i = 0; i < 7; i++) {
      final y = hy - 26 - rnd.nextDouble() * 210;
      final cx = rnd.nextDouble() * w;
      final cw = 90 + rnd.nextDouble() * 220;
      final ch = 3 + rnd.nextDouble() * 7;
      final near = (1 - ((cx - sun.dx).abs() / w)).clamp(0.0, 1.0);
      final lit = Color.lerp(Color.lerp(k.middle, O.cloudRose, .6)!, O.sunGlint, near)!;
      canvas.drawOval(
          Rect.fromCenter(center: Offset(cx, y), width: cw, height: ch),
          Paint()
            ..color = lit.withValues(alpha: (.28 + .35 * near) * glow)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
      // A darker top edge: the cloud's shadowed side.
      canvas.drawOval(
          Rect.fromCenter(center: Offset(cx + 6, y - ch * .6), width: cw * .8, height: ch * .7),
          Paint()
            ..color = k.middle.withValues(alpha: .22 * glow)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SkyPainter o) => o.sky != sky || o.anchor != anchor || o.sea != sea || o.weather?.code != weather?.code || o.weather?.cloud != weather?.cloud;
}

/// Where a body sits on the arc: a true half circle standing on the horizon
/// (owner, 2026-11-30). f = 0 rising side (left) … 1 setting side.
class _ArcGeometry {
  final Size size;
  _ArcGeometry(this.size);
  /// The sea line sits a little above the box's foot so more water shows
  /// above the prayer rail (owner, 2026-11-30).
  double get horizonY => size.height - 40;
  double get inset => 6;
  double get radius => math.min((size.width - 2 * inset) / 2, horizonY - 14);
  Offset point(double f) {
    final a = math.pi * f.clamp(0.0, 1.0);
    return Offset(size.width / 2 - radius * math.cos(a), horizonY - radius * math.sin(a));
  }
}

/// Ink for what sits on the top of Today's sky (the date, the countdown).
/// The sky's own ink is picked for its middle band; at dawn and dusk the top
/// is the deep sunrise/sunset blue, so the choice is made against what is
/// really painted there (see _SkyPainter's anchored ramp).
bool skyTopIsDark(SkyState sky) {
  if (sky.isNight) return true;
  final g = sky.horizonGlow;
  final zen = Color.lerp(sky.colors.zenith, O.duskZenith, g)!;
  final mid = Color.lerp(sky.colors.middle, O.duskViolet, g)!;
  final top = Color.lerp(zen, mid, .35)!;
  final lum = top.computeLuminance();
  double ratio(Color a) {
    final l = a.computeLuminance();
    return (math.max(l, lum) + .05) / (math.min(l, lum) + .05);
  }
  return ratio(SkyModel.lightInk) > ratio(SkyModel.darkInk);
}

Color skyTopInk(SkyState sky) => skyTopIsDark(sky) ? SkyModel.lightInk : SkyModel.darkInk;

/// The gold accent for the same place: champagne on a dark top, bronze on a
/// bright one.
Color skyTopAccent(SkyState sky) => skyTopIsDark(sky) ? SkyModel.champagne : sky.accent;

/// The countdown to the next prayer, Sukun's hero.
class SukunCountdown extends StatelessWidget {
  final SkyState sky;
  final String prayer;
  final DateTime at;
  final DateTime now;
  /// A second fact beside the time: "sunrise 6:41" by night, "sunset 5:32" by day.
  final String? note;
  const SukunCountdown(
      {super.key, required this.sky, required this.prayer, required this.at, required this.now, this.note});

  @override
  Widget build(BuildContext c) {
    final left = at.difference(now);
    final h = left.inHours, m = left.inMinutes % 60;
    final ink = skyTopInk(sky);
    Widget unit(String s) => Padding(
        padding: const EdgeInsets.only(left: 4, right: S.x2),
        child: Text(s, style: (h > 0 ? FO.unitSm : FO.unitLg).copyWith(color: ink.withValues(alpha: h > 0 ? 0.5 : 0.55))));
    // FigCraft: one number at 168 pt; hours and minutes at 132 pt, set 24 pt
    // lower in the same 176 pt band, so the line under it never moves.
    final big = (h > 0 ? FO.giantSm : FO.giant).copyWith(color: ink);
    return Semantics(
      label: '$prayer in $h hours $m minutes',
      child: ExcludeSemantics(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${prayer.toUpperCase()} IN',
              style: F.eyebrow.copyWith(color: skyTopAccent(sky), fontWeight: FontWeight.w700)),
          // FigCraft sets the numerals 6 pt left of the text column, so the
          // glyphs (not their box) line up with FAJR IN.
          Container(
            height: MediaQuery.sizeOf(c).height < 840 ? null : 176,
            alignment: Alignment.topLeft,
            padding: EdgeInsets.only(top: h > 0 && MediaQuery.sizeOf(c).height >= 840 ? 24 : 0),
            child: Transform.translate(offset: const Offset(-6, 0), child: ConstrainedBox(
            // A short phone gets a shorter number, so the page still fits.
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(c).height < 840 ? 124 : double.infinity),
            child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                if (h > 0) ...[
                  Text('$h', style: big),
                  unit('h'),
                  Text(m.toString().padLeft(2, '0'), style: big),
                  unit('m'),
                ] else ...[
                  Text('$m', style: big),
                  unit('min'),
                ],
              ],
            ),
          )))),
          Text(
              'at ${TimeOfDay.fromDateTime(at).format(c)}${note == null ? '' : '  ·  $note'}',
              style: F.body.copyWith(color: ink.withValues(alpha: 0.7), fontWeight: FontWeight.w600)),
        ]),
      ),
    );
  }
}

/// The sun (by day) or the moon (by night) on the arch, each with a fading
/// trail behind it and a few dots ahead. No line across the sky.
class SukunSkyArc extends StatelessWidget {
  final SkyState sky;
  final DateTime now;
  /// Where the prayers sit on the path (0 … 1).
  final List<double> marks;
  // No prayer dots on the arc by default (owner, 2026-11-30): Fajr and Isha
  // fall in the dark, so the sun's path could only ever show four of five;
  // the rail under it carries all five.
  const SukunSkyArc({super.key, required this.sky, required this.now, this.marks = const [], this.veil = 0});

  /// 0..1: how much cloud hides the sun or moon (an overcast or rainy sky).
  final double veil;

  /// Previews set the arc's sun and moon size; otherwise the Settings choice.
  @visibleForTesting
  static double? debugSkyArcScale;

  @override
  Widget build(BuildContext c) {
    return ExcludeSemantics(
      child: ValueListenableBuilder(valueListenable: skyBodySize, builder: (c, _, _) => LayoutBuilder(builder: (c, box) {
        final size = Size(box.maxWidth, box.maxHeight);
        final g = _ArcGeometry(size);
        final f = sky.arcProgress;
        final pos = g.point(f);
        final bodySize = (sky.isNight ? 46.0 : 52.0) * (debugSkyArcScale ?? skyBodySize.value.today);
        final Widget body;
        if (sky.isNight) {
          // Moon lit on the side facing the sun (below the horizon on the
          // setting side in the evening, the rising side before dawn).
          final sunBelow = Offset(f < 0.5 ? size.width + 60 : -60, g.horizonY + 90);
          final a = math.atan2(sunBelow.dy - pos.dy, sunBelow.dx - pos.dx);
          final phase = SkyModel.moonPhase(now);
          final waxing = phase < 0.5;
          body = _Halo(
            color: SkyModel.lightInk,
            strength: 0.25 + 0.5 * (1 - (phase - 0.5).abs() * 2),
            size: bodySize,
            child: Transform.rotate(
              angle: a - (waxing ? 0 : math.pi),
              child: litMoon(
                  Image.asset('assets/sky/moon-${SkyModel.moonImageIndex(now).toString().padLeft(2, '0')}.png',
                      width: bodySize, height: bodySize, filterQuality: FilterQuality.high),
                  size: bodySize,
                  sky: Color.lerp(sky.colors.middle, sky.colors.horizon, .5)!),
            ),
          );
        } else {
          // How low and warm the sun is: 0 high and white-gold, 1 a deep
          // orange disc on the sea line.
          final warm = sky.horizonGlow.clamp(0.0, 1.0);
          final near = (1 - (g.horizonY - pos.dy) / 60).clamp(0.0, 1.0) * warm;
          body = SizedBox.square(
            dimension: bodySize * 4,
            child: CustomPaint(painter: _SunPainter(bodySize / 2, warm, near)),
          );
        }
        final tone = sky.isNight ? SkyModel.lightInk : C.champagneDeep;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final box = c.findRenderObject();
          if (box is! RenderBox || !box.attached) return;
          final o = box.localToGlobal(Offset.zero);
          skyAnchor.value = SkyAnchor(o.dy + g.horizonY, o.dx + pos.dx, o.dy + pos.dy);
        });
        return Stack(clipBehavior: Clip.none, children: [
          // The sea: from the horizon down past the bottom of the screen, with
          // slow waves and the sun's or moon's glint on it.
          Positioned(
            left: -S.x16,
            right: -S.x16,
            top: g.horizonY + 1,
            height: 1400,
            child: IgnorePointer(
              child: SukunSea(
                sky: sky,
                glintX: pos.dx + S.x16,
                glint: pos.dy < g.horizonY,
              ),
            ),
          ),
          Positioned.fill(child: CustomPaint(painter: _ArcPainter(g, f, sky.ink, tone, sky.accent, marks))),
          // Only what is above the horizon shows.
          Positioned.fill(
            child: ClipRect(
              clipper: _AboveHorizon(g.horizonY + 2),
              child: Stack(clipBehavior: Clip.none, children: [
                Positioned(
                  left: pos.dx - bodySize * 2,
                  top: pos.dy - bodySize * 2,
                  width: bodySize * 4,
                  height: bodySize * 4,
                  // Cloud dims the sun with opacity (it is all glow), but the
                  // moon is solid: fading it let the stars show through it
                  // (owner, on device). Its cloud is a sky-coloured veil
                  // laid over the disc instead.
                  child: Center(
                    child: sky.isNight
                        ? Stack(alignment: Alignment.center, children: [
                            body,
                            if (veil > 0)
                              Container(
                                width: bodySize,
                                height: bodySize,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: sky.colors.middle.withValues(alpha: .65 * veil.clamp(0.0, 1.0)),
                                ),
                              ),
                          ])
                        : Opacity(opacity: 1 - .65 * veil.clamp(0.0, 1.0), child: body),
                  ),
                ),
              ]),
            ),
          ),
        ]);
      })),
    );
  }
}

class _AboveHorizon extends CustomClipper<Rect> {
  final double y;
  _AboveHorizon(this.y);
  @override
  Rect getClip(Size size) => Rect.fromLTRB(-200, -400, size.width + 200, y);
  @override
  bool shouldReclip(_AboveHorizon o) => o.y != y;
}

/// A soft corona or moonlight halo around a body.
/// The sun as it looks: high in the sky a blinding near-white core with a
/// soft limb and a wide warm bloom; low on the sea a deeper orange disc,
/// redder at the bottom where its light crosses more air, a touch flattened.
class _SunPainter extends CustomPainter implements GuideDecoration {
  final double r, warm, near;
  _SunPainter(this.r, this.warm, this.near);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    Color mix(Color day, Color dusk) => Color.lerp(day, dusk, warm)!;
    void glow(double radius, Color col, double alpha) => canvas.drawCircle(
        c,
        radius,
        Paint()
          ..blendMode = BlendMode.screen
          ..shader = RadialGradient(colors: [col.withValues(alpha: alpha), col.withValues(alpha: 0)])
              .createShader(Rect.fromCircle(center: c, radius: radius)));
    // Atmosphere around it: wide and faint, then tighter and brighter.
    glow(r * 4, mix(O.sunHalo, O.sunLowMid), .32);
    glow(r * 2.2, mix(O.sunCore, O.sunLowTop), .5);
    glow(r * 1.35, mix(C.white, O.sunLowTop), .7 - .3 * warm);

    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.scale(1, 1 - .1 * near);
    final disc = Rect.fromCircle(center: Offset.zero, radius: r);
    // Body: vertical reddening when low, a white-hot centre when high.
    canvas.drawCircle(
        Offset.zero,
        r,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [mix(O.sunCore, O.sunLowTop), mix(O.sunCore, O.sunLowMid), mix(O.sunEdge, O.sunLowFoot)],
          ).createShader(disc));
    canvas.drawCircle(
        Offset.zero,
        r,
        Paint()
          ..shader = RadialGradient(colors: [
            C.white.withValues(alpha: .95 * math.pow(1 - warm, 1.6)),
            C.white.withValues(alpha: .6 * math.pow(1 - warm, 1.6)),
            C.white.withValues(alpha: 0),
          ], stops: const [0, .55, 1])
              .createShader(disc));
    // A soft limb rather than a hard outline.
    canvas.drawCircle(
        Offset.zero,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * .12
          ..color = mix(O.sunEdge, O.sunLowFoot).withValues(alpha: .35)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .08));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SunPainter o) => o.r != r || o.warm != warm || o.near != near;
}

class _Halo extends StatelessWidget {
  final Color color;
  final double strength, size;
  final Widget child;
  const _Halo({required this.color, required this.strength, required this.size, required this.child});

  @override
  Widget build(BuildContext c) => Stack(alignment: Alignment.center, children: [
        Container(
          width: size * 4,
          height: size * 4,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [
              color.withValues(alpha: 0.42 * strength),
              color.withValues(alpha: 0.14 * strength),
              color.withValues(alpha: 0),
            ], stops: const [0.18, 0.4, 1]),
          ),
        ),
        Container(
          decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [
            BoxShadow(color: color.withValues(alpha: 0.6 * strength), blurRadius: size * 0.3),
          ]),
          child: child,
        ),
      ]);
}

class _ArcPainter extends CustomPainter implements GuideDecoration {
  final _ArcGeometry g;
  final double f;
  final Color ink, tone, mark;
  final List<double> marks;
  _ArcPainter(this.g, this.f, this.ink, this.tone, this.mark, this.marks);

  @override
  void paint(Canvas canvas, Size size) {
    // The horizon: a hairline that fades out at both ends.
    final hr = Rect.fromLTWH(0, g.horizonY, size.width, 0.8);
    canvas.drawRect(
        hr,
        Paint()
          ..shader = LinearGradient(colors: [
            ink.withValues(alpha: 0),
            ink.withValues(alpha: 0.3),
            ink.withValues(alpha: 0),
          ]).createShader(hr));
    // The path as a string of pearls: brighter toward the body behind it,
    // faint and even ahead of it.
    const n = 64;
    for (var i = 0; i <= n; i++) {
      final t = i / n;
      if (t < f - 0.015) {
        canvas.drawCircle(g.point(t), 1.3,
            Paint()..color = tone.withValues(alpha: 0.08 + 0.55 * math.pow(t / math.max(f, 0.001), 2.2).toDouble()));
      } else if (t > f + 0.03) {
        canvas.drawCircle(g.point(t), 0.9, Paint()..color = ink.withValues(alpha: 0.26));
      }
    }
    // Small open rings where the prayers sit on the path.
    for (final m in marks) {
      canvas.drawCircle(g.point(m), 3,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..color = mark.withValues(alpha: 0.8));
    }
  }

  @override
  bool shouldRepaint(_ArcPainter o) => o.f != f || o.ink != ink || o.tone != tone || o.marks != marks;
}

/// The five prayers with their times; the next one is marked.
class SukunPrayerStrip extends StatelessWidget {
  final SkyState sky;
  final PrayerDay day;
  final String? next;
  const SukunPrayerStrip({super.key, required this.sky, required this.day, this.next});

  @override
  Widget build(BuildContext c) {
    final ink = sky.ink;
    // Very large text: five rows, name left and time right, the next one lit.
    if (bigText(c)) {
      return _Frost(R.rXl, Container(
        padding: const EdgeInsets.all(S.x1),
        decoration: O.glass(!sky.light, radius: R.rXl, clear: true),
        child: Column(children: [
          for (final (name, t) in day.prayers)
            Semantics(
              label: '$name ${TimeOfDay.fromDateTime(t).format(c)}${name == next ? ', next' : ''}',
              child: ExcludeSemantics(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: S.x3, vertical: S.x2),
                  decoration: name == next ? BoxDecoration(gradient: O.gold, borderRadius: R.rLg) : null,
                  child: Row(children: [
                    Expanded(
                      child: Text(name,
                          style: F.body.copyWith(
                              color: name == next ? O.onGold : ink, fontWeight: FontWeight.w700)),
                    ),
                    Text(_hm(t), style: F.time.copyWith(color: name == next ? O.onGold : ink)),
                  ]),
                ),
              ),
            ),
        ]),
      ));
    }
    // A glass rail; the next prayer is lit like a lantern.
    return _Frost(R.rXl, Container(
      padding: const EdgeInsets.all(S.x1),
      decoration: O.glass(!sky.light, radius: R.rXl, clear: true),
      child: Row(children: [
        for (final (name, t) in day.prayers)
          Expanded(
            child: Semantics(
              label: '$name ${TimeOfDay.fromDateTime(t).format(c)}${name == next ? ', next' : ''}',
              child: ExcludeSemantics(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  decoration: name == next
                      ? BoxDecoration(gradient: O.gold, borderRadius: O.r20, boxShadow: O.glow(C.champagne, a: .45, r: 18))
                      : null,
                  child: Column(children: [
                    Text(name,
                        maxLines: 1,
                        style: FO.railName.copyWith(
                            color: name == next ? O.onGold : ink.withValues(alpha: _past(name) ? 0.74 : 0.92))),
                    const SizedBox(height: 2),
                    Text(_hm(t),
                        style: FO.railTime.copyWith(
                            color: name == next ? O.onGold : ink.withValues(alpha: _past(name) ? 0.74 : 0.92))),
                  ]),
                ),
              ),
            ),
          ),
      ]),
    ));
  }

  /// FigCraft dims the prayers already gone today (before the next one).
  bool _past(String name) {
    final names = [for (final (n, _) in day.prayers) n];
    final i = names.indexOf(name), j = next == null ? -1 : names.indexOf(next!);
    return j > 0 && i >= 0 && i < j;
  }

  static String hm(DateTime t) => _hm(t);
  static String _hm(DateTime t) {
    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    return '$h:${t.minute.toString().padLeft(2, '0')}';
  }
}

/// A glass panel on the sky: a faint fill of the sky's ink and a lit rim.
class SukunGlass extends StatelessWidget {
  final SkyState sky;
  final Widget child;
  final EdgeInsets pad;
  final VoidCallback? onTap;
  final String? semanticLabel;
  final Color? tint;
  const SukunGlass(
      {super.key, required this.sky, required this.child, this.pad = const EdgeInsets.all(S.x4), this.onTap, this.semanticLabel, this.tint});

  @override
  Widget build(BuildContext c) => Pressable(
        onTap: onTap,
        semanticLabel: semanticLabel,
        child: _Frost(
          O.r26,
          Container(
            width: double.infinity,
            padding: pad,
            decoration: O.glass(!sky.light, tint: tint, radius: O.r26, clear: true),
            child: child,
          ),
        ),
      );
}

/// Real glass frosts what moves behind it (the sea's sparkles), so text on
/// it stays readable.
class _Frost extends StatelessWidget {
  final BorderRadius radius;
  final Widget child;
  const _Frost(this.radius, this.child);

  @override
  Widget build(BuildContext c) => ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5), child: child),
      );
}

/// The Fajr alarm card: what the band will do, and whether it has it.
class SukunFajrCard extends StatelessWidget {
  final SkyState sky;
  final bool enabled;
  final DateTime? at;
  final bool onBand;
  final DateTime now;
  final VoidCallback? onTap;
  /// Minutes after Fajr the buzz comes.
  final int? offset;
  /// A prayer buzz holds the band's alarm now; Fajr goes on after it.
  final bool afterPrayer;
  const SukunFajrCard(
      {super.key,
      this.offset,
      this.afterPrayer = false,
      required this.sky,
      required this.enabled,
      required this.at,
      required this.onBand,
      required this.now,
      this.onTap});

  @override
  Widget build(BuildContext c) {
    final ink = sky.ink;
    final when = at;
    final tomorrow = when != null &&
        DateTime(when.year, when.month, when.day)
                .difference(DateTime(now.year, now.month, now.day))
                .inDays ==
            1;
    final status = !enabled
        ? 'Off'
        : onBand
            ? 'On your band${offset == null ? '' : ' · +$offset min'}'
            : afterPrayer
                ? 'Goes on after Isha'
                : 'Not on the band yet${offset == null ? '' : ' · +$offset min'}';
    return SukunGlass(
      sky: sky,
      tint: O.ember,
      pad: const EdgeInsets.fromLTRB(S.x3, 10, 6, S.x2),
      onTap: onTap,
      semanticLabel: 'Fajr alarm, $status${when == null ? '' : ', ${TimeOfDay.fromDateTime(when).format(c)}'}',
      child: ExcludeSemantics(
        child: _fajrLayout(c, ink, when, tomorrow, status),
      ),
    );
  }

  Widget _fajrLayout(BuildContext c, Color ink, DateTime? when, bool tomorrow, String status) {
    // Very large text: the time goes under the title instead of beside it.
    final stacked = MediaQuery.textScalerOf(c).scale(10) > 13;
    final time = enabled && when != null
        ? Column(crossAxisAlignment: stacked ? CrossAxisAlignment.start : CrossAxisAlignment.end, children: [
            Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
              Text(SukunPrayerStrip._hm(when), style: FO.cardTime.copyWith(color: ink)),
              const SizedBox(width: 3),
              Text(when.hour < 12 ? 'AM' : 'PM', style: F.over.copyWith(color: ink.withValues(alpha: 0.6), fontWeight: FontWeight.w700)),
            ]),
            Text(tomorrow ? 'Tomorrow' : 'Today', style: FO.tiny11.copyWith(color: ink.withValues(alpha: 0.5))),
          ])
        : null;
    final title = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Fajr alarm', style: FO.cardTitle.copyWith(color: ink)),
      const SizedBox(height: 2),
      Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: enabled && (onBand || afterPrayer) ? C.green : (enabled ? C.champagne : ink.withValues(alpha: 0.35)),
              boxShadow: enabled && (onBand || afterPrayer) ? O.glow(C.green, a: .8, r: 6) : null),
        ),
        const SizedBox(width: S.x2),
        Flexible(child: Text(status, style: FO.small.copyWith(color: ink.withValues(alpha: 0.62)))),
      ]),
      if (stacked && time != null) ...[
        const SizedBox(height: S.x2),
        FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: time),
      ],
    ]);
    return Row(children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: O.emberFill,
                boxShadow: O.glow(O.ember, a: .5, r: 16)),
            child: const Icon(LucideIcons.alarmClock, size: 21, color: O.onEmber),
          ),
          const SizedBox(width: S.x3),
          Expanded(child: title),
          if (!stacked && time != null) time,
          const SizedBox(width: S.x2),
        ]);
  }
}

/// Sukun's header on the sky: the date and the Hijri date, with Edge's
/// battery line and profile avatar on the right.
class SukunHeader extends StatelessWidget {
  final SkyState sky;
  final DateTime now;
  final String? hijri;
  final Widget? trailing;
  final Widget? battery;
  const SukunHeader({super.key, required this.sky, required this.now, this.hijri, this.trailing, this.battery});

  static const _days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
  static const _months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];

  @override
  Widget build(BuildContext c) {
    // The date sits on the top of the sky, which at dawn and dusk is much
    // darker than the band the sky's own ink is picked for.
    final ink = skyTopInk(sky);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${_days[now.weekday - 1]}, ${now.day} ${_months[now.month - 1]}',
              style: FO.date.copyWith(color: ink.withValues(alpha: 0.9))),
          if (hijri != null)
            Text(hijri!, style: F.title.copyWith(color: skyTopAccent(sky))),
          if (battery != null) ...[const SizedBox(height: S.x1), battery!],
        ]),
      ),
      ?trailing,
    ]);
  }
}

/// The battery pill, as drawn in FigCraft: a glass capsule with a thin mint
/// ring, the percentage, a hairline, and the days left when the forecaster
/// can stand behind a number.
class SukunBatteryPill extends StatelessWidget {
  final SkyState sky;
  final double percent;
  final bool charging;
  /// Days until empty at the measured drain rate; null hides it.
  final double? days;
  const SukunBatteryPill({super.key, required this.sky, required this.percent, required this.charging, this.days});

  @override
  Widget build(BuildContext c) {
    final ink = sky.ink;
    final level = (percent / 100).clamp(0.0, 1.0);
    final tone = charging ? C.champagne : (level < 0.15 ? O.ember : C.green);
    final d = days;
    final dayText = d == null || charging ? null : (d < 1 ? '<1d' : '${d.round()}d');
    return Semantics(
      label: 'Band battery ${percent.round()} percent'
          '${charging ? ', charging' : ''}${dayText == null ? '' : ', about ${d!.round()} days left'}',
      child: ExcludeSemantics(
        child: Container(
          height: 32,
          // FigCraft: 112 pt wide; longer readings ("100%", "12d") still fit.
          constraints: const BoxConstraints(minWidth: 112),
          padding: const EdgeInsets.only(left: 7, right: S.x3),
          decoration: O.glass(!sky.light, radius: R.rPill),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            GlowRing(
              value: level,
              color: tone,
              size: 18,
              thick: .22,
              child: charging ? Icon(LucideIcons.zap, size: 9, color: tone) : null,
            ),
            const SizedBox(width: S.x2),
            Text('${percent.round()}%', style: F.cap.copyWith(color: ink, fontWeight: FontWeight.w700)),
            if (dayText != null) ...[
              Container(
                width: 1,
                height: 14,
                margin: const EdgeInsets.symmetric(horizontal: 6),
                color: ink.withValues(alpha: .2),
              ),
              Text(dayText, style: F.cap.copyWith(color: ink.withValues(alpha: .6), fontWeight: FontWeight.w700)),
            ],
          ]),
        ),
      ),
    );
  }
}

/// The glass surface the pill and the round header button share.
class _GlassShape extends StatelessWidget {
  final SkyState sky;
  final bool circle;
  final Widget child;
  const _GlassShape({required this.sky, required this.circle, required this.child});

  @override
  Widget build(BuildContext c) {
    // Observatory glass, no drop shadow (it shows through as a slab).
    return Container(
      decoration: O.glass(!sky.light, radius: R.rPill, strong: true),
      child: child,
    );
  }
}

/// Sukun's round glass button (settings / profile).
class SukunGlassButton extends StatelessWidget {
  final SkyState sky;
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const SukunGlassButton({super.key, required this.sky, required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext c) => Pressable(
        onTap: onTap,
        semanticLabel: label,
        child: _GlassShape(
          sky: sky,
          circle: true,
          child: SizedBox(width: 44, height: 44, child: Icon(icon, size: 18, color: sky.ink)),
        ),
      );
}

/// Sukun's quiet line under the alarm, carrying Edge's three numbers.
/// Each one opens its own screen.
class SukunMetricsLine extends StatelessWidget {
  final SkyState sky;
  final List<({IconData icon, String value, String label, VoidCallback onTap})> items;
  const SukunMetricsLine({super.key, required this.sky, required this.items});

  @override
  Widget build(BuildContext c) {
    final ink = sky.ink;
    final row = <Widget>[];
    for (var i = 0; i < items.length; i++) {
      final it = items[i];
      if (i > 0) {
        row.add(Padding(
          padding: const EdgeInsets.symmetric(horizontal: S.x2),
          child: Text('·', style: F.head.copyWith(color: ink.withValues(alpha: 0.35))),
        ));
      }
      row.add(Pressable(
        onTap: it.onTap,
        semanticLabel: '${it.label} ${it.value}',
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: S.tap),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(it.icon, size: 17, color: ink.withValues(alpha: 0.75)),
            const SizedBox(width: S.x2),
            Text(it.value, style: F.t2.copyWith(color: ink.withValues(alpha: 0.92))),
          ]),
        ),
      ));
    }
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: row),
    );
  }
}

/// "Your day" with a chevron: the door to everything else that used to live on Home.
class SukunMoreHint extends StatelessWidget {
  final SkyState sky;
  final String label;
  final VoidCallback onTap;
  const SukunMoreHint({super.key, required this.sky, required this.label, required this.onTap});

  @override
  Widget build(BuildContext c) => Pressable(
        onTap: onTap,
        semanticLabel: label,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: S.tap),
          // Text only (owner): full ink and a soft halo of the water's own
          // shade keep it legible over the moving sea without a box.
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            // The water is always darker than the sky, so the label is pale.
            Text(label,
                style: F.cap.copyWith(color: SkyModel.lightInk, fontWeight: FontWeight.w700, shadows: [
                  Shadow(color: O.ink0.withValues(alpha: .5), blurRadius: 6),
                ])),
            const SizedBox(width: S.x1),
            Icon(LucideIcons.chevronDown, size: 15, color: SkyModel.lightInk.withValues(alpha: 0.85)),
          ]),
        ),
      );
}


/// Edge's three numbers as glowing stones beside the countdown: Recovery
/// (mint), Strain (amber), Sleep (periwinkle). Each opens its own screen.
class SukunVitals extends StatelessWidget {
  final SkyState sky;
  /// [value] null = nothing measured: the stone shows the metric's [icon]
  /// in an empty ring and says so, never a dash.
  final List<({String label, String? value, IconData icon, double? fraction, Color color, VoidCallback onTap})> items;
  /// Side by side (very large text) instead of stacked.
  final bool horizontal;
  const SukunVitals({super.key, required this.sky, required this.items, this.horizontal = false});

  @override
  Widget build(BuildContext c) {
    final ink = sky.ink;
    final stones = [
      for (final it in items)
        Pressable(
          onTap: it.onTap,
          semanticLabel: it.value == null ? '${it.label}, no reading yet' : '${it.label} ${it.value}',
          child: Padding(
            padding: const EdgeInsets.only(bottom: S.x3),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              GlowRing(
                value: it.fraction ?? 0,
                color: it.color,
                size: 46,
                thick: .13,
                child: it.value == null
                    ? Icon(it.icon, size: 18, color: ink.withValues(alpha: .45))
                    : FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Padding(
                          padding: const EdgeInsets.all(5),
                          child: Text(it.value!, style: F.cap.copyWith(color: ink, fontWeight: FontWeight.w800)),
                        ),
                      ),
              ),
              const SizedBox(height: 4),
              SizedBox(
                width: 84,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(it.label.toUpperCase(),
                      style: FO.micro.copyWith(color: sky.light ? ink.withValues(alpha: .6) : it.color)),
                ),
              ),
            ]),
          ),
        ),
    ];
    return horizontal
        ? Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: stones)
        : Column(mainAxisSize: MainAxisSize.min, children: stones);
  }
}


/// The sea's colour just under the horizon and its deep colour below.
(Color, Color) seaColors(SkyState sky) {
  if (sky.isNight) {
    // Night water mirrors the night sky: its horizon colour at the line,
    // falling to near-black toward the viewer.
    final deep = Color.lerp(sky.colors.zenith, O.ink0, .55)!;
    return (Color.lerp(sky.colors.horizon, deep, .35)!, deep);
  }
  final glow = sky.horizonGlow;
  final deep = Color.lerp(sky.light ? O.seaDay : O.seaDusk, O.seaDusk, glow)!;
  // Water mirrors the sky at the horizon: at sunset it holds the gold.
  final mirror = Color.lerp(sky.colors.horizon, O.sunGlint, .3 * glow)!;
  return (Color.lerp(mirror, deep, .55 - .1 * glow)!, Color.lerp(deep, O.ink0, .25 * glow)!);
}

/// A slow-moving sea under the horizon: soft wave lines drifting sideways,
/// closer together near the horizon, and a shimmering column of light under
/// the sun or the moon. About 15 frames a second, only while Today is on
/// screen, and still when the platform asks for reduced motion.
class SukunSea extends StatefulWidget {
  final SkyState sky;
  /// Where the body is, across the sea's own width.
  final double glintX;
  /// Whether the body is up (it has a reflection only then).
  final bool glint;
  const SukunSea({super.key, required this.sky, required this.glintX, required this.glint});

  @override
  State<SukunSea> createState() => _SukunSeaState();
}

final _underTest = Platform.environment.containsKey('FLUTTER_TEST');

class _SukunSeaState extends State<SukunSea> with WidgetsBindingObserver {
  // A plain timer at ~15 fps rather than a Ticker: a Ticker asks for a frame
  // on every vsync (60-120 Hz) even when the painter skips most of them,
  // and each of those frames recomposites the frosted glass above the sea.
  Timer? _timer;
  final _t = ValueNotifier<double>(0);
  final _clock = Stopwatch();
  bool _visible = true, _foreground = true;

  void _sync() {
    final on = Motion.enabled(context) && !_underTest && _visible && _foreground;
    if (on && _timer == null) {
      _clock.start();
      _timer = Timer.periodic(Motion.seaFrame, (_) => _t.value = _clock.elapsedMilliseconds / 1000);
    } else if (!on && _timer != null) {
      _timer!.cancel();
      _timer = null;
      _clock.stop();
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _sync();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Off another tab (TickerMode off) the sea stands still.
    _visible = TickerMode.valuesOf(context).enabled;
    _sync();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) => RepaintBoundary(
        child: CustomPaint(
          painter: _SeaPainter(widget.sky, widget.glintX, widget.glint, _t),
          child: const SizedBox.expand(),
        ),
      );
}

/// One fleck of light or shadow on the water, placed once and reused.
class _Fleck {
  final double u, x, len, speed, phase, off;
  final bool dark;
  const _Fleck(this.u, this.x, this.len, this.speed, this.phase, this.off, this.dark);
}

List<_Fleck> _flecks(int seed, int n) {
  final r = math.Random(seed);
  return List.generate(
      n,
      (_) => _Fleck(r.nextDouble(), r.nextDouble(), .5 + r.nextDouble(), r.nextDouble() - .5,
          r.nextDouble() * math.pi * 2, r.nextDouble() + r.nextDouble() - 1, r.nextDouble() < .45));
}

final _ripples = _flecks(11, 460);
final _sparks = _flecks(23, 240);

class _SeaPainter extends CustomPainter implements GuideDecoration {
  final SkyState sky;
  final double glintX;
  final bool glint;
  final ValueNotifier<double> t;
  _SeaPainter(this.sky, this.glintX, this.glint, this.t) : super(repaint: t);

  @override
  void paint(Canvas canvas, Size size) {
    final time = t.value;
    final w = size.width;
    final (top, deep) = seaColors(sky);
    final sunsetK = sky.isNight ? 0.0 : sky.horizonGlow;
    final band = math.min(size.height, 220.0 + 160 * sunsetK);
    final r = Offset.zero & size;
    // Water is brightest at the horizon, where it mirrors the sky, and
    // darkens toward the viewer. At sunrise and sunset it mirrors the sky's
    // ramp upside down and darker: gold on the line, then orange, rose and
    // violet, falling to deep indigo up close.
    Color dim(Color c, double k) => Color.lerp(O.ink0, c, k)!;
    final g = sunsetK;
    final dayStops = [top, Color.lerp(top, deep, .3)!, Color.lerp(top, deep, .55)!, Color.lerp(top, deep, .8)!, deep];
    final duskStops = [dim(O.duskGold, .88), dim(O.duskOrange, .78), dim(O.duskRose, .6), dim(O.duskViolet, .5), deep];
    canvas.drawRect(
        r,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [for (var i = 0; i < 5; i++) Color.lerp(dayStops[i], duskStops[i], g)!],
            stops: [0, band * .08 / size.height, band * .22 / size.height, band * .45 / size.height, band / size.height],
          ).createShader(r));
    // Haze where sea meets sky.
    canvas.drawRect(
        Rect.fromLTWH(0, 0, w, 6),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [sky.colors.horizon.withValues(alpha: sky.isNight ? .25 : .55), sky.colors.horizon.withValues(alpha: 0)],
          ).createShader(Rect.fromLTWH(0, 0, w, 6)));

    final glow = sky.isNight ? 0.0 : sky.horizonGlow;
    // A low sun lays a wide warm sheen on the water under it.
    if (glow > .01 && glint) {
      canvas.save();
      canvas.translate(glintX, 2);
      canvas.scale(1, .22);
      final rad = w * .36;
      canvas.drawCircle(
          Offset.zero,
          rad,
          Paint()
            ..blendMode = BlendMode.plus
            ..shader = RadialGradient(colors: [O.sunGlint.withValues(alpha: .45 * glow), O.sunGlint.withValues(alpha: 0)])
                .createShader(Rect.fromCircle(center: Offset.zero, radius: rad)));
      canvas.restore();
    }

    // The low sun's own reflection: a stretched, broken copy of the disc
    // standing on the sea line, before the glitter path takes over.
    if (glow > .2 && glint) {
      const sunR = 24.0;
      final len = band * .16;
      final rp = Paint()..strokeCap = StrokeCap.round;
      for (var y = 1.0; y < len; y += 2.6) {
        final k = y / len;
        final shimmer = .7 + .3 * math.sin(time * 2.1 + y * .9);
        final half = sunR * (1 - .55 * k) * (.85 + .15 * math.sin(time * 1.3 + y));
        final dx = math.sin(time * .8 + y * .4) * 1.2;
        rp
          ..strokeWidth = 1.6
          ..color = Color.lerp(O.sunLowTop, O.sunLowFoot, k)!.withValues(alpha: (glow - .2) * 1.1 * (1 - k * .7) * shimmer);
        canvas.drawLine(Offset(glintX - half + dx, y), Offset(glintX + half + dx, y), rp);
      }
    }

    // Ripples: small and packed at the horizon, longer and looser up close.
    final lit = sky.isNight ? Color.lerp(sky.colors.horizon, O.pearl, .45)! : Color.lerp(sky.colors.horizon, C.white, .45)!;
    final shade = Color.lerp(deep, O.ink0, .5)!;
    final pt = Paint()..strokeCap = StrokeCap.round;
    for (final f in _ripples) {
      if (f.dark) continue; // no dark lines on the water (owner)
      final depth = f.u * f.u;
      final s = .12 + depth;
      final len = (3 + 30 * s) * f.len;
      final y = 1 + depth * band + math.sin(time * .8 + f.phase) * .5 * s;
      final span = w + len * 2;
      final x = ((f.x * span + time * f.speed * 7 * s) % span + span) % span - len;
      final shimmer = .5 + .5 * math.sin(time * (.5 + f.len * .6) + f.phase);
      pt
        ..strokeWidth = .45 + 1.5 * s
        ..color = f.dark
            ? shade.withValues(alpha: .34 * shimmer * (.5 + .5 * s))
            : lit.withValues(alpha: (sky.isNight ? .16 : .22) * shimmer * (.6 + .4 * s));
      canvas.drawLine(Offset(x, y), Offset(x + len, y), pt);
    }

    if (!glint) return;
    // The path of light under the sun or moon: a soft column, then sparkles
    // that break apart and widen as they come toward the viewer.
    final warm = !sky.isNight;
    final col = warm ? Color.lerp(O.sunGlint, O.sunsetRed, .45 * glow)! : O.pearl;
    canvas.save();
    canvas.translate(glintX, band * (.3 + .08 * glow));
    canvas.scale(1, 3.2 + .8 * glow);
    canvas.drawCircle(
        Offset.zero,
        band * .11,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = RadialGradient(colors: [col.withValues(alpha: warm ? .14 + .06 * glow : .2), col.withValues(alpha: 0)])
              .createShader(Rect.fromCircle(center: Offset.zero, radius: band * .11)));
    canvas.restore();
    final sp = Paint()
      ..strokeCap = StrokeCap.round
      ..blendMode = BlendMode.plus;
    for (final f in _sparks) {
      final d = math.pow(f.u, 1.6).toDouble();
      final spread = 3 + 30 * d;
      final x = glintX + f.off * spread + math.sin(time * .6 + f.phase) * 1.5 * (.3 + d);
      final y = 1 + d * band;
      final len = (2 + 16 * d) * f.len;
      final on = (warm ? .3 : .5) + (warm ? .7 : .5) * math.pow(math.max(0, math.sin(time * (1.4 + f.len) + f.phase)), 3).toDouble();
      final fade = 1 - f.off.abs() * .85;
      final c2 = warm ? Color.lerp(col, O.sunsetRed, d * glow)! : col;
      sp
        ..strokeWidth = .6 + 1.6 * d
        ..color = c2.withValues(alpha: (warm ? .95 : .9) * on * fade * (1 - d * .45));
      canvas.drawLine(Offset(x - len / 2, y), Offset(x + len / 2, y), sp);
    }
  }

  @override
  bool shouldRepaint(_SeaPainter o) => o.sky != sky || o.glintX != glintX || o.glint != glint;
}

/// Rain over Today when it is raining: thin streaks falling across the sky
/// and small rings opening on the sea where drops land. Still under reduced
/// motion (a few still streaks), paused off-screen and in tests.
class SukunRain extends StatefulWidget {
  final double strength; // 0..1
  final bool night;
  const SukunRain({super.key, required this.strength, required this.night});
  @override
  State<SukunRain> createState() => _SukunRainState();
}

class _SukunRainState extends State<SukunRain> with WidgetsBindingObserver {
  Timer? _timer;
  final _t = ValueNotifier<double>(0);
  final _clock = Stopwatch();
  bool _visible = true, _foreground = true;

  void _sync() {
    final on = Motion.enabled(context) && !_underTest && _visible && _foreground;
    if (on && _timer == null) {
      _clock.start();
      _timer = Timer.periodic(Motion.seaFrame, (_) => _t.value = _clock.elapsedMilliseconds / 1000);
    } else if (!on && _timer != null) {
      _timer!.cancel();
      _timer = null;
      _clock.stop();
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _sync();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible = TickerMode.valuesOf(context).enabled;
    _sync();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) => IgnorePointer(
        child: RepaintBoundary(
          child: CustomPaint(
            painter: _RainPainter(_t, widget.strength, widget.night, skyAnchor),
            child: const SizedBox.expand(),
          ),
        ),
      );
}

class _RainPainter extends CustomPainter implements GuideDecoration {
  final ValueNotifier<double> t;
  final double k;
  final bool night;
  final ValueNotifier<SkyAnchor?> anchor;
  _RainPainter(this.t, this.k, this.night, this.anchor) : super(repaint: t);

  @override
  void paint(Canvas canvas, Size size) {
    final time = t.value;
    final rnd = math.Random(5);
    final n = (40 + 110 * k).round();
    final col = (night ? O.pearl : C.white).withValues(alpha: night ? .22 : .38);
    final p = Paint()..color = col..strokeWidth = 1..strokeCap = StrokeCap.round;
    final hy = anchor.value?.horizonY ?? size.height * .62;
    for (var i = 0; i < n; i++) {
      final x0 = rnd.nextDouble() * size.width;
      final speed = 520 + rnd.nextDouble() * 380;
      final len = 10 + rnd.nextDouble() * 14;
      final phase = rnd.nextDouble() * size.height;
      final y = (phase + time * speed) % (size.height + 40) - 20;
      // A slight slant, as rain falls in a little wind.
      final x = (x0 + y * .12) % size.width;
      canvas.drawLine(Offset(x, y), Offset(x - len * .12, y - len), p);
    }
    // Rings on the sea where drops land: each grows and fades.
    final ring = Paint()..style = PaintingStyle.stroke..strokeWidth = .8;
    for (var i = 0; i < (8 + 22 * k).round(); i++) {
      final x = rnd.nextDouble() * size.width;
      final depth = rnd.nextDouble();
      final y = hy + 8 + depth * depth * (size.height - hy - 8);
      final life = (time * (.6 + rnd.nextDouble() * .5) + rnd.nextDouble()) % 1;
      final r = (2 + 10 * life) * (.4 + depth);
      ring.color = col.withValues(alpha: (1 - life) * (night ? .25 : .35));
      canvas.save();
      canvas.translate(x, y);
      canvas.scale(1, .32);
      canvas.drawCircle(Offset.zero, r, ring);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_RainPainter o) => o.k != k || o.night != night;
}

/// The temperature on Today's header: an icon for the weather and the
/// degrees; a tap says the condition in words ("Light rain").
class SukunWeather extends StatefulWidget {
  final SkyState sky;
  final WeatherNow weather;
  final bool fahrenheit;
  const SukunWeather({super.key, required this.sky, required this.weather, this.fahrenheit = false});
  @override
  State<SukunWeather> createState() => _SukunWeatherState();
}

class _SukunWeatherState extends State<SukunWeather> {
  bool _words = false;

  @override
  Widget build(BuildContext c) {
    final w = widget.weather;
    final ink = skyTopInk(widget.sky);
    final night = widget.sky.isNight;
    final icon = switch (w.kind) {
      WeatherKind.clear => night ? LucideIcons.moon : LucideIcons.sun,
      WeatherKind.partly => night ? LucideIcons.cloudMoon : LucideIcons.cloudSun,
      WeatherKind.cloudy => LucideIcons.cloud,
      WeatherKind.fog => LucideIcons.cloudFog,
      WeatherKind.drizzle => LucideIcons.cloudDrizzle,
      WeatherKind.rain => LucideIcons.cloudRain,
      WeatherKind.storm => LucideIcons.cloudLightning,
      WeatherKind.snow => LucideIcons.cloudSnow,
    };
    final deg = widget.fahrenheit ? w.tempC * 9 / 5 + 32 : w.tempC;
    return Pressable(
      onTap: () => setState(() => _words = !_words),
      semanticLabel: '${w.words}, ${deg.round()} degrees',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: S.x1, vertical: S.x1),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 17, color: ink.withValues(alpha: .9)),
          const SizedBox(width: S.x1),
          Text(_words ? '${w.words} · ${deg.round()}°' : '${deg.round()}°',
              style: FO.rowValue.copyWith(color: ink)),
        ]),
      ),
    );
  }
}


/// A real-looking night sky (owner, 2026-11-30): mostly faint stars and a
/// few bright ones (brightness falls off as in the real sky), each with its
/// own temperature (blue-white, white, warm, now and then orange), the
/// brightest with a soft glow, all fading toward the horizon where the air
/// is thickest. Fixed positions per [seed].
void paintStars(Canvas canvas, Size size, double alpha,
    {int seed = 7, int count = 190, double? bottom}) {
  if (alpha <= 0) return;
  final rnd = math.Random(seed);
  final low = bottom ?? size.height;
  final core = Paint();
  final glow = Paint()..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.6);
  for (var i = 0; i < count; i++) {
    final x = rnd.nextDouble() * size.width;
    final y = rnd.nextDouble() * low;
    // Magnitude: u^3 puts most stars at the faint end.
    final u = rnd.nextDouble();
    final m = u * u * u; // 0 faint .. 1 bright
    final t = rnd.nextDouble();
    final col = t < .22
        ? O.starBlue
        : t < .74
            ? O.star
            : t < .93
                ? O.starWarm
                : O.starOrange;
    // Thicker air near the horizon dims them.
    final air = (1 - math.pow(y / low, 3) * .75).toDouble();
    final a = ((.22 + .78 * m) * air * alpha).clamp(0.0, 1.0);
    final r = .45 + 1.25 * m;
    if (m > .45) {
      glow.color = col.withValues(alpha: a * .55);
      canvas.drawCircle(Offset(x, y), r * 2.6, glow);
    }
    core.color = col.withValues(alpha: a);
    canvas.drawCircle(Offset(x, y), r, core);
  }
}


/// The app's sky for [at], painted off screen into [size] (owner,
/// 2026-11-30: notifications that look like the app). The same sky as Today
/// (its sunrise and sunset ramp, clouds and stars), a calm sea from
/// [horizonY] down with the body's glint on it, and the sun or [moon] on its
/// arc, [bodyR] in radius.
///
/// [keepClear] is where the words go: the body moves aside rather than sit
/// on them. Returns where the body was drawn.
Offset paintSkyScene(Canvas canvas, Size size, DateTime at,
    {required double horizonY, required double bodyR, ui.Image? moon, Rect? keepClear, bool drawBody = true}) {
  final sky = SkyModel.state(at, SkyDays.on(at), dark: false);
  // Where the sun or moon is on its arc at [at].
  final f = sky.arcProgress.clamp(0.0, 1.0);
  final rad = math.min(size.width * .38, (horizonY - bodyR - 12) / .92);
  final a = math.pi * f;
  var body = Offset(size.width / 2 - rad * math.cos(a), horizonY - rad * .92 * math.sin(a));
  if (keepClear != null && keepClear.inflate(bodyR * 1.3).contains(body)) {
    // Aside from the words: to their right, or to their left when they are
    // on the right (Arabic).
    body = keepClear.center.dx > size.width / 2
        ? Offset(math.min(body.dx, keepClear.left - bodyR * 2.6), body.dy)
        : Offset(math.max(body.dx, keepClear.right + bodyR * 1.8), body.dy);
  }
  _SkyPainter(sky, ValueNotifier(SkyAnchor(horizonY, body.dx, body.dy)), false).paint(canvas, size);
  // The sea.
  final (top, deep) = seaColors(sky);
  final seaRect = Rect.fromLTRB(0, horizonY, size.width, size.height);
  canvas.drawRect(
      seaRect,
      Paint()
        ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [top, deep])
            .createShader(seaRect));
  // Its glint: broken streaks under the body, narrowing toward the shore.
  if (drawBody && body.dy < horizonY) {
    final glint = sky.isNight ? SkyModel.lightInk : O.sunLowTop;
    // Many short broken flecks, wider and looser toward the shore, softly
    // blurred: water, not a ladder.
    final rnd = math.Random(3);
    final fleck = Paint()..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.4);
    final depth = size.height - horizonY;
    for (var i = 0; i < 90; i++) {
      final t = math.pow(rnd.nextDouble(), 1.4).toDouble();
      final y = horizonY + 3 + t * (depth - 6);
      final spread = bodyR * (.35 + 1.6 * t);
      final x = body.dx + (rnd.nextDouble() * 2 - 1) * spread;
      final w = (4 + rnd.nextDouble() * 26) * (.5 + t);
      fleck.color = glint.withValues(alpha: (.18 + .45 * rnd.nextDouble()) * (1 - .7 * t) * (1 - ((x - body.dx).abs() / (spread + 1)) * .6));
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, y), width: w, height: 1.2 + 1.6 * t), const Radius.circular(2)),
          fleck);
    }
  }
  if (!drawBody) return body;
  // The body, above the sea line only.
  canvas.save();
  canvas.clipRect(Rect.fromLTRB(0, 0, size.width, horizonY + 1));
  if (sky.isNight) {
    canvas.drawCircle(
        body,
        bodyR * 2.2,
        Paint()
          ..shader = RadialGradient(colors: [
            SkyModel.lightInk.withValues(alpha: .28),
            SkyModel.lightInk.withValues(alpha: 0),
          ]).createShader(Rect.fromCircle(center: body, radius: bodyR * 2.2)));
    if (moon != null) {
      canvas.drawImageRect(
          moon,
          Rect.fromLTWH(0, 0, moon.width.toDouble(), moon.height.toDouble()),
          Rect.fromCircle(center: body, radius: bodyR),
          Paint()..filterQuality = FilterQuality.high);
    } else {
      canvas.drawCircle(body, bodyR, Paint()..color = SkyModel.lightInk);
    }
  } else {
    final warm = sky.horizonGlow.clamp(0.0, 1.0);
    final near = (1 - (horizonY - body.dy) / (bodyR * 2.4)).clamp(0.0, 1.0) * warm;
    canvas.save();
    canvas.translate(body.dx - bodyR * 4, body.dy - bodyR * 4);
    _SunPainter(bodyR, warm, near).paint(canvas, Size.square(bodyR * 8));
    canvas.restore();
  }
  canvas.restore();
  return body;
}

/// The ink that reads on [paintSkyScene]'s sky at [at]: whether it is dark.
bool skySceneIsDark(DateTime at) => skyTopIsDark(SkyModel.state(at, SkyDays.on(at), dark: false));


/// The moon with a see-through dark side (owner, 2026-11-30, on device:
/// the dark side should be see-through, with the moon itself showing in it).
/// Layers: a disc of the sky's own colour, so no star shows through; the
/// full moon, faint, so the dark side is the moon's own surface in shadow;
/// and the moon of tonight's phase with only its lit part kept, solid.
Widget litMoon(Widget moon, {required double size, required Color sky, double ghost = .26}) => SizedBox.square(
      dimension: size,
      child: Stack(alignment: Alignment.center, children: [
        Container(decoration: BoxDecoration(shape: BoxShape.circle, color: sky)),
        Opacity(
          opacity: ghost,
          child: Image.asset('assets/sky/moon-15.png', width: size, height: size, filterQuality: FilterQuality.high),
        ),
        ColorFiltered(
          colorFilter: const ColorFilter.matrix([
            1, 0, 0, 0, 0, //
            0, 1, 0, 0, 0, //
            0, 0, 1, 0, 0, //
            // Steep: every lit pixel stays fully solid; only the dark side
            // fades out, leaving the faint full moon under it.
            1.28, 4.29, .43, 0, -30,
          ]),
          child: moon,
        ),
      ]),
    );
