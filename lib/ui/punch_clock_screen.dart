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
                      onEditNote: (index) => _editEntryNote(context, index),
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
                            currentNote: state.currentNote,
                            onNoteChanged: controller.setCurrentNote,
                            pomodoroController: pomodoroController,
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

  Future<void> _editEntryNote(BuildContext context, int index) async {
    final entries = controller.state.todayEntries;
    if (index >= entries.length) {
      return;
    }
    final note = await showDialog<String>(
      context: context,
      builder: (context) => _EditNoteDialog(entry: entries[index]),
    );
    if (note != null) {
      await controller.updateEntryNote(index, note);
    }
  }
}

/// Left panel showing list of completed time entries and recent daily totals.
class _EntriesPanel extends StatelessWidget {
  final List<TimeEntry> entries;
  final Duration totalToday;
  final List<DailyTotal> recentDailyTotals;
  final ValueChanged<int> onEditNote;

  const _EntriesPanel({
    required this.entries,
    required this.totalToday,
    required this.recentDailyTotals,
    required this.onEditNote,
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
                      return _EntryRow(
                        entry: entries[index],
                        onTap: () => onEditNote(index),
                      );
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
          Flexible(
            child: Text(
              _formatDate(dailyTotal.date),
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 9,
                color: Color(0xFF8E8E93),
              ),
            ),
          ),
          Flexible(
            child: Text(
              _formatDuration(dailyTotal.total),
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 10,
                fontFeatures: [FontFeature.tabularFigures()],
                color: Color(0xFF1D1D1F),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A single row showing a time entry duration and its description.
///
/// Clicking the row opens a dialog to add or edit the description.
class _EntryRow extends StatelessWidget {
  final TimeEntry entry;
  final VoidCallback onTap;

  const _EntryRow({required this.entry, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final hasNote = entry.note.isNotEmpty;
    final row = InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: Column(
          children: [
            Text(
              _formatDuration(entry.duration),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 11,
                fontFeatures: [FontFeature.tabularFigures()],
                color: Color(0xFF1D1D1F),
              ),
            ),
            if (hasNote)
              Text(
                entry.note,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 9, color: Color(0xFF8E8E93)),
              ),
          ],
        ),
      ),
    );

    return Tooltip(
      message: hasNote ? entry.note : 'Add description',
      waitDuration: const Duration(milliseconds: 500),
      child: row,
    );
  }
}

/// Dialog for adding or editing the description of a completed entry.
///
/// Pops with the entered text on save, or null on cancel.
class _EditNoteDialog extends StatefulWidget {
  final TimeEntry entry;

  const _EditNoteDialog({required this.entry});

  @override
  State<_EditNoteDialog> createState() => _EditNoteDialogState();
}

class _EditNoteDialogState extends State<_EditNoteDialog> {
  late final TextEditingController _textController = TextEditingController(
    text: widget.entry.note,
  );

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  void _save() {
    Navigator.of(context).pop(_textController.text);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        'Session ${_formatDuration(widget.entry.duration)}',
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
      content: SizedBox(
        width: 320,
        child: _NoteTextField(
          controller: _textController,
          autofocus: true,
          onSubmitted: (_) => _save(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}

/// Field for describing the current session.
///
/// Keeps its text in sync with [note] when it changes from outside, such as
/// being cleared on punch out.
class _CurrentNoteField extends StatefulWidget {
  final String note;
  final ValueChanged<String> onChanged;

  const _CurrentNoteField({required this.note, required this.onChanged});

  @override
  State<_CurrentNoteField> createState() => _CurrentNoteFieldState();
}

class _CurrentNoteFieldState extends State<_CurrentNoteField> {
  late final TextEditingController _textController = TextEditingController(
    text: widget.note,
  );

  @override
  void didUpdateWidget(_CurrentNoteField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.note != TimeEntry.normalizeNote(_textController.text)) {
      _textController.text = widget.note;
    }
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _NoteTextField(
      controller: _textController,
      onChanged: widget.onChanged,
      onSubmitted: (_) => FocusScope.of(context).unfocus(),
    );
  }
}

/// Text field for a session description, limited to
/// [TimeEntry.maxNoteLength] characters.
class _NoteTextField extends StatelessWidget {
  final TextEditingController controller;
  final bool autofocus;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  const _NoteTextField({
    required this.controller,
    this.autofocus = false,
    this.onChanged,
    this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    const border = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(6)),
      borderSide: BorderSide(color: Color(0xFFE5E5EA)),
    );
    return TextField(
      controller: controller,
      autofocus: autofocus,
      maxLength: TimeEntry.maxNoteLength,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      style: const TextStyle(fontSize: 12, color: Color(0xFF1D1D1F)),
      decoration: const InputDecoration(
        hintText: 'What are you working on?',
        hintStyle: TextStyle(fontSize: 12, color: Color(0xFFC7C7CC)),
        isDense: true,
        counterStyle: TextStyle(fontSize: 9, color: Color(0xFF8E8E93)),
        contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        border: border,
        enabledBorder: border,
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
  final String currentNote;
  final ValueChanged<String> onNoteChanged;
  final PomodoroController pomodoroController;

  const _ControlsPanel({
    required this.elapsed,
    required this.punchedIn,
    required this.isMuted,
    required this.onToggle,
    required this.onReset,
    required this.onToggleMute,
    required this.currentNote,
    required this.onNoteChanged,
    required this.pomodoroController,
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

          // Large time display, with the running pomodoro countdown in
          // orange next to it.
          ListenableBuilder(
            listenable: pomodoroController,
            builder: (context, _) {
              final pomodoroRunning = pomodoroController.isRunning;
              return Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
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
                  if (pomodoroRunning) ...[
                    const SizedBox(width: 10),
                    Text(
                      formatPomodoroRemaining(pomodoroController.remaining),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        fontFeatures: [FontFeature.tabularFigures()],
                        color: Color(0xFFFF4500), // fire orange
                      ),
                    ),
                  ],
                ],
              );
            },
          ),

          const SizedBox(height: 8),

          // Description of the current session.
          SizedBox(
            width: 280,
            child: _CurrentNoteField(
              note: currentNote,
              onChanged: onNoteChanged,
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
