/// A single IELTS-style practice question.
class Question {
  final String id;
  final String text;
  final String topic;

  const Question({
    required this.id,
    required this.text,
    required this.topic,
  });
}
