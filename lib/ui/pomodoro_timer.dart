import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../controllers/pomodoro_controller.dart';

const Color _tomatoRed = Color(0xFFE5482F);
const Color _leafGreen = Color(0xFF3FA34D);
const Color _labelGray = Color(0xFF8E8E93);
const Color _textDark = Color(0xFF1D1D1F);

/// A small tomato timer: tap the tomato to start or cancel, edit the minutes
/// next to it while idle.
class PomodoroTimer extends StatefulWidget {
  final PomodoroController controller;

  const PomodoroTimer({super.key, required this.controller});

  @override
  State<PomodoroTimer> createState() => _PomodoroTimerState();
}

class _PomodoroTimerState extends State<PomodoroTimer> {
  late final TextEditingController _textController;
  late final FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(
      text: widget.controller.minutes.toString(),
    );
    _focusNode = FocusNode();
    _focusNode.addListener(() {
      if (!_focusNode.hasFocus) _commitMinutes();
    });
  }

  @override
  void dispose() {
    _textController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  /// Applies the typed value, falling back to the current one if invalid.
  void _commitMinutes() {
    final parsed = int.tryParse(_textController.text);
    if (parsed != null && parsed > 0) {
      widget.controller.setMinutes(parsed);
    }
    _textController.text = widget.controller.minutes.toString();
  }

  void _onTomatoTap() {
    if (_focusNode.hasFocus) {
      _commitMinutes();
      _focusNode.unfocus();
    }
    widget.controller.toggle();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final controller = widget.controller;
        final running = controller.isRunning;

        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Tooltip(
              message: running ? 'Cancel timer' : 'Start timer',
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  onTap: _onTomatoTap,
                  child: SizedBox(
                    width: 30,
                    height: 30,
                    child: CustomPaint(
                      painter: _TomatoPainter(
                        progress: controller.progress,
                        running: running,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            running
                ? Text(
                    formatPomodoroRemaining(controller.remaining),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      fontFeatures: [FontFeature.tabularFigures()],
                      color: _tomatoRed,
                    ),
                  )
                : _buildMinutesField(),
          ],
        );
      },
    );
  }

  Widget _buildMinutesField() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 30,
          child: TextField(
            controller: _textController,
            focusNode: _focusNode,
            textAlign: TextAlign.center,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(
                maxPomodoroMinutes.toString().length,
              ),
            ],
            onSubmitted: (_) => _commitMinutes(),
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              fontFeatures: [FontFeature.tabularFigures()],
              color: _textDark,
            ),
            decoration: const InputDecoration(
              isDense: true,
              contentPadding: EdgeInsets.symmetric(vertical: 4),
              border: UnderlineInputBorder(
                borderSide: BorderSide(color: Color(0xFFE5E5EA)),
              ),
              enabledBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: Color(0xFFE5E5EA)),
              ),
              focusedBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: _tomatoRed),
              ),
            ),
          ),
        ),
        const SizedBox(width: 2),
        const Text('min', style: TextStyle(fontSize: 10, color: _labelGray)),
      ],
    );
  }
}

/// Paints a tomato. While running, a lighter wedge shows elapsed progress.
class _TomatoPainter extends CustomPainter {
  final double progress;
  final bool running;

  _TomatoPainter({required this.progress, required this.running});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final body = Rect.fromLTWH(0, h * 0.18, w, h * 0.82);

    canvas.drawOval(body, Paint()..color = _tomatoRed);

    if (running && progress > 0) {
      canvas.save();
      canvas.clipPath(Path()..addOval(body));
      canvas.drawArc(
        body.inflate(2),
        -math.pi / 2,
        2 * math.pi * progress,
        true,
        Paint()..color = Colors.white.withValues(alpha: 0.45),
      );
      canvas.restore();
    }

    // Highlight.
    canvas.drawOval(
      Rect.fromLTWH(w * 0.2, h * 0.32, w * 0.22, h * 0.14),
      Paint()..color = Colors.white.withValues(alpha: 0.35),
    );

    // Leaves: a small star of ellipses around the stem.
    final leafPaint = Paint()..color = _leafGreen;
    final center = Offset(w / 2, h * 0.22);
    for (var i = 0; i < 5; i++) {
      final angle = -math.pi / 2 + i * 2 * math.pi / 5 + math.pi / 5;
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(angle);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(w * 0.12, 0),
          width: w * 0.26,
          height: h * 0.1,
        ),
        leafPaint,
      );
      canvas.restore();
    }

    // Stem.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.47, 0, w * 0.06, h * 0.22),
        const Radius.circular(2),
      ),
      leafPaint,
    );
  }

  @override
  bool shouldRepaint(_TomatoPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.running != running;
}

/// Formats remaining time as MM:SS, rounding up so it never shows 00:00
/// while time is left.
String formatPomodoroRemaining(Duration d) {
  final totalSeconds = (d.inMilliseconds / 1000).ceil();
  final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
  final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}
