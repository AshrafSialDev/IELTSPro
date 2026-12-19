/// App-wide constants for IELTSPro.
class AppConstants {
  AppConstants._();

  static const String appName = 'IELTSPro';
  static const String tagline = 'Practice. Speak. Improve.';
  static const String appVersion = '1.1.0';

  /// Short preparation time before a speaking challenge starts (seconds).
  static const int prepSeconds = 30;

  /// Available speaking durations in seconds (1, 2 and 5 minutes).
  static const List<int> speakingDurations = <int>[60, 120, 300];

  /// Words/phrases commonly used as fillers, detected in transcripts.
  static const List<String> fillerWords = <String>[
    'um',
    'uh',
    'er',
    'ah',
    'like',
    'you know',
    'i mean',
    'well',
    'actually',
    'basically',
    'so',
  ];

  /// Linking words that signal connected ideas.
  static const List<String> linkingWords = <String>[
    'however',
    'moreover',
    'furthermore',
    'although',
    'because',
    'therefore',
    'firstly',
    'secondly',
    'finally',
    'in addition',
    'on the other hand',
    'for example',
    'in conclusion',
    'despite',
    'whereas',
  ];

  /// Very common words ignored when hunting for repeated words.
  static const List<String> stopWords = <String>[
    'i', 'me', 'my', 'we', 'our', 'you', 'your', 'he', 'she', 'it', 'they',
    'them', 'this', 'that', 'these', 'those', 'a', 'an', 'the', 'and', 'or',
    'but', 'to', 'of', 'in', 'on', 'for', 'with', 'at', 'as', 'is', 'are',
    'was', 'were', 'be', 'been', 'have', 'has', 'had', 'do', 'does', 'did',
    'will', 'would', 'can', 'could', 'should', 'very', 'just', 'really',
    'there', 'here', 'it\'s', 'don\'t', 'didn\'t', 'wasn\'t',
  ];
}
