/// Time spent on an activity away from the computer, entered by hand.
class ManualEntry {
  /// Unique id within its day (creation time in epoch milliseconds).
  final int id;

  /// How long the activity took.
  final Duration duration;

  /// Short description of the activity.
  final String note;

  const ManualEntry({
    required this.id,
    required this.duration,
    required this.note,
  });

  /// Creates a ManualEntry from JSON map.
  factory ManualEntry.fromJson(Map<String, dynamic> json) {
    return ManualEntry(
      id: json['id'] as int,
      duration: Duration(minutes: json['minutes'] as int),
      note: json['note'] as String? ?? '',
    );
  }

  /// Converts this entry to a JSON map.
  Map<String, dynamic> toJson() {
    return {'id': id, 'minutes': duration.inMinutes, 'note': note};
  }
}
