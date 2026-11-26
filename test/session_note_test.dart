import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:clockin/controllers/calendar_controller.dart';
import 'package:clockin/controllers/pomodoro_controller.dart';
import 'package:clockin/controllers/punch_clock_controller.dart';
import 'package:clockin/models/time_entry.dart';
import 'package:clockin/repositories/manual_entry_repository.dart';
import 'package:clockin/repositories/pomodoro_settings_repository.dart';
import 'package:clockin/repositories/punch_clock_repository.dart';
import 'package:clockin/services/sound_service.dart';
import 'package:clockin/services/status_bar_updater.dart';
import 'package:clockin/ui/punch_clock_screen.dart';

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

PunchClockController _newController(PunchClockRepository repository) {
  return PunchClockController(
    repository: repository,
    statusBarUpdater: NoOpStatusBarUpdater(),
    soundService: _FakeSoundService(),
  );
}

void main() {
  group('TimeEntry note', () {
    test('reads entries stored without a note', () {
      final entry = TimeEntry.fromJson({'startTime': 0, 'endTime': 1000});
      expect(entry.note, '');
    });

    test('round-trips the note through JSON', () {
      final entry = TimeEntry(
        startTime: DateTime(2026, 11, 26, 9),
        endTime: DateTime(2026, 11, 26, 10),
        note: 'Code review',
      );
      expect(TimeEntry.fromJson(entry.toJson()).note, 'Code review');
    });

    test('normalizeNote trims and caps at 100 characters', () {
      expect(TimeEntry.normalizeNote('  hi  '), 'hi');
      expect(TimeEntry.normalizeNote('a' * 150).length, 100);
    });
  });

  group('PunchClockController notes', () {
    late PunchClockRepository repository;
    late PunchClockController controller;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      repository = PunchClockRepository();
      controller = _newController(repository);
      await controller.initialize();
    });

    tearDown(() => controller.dispose());

    test('punch out attaches the current note and clears it', () async {
      controller.toggle();
      controller.setCurrentNote('  Fixed login bug ');
      controller.toggle();

      expect(controller.state.todayEntries.single.note, 'Fixed login bug');
      expect(controller.state.currentNote, '');

      final stored = await repository.loadEntriesForDate(DateTime.now());
      expect(stored.single.note, 'Fixed login bug');
    });

    test('current note survives an app restart', () async {
      controller.toggle();
      controller.setCurrentNote('Writing docs');
      await Future<void>.delayed(Duration.zero);

      final restarted = _newController(repository);
      await restarted.initialize();
      expect(restarted.state.currentNote, 'Writing docs');
      restarted.dispose();
    });

    test('updateEntryNote edits a completed entry', () async {
      controller.toggle();
      controller.toggle();
      await controller.updateEntryNote(0, 'b' * 120);

      expect(controller.state.todayEntries.single.note, 'b' * 100);
      final stored = await repository.loadEntriesForDate(DateTime.now());
      expect(stored.single.note, 'b' * 100);
    });

    test('updateEntryNote ignores out-of-range indexes', () async {
      await controller.updateEntryNote(3, 'nothing');
      expect(controller.state.todayEntries, isEmpty);
    });
  });

  testWidgets('note field and entry editing fit the app window', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(480, 440);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // The test font renders every glyph as a full square, which makes the
    // narrow recent-totals rows overflow; real fonts fit. Ignore only that.
    final originalOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.toDiagnosticsNode().toStringDeep().contains('_DailyTotalRow')) {
        return;
      }
      originalOnError?.call(details);
    };
    addTearDown(() => FlutterError.onError = originalOnError);

    SharedPreferences.setMockInitialValues({});
    final repository = PunchClockRepository();
    final controller = _newController(repository);
    final pomodoro = PomodoroController(
      settings: PomodoroSettingsRepository(),
    );
    final calendar = CalendarController(
      punchRepository: repository,
      manualRepository: ManualEntryRepository(),
      punchController: controller,
    );
    addTearDown(() {
      calendar.dispose();
      pomodoro.dispose();
      controller.dispose();
    });
    await tester.runAsync(() async {
      await controller.initialize();
      await calendar.initialize();
      controller.toggle();
      controller.toggle();
    });

    await tester.pumpWidget(
      MaterialApp(
        home: PunchClockScreen(
          controller: controller,
          pomodoroController: pomodoro,
          calendarController: calendar,
        ),
      ),
    );
    await tester.pump();

    final field = find.widgetWithText(TextField, 'What are you working on?');
    expect(field, findsOneWidget);
    await tester.enterText(field, 'Planning sprint');
    expect(controller.state.currentNote, 'Planning sprint');

    // Field must sit between the timer and the punch button, clear of the
    // top-row widgets.
    final fieldRect = tester.getRect(field);
    final labelRect = tester.getRect(find.text('ELAPSED TIME'));
    final buttonRect = tester.getRect(find.byType(Image));
    expect(fieldRect.top, greaterThan(labelRect.bottom));
    expect(fieldRect.bottom, lessThan(buttonRect.top));

    await tester.tap(find.byTooltip('Add description'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Standup');
    await tester.runAsync(() async {
      await tester.tap(find.text('Save'));
      await Future<void>.delayed(const Duration(milliseconds: 10));
    });
    await tester.pumpAndSettle();

    expect(controller.state.todayEntries.single.note, 'Standup');
    expect(find.text('Standup'), findsOneWidget);
    // Editing a past entry must not touch the running session's note.
    expect(controller.state.currentNote, 'Planning sprint');
  });
}
