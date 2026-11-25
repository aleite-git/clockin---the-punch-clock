import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../controllers/calendar_controller.dart';
import '../controllers/punch_clock_controller.dart';
import '../models/day_summary.dart';
import '../utils/duration_text.dart';

const Color _background = Color(0xFFF5F5F7);
const Color _textDark = Color(0xFF1D1D1F);
const Color _labelGray = Color(0xFF8E8E93);
const Color _faint = Color(0xFFC7C7CC);
const Color _divider = Color(0xFFE5E5EA);
const Color _green = Color(0xFF4CD964);
const Color _yellow = Color(0xFFFFCC00);
const Color _red = Color(0xFFE74C3C);
const Color _streakOrange = Color(0xFFFF9500);

const List<String> _monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July', //
  'August', 'September', 'October', 'November', 'December',
];
const List<String> _weekdayNames = [
  'Mon',
  'Tue',
  'Wed',
  'Thu',
  'Fri',
  'Sat',
  'Sun',
];

/// Color for a day level, or null when nothing is logged.
Color? _colorFor(DayLevel level) => switch (level) {
  DayLevel.none => null,
  DayLevel.red => _red,
  DayLevel.yellow => _yellow,
  DayLevel.green => _green,
};

/// Small link showing the current streak; opens the calendar when clicked.
class StreakLink extends StatelessWidget {
  final CalendarController calendarController;
  final PunchClockController punchController;

  const StreakLink({
    super.key,
    required this.calendarController,
    required this.punchController,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: calendarController,
      builder: (context, _) {
        return Tooltip(
          message: 'Streak of 6h+ days. Open calendar',
          child: CupertinoButton(
            padding: EdgeInsets.zero,
            minimumSize: Size.zero,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => CalendarScreen(
                  calendarController: calendarController,
                  punchController: punchController,
                ),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.local_fire_department,
                  size: 16,
                  color: _streakOrange,
                ),
                Text(
                  '${calendarController.streak}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: _textDark,
                  ),
                ),
                const SizedBox(width: 6),
                const Text(
                  'Calendar',
                  style: TextStyle(
                    fontSize: 11,
                    color: Color(0xFF007AFF),
                    decoration: TextDecoration.underline,
                    decorationColor: Color(0xFF007AFF),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Month calendar showing hours per day, colored by thresholds.
class CalendarScreen extends StatefulWidget {
  final CalendarController calendarController;
  final PunchClockController punchController;

  const CalendarScreen({
    super.key,
    required this.calendarController,
    required this.punchController,
  });

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  @override
  void initState() {
    super.initState();
    widget.calendarController.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final calendar = widget.calendarController;
    return Scaffold(
      backgroundColor: _background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: ListenableBuilder(
            // The punch clock ticks every second, keeping today live.
            listenable: Listenable.merge([calendar, widget.punchController]),
            builder: (context, _) {
              return Container(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    _buildHeader(context, calendar),
                    const SizedBox(height: 4),
                    _buildWeekdayRow(),
                    const SizedBox(height: 2),
                    Expanded(child: _buildGrid(context, calendar)),
                    const SizedBox(height: 6),
                    _buildLegend(),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, CalendarController calendar) {
    final month = calendar.visibleMonth;
    return Row(
      children: [
        CupertinoButton(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          minimumSize: const Size(28, 28),
          onPressed: () => Navigator.of(context).pop(),
          child: const Icon(CupertinoIcons.back, size: 18, color: _labelGray),
        ),
        CupertinoButton(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          minimumSize: const Size(28, 28),
          onPressed: calendar.previousMonth,
          child: const Icon(
            CupertinoIcons.chevron_left,
            size: 14,
            color: _textDark,
          ),
        ),
        SizedBox(
          width: 130,
          child: Text(
            '${_monthNames[month.month - 1]} ${month.year}',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: _textDark,
            ),
          ),
        ),
        CupertinoButton(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          minimumSize: const Size(28, 28),
          onPressed: calendar.isCurrentMonth ? null : calendar.nextMonth,
          child: Icon(
            CupertinoIcons.chevron_right,
            size: 14,
            color: calendar.isCurrentMonth ? _faint : _textDark,
          ),
        ),
        const Spacer(),
        const Icon(Icons.local_fire_department, size: 16, color: _streakOrange),
        const SizedBox(width: 2),
        Text(
          '${calendar.streak} day streak',
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: _textDark,
          ),
        ),
        const SizedBox(width: 4),
      ],
    );
  }

  Widget _buildWeekdayRow() {
    return Row(
      children: [
        for (final name in _weekdayNames)
          Expanded(
            child: Text(
              name.toUpperCase(),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w600,
                color: _labelGray,
                letterSpacing: 1,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildGrid(BuildContext context, CalendarController calendar) {
    final month = calendar.visibleMonth;
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final leadingBlanks = month.weekday - DateTime.monday;
    final rowCount = ((leadingBlanks + daysInMonth) / 7).ceil();

    return Column(
      children: [
        for (var row = 0; row < rowCount; row++)
          Expanded(
            child: Row(
              children: [
                for (var col = 0; col < 7; col++)
                  Expanded(
                    child: _buildCell(
                      context,
                      calendar,
                      row * 7 + col - leadingBlanks + 1,
                      daysInMonth,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildCell(
    BuildContext context,
    CalendarController calendar,
    int day,
    int daysInMonth,
  ) {
    if (day < 1 || day > daysInMonth) return const SizedBox.shrink();

    final month = calendar.visibleMonth;
    final date = DateTime(month.year, month.month, day);
    final future = calendar.isFuture(date);
    final today = calendar.isToday(date);
    final summary = calendar.summaryFor(date);
    final color = summary == null ? null : _colorFor(summary.level);
    final hasManual = summary?.manualEntries.isNotEmpty ?? false;

    return Padding(
      padding: const EdgeInsets.all(2),
      child: MouseRegion(
        cursor: future ? MouseCursor.defer : SystemMouseCursors.click,
        child: GestureDetector(
          onTap: future ? null : () => _openDay(context, date),
          child: Container(
            decoration: BoxDecoration(
              color: color?.withValues(alpha: 0.28) ?? const Color(0xFFF8F8FA),
              borderRadius: BorderRadius.circular(6),
              border: today ? Border.all(color: _textDark, width: 1.5) : null,
            ),
            padding: const EdgeInsets.fromLTRB(4, 2, 4, 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      '$day',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: today ? FontWeight.w800 : FontWeight.w500,
                        color: future ? _faint : _labelGray,
                      ),
                    ),
                    const Spacer(),
                    if (hasManual)
                      const Icon(Icons.edit_note, size: 11, color: _labelGray),
                  ],
                ),
                Expanded(
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        summary == null || summary.total <= Duration.zero
                            ? ''
                            : formatHoursMinutes(summary.total),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          fontFeatures: [FontFeature.tabularFigures()],
                          color: _textDark,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLegend() {
    Widget swatch(Color color, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 9, color: _labelGray)),
      ],
    );

    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          swatch(_green, '6h+'),
          const SizedBox(width: 12),
          swatch(_yellow, '2–6h'),
          const SizedBox(width: 12),
          swatch(_red, 'under 2h'),
          const SizedBox(width: 12),
          const Text(
            'Click a day to add activity',
            style: TextStyle(fontSize: 9, color: _labelGray),
          ),
        ],
      ),
    );
  }

  void _openDay(BuildContext context, DateTime date) {
    showDialog<void>(
      context: context,
      builder: (_) => _DayDialog(
        date: date,
        calendarController: widget.calendarController,
        punchController: widget.punchController,
      ),
    );
  }
}

/// Details for a single day, with manual activity entry.
class _DayDialog extends StatefulWidget {
  final DateTime date;
  final CalendarController calendarController;
  final PunchClockController punchController;

  const _DayDialog({
    required this.date,
    required this.calendarController,
    required this.punchController,
  });

  @override
  State<_DayDialog> createState() => _DayDialogState();
}

class _DayDialogState extends State<_DayDialog> {
  final _hoursController = TextEditingController();
  final _noteController = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _hoursController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final duration = parseHoursInput(_hoursController.text);
    if (duration == null) {
      setState(() => _error = 'Enter hours like 1.5 or 1:30 (max 24h)');
      return;
    }
    setState(() => _error = null);
    await widget.calendarController.addManualEntry(
      widget.date,
      duration,
      _noteController.text,
    );
    _hoursController.clear();
    _noteController.clear();
  }

  @override
  Widget build(BuildContext context) {
    final date = widget.date;
    final title =
        '${_weekdayNames[date.weekday - 1]}, '
        '${_monthNames[date.month - 1]} ${date.day}, ${date.year}';

    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.all(24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360, maxHeight: 380),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: ListenableBuilder(
            listenable: Listenable.merge([
              widget.calendarController,
              widget.punchController,
            ]),
            builder: (context, _) {
              final summary =
                  widget.calendarController.summaryFor(date) ??
                  DaySummary(date: date, tracked: Duration.zero);
              final color = _colorFor(summary.level);

              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: _textDark,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _row('Tracked', formatHoursMinutes(summary.tracked)),
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (final entry in summary.manualEntries)
                          _row(
                            entry.note.isEmpty ? 'Other activity' : entry.note,
                            formatHoursMinutes(entry.duration),
                            onRemove: () => widget.calendarController
                                .removeManualEntry(date, entry.id),
                          ),
                      ],
                    ),
                  ),
                  const Divider(color: _divider, height: 14),
                  Row(
                    children: [
                      if (color != null)
                        Container(
                          width: 9,
                          height: 9,
                          margin: const EdgeInsets.only(right: 6),
                          decoration: BoxDecoration(
                            color: color,
                            shape: BoxShape.circle,
                          ),
                        ),
                      const Text(
                        'Total',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: _textDark,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        formatHoursMinutes(summary.total),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: _textDark,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'ADD OTHER ACTIVITY',
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w600,
                      color: _labelGray,
                      letterSpacing: 1,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      SizedBox(
                        width: 60,
                        child: _field(_hoursController, 'Hours'),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _field(_noteController, 'What? (e.g. meeting)'),
                      ),
                      const SizedBox(width: 8),
                      CupertinoButton(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        minimumSize: const Size(0, 30),
                        color: _green,
                        borderRadius: BorderRadius.circular(8),
                        onPressed: _add,
                        child: const Text(
                          'Add',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        _error!,
                        style: const TextStyle(fontSize: 10, color: _red),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: CupertinoButton(
                      padding: EdgeInsets.zero,
                      minimumSize: Size.zero,
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text(
                        'Done',
                        style: TextStyle(fontSize: 12, color: _labelGray),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _row(String label, String value, {VoidCallback? onRemove}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: _textDark),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 12,
              fontFeatures: [FontFeature.tabularFigures()],
              color: _textDark,
            ),
          ),
          SizedBox(
            width: 24,
            child: onRemove == null
                ? null
                : CupertinoButton(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(20, 20),
                    onPressed: onRemove,
                    child: const Icon(
                      CupertinoIcons.xmark_circle_fill,
                      size: 14,
                      color: _faint,
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _field(TextEditingController controller, String hint) {
    return TextField(
      controller: controller,
      maxLength: controller == _noteController ? 40 : 5,
      onSubmitted: (_) => _add(),
      style: const TextStyle(fontSize: 12, color: _textDark),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(fontSize: 12, color: _faint),
        counterText: '',
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: const BorderSide(color: _divider),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: const BorderSide(color: _divider),
        ),
      ),
    );
  }
}
