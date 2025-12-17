/// Represents a single punch in/out session.
class TimeEntry {
  /// When the user punched in.
  final DateTime startTime;

  /// When the user punched out.
  final DateTime endTime;

  /// The duration of this session.
  Duration get duration => endTime.difference(startTime);

  const TimeEntry({
    required this.startTime,
    required this.endTime,
  });

  /// Creates a TimeEntry from JSON map.
  factory TimeEntry.fromJson(Map<String, dynamic> json) {
    return TimeEntry(
      startTime: DateTime.fromMillisecondsSinceEpoch(json['startTime'] as int),
      endTime: DateTime.fromMillisecondsSinceEpoch(json['endTime'] as int),
    );
  }

  /// Converts this entry to a JSON map.
  Map<String, dynamic> toJson() {
    return {
      'startTime': startTime.millisecondsSinceEpoch,
      'endTime': endTime.millisecondsSinceEpoch,
    };
  }

  @override
  String toString() {
    return 'TimeEntry(startTime: $startTime, endTime: $endTime, duration: $duration)';
  }
}
