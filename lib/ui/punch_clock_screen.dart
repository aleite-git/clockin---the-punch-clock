import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../controllers/calendar_controller.dart';
import '../controllers/pomodoro_controller.dart';
import '../controllers/punch_clock_controller.dart';
import '../models/punch_clock_state.dart' show DailyTotal;
import '../models/time_entry.dart';
import 'calendar_screen.dart';
import 'pomodoro_timer.dart';

/// Main screen for the punch clock app.
class PunchClockScreen extends StatelessWidget {
  final PunchClockController controller;
  final PomodoroController pomodoroController;
  final CalendarController calendarController;

  const PunchClockScreen({
    super.key,
    required this.controller,
    required this.pomodoroController,
    required this.calendarController,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (!controller.isInitialized) {
          return const Center(
            child: CupertinoActivityIndicator(),
          );
        }

        final state = controller.state;
        final elapsed = state.elapsed;
        final punchedIn = state.punchedIn;
        final entries = state.todayEntries;
        final totalToday = state.totalToday;
        final recentDailyTotals = state.recentDailyTotals;

        return Scaffold(
          backgroundColor: const Color(0xFFF5F5F7),
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  // Left panel: Time entries list
                  SizedBox(
                    width: 100,
                    child: _EntriesPanel(
                      entries: entries,
                      totalToday: totalToday,
                      recentDailyTotals: recentDailyTotals,
                    ),
                  ),

                  const SizedBox(width: 12),

                  // Right panel: Timer and controls
                  Expanded(
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: _ControlsPanel(
                            elapsed: elapsed,
                            punchedIn: punchedIn,
                            isMuted: controller.isMuted,
                            onToggle: controller.toggle,
                            onReset: controller.reset,
                            onToggleMute: controller.toggleMute,
                          ),
                        ),

                        // Top-left: streak and calendar link
                        Positioned(
                          top: 12,
                          left: 12,
                          child: StreakLink(
                            calendarController: calendarController,
                            punchController: controller,
                          ),
                        ),

                        // Top-right: pomodoro timer
                        Positioned(
                          top: 10,
                          right: 12,
                          child: PomodoroTimer(controller: pomodoroController),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Left panel showing list of completed time entries and recent daily totals.
class _EntriesPanel extends StatelessWidget {
  final List<TimeEntry> entries;
  final Duration totalToday;
  final List<DailyTotal> recentDailyTotals;

  const _EntriesPanel({
    required this.entries,
    required this.totalToday,
    required this.recentDailyTotals,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          // Header
          Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: Color(0xFFE5E5EA)),
              ),
            ),
            child: const Center(
              child: Text(
                'TODAY',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF8E8E93),
                  letterSpacing: 1,
                ),
              ),
            ),
          ),

          // Today's entries breakdown
          Expanded(
            flex: 2,
            child: entries.isEmpty
                ? const Center(
                    child: Text(
                      '—',
                      style: TextStyle(
                        fontSize: 12,
                        color: Color(0xFFC7C7CC),
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    itemCount: entries.length,
                    itemBuilder: (context, index) {
                      return _EntryRow(entry: entries[index]);
                    },
                  ),
          ),

          // Today's total
          Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: const BoxDecoration(
              border: Border(
                top: BorderSide(color: Color(0xFFE5E5EA)),
              ),
            ),
            child: Center(
              child: Text(
                _formatDuration(totalToday),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  fontFeatures: [FontFeature.tabularFigures()],
                  color: Color(0xFF1D1D1F),
                ),
              ),
            ),
          ),

          // Recent days section
          if (recentDailyTotals.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.symmetric(vertical: 6),
              decoration: const BoxDecoration(
                border: Border(
                  top: BorderSide(color: Color(0xFFE5E5EA)),
                ),
              ),
              child: const Center(
                child: Text(
                  'RECENT (7D)',
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF8E8E93),
                    letterSpacing: 1,
                  ),
                ),
              ),
            ),
            Expanded(
              flex: 1,
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(vertical: 2),
                itemCount: recentDailyTotals.length,
                itemBuilder: (context, index) {
                  return _DailyTotalRow(dailyTotal: recentDailyTotals[index]);
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A single row showing a daily total.
class _DailyTotalRow extends StatelessWidget {
  final DailyTotal dailyTotal;

  const _DailyTotalRow({required this.dailyTotal});

  String _formatDate(DateTime date) {
    final weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return weekdays[date.weekday - 1];
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            _formatDate(dailyTotal.date),
            style: const TextStyle(
              fontSize: 9,
              color: Color(0xFF8E8E93),
            ),
          ),
          Text(
            _formatDuration(dailyTotal.total),
            style: const TextStyle(
              fontSize: 10,
              fontFeatures: [FontFeature.tabularFigures()],
              color: Color(0xFF1D1D1F),
            ),
          ),
        ],
      ),
    );
  }
}

/// A single row showing a time entry duration.
class _EntryRow extends StatelessWidget {
  final TimeEntry entry;

  const _EntryRow({required this.entry});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      child: Text(
        _formatDuration(entry.duration),
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 11,
          fontFeatures: [FontFeature.tabularFigures()],
          color: Color(0xFF1D1D1F),
        ),
      ),
    );
  }
}

/// Right panel with timer display and controls.
class _ControlsPanel extends StatelessWidget {
  final Duration elapsed;
  final bool punchedIn;
  final bool isMuted;
  final VoidCallback onToggle;
  final VoidCallback onReset;
  final VoidCallback onToggleMute;

  const _ControlsPanel({
    required this.elapsed,
    required this.punchedIn,
    required this.isMuted,
    required this.onToggle,
    required this.onReset,
    required this.onToggleMute,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Spacer(flex: 2),

          // "ELAPSED TIME" label
          const Text(
            'ELAPSED TIME',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: Color(0xFF8E8E93),
              letterSpacing: 1.5,
            ),
          ),

          const SizedBox(height: 4),

          // Large time display
          Text(
            _formatDuration(elapsed),
            style: const TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.w900,
              fontFeatures: [FontFeature.tabularFigures()],
              color: Color(0xFF1D1D1F),
              letterSpacing: 1,
            ),
          ),

          const Spacer(flex: 1),

          // Large circular button with logo
          GestureDetector(
            onTap: onToggle,
            child: Container(
              width: 200,
              height: 200,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: punchedIn
                    ? const Color(0xFFE74C3C) // Red when running
                    : const Color(0xFF4CD964), // Green when stopped
                boxShadow: [
                  BoxShadow(
                    color: (punchedIn
                            ? const Color(0xFFE74C3C)
                            : const Color(0xFF4CD964))
                        .withOpacity(0.4),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Center(
                child: Image.asset(
                  'assets/logo.png',
                  width: 180,
                  height: 180,
                ),
              ),
            ),
          ),

          const Spacer(flex: 1),

          // Reset and Silence buttons
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CupertinoButton(
                padding: EdgeInsets.zero,
                onPressed: onReset,
                child: const Text(
                  'Reset',
                  style: TextStyle(
                    fontSize: 12,
                    color: Color(0xFF8E8E93),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              CupertinoButton(
                padding: EdgeInsets.zero,
                onPressed: onToggleMute,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isMuted ? Icons.volume_off : Icons.volume_up,
                      size: 16,
                      color: const Color(0xFF8E8E93),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      isMuted ? 'Unmute' : 'Silence',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF8E8E93),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const Spacer(flex: 1),
        ],
      ),
    );
  }
}

/// Formats duration as HH:MM:SS.
String _formatDuration(Duration d) {
  final hours = d.inHours.toString().padLeft(2, '0');
  final minutes = (d.inMinutes % 60).toString().padLeft(2, '0');
  final seconds = (d.inSeconds % 60).toString().padLeft(2, '0');
  return '$hours:$minutes:$seconds';
}
