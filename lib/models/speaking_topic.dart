/// A speaking cue card: a topic plus supporting bullet points,
/// in the style of IELTS Speaking Part 2.
class SpeakingTopic {
  final String id;
  final String title;
  final List<String> points;
  final String category;

  const SpeakingTopic({
    required this.id,
    required this.title,
    required this.points,
    required this.category,
  });
}
