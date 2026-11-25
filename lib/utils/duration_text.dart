/// Longest duration accepted for a single manual entry.
const Duration maxManualEntry = Duration(hours: 24);

/// Parses hours typed by the user, e.g. `1.5`, `1,5`, `1:30` or `2`.
///
/// Returns null if the text is not a positive duration of at most
/// [maxManualEntry].
Duration? parseHoursInput(String text) {
  final input = text.trim().replaceAll(',', '.');
  if (input.isEmpty) return null;

  Duration? result;
  final colon = RegExp(r'^(\d{1,2}):(\d{1,2})$').firstMatch(input);
  if (colon != null) {
    final minutes = int.parse(colon.group(2)!);
    if (minutes < 60) {
      result = Duration(hours: int.parse(colon.group(1)!), minutes: minutes);
    }
  } else if (RegExp(r'^\d*\.?\d+$').hasMatch(input)) {
    result = Duration(minutes: (double.parse(input) * 60).round());
  }

  if (result == null || result <= Duration.zero || result > maxManualEntry) {
    return null;
  }
  return result;
}

/// Formats a duration compactly, e.g. `6h 30m`, `6h`, `45m`.
String formatHoursMinutes(Duration d) {
  final hours = d.inHours;
  final minutes = d.inMinutes % 60;
  if (hours == 0) return '${minutes}m';
  if (minutes == 0) return '${hours}h';
  return '${hours}h ${minutes}m';
}
