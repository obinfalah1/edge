// A phone notification at each of the five prayers (owner, 2026-11-30), each
// with its own switch, apart from the band's buzzes. It carries a picture of
// the app's sky at that prayer (see sky_art.dart).
//
// Armed as one-shots for the next few prayers from the cached prayer day
// (`prayer_day_cache_v1`, the one Today's sky reads), so it fires with the
// app closed and no network. Re-armed on every foreground pass and
// background sync, which keeps it rolling forward.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../state/clock_format.dart';
import '../state/prefs.dart';
import 'notification_event.dart';
import 'notification_service.dart';
import 'sky_art.dart';
import '../widget/widget_service.dart' show WidgetService;

enum PrayerNote {
  fajr('Fajr', 'الفجر'),
  dhuhr('Dhuhr', 'الظهر'),
  asr('Asr', 'العصر'),
  maghrib('Maghrib', 'المغرب'),
  isha('Isha', 'العشاء');

  final String label;
  final String arabic;
  const PrayerNote(this.label, this.arabic);

  String labelIn(bool ar) => ar ? arabic : label;

  String get prefKey => 'prayer_note_on_$name';
}

/// The five switches, live (the settings rows listen to it). All on by
/// default: the owner asked for all five.
class PrayerNoteSettings extends ChangeNotifier {
  PrayerNoteSettings._();
  static final PrayerNoteSettings instance = PrayerNoteSettings._();

  bool isOn(PrayerNote p) => Prefs.getBool(p.prefKey, true);

  void set(PrayerNote p, bool on) {
    Prefs.setBool(p.prefKey, on);
    notifyListeners();
    unawaited(schedulePrayerNotifications());
  }

  bool get anyOn => PrayerNote.values.any(isOn);

  /// The widget's and the notifications' language, apart from the app's
  /// (owner, 2026-11-30). English unless set to Arabic.
  bool get arabic => Prefs.getString(kSkyLangKey, 'en') == 'ar';

  void setArabic(bool ar) {
    Prefs.setString(kSkyLangKey, ar ? 'ar' : 'en');
    notifyListeners();
    // New words: the pictures are drawn again and the notifications re-armed.
    unawaited(schedulePrayerNotifications(drawArt: true, forceArt: true));
    unawaited(WidgetService.setSkyLanguage(ar));
  }
}

const String kSkyLangKey = 'sky_lang';

bool _arabicIn(SharedPreferences sp) => sp.getString(kSkyLangKey) == 'ar';

/// "3:09 م" / "3:09 PM".
String prayerClock(DateTime t, bool ar) {
  if (!ar) return formatClock(t.hour, t.minute);
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  return '$h:${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'ص' : 'م'}';
}

String prayerBody(DateTime t, bool ar) =>
    ar ? '${prayerClock(t, true)} · حان وقت الصلاة' : '${prayerClock(t, false)} · time for prayer';

/// The kept picture's name for a prayer (or 'battery_day'/'battery_night')
/// in a language.
String artName(String base, bool ar) => ar ? '${base}_ar' : base;

/// The next [count] enabled prayers strictly after [now], from [cache]
/// (`yyyy-MM-dd` → prayer → unix seconds).
List<({PrayerNote prayer, DateTime at})> upcomingPrayerNotes(
    Map<String, Map<String, int>> cache, DateTime now, bool Function(PrayerNote) on,
    {int count = NotificationService.maxPrayerNoteSlots}) {
  final out = <({PrayerNote prayer, DateTime at})>[];
  final days = cache.keys.toList()..sort();
  for (final day in days) {
    for (final p in PrayerNote.values) {
      final s = cache[day]?[p.name];
      if (s == null || !on(p)) continue;
      final at = DateTime.fromMillisecondsSinceEpoch(s * 1000);
      if (at.isAfter(now)) out.add((prayer: p, at: at));
    }
  }
  out.sort((a, b) => a.at.compareTo(b.at));
  return out.take(count).toList();
}

Map<String, Map<String, int>> _prayerDays(SharedPreferences sp) {
  final raw = sp.getString('prayer_day_cache_v1');
  if (raw == null || raw.isEmpty) return {};
  try {
    final m = jsonDecode(raw) as Map<String, dynamic>;
    return {
      for (final e in m.entries)
        e.key: {
          for (final f in (e.value as Map<String, dynamic>).entries)
            if (f.value is num) f.key: (f.value as num).toInt(),
        },
    };
  } catch (_) {
    return {};
  }
}

/// Draw the pictures again when they are missing or a few days old, so the
/// sky in them follows the seasons. Only while the app is on screen.
Future<void> refreshPrayerArt(SharedPreferences sp, {DateTime? now, bool force = false}) async {
  final at = now ?? DateTime.now();
  final ar = _arabicIn(sp);
  final last = sp.getInt('prayer_note_art_at_ms') ?? 0;
  if (!force &&
      at.millisecondsSinceEpoch - last < const Duration(days: 3).inMilliseconds &&
      await SkyArt.thumbFor(artName('prayer_isha', ar)) != null) {
    return;
  }
  final days = _prayerDays(sp);
  final today = days[_key(at)] ?? days.values.firstOrNull;
  if (today == null) return;
  for (final p in PrayerNote.values) {
    final s = today[p.name];
    if (s == null) continue;
    var t = DateTime.fromMillisecondsSinceEpoch(s * 1000);
    // Maghrib is the sunset itself: the sun on the sea line, not the night
    // just after it.
    if (p == PrayerNote.maghrib) t = t.subtract(const Duration(minutes: 3));
    await SkyArt.keep(artName('prayer_${p.name}', ar), t, p.labelIn(ar), ar ? 'حان وقت الصلاة' : 'Time for prayer',
        eyebrow: ar ? 'صلاة' : 'PRAYER', rtl: ar);
  }
  // The low-battery picture, by day and by night.
  final noon = DateTime(at.year, at.month, at.day, 12, 30);
  final night = DateTime(at.year, at.month, at.day, 21, 30);
  await SkyArt.keep(artName('battery_day', ar), noon, '', '', battery: true, rtl: ar);
  await SkyArt.keep(artName('battery_night', ar), night, '', '', battery: true, rtl: ar);
  await sp.setInt('prayer_note_art_at_ms', at.millisecondsSinceEpoch);
}

String _key(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Cancel the prayer slots and arm the next prayers. [drawArt]: also redraw
/// the pictures first (foreground only). Never throws.
Future<void> schedulePrayerNotifications({bool drawArt = false, bool forceArt = false, DateTime? now}) async {
  try {
    final sp = await SharedPreferences.getInstance();
    final at = now ?? DateTime.now();
    final ar = _arabicIn(sp);
    if (drawArt) await refreshPrayerArt(sp, now: at, force: forceArt);
    final svc = NotificationService.instance;
    // A background sync may be the first to arm them: the plugin and the
    // time zone must be set up (both no-ops once done).
    await svc.init();
    for (var i = 0; i < NotificationService.maxPrayerNoteSlots; i++) {
      await svc.cancel(NotificationService.idPrayerNoteBase + i);
    }
    // Read from [sp], not Prefs: a background sync may not have Prefs loaded.
    final next = upcomingPrayerNotes(_prayerDays(sp), at, (p) => sp.getBool(p.prefKey) ?? true);
    for (var i = 0; i < next.length; i++) {
      final n = next[i];
      final id = NotificationService.idPrayerNoteBase + i;
      final art = artName('prayer_${n.prayer.name}', ar);
      await svc.scheduleOnce(
        id: id,
        category: NotifCategory.reminders,
        title: n.prayer.labelIn(ar),
        body: prayerBody(n.at, ar),
        at: n.at,
        attachment: await SkyArt.copyFor(art, id),
        thumb: await SkyArt.thumbFor(art),
      );
    }
  } catch (e) {
    debugPrint('[prayer-notes] schedule failed: $e');
  }
}


/// What Settings' test button can send.
enum TestNote {
  fajr('Fajr', PrayerNote.fajr),
  dhuhr('Dhuhr', PrayerNote.dhuhr),
  asr('Asr', PrayerNote.asr),
  maghrib('Maghrib', PrayerNote.maghrib),
  isha('Isha', PrayerNote.isha),
  lowBattery('Low battery', null);

  final String label;
  final PrayerNote? prayer;
  const TestNote(this.label, this.prayer);
}

/// Send one test notification in a few seconds, with its picture drawn
/// fresh. Returns whether it was armed.
Future<bool> sendTestNotification(TestNote which, {DateTime? now}) async {
  final sp = await SharedPreferences.getInstance();
  final at = now ?? DateTime.now();
  final svc = NotificationService.instance;
  final p = which.prayer;
  final ar = _arabicIn(sp);
  if (p == null) {
    final night = SkyArt.sceneIsNight(at);
    final name = artName(night ? 'battery_night' : 'battery_day', ar);
    await SkyArt.keep(name, night ? DateTime(at.year, at.month, at.day, 21, 30) : DateTime(at.year, at.month, at.day, 12, 30), '', '',
        battery: true, rtl: ar);
    return svc.sendTest(
      title: ar ? 'البطارية منخفضة' : 'Low battery',
      body: ar ? 'السوار عند 15%. اشحنه قريبًا. (تجربة)' : 'Your band is at 15%. Charge it soon. (test)',
      attachment: await SkyArt.copyFor(name, NotificationService.idTestNote),
      thumb: await SkyArt.thumbFor(name),
    );
  }
  // Today's time for that prayer, from the same cache the real ones use.
  final s = _prayerDays(sp)[_key(at)]?[p.name];
  final t = s == null ? at : DateTime.fromMillisecondsSinceEpoch(s * 1000);
  final art = artName('prayer_${p.name}', ar);
  await SkyArt.keep(art, p == PrayerNote.maghrib ? t.subtract(const Duration(minutes: 3)) : t, p.labelIn(ar),
      ar ? 'حان وقت الصلاة' : 'Time for prayer',
      eyebrow: ar ? 'صلاة' : 'PRAYER', rtl: ar);
  return svc.sendTest(
    title: p.labelIn(ar),
    body: '${prayerBody(t, ar)} ${ar ? '(تجربة)' : '(test)'}',
    attachment: await SkyArt.copyFor(art, NotificationService.idTestNote),
    thumb: await SkyArt.thumbFor(art),
  );
}
