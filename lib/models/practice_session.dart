/// The kind of practice a session represents.
enum PracticeType { qa, speaking }

/// One completed practice attempt, persisted locally for the Progress screen.
class PracticeSession {
  final String id;
  final PracticeType type;
  final DateTime date;
  final String prompt;
  final int durationSeconds;
  final int? scorePercent;
  final double? band;

  const PracticeSession({
    required this.id,
    required this.type,
    required this.date,
    required this.prompt,
    required this.durationSeconds,
    this.scorePercent,
    this.band,
  });

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'type': type.name,
        'date': date.toIso8601String(),
        'prompt': prompt,
        'durationSeconds': durationSeconds,
        'scorePercent': scorePercent,
        'band': band,
      };

  factory PracticeSession.fromJson(Map<String, dynamic> json) {
    return PracticeSession(
      id: json['id'] as String,
      type: PracticeType.values.byName(json['type'] as String),
      date: DateTime.parse(json['date'] as String),
      prompt: json['prompt'] as String,
      durationSeconds: json['durationSeconds'] as int,
      scorePercent: json['scorePercent'] as int?,
      band: (json['band'] as num?)?.toDouble(),
    );
  }
}
