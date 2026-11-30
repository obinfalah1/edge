// Pictures for notifications, in the app's look (owner, 2026-11-30). iOS
// draws the banner itself, so the look rides in the picture it carries: the
// app's own sky at that hour (sun or moon, sea, clouds, stars), with the
// prayer and its time in gold Bodoni. The banner shows it small on the
// right; a press shows it whole.
//
// Drawn while the app is on screen and kept as files. A notification armed
// later (the band's background sync) reuses the file; iOS takes each
// attachment it is given, so every notification gets its own copy.

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';

import '../sky/sky_model.dart';
import '../sky/sky_clock.dart' show SkyDays;
import '../ui2/sukun/sukun_home.dart' show paintSkyScene, skySceneIsDark;

class SkyArt {
  SkyArt._();

  /// 3:2, the shape iOS shows a picture at when the notification is pressed.
  static const double w = 1200, h = 800;

  static const _gold = Color(0xFFE8CFA0);
  static const _goldDeep = Color(0xFF9A7436);
  static const _serif = 'Bodoni 72';
  // Arabic falls through to the system's Arabic faces.
  static const _serifFallback = ['Sukun Serif', 'SF Arabic', 'Geeza Pro', 'Times New Roman'];

  static Future<Directory> _dir() async {
    final d = Directory('${(await getApplicationSupportDirectory()).path}/sky_art');
    if (!d.existsSync()) d.createSync(recursive: true);
    return d;
  }

  /// Whether [at] is night on the app's sky (picks the night picture).
  static bool sceneIsNight(DateTime at) => SkyModel.state(at, SkyDays.on(at), dark: false).isNight;

  static ui.Image? _moon;
  static Future<ui.Image?> _moonImage(DateTime at) async {
    try {
      final i = SkyModel.moonImageIndex(at).toString().padLeft(2, '0');
      final data = await rootBundle.load('assets/sky/moon-$i.png');
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      return _moon = (await codec.getNextFrame()).image;
    } catch (_) {
      return _moon;
    }
  }

  static double _textWidth(String title, String line) {
    double width(String s, double size) => (TextPainter(
          text: TextSpan(text: s, style: TextStyle(fontFamily: _serif, fontFamilyFallback: _serifFallback, fontSize: size)),
          textDirection: TextDirection.ltr,
        )..layout())
            .width;
    return math.max(width(title, 132), width(line, 52)) + 30;
  }

  static void _text(Canvas c, String s, Offset at, double size, Color color,
      {FontWeight weight = FontWeight.w400, double spacing = 0, bool shadow = true, bool rtl = false}) {
    final tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(
          fontFamily: _serif,
          fontFamilyFallback: _serifFallback,
          fontSize: size,
          fontWeight: weight,
          letterSpacing: spacing,
          color: color,
          shadows: shadow ? const [Shadow(color: Color(0x66000000), blurRadius: 18, offset: Offset(0, 3))] : null,
        ),
      ),
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
    )..layout();
    // Right to left: [at].dx is the right edge.
    tp.paint(c, rtl ? Offset(at.dx - tp.width, at.dy) : at);
  }

  /// The square of the picture the small banner thumbnail shows, as
  /// fractions: around the sun or moon (set by the last [draw]).
  static Rect thumb = const Rect.fromLTWH(0, 0, 1, 1);

  /// The picture: the sky at [at] with [title] large and [line] under it.
  static Future<Uint8List?> draw(DateTime at, String title, String line, {String eyebrow = 'SUKUN', bool rtl = false}) async {
    try {
      final rec = ui.PictureRecorder();
      final c = Canvas(rec, const Rect.fromLTWH(0, 0, w, h));
      final tw = _textWidth(title, line);
      // Arabic sits on the right, English on the left.
      final words = rtl ? Rect.fromLTWH(w - 40 - tw, 40, tw, 300) : Rect.fromLTWH(40, 40, tw, 300);
      final body = paintSkyScene(c, const Size(w, h), at,
          horizonY: h * .68, bodyR: 74, moon: await _moonImage(at), keepClear: words);
      // A square of the picture's height, centred on the body where it fits,
      // and clear of the words when the body is up beside them.
      final side = h * .62;
      var left = (body.dx - side / 2).clamp(0.0, w - side);
      if (body.dy - side / 2 < words.bottom) {
        if (!rtl && left < words.right && words.right + side <= w) left = words.right;
        if (rtl && left + side > words.left && words.left - side >= 0) left = words.left - side;
      }
      final top = (body.dy - side / 2).clamp(0.0, h - side);
      thumb = Rect.fromLTWH(left / w, top / h, side / w, side / h);
      // Gold reads on every hour of this sky: bright gold on the dark ones,
      // a deeper gold on the light ones.
      final dark = skySceneIsDark(at);
      final gold = dark ? _gold : _goldDeep;
      final x = rtl ? w - 64 : 64.0;
      _text(c, eyebrow, Offset(x, 58), 30, gold.withValues(alpha: .9), weight: FontWeight.w600, spacing: rtl ? 0 : 6, shadow: dark, rtl: rtl);
      _text(c, title, Offset(rtl ? w - 60 : 60, 98), 132, gold, shadow: dark, rtl: rtl);
      _text(c, line, Offset(x, 262), 52, gold.withValues(alpha: .92), shadow: dark, rtl: rtl);
      final img = await rec.endRecording().toImage(w.toInt(), h.toInt());
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      return png?.buffer.asUint8List();
    } catch (e) {
      debugPrint('[sky-art] draw failed: $e');
      return null;
    }
  }

  static const _low = Color(0xFFFF5A4E);
  static const _lowDeep = Color(0xFFE2362B);

  /// Low battery: the sky at [at] with a battery drawn on it, nearly empty,
  /// its last sliver red (owner: it should look like a low battery).
  static Future<Uint8List?> drawBattery(DateTime at, {double level = .12, bool rtl = false}) async {
    try {
      final rec = ui.PictureRecorder();
      final c = Canvas(rec, const Rect.fromLTWH(0, 0, w, h));
      paintSkyScene(c, const Size(w, h), at, horizonY: h * .68, bodyR: 74, drawBody: false);
      final dark = skySceneIsDark(at);
      final gold = dark ? _gold : _goldDeep;
      // The battery, on the right, above the sea.
      const bw = 380.0, bh = 180.0;
      final center = Offset(rtl ? w * .30 : w * .72, h * .40);
      final body = Rect.fromCenter(center: center, width: bw, height: bh);
      final shell = RRect.fromRectAndRadius(body, const Radius.circular(40));
      // A soft dark glass behind it so it reads on a bright sky too.
      c.drawRRect(shell, Paint()..color = const Color(0x33000000));
      c.drawRRect(
          shell,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 12
            ..color = gold);
      // The terminal.
      c.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(body.right + 12, center.dy - 34, 22, 68), const Radius.circular(10)),
          Paint()..color = gold);
      // The charge left: a red sliver that glows (a battery drains toward its
      // terminal's far end in either language).
      final inner = body.deflate(26);
      final fill = Rect.fromLTWH(inner.left, inner.top, inner.width * level.clamp(.06, 1.0), inner.height);
      final fr = RRect.fromRectAndRadius(fill, const Radius.circular(18));
      c.drawRRect(fr, Paint()
        ..color = _low.withValues(alpha: .55)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 22));
      c.drawRRect(
          fr,
          Paint()
            ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [_low, _lowDeep])
                .createShader(fill));
      // Its reflection on the sea, faint.
      c.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(center.dx, h * .68 + 40), width: bw * .8, height: 10),
              const Radius.circular(6)),
          Paint()
            ..color = gold.withValues(alpha: .18)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
      final x = rtl ? w - 64 : 64.0;
      _text(c, rtl ? 'السوار' : 'BAND', Offset(x, 58), 30, gold.withValues(alpha: .9), weight: FontWeight.w600, spacing: rtl ? 0 : 6, shadow: dark, rtl: rtl);
      _text(c, rtl ? 'البطارية منخفضة' : 'Low battery', Offset(rtl ? w - 60 : 60, 98), rtl ? 96 : 112, gold, shadow: dark, rtl: rtl);
      _text(c, rtl ? 'اشحن السوار قريبًا' : 'Charge your band soon', Offset(x, 238), 48, gold.withValues(alpha: .92), shadow: dark, rtl: rtl);
      // The thumbnail frames the battery.
      const side = h * .62;
      final left = (center.dx - side / 2 + 10).clamp(0.0, w - side);
      final top = (center.dy - side / 2).clamp(0.0, h - side);
      thumb = Rect.fromLTWH(left / w, top / h, side / w, side / h);
      final img = await rec.endRecording().toImage(w.toInt(), h.toInt());
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      return png?.buffer.asUint8List();
    } catch (e) {
      debugPrint('[sky-art] battery failed: $e');
      return null;
    }
  }

  /// Draw and keep the picture under [name]; returns its file.
  static Future<File?> keep(String name, DateTime at, String title, String line,
      {String eyebrow = 'SUKUN', bool battery = false, bool rtl = false}) async {
    final png = battery ? await drawBattery(at, rtl: rtl) : await draw(at, title, line, eyebrow: eyebrow, rtl: rtl);
    if (png == null) return null;
    try {
      final d = await _dir();
      final f = File('${d.path}/$name.png');
      await f.writeAsBytes(png, flush: true);
      final t = thumb;
      await File('${d.path}/$name.thumb').writeAsString('${t.left},${t.top},${t.width},${t.height}');
      return f;
    } catch (_) {
      return null;
    }
  }

  /// A fresh copy of the kept picture [name] for one notification (iOS takes
  /// the file it is handed). Null when there is none yet.
  static Future<String?> copyFor(String name, int id) async {
    try {
      final d = await _dir();
      final src = File('${d.path}/$name.png');
      if (!src.existsSync()) return null;
      final out = '${d.path}/n_${id}_${DateTime.now().microsecondsSinceEpoch}.png';
      await src.copy(out);
      return out;
    } catch (_) {
      return null;
    }
  }

  /// The thumbnail square kept with the picture [name], as fractions.
  static Future<Rect?> thumbFor(String name) async {
    try {
      final f = File('${(await _dir()).path}/$name.thumb');
      if (!f.existsSync()) return null;
      final v = (await f.readAsString()).split(',').map(double.parse).toList();
      return Rect.fromLTWH(v[0], v[1], v[2], v[3]);
    } catch (_) {
      return null;
    }
  }
}
