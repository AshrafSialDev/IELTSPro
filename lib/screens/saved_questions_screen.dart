import 'package:flutter/material.dart';

import '../core/service_locator.dart';
import '../models/question.dart';
import '../widgets/pastel.dart';
import 'qa_screen.dart';

/// Questions the user bookmarked for later practice.
class SavedQuestionsScreen extends StatefulWidget {
  const SavedQuestionsScreen({super.key});

  @override
  State<SavedQuestionsScreen> createState() => _SavedQuestionsScreenState();
}

class _SavedQuestionsScreenState extends State<SavedQuestionsScreen> {
  List<Question> _saved = [];

  @override
  void initState() {
    super.initState();
    _reload();
    Services.saved.savedIds.addListener(_reload);
  }

  @override
  void dispose() {
    Services.saved.savedIds.removeListener(_reload);
    super.dispose();
  }

  void _reload() {
    if (!mounted) return;
    setState(() {
      _saved = Services.saved.savedIds.value
          .map(Services.questions.questionById)
          .whereType<Question>()
          .toList();
    });
  }

  void _practice(Question question) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => QaScreen(initialQuestion: question),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Saved Questions')),
      body: _saved.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.bookmark_outline_rounded,
                        size: 72, color: scheme.onSurfaceVariant),
                    const SizedBox(height: 16),
                    Text(
                      'No saved questions',
                      style: text.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Tap the bookmark icon on any question in Q&A Practice to save it here.',
                      style: text.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              itemCount: _saved.length,
              itemBuilder: (context, index) {
                final q = _saved[index];
                return PastelCard(
                  background: Pastel.neutral,
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: EdgeInsets.zero,
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 6),
                    title: Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Chip(
                        label: Text(q.topic),
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                    subtitle: Text(
                      q.text,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodyMedium
                          ?.copyWith(fontWeight: FontWeight.w500),
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline_rounded),
                      tooltip: 'Remove',
                      color: scheme.error,
                      onPressed: () =>
                          Services.saved.toggle(q.id),
                    ),
                    onTap: () => _practice(q),
                  ),
                );
              },
            ),
    );
  }
}
