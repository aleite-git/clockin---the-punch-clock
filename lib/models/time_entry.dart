/// Represents a single punch in/out session.
class TimeEntry {
  /// Maximum number of characters allowed in [note].
  static const int maxNoteLength = 100;

  /// When the user punched in.
  final DateTime startTime;

  /// When the user punched out.
  final DateTime endTime;

  /// Short description of what was done during this session.
  final String note;

  /// The duration of this session.
  Duration get duration => endTime.difference(startTime);

  const TimeEntry({
    required this.startTime,
    required this.endTime,
    this.note = '',
  });

  /// Creates a TimeEntry from JSON map.
  factory TimeEntry.fromJson(Map<String, dynamic> json) {
    return TimeEntry(
      startTime: DateTime.fromMillisecondsSinceEpoch(json['startTime'] as int),
      endTime: DateTime.fromMillisecondsSinceEpoch(json['endTime'] as int),
      note: json['note'] as String? ?? '',
    );
  }

  /// Converts this entry to a JSON map.
  Map<String, dynamic> toJson() {
    return {
      'startTime': startTime.millisecondsSinceEpoch,
      'endTime': endTime.millisecondsSinceEpoch,
      if (note.isNotEmpty) 'note': note,
    };
  }

  /// Creates a copy with optional field overrides.
  TimeEntry copyWith({DateTime? startTime, DateTime? endTime, String? note}) {
    return TimeEntry(
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      note: note ?? this.note,
    );
  }

  /// Trims [note] and truncates it to [maxNoteLength] characters.
  static String normalizeNote(String note) {
    final trimmed = note.trim();
    if (trimmed.length <= maxNoteLength) {
      return trimmed;
    }
    return trimmed.substring(0, maxNoteLength);
  }

  @override
  String toString() {
    return 'TimeEntry(startTime: $startTime, endTime: $endTime, '
        'duration: $duration, note: $note)';
  }
}
