// Observatory: the shared pieces of the redesign drawn in FigCraft
// (~/claude/edge-sukun-figcraft). A page backdrop lit by its own accent, the
// frosted glass panel, the glowing progress ring and the gold/ember actions.
// Every pigment, size and radius is spent from theme.dart (O, FO, P, C).

import 'skeleton/guide_plot.dart' show GuideDecoration, GuideRing;
import 'dart:math' as math;
import 'dart:ui' as ui show ImageFilter;

import 'package:flutter/material.dart';

import '../sky/sky_clock.dart';
import '../sky/sky_model.dart';
import '../weather/weather.dart';
import 'grammar.dart';
import 'sukun/sukun_home.dart' show SukunSkyBackdrop, paintStars;
import 'theme.dart';

/// The page sky: the same sky as Today, following the time of day (bright
/// morning blue, the sunset ramp, stars at night), with a soft glow of the
/// page's [accent] (and optionally [accent2]) over the top.
class ObsBackdrop extends StatelessWidget {
  final Color accent;
  final Color? accent2;
  final double strength;
  final int seed;
  const ObsBackdrop({super.key, required this.accent, this.accent2, this.strength = 1, this.seed = 5});

  @override
  Widget build(BuildContext c) {
    final p = P.of(c);
    return IgnorePointer(
      child: ListenableBuilder(
        listenable: Listenable.merge([SkyClock.instance, Weather.instance]),
        builder: (c, _) {
          final now = SkyClock.instance.now;
          final sky = SkyModel.state(now, SkyDays.on(now), dark: false);
          // Dawn and sunset are bright skies under a dark theme: a veil of
          // ink keeps them warm but lets grey secondary text read (Today
          // keeps the full sky; its text sits on frosted glass).
          final veil = !sky.light && !sky.isNight;
          return Stack(fit: StackFit.expand, children: [
            SukunSkyBackdrop(sky: sky, sea: false, weather: Weather.instance.now),
            if (veil)
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [O.ink0.withValues(alpha: .45), O.ink0.withValues(alpha: .72)],
                  ),
                ),
              ),
            CustomPaint(painter: _AuroraPainter(accent, accent2, p.dark, strength * .6, seed, sky: false)),
          ]);
        },
      ),
    );
  }
}

class _AuroraPainter extends CustomPainter implements GuideDecoration {
  final Color a;
  final Color? a2;
  final bool dark;
  final double k;
  final int seed;
  /// Paint the page gradient and stars too (false: only the accent glow).
  final bool sky;
  _AuroraPainter(this.a, this.a2, this.dark, this.k, this.seed, {this.sky = true});

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    if (sky) {
      canvas.drawRect(
          r,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: O.pageGradient(a, dark),
              stops: const [0, .5, 1],
            ).createShader(r));
    }
    final top = math.min(size.height, 560.0);
    void blob(Offset c, double rx, double ry, Color col, double alpha) {
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.scale(1, ry / rx);
      canvas.translate(-c.dx, -c.dy);
      canvas.drawCircle(
          c,
          rx,
          Paint()
            ..shader = RadialGradient(colors: [col.withValues(alpha: alpha), col.withValues(alpha: 0)])
                .createShader(Rect.fromCircle(center: c, radius: rx)));
      canvas.restore();
    }

    final alpha = (dark ? .38 : .16) * k;
    blob(Offset(size.width * .36, top * -.02), size.width * .78, top * .52, a, alpha);
    if (a2 != null) blob(Offset(size.width * .92, top * .08), size.width * .46, top * .36, a2!, alpha * .7);
    if (!dark || !sky) return;
    paintStars(canvas, size, 1, seed: seed, count: 110, bottom: math.min(size.height, 900) * .9);
  }

  @override
  bool shouldRepaint(_AuroraPainter o) => o.a != a || o.a2 != a2 || o.dark != dark || o.k != k;
}

/// A page that sits on its own aurora (pushed screens: Alarm, Settings,
/// Recovery, Your day). Tabs get theirs from the shell.
class ObsPage extends StatelessWidget {
  final Color accent;
  final Color? accent2;
  final Widget child;
  const ObsPage({super.key, required this.accent, this.accent2, required this.child});

  @override
  Widget build(BuildContext c) => Stack(children: [
        Positioned.fill(child: ObsBackdrop(accent: accent, accent2: accent2)),
        child,
      ]);
}

/// A frosted glass panel.
class Glass extends StatelessWidget {
  final Widget child;
  final EdgeInsets pad;
  final Color? tint;
  final BorderRadius radius;
  final bool strong;
  const Glass({super.key, required this.child, this.pad = const EdgeInsets.all(S.x4), this.tint,
      this.radius = R.rXl, this.strong = false});

  @override
  Widget build(BuildContext c) => Container(
        padding: pad,
        decoration: O.glass(P.of(c).dark, tint: tint, radius: radius, strong: strong),
        child: child,
      );
}

/// A ring that glows: the Recovery / Strain / Sleep stones.
class GlowRing extends StatelessWidget {
  final double value; // 0..1, or null-ish negative for "learning"
  final Color color;
  final double size;
  final double thick;
  final Widget? child;
  const GlowRing({super.key, required this.value, required this.color, this.size = 46, this.thick = .12, this.child});

  @override
  Widget build(BuildContext c) {
    final v = value.clamp(0, 1).toDouble();
    // A new value sweeps from the old one (a day swiped on Your day); the
    // first showing draws at once.
    return SizedBox.square(
      dimension: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: v, end: v),
        duration: motion(c, Motion.grow),
        curve: Curves.easeOutCubic,
        builder: (c, t, kid) => CustomPaint(
          painter: _GlowRingPainter(t, color, thick, P.of(c).dark ? O.star : P.of(c).ink, P.of(c).dark),
          child: kid,
        ),
        child: Center(child: child),
      ),
    );
  }
}

class _GlowRingPainter extends CustomPainter implements GuideRing {
  @override
  Color get guideLineColor => c;
  final double v, thick;
  final Color c, trackInk;
  final bool dark;
  _GlowRingPainter(this.v, this.c, this.thick, this.trackInk, this.dark);
  @override
  void paint(Canvas canvas, Size s) {
    // [thick] is a share of the radius, as in FigCraft (inner radius 1 − thick).
    final w = s.width / 2 * thick;
    final rect = (Offset.zero & s).deflate(w / 2);
    canvas.drawArc(rect, 0, math.pi * 2, false,
        Paint()..style = PaintingStyle.stroke..strokeWidth = w..color = trackInk.withValues(alpha: dark ? .10 : .16));
    if (v <= 0) return;
    final sweep = math.pi * 2 * v;
    canvas.drawArc(rect, -math.pi / 2, sweep, false,
        Paint()..style = PaintingStyle.stroke..strokeWidth = w..strokeCap = StrokeCap.round
          ..color = c.withValues(alpha: .5)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
    canvas.drawArc(rect, -math.pi / 2, sweep, false,
        Paint()..style = PaintingStyle.stroke..strokeWidth = w..strokeCap = StrokeCap.round..color = c);
  }

  @override
  bool shouldRepaint(_GlowRingPainter o) => o.v != v || o.c != c;
}

/// Spaced capitals over a hero (FAJR IN, TOTAL SLEEP).
class Eyebrow extends StatelessWidget {
  final String text;
  final Color color;
  final TextAlign align;
  const Eyebrow(this.text, this.color, {super.key, this.align = TextAlign.start});
  @override
  Widget build(BuildContext c) => Text(text.toUpperCase(),
      textAlign: align, style: F.eyebrow.copyWith(color: P.of(c).on(color), fontWeight: FontWeight.w700));
}

/// The pill-shaped primary action: gold by default, ember for the alarm.
class GoldButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool ember;
  const GoldButton(this.label, {super.key, this.icon, this.onTap, this.ember = false});

  @override
  Widget build(BuildContext c) {
    final ink = ember ? O.onEmber : O.onGold;
    return Pressable(
      onTap: onTap,
      semanticLabel: label,
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: S.x5, vertical: S.x3),
        decoration: BoxDecoration(
          gradient: ember ? O.emberFill : O.gold,
          borderRadius: R.rPill,
          boxShadow: O.glow(ember ? O.ember : C.champagne, a: .4, r: 24),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 18, color: ink), const SizedBox(width: S.x2)],
          Flexible(
              child: Text(label,
                  textAlign: TextAlign.center,
                  style: FO.button.copyWith(color: ink),
                  maxLines: 2)),
        ]),
      ),
    );
  }
}

/// A [Scaffold] whose body sits on an Observatory aurora of [accent].
class ObsScaffold extends StatelessWidget {
  final Color accent;
  final Color? accent2;
  final Color? backgroundColor;
  final Widget body;
  final Widget? bottomNavigationBar;
  const ObsScaffold({super.key, required this.accent, this.accent2, this.backgroundColor, required this.body,
      this.bottomNavigationBar});

  @override
  Widget build(BuildContext c) => Scaffold(
        backgroundColor: backgroundColor,
        bottomNavigationBar: bottomNavigationBar,
        body: ObsPage(accent: accent, accent2: accent2, child: body),
      );
}

/// The look of an iOS switch for a row whose tap toggles it. The row owns the
/// tap; this only shows the state.
class ObsSwitch extends StatelessWidget {
  final bool on;
  final Color color;
  const ObsSwitch(this.on, {super.key, this.color = C.green});

  @override
  Widget build(BuildContext c) {
    final p = P.of(c);
    return Semantics(
      toggled: on,
      child: AnimatedContainer(
        duration: motion(c, Motion.base),
        width: 51,
        height: 31,
        padding: const EdgeInsets.all(2),
        alignment: on ? Alignment.centerRight : Alignment.centerLeft,
        decoration: BoxDecoration(
          color: on ? color : p.wash(p.ink, strength: .9),
          borderRadius: R.rPill,
          boxShadow: on && p.dark ? O.glow(color, a: .35, r: 10) : null,
        ),
        child: Container(
          width: 27,
          height: 27,
          decoration: BoxDecoration(
            color: C.white,
            shape: BoxShape.circle,
            boxShadow: [BoxShadow(color: p.shadow.withValues(alpha: .25), blurRadius: 4, offset: const Offset(0, 2))],
          ),
        ),
      ),
    );
  }
}


/// The glass sheet that rises from the bottom over the sky, for a page
/// opened by a swipe up (Sleep's full details, Today's Your day). One look
/// and one motion for both (owner, 2026-11-30). [builder] gets the sheet's
/// scroll controller: give it to the list inside so a drag down at its top
/// lowers the sheet.
Future<void> showSkySheet(BuildContext c,
    {required Widget Function(BuildContext, ScrollController) builder}) {
  return showModalBottomSheet<void>(
    context: c,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (sc) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: .92,
      minChildSize: .4,
      maxChildSize: .95,
      builder: (sc, ctl) {
        final p = P.of(sc);
        const top = BorderRadius.vertical(top: Radius.circular(28));
        return ClipRRect(
          borderRadius: top,
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: DecoratedBox(
              decoration: O.glass(p.dark, strong: true, radius: top),
              child: builder(sc, ctl),
            ),
          ),
        );
      },
    ),
  );
}

/// The grab bar at the top of a [showSkySheet].
Widget skySheetHandle(BuildContext c) => Center(
      child: Container(
        width: 40,
        height: 5,
        margin: const EdgeInsets.only(bottom: S.x3),
        decoration: BoxDecoration(color: P.of(c).ink3.withValues(alpha: .4), borderRadius: R.rPill),
      ),
    );
