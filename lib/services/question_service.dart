import 'dart:math';

import '../data/question_bank.dart';
import '../data/speaking_topics.dart';
import '../models/question.dart';
import '../models/speaking_topic.dart';

/// Serves random IELTS questions and speaking topics from the local banks.
///
/// The banks are plain Dart lists, so adding content later is just adding
/// rows — no service changes needed.
class QuestionService {
  final Random _random = Random();

  /// A random question, optionally limited to one [topic] and/or excluding
  /// the question just shown (so "New question" never repeats immediately).
  Question randomQuestion({String? topic, Question? exclude}) {
    final pool = topic == null
        ? List<Question>.of(questionBank)
        : questionBank.where((q) => q.topic == topic).toList();
    if (pool.isEmpty) {
      throw StateError('No questions found for topic "$topic".');
    }
    if (pool.length == 1) return pool.first;
    Question picked;
    do {
      picked = pool[_random.nextInt(pool.length)];
    } while (exclude != null && picked.id == exclude.id);
    return picked;
  }

  /// A random speaking cue card, optionally excluding the one just shown.
  SpeakingTopic randomTopic({SpeakingTopic? exclude}) {
    if (speakingTopics.isEmpty) {
      throw StateError('No speaking topics available.');
    }
    if (speakingTopics.length == 1) return speakingTopics.first;
    SpeakingTopic picked;
    do {
      picked = speakingTopics[_random.nextInt(speakingTopics.length)];
    } while (exclude != null && picked.id == exclude.id);
    return picked;
  }

  /// Looks a question up by id (used for saved questions).
  Question? questionById(String id) {
    for (final q in questionBank) {
      if (q.id == id) return q;
    }
    return null;
  }
}
