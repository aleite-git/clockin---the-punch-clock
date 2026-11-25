import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:clockin/controllers/calendar_controller.dart';
import 'package:clockin/controllers/punch_clock_controller.dart';
import 'package:clockin/models/day_summary.dart';
import 'package:clockin/models/time_entry.dart';
import 'package:clockin/repositories/manual_entry_repository.dart';
import 'package:clockin/repositories/punch_clock_repository.dart';
import 'package:clockin/services/sound_service.dart';
import 'package:clockin/services/status_bar_updater.dart';
import 'package:clockin/ui/calendar_screen.dart';
import 'package:clockin/utils/duration_text.dart';

/// Silent stand-in so tests don't create real audio players.
class _FakeSoundService implements SoundService {
  @override
  bool get isMuted => true;
  @override
  Future<void> init() async {}
  @override
  Future<void> playDing() async {}
  @override
  void toggleMute() {}
  @override
  void setMuted(bool muted) {}
  @override
  void dispose() {}
}

/// Wednesday.
final DateTime _today = DateTime(2026, 11, 25, 10);

DateTime _day(int offset) =>
    DateTime(_today.year, _today.month, _today.day + offset);

void main() {
  group('levelFor', () {
    test('applies 2h and 6h thresholds', () {
      expect(levelFor(Duration.zero), DayLevel.none);
      expect(levelFor(const Duration(minutes: 119)), DayLevel.red);
      expect(levelFor(const Duration(hours: 2)), DayLevel.yellow);
      expect(levelFor(const Duration(minutes: 359)), DayLevel.yellow);
      expect(levelFor(const Duration(hours: 6)), DayLevel.green);
    });
  });

  group('parseHoursInput', () {
    test('accepts decimals, commas and h:mm', () {
      expect(parseHoursInput('1.5'), const Duration(minutes: 90));
      expect(parseHoursInput('1,5'), const Duration(minutes: 90));
      expect(parseHoursInput('.25'), const Duration(minutes: 15));
      expect(parseHoursInput('1:30'), const Duration(minutes: 90));
      expect(parseHoursInput(' 2 '), const Duration(hours: 2));
    });

    test('rejects invalid, zero and over 24h', () {
      for (final bad in ['', 'abc', '0', '1:75', '25', '-1']) {
        expect(parseHoursInput(bad), isNull, reason: bad);
      }
    });
  });

  group('countStreakBackFrom', () {
    Future<int> streak(Map<int, int> hoursByOffset) => countStreakBackFrom(
      _day(-1),
      (date) async {
        final offset = date.difference(_day(0)).inDays;
        return Duration(hours: hoursByOffset[offset] ?? 0);
      },
    );

    test('counts consecutive green weekdays', () async {
      // Tue, Mon green; Sun, Sat empty (skipped); Fri green; Thu yellow.
      expect(await streak({-1: 6, -2: 8, -5: 7, -6: 3}), 3);
    });

    test('green weekend days count', () async {
      expect(await streak({-1: 6, -2: 6, -3: 6, -4: 6, -5: 6}), 5);
    });

    test('empty weekday breaks the streak', () async {
      expect(await streak({-2: 8}), 0);
    });
  });

  group('CalendarController', () {
    late PunchClockRepository punchRepository;
    late PunchClockController punchController;
    late CalendarController calendar;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      punchRepository = PunchClockRepository();
      await punchRepository.init();
      punchController = PunchClockController(
        repository: punchRepository,
        statusBarUpdater: NoOpStatusBarUpdater(),
        soundService: _FakeSoundService(),
      );
      calendar = CalendarController(
        punchRepository: punchRepository,
        manualRepository: ManualEntryRepository(),
        punchController: punchController,
        clock: () => _today,
      );
    });

    tearDown(() => calendar.dispose());

    Future<void> track(int offset, Duration duration) {
      final start = _day(offset).add(const Duration(hours: 9));
      return punchRepository.saveEntriesForDate(start, [
        TimeEntry(startTime: start, endTime: start.add(duration)),
      ]);
    }

    test('manual entries add to tracked time and extend streak', () async {
      await track(-1, const Duration(hours: 5));
      await track(-2, const Duration(hours: 6));
      await calendar.initialize();

      expect(calendar.summaryFor(_day(-1))!.level, DayLevel.yellow);
      expect(calendar.streak, 0);

      await calendar.addManualEntry(_day(-1), const Duration(hours: 1), 'Gym');

      final summary = calendar.summaryFor(_day(-1))!;
      expect(summary.total, const Duration(hours: 6));
      expect(summary.manualEntries.single.note, 'Gym');
      expect(calendar.streak, 2);

      await calendar.removeManualEntry(
        _day(-1),
        summary.manualEntries.single.id,
      );
      expect(calendar.summaryFor(_day(-1))!.total, const Duration(hours: 5));
      expect(calendar.streak, 0);
    });

    test('today counts once green but never breaks the streak', () async {
      await track(-1, const Duration(hours: 7));
      await calendar.initialize();
      expect(calendar.streak, 1);

      await calendar.addManualEntry(_day(0), const Duration(hours: 6), '');
      expect(calendar.summaryFor(_day(0))!.level, DayLevel.green);
      expect(calendar.streak, 2);
    });

    test('ignores future days and stops at current month', () async {
      await calendar.initialize();
      await calendar.addManualEntry(_day(1), const Duration(hours: 1), 'x');
      expect(calendar.summaryFor(_day(1)), isNull);

      await calendar.nextMonth();
      expect(calendar.visibleMonth, DateTime(2026, 11));
      await calendar.previousMonth();
      expect(calendar.visibleMonth, DateTime(2026, 10));
    });

    testWidgets('calendar and day dialog fit the app window', (tester) async {
      tester.view.physicalSize = const Size(480, 440);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.runAsync(() async {
        await track(-1, const Duration(hours: 7));
        await calendar.initialize();
        await calendar.addManualEntry(
          _day(-1),
          const Duration(minutes: 30),
          'A fairly long note about a meeting away',
        );
      });

      await tester.pumpWidget(
        MaterialApp(
          home: CalendarScreen(
            calendarController: calendar,
            punchController: punchController,
          ),
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();

      expect(find.text('November 2026'), findsOneWidget);
      expect(find.text('7h 30m'), findsOneWidget);

      await tester.tap(find.text('7h 30m'));
      await tester.pumpAndSettle();
      expect(find.text('ADD OTHER ACTIVITY'), findsOneWidget);
      expect(find.text('Total'), findsOneWidget);
    });
  });
}
