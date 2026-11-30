import 'package:flutter_test/flutter_test.dart';
import 'package:openstrap_edge/notify/notification_service.dart';
import 'package:openstrap_edge/notify/prayer_notifications.dart';

int _u(int d, int h, int m) => DateTime(2026, 11, d, h, m).millisecondsSinceEpoch ~/ 1000;
Map<String, int> _day(int d) => {
      'fajr': _u(d, 5, 19), 'sunrise': _u(d, 6, 41), 'dhuhr': _u(d, 12, 7),
      'asr': _u(d, 15, 9), 'maghrib': _u(d, 17, 32), 'isha': _u(d, 18, 50),
    };

void main() {
  final cache = {'2026-11-22': _day(22), '2026-11-23': _day(23)};

  test('the next five prayers after now, in order, across midnight', () {
    final n = upcomingPrayerNotes(cache, DateTime(2026, 11, 22, 16), (_) => true);
    expect(n.map((e) => e.prayer).toList(),
        [PrayerNote.maghrib, PrayerNote.isha, PrayerNote.fajr, PrayerNote.dhuhr, PrayerNote.asr]);
    expect(n.first.at, DateTime(2026, 11, 22, 17, 32));
    expect(n[2].at, DateTime(2026, 11, 23, 5, 19));
  });

  test('a prayer switched off is skipped; sunrise is never one', () {
    final n = upcomingPrayerNotes(cache, DateTime(2026, 11, 22, 0), (p) => p != PrayerNote.asr);
    expect(n.map((e) => e.prayer), isNot(contains(PrayerNote.asr)));
    expect(n.length, NotificationService.maxPrayerNoteSlots);
  });

  test('the prayer slots may be scheduled; the slot past them may not', () {
    for (var i = 0; i < NotificationService.maxPrayerNoteSlots; i++) {
      expect(NotificationService.maySchedule(NotificationService.idPrayerNoteBase + i), isTrue);
    }
    expect(NotificationService.maySchedule(NotificationService.idPrayerNoteBase + NotificationService.maxPrayerNoteSlots), isFalse);
  });
}
