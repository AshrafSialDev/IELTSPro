/// A single scored category inside a speaking analysis
/// (Fluency, Vocabulary, Grammar, Pronunciation).
class CategoryScore {
  final String name;
  final int percent;

  const CategoryScore({required this.name, required this.percent});

  Map<String, dynamic> toJson() => <String, dynamic>{
        'name': name,
        'percent': percent,
      };

  factory CategoryScore.fromJson(Map<String, dynamic> json) {
    return CategoryScore(
      name: json['name'] as String,
      percent: json['percent'] as int,
    );
  }
}

/// The full result of one speaking challenge analysis.
class SpeakingResult {
  final String id;
  final DateTime date;
  final String topicTitle;
  final int targetSeconds;
  final int spokenSeconds;
  final String transcript;
  final int overallPercent;
  final double estimatedBand;
  final List<CategoryScore> categories;
  final int wordCount;
  final Map<String, int> fillerCounts;
  final Map<String, int> repeatedWords;
  final List<String> suggestions;

  /// True when produced by the labeled demo analyzer instead of a real AI.
  final bool isDemo;

  const SpeakingResult({
    required this.id,
    required this.date,
    required this.topicTitle,
    required this.targetSeconds,
    required this.spokenSeconds,
    required this.transcript,
    required this.overallPercent,
    required this.estimatedBand,
    required this.categories,
    required this.wordCount,
    required this.fillerCounts,
    required this.repeatedWords,
    required this.suggestions,
    required this.isDemo,
  });

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'date': date.toIso8601String(),
        'topicTitle': topicTitle,
        'targetSeconds': targetSeconds,
        'spokenSeconds': spokenSeconds,
        'transcript': transcript,
        'overallPercent': overallPercent,
        'estimatedBand': estimatedBand,
        'categories': categories.map((c) => c.toJson()).toList(),
        'wordCount': wordCount,
        'fillerCounts': fillerCounts,
        'repeatedWords': repeatedWords,
        'suggestions': suggestions,
        'isDemo': isDemo,
      };

  factory SpeakingResult.fromJson(Map<String, dynamic> json) {
    return SpeakingResult(
      id: json['id'] as String,
      date: DateTime.parse(json['date'] as String),
      topicTitle: json['topicTitle'] as String,
      targetSeconds: json['targetSeconds'] as int,
      spokenSeconds: json['spokenSeconds'] as int,
      transcript: json['transcript'] as String,
      overallPercent: json['overallPercent'] as int,
      estimatedBand: (json['estimatedBand'] as num).toDouble(),
      categories: (json['categories'] as List)
          .map((e) => CategoryScore.fromJson(e as Map<String, dynamic>))
          .toList(),
      wordCount: json['wordCount'] as int,
      fillerCounts: Map<String, int>.from(json['fillerCounts'] as Map),
      repeatedWords: Map<String, int>.from(json['repeatedWords'] as Map),
      suggestions: List<String>.from(json['suggestions'] as List),
      isDemo: json['isDemo'] as bool,
    );
  }
}
