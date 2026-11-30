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
import '../ui2/sukun/sukun_home.dart' show paintSkyScene, skySceneIsDark;

class SkyArt {
  SkyArt._();

  /// 3:2, the shape iOS shows a picture at when the notification is pressed.
  static const double w = 1200, h = 800;

  static const _gold = Color(0xFFE8CFA0);
  static const _goldDeep = Color(0xFF9A7436);
  static const _serif = 'Bodoni 72';
  static const _serifFallback = ['Sukun Serif', 'Times New Roman'];

  static Future<Directory> _dir() async {
    final d = Directory('${(await getApplicationSupportDirectory()).path}/sky_art');
    if (!d.existsSync()) d.createSync(recursive: true);
    return d;
  }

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
      {FontWeight weight = FontWeight.w400, double spacing = 0, bool shadow = true}) {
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
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, at);
  }

  /// The square of the picture the small banner thumbnail shows, as
  /// fractions: around the sun or moon (set by the last [draw]).
  static Rect thumb = const Rect.fromLTWH(0, 0, 1, 1);

  /// The picture: the sky at [at] with [title] large and [line] under it.
  static Future<Uint8List?> draw(DateTime at, String title, String line, {String eyebrow = 'SUKUN'}) async {
    try {
      final rec = ui.PictureRecorder();
      final c = Canvas(rec, const Rect.fromLTWH(0, 0, w, h));
      final words = Rect.fromLTWH(40, 40, _textWidth(title, line), 300);
      final body = paintSkyScene(c, const Size(w, h), at,
          horizonY: h * .68, bodyR: 74, moon: await _moonImage(at), keepClear: words);
      // A square of the picture's height, centred on the body where it fits,
      // and clear of the words when the body is up beside them.
      final side = h * .62;
      var left = (body.dx - side / 2).clamp(0.0, w - side);
      if (body.dy - side / 2 < words.bottom && left < words.right && words.right + side <= w) left = words.right;
      final top = (body.dy - side / 2).clamp(0.0, h - side);
      thumb = Rect.fromLTWH(left / w, top / h, side / w, side / h);
      // Gold reads on every hour of this sky: bright gold on the dark ones,
      // a deeper gold on the light ones.
      final dark = skySceneIsDark(at);
      final gold = dark ? _gold : _goldDeep;
      _text(c, eyebrow, const Offset(64, 58), 30, gold.withValues(alpha: .9), weight: FontWeight.w600, spacing: 6, shadow: dark);
      _text(c, title, const Offset(60, 98), 132, gold, shadow: dark);
      _text(c, line, const Offset(64, 262), 52, gold.withValues(alpha: .92), shadow: dark);
      final img = await rec.endRecording().toImage(w.toInt(), h.toInt());
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      return png?.buffer.asUint8List();
    } catch (e) {
      debugPrint('[sky-art] draw failed: $e');
      return null;
    }
  }

  /// Draw and keep the picture under [name]; returns its file.
  static Future<File?> keep(String name, DateTime at, String title, String line, {String eyebrow = 'SUKUN'}) async {
    final png = await draw(at, title, line, eyebrow: eyebrow);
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
