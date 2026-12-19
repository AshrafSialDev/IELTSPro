import 'dart:async';

import 'package:flutter/material.dart';

import '../core/service_locator.dart';
import '../services/ai_analysis_service.dart';
import '../services/ai_chat_service.dart';
import '../services/chat_backend.dart';
import '../services/stt_service.dart';
import '../widgets/pastel.dart';
import 'speaking_result_screen.dart';

class AiChatScreen extends StatefulWidget {
  const AiChatScreen({super.key, this.tutor = false});
  final bool tutor;

  @override
  State<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends State<AiChatScreen> {
  final List<ChatMessage> _history = [];
  final _topicController = TextEditingController();
  final _inputController = TextEditingController();
  final _scrollController = ScrollController();

  String? _failure;
  VoidCallback? _retry;

  void _failed(String message, VoidCallback retry) {
    setState(() {
      _busy = false;
      _scoring = false;
      _failure = message;
      _retry = retry;
    });
    _scrollToBottom();
  }

  late bool _started = widget.tutor;
  bool _switchingMic = false;
  bool _busy = false;
  bool _listening = false;
  late bool _muted = widget.tutor;
  bool _scoring = false;
  String _liveTranscript = '';
  DateTime? _startTime;
  StreamSubscription<String>? _sttSub;
  // Bumped on every restart: late AI replies from a previous chat are
  // discarded instead of leaking into the new one.
  int _epoch = 0;

  @override
  void dispose() {
    _sttSub?.cancel();
    _topicController.dispose();
    _inputController.dispose();
    _scrollController.dispose();
    // Never leave the recognizer or TTS running after leaving the chat.
    if (Services.isReady) {
      Services.stt.cancel();
      Services.audio.stopSpeaking();
    }
    super.dispose();
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  /// Speaks the AI's reply aloud. A TTS failure never breaks the chat —
  /// the text stays visible.
  Future<void> _speak(String text) async {
    if (_muted || text.isEmpty) return;
    try {
      await Services.audio.speak(text);
    } catch (_) {
      // ignore: chat continues as text
    }
  }

  Future<void> _startChat() async {
    if (_busy) return;
    _failure = null;
    FocusScope.of(context).unfocus();
    final epoch = _epoch;
    setState(() {
      _started = true;
      _busy = true;
      _startTime = DateTime.now();
    });
    try {
      final question = await Services.aiChat.openingQuestion(
        topic: _topicController.text,
      );
      if (!mounted || epoch != _epoch) return;
      setState(() {
        _history.add(ChatMessage(role: 'assistant', content: question));
        _busy = false;
      });
      _scrollToBottom();
      await _speak(question);
    } catch (e) {
      if (!mounted || epoch != _epoch) return;
      _failed(
        e is ChatBackendException ? e.message : 'Could not start the chat.',
        _startChat,
      );
    }
  }

  Future<void> _sendText(String text, {bool retry = false}) async {
    final clean = text.trim();
    if (clean.isEmpty || _busy || _scoring) return;
    if (clean.length > 4000) {
      _inputController.text = clean;
      _snack('Shorten your message to 4,000 characters.');
      return;
    }
    _failure = null;
    if (!retry) _inputController.clear();
    final epoch = _epoch;
    setState(() {
      if (!retry) _history.add(ChatMessage(role: 'user', content: clean));
      _busy = true;
    });
    _scrollToBottom();
    try {
      final reply = await Services.aiChat.reply(
        _history,
        clean,
        tutor: widget.tutor,
      );
      if (!mounted || epoch != _epoch) return;
      setState(() {
        _history.add(ChatMessage(role: 'assistant', content: reply));
        _busy = false;
      });
      _scrollToBottom();
      await _speak(reply);
    } catch (e) {
      if (!mounted || epoch != _epoch) return;
      _failed(
        e is ChatBackendException ? e.message : 'The AI did not answer.',
        () => _sendText(clean, retry: true),
      );
    }
  }

  Future<void> _toggleMic() async {
    if (_switchingMic) return;
    _switchingMic = true;
    FocusScope.of(context).unfocus();
    try {
      if (_listening) {
        await _stopMicAndSend();
      } else {
        await _startMic();
      }
    } finally {
      _switchingMic = false;
    }
  }

  Future<void> _startMic() async {
    try {
      await Services.audio.stopSpeaking();
      if (!mounted) return;
      await Services.stt.startListening();
      if (!mounted) {
        await Services.stt.cancel();
        return;
      }
    } on SttUnavailableException catch (e) {
      _snack(e.message);
      return;
    } catch (_) {
      _snack('Speech recognition did not start on this device.');
      return;
    }
    _sttSub = Services.stt.transcriptStream.listen((text) {
      if (mounted) setState(() => _liveTranscript = text);
    });
    if (mounted) {
      setState(() {
        _listening = true;
        _liveTranscript = '';
      });
    }
  }

  Future<void> _stopMicAndSend() async {
    String text = '';
    try {
      text = await Services.stt.stopListening();
    } catch (_) {
      text = _liveTranscript;
    }
    await _sttSub?.cancel();
    _sttSub = null;
    if (mounted) {
      setState(() {
        _listening = false;
        _liveTranscript = '';
      });
    }
    if (!mounted) return;
    if (text.trim().isNotEmpty) {
      await _sendText(text);
    } else {
      _snack('No speech detected — try again.');
    }
  }

  Future<void> _finishAndScore() async {
    if (_scoring || _busy) return;
    final transcript = AiChatService.userTranscript(_history);
    if (transcript.isEmpty) {
      _snack('Answer at least one question first.');
      return;
    }
    final epoch = _epoch;
    _failure = null;
    setState(() => _scoring = true);
    try {
      final elapsed = DateTime.now()
          .difference(_startTime ?? DateTime.now())
          .inSeconds;
      final seconds = elapsed < 1 ? 1 : elapsed;
      final result = await Services.analysis.analyze(
        topicTitle: 'AI speaking chat',
        targetSeconds: seconds,
        spokenSeconds: seconds,
        transcript: transcript,
      );
      // The user may have hit "New chat" while scoring was in flight: never
      // save or show a score for a conversation that no longer exists.
      if (!mounted || epoch != _epoch) return;
      await Services.progress.saveSpeakingResult(result);
      if (!mounted || epoch != _epoch) return;
      setState(() => _scoring = false);
      await Services.audio.stopSpeaking();
      if (!mounted || !context.mounted || epoch != _epoch) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => SpeakingResultScreen(
            result: result,
            tryAnotherRoute: '/aichat',
            tryAnotherLabel: 'New AI Chat',
          ),
        ),
      );
    } catch (e) {
      if (!mounted || epoch != _epoch) return;
      _failed(
        e is ChatBackendException
            ? e.message
            : e is AiAnalysisException
            ? e.message
            : 'Scoring failed. Please try again.',
        _finishAndScore,
      );
    }
  }

  Future<void> _restart() async {
    _epoch++;
    await Services.stt.cancel();
    await Services.audio.stopSpeaking();
    await _sttSub?.cancel();
    _sttSub = null;
    if (mounted) {
      setState(() {
        _failure = null;
        _history.clear();
        _inputController.clear();
        _started = widget.tutor;
        _busy = false;
        _listening = false;
        _scoring = false;
        _liveTranscript = '';
        _startTime = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.tutor ? 'AI Tutor' : 'AI Examiner'),
        actions: [
          IconButton(
            tooltip: _muted ? 'Unmute AI voice' : 'Mute AI voice',
            icon: Icon(
              _muted ? Icons.volume_off_outlined : Icons.volume_up_outlined,
            ),
            onPressed: () {
              setState(() => _muted = !_muted);
              if (_muted) Services.audio.stopSpeaking();
            },
          ),
          if (_started && (_history.isNotEmpty || _failure != null))
            IconButton(
              tooltip: 'New chat',
              icon: const Icon(Icons.refresh_rounded),
              onPressed: _restart,
            ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (!_started) {
      return _StartView(
        topicController: _topicController,
        busy: _busy,
        onStart: _startChat,
      );
    }
    final scheme = Theme.of(context).colorScheme;
    final userTurns = _history.where((m) => m.role == 'user').length;
    return Column(
      children: [
        Expanded(
          child: widget.tutor && _history.isEmpty
              ? ListView(
                  padding: const EdgeInsets.fromLTRB(20, 28, 20, 16),
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: CircleAvatar(
                        radius: 26,
                        backgroundColor: scheme.primaryContainer,
                        child: Icon(
                          Icons.auto_awesome_rounded,
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'What would you like to work on?',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Type a question or use the microphone. Tap the speaker to hear replies.',
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 20),
                    for (final (icon, prompt) in [
                      (
                        Icons.edit_note_rounded,
                        'Help me structure a Task 2 essay',
                      ),
                      (
                        Icons.menu_book_rounded,
                        'How can I read passages faster?',
                      ),
                      (
                        Icons.headphones_rounded,
                        'Help me spot listening distractors',
                      ),
                      (Icons.mic_none_rounded, 'Give me a speaking exercise'),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Card(
                          child: ListTile(
                            leading: Icon(icon, color: scheme.primary),
                            title: Text(prompt),
                            trailing: const Icon(
                              Icons.north_east_rounded,
                              size: 18,
                            ),
                            onTap: () => _sendText(prompt),
                          ),
                        ),
                      ),
                  ],
                )
              : ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  itemCount:
                      _history.length + (_busy || _failure != null ? 1 : 0),
                  itemBuilder: (context, i) {
                    if (i >= _history.length) {
                      if (_failure != null) {
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _failure!,
                                  style: TextStyle(color: scheme.error),
                                ),
                                Wrap(
                                  children: [
                                    FilledButton.tonalIcon(
                                      onPressed: _retry,
                                      icon: const Icon(Icons.refresh),
                                      label: const Text('Retry'),
                                    ),
                                    TextButton(
                                      onPressed: () => Navigator.pushNamed(
                                        context,
                                        '/settings',
                                      ),
                                      child: const Text('Server settings'),
                                    ),
                                    if (_history.isNotEmpty)
                                      TextButton(
                                        onPressed: () {
                                          setState(() {
                                            _failure = null;
                                            if (_history.last.role == 'user') {
                                              _inputController.text = _history
                                                  .removeLast()
                                                  .content;
                                            }
                                          });
                                        },
                                        child: Text(
                                          _history.last.role == 'user'
                                              ? 'Edit answer'
                                              : 'Keep practising',
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      }
                      return const _TypingBubble();
                    }
                    final m = _history[i];
                    return _ChatBubble(
                      text: m.content,
                      isUser: m.role == 'user',
                      scheme: scheme,
                    );
                  },
                ),
        ),
        if (_listening)
          _ListeningBanner(
            transcript: _liveTranscript.isEmpty
                ? 'Listening… tap the mic when you finish.'
                : _liveTranscript,
          ),
        if (_failure == null)
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!widget.tutor && userTurns > 0)
                    OutlinedButton.icon(
                      onPressed:
                          (_listening || _scoring || _busy || userTurns == 0)
                          ? null
                          : _finishAndScore,
                      icon: _scoring
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.emoji_events_outlined),
                      label: Text(
                        _scoring ? 'Scoring…' : 'Finish for an estimate',
                      ),
                    ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _MicButton(
                        listening: _listening,
                        busy: _busy || _scoring,
                        onTap: _toggleMic,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          enabled: !_listening && !_busy && !_scoring,
                          controller: _inputController,
                          textInputAction: TextInputAction.send,
                          onSubmitted: _sendText,
                          decoration: InputDecoration(
                            hintText: widget.tutor
                                ? 'Ask a question…'
                                : 'Your answer…',
                            border: const OutlineInputBorder(),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        tooltip: 'Send',
                        icon: const Icon(Icons.send_rounded),
                        onPressed: (_listening || _busy || _scoring)
                            ? null
                            : () => _sendText(_inputController.text),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Pre-chat screen: optional topic + start button.
class _StartView extends StatelessWidget {
  const _StartView({
    required this.topicController,
    required this.busy,
    required this.onStart,
  });

  final TextEditingController topicController;
  final bool busy;
  final Future<void> Function() onStart;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
      children: [
        Icon(Icons.forum_outlined, size: 64, color: scheme.primary),
        const SizedBox(height: 16),
        Text(
          'Chat with an AI examiner',
          style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        PastelCard(
          background: Pastel.lavender,
          child: Text(
            'The AI asks follow-up questions and speaks them aloud. '
            'Answer by voice or typing. Get a transcript-based estimate. Pronunciation is not assessed.',
            style: text.bodyMedium,
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 24),
        TextField(
          controller: topicController,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(
            labelText: 'Topic (optional)',
            hintText: 'e.g. travel, technology, food…',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: busy ? null : onStart,
          icon: busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.play_arrow_rounded),
          label: Text(busy ? 'Starting…' : 'Start conversation'),
        ),
      ],
    );
  }
}

/// One chat bubble.
class _ChatBubble extends StatelessWidget {
  const _ChatBubble({
    required this.text,
    required this.isUser,
    required this.scheme,
  });

  final String text;
  final bool isUser;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    final bg = isUser ? scheme.primary : scheme.surfaceContainerHigh;
    final fg = isUser ? scheme.onPrimary : scheme.onSurface;
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.8,
        ),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(isUser ? 16 : 4),
            bottomRight: Radius.circular(isUser ? 4 : 16),
          ),
        ),
        child: Text(text, style: TextStyle(color: fg, height: 1.35)),
      ),
    );
  }
}

/// "AI is thinking…" bubble.
class _TypingBubble extends StatelessWidget {
  const _TypingBubble();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHigh,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(16),
            topRight: Radius.circular(16),
            bottomRight: Radius.circular(16),
            bottomLeft: Radius.circular(4),
          ),
        ),
        child: Semantics(
          liveRegion: true,
          label: 'Preparing reply',
          child: SizedBox(
            width: 150,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Thinking…',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
                const SizedBox(height: 10),
                LinearProgressIndicator(
                  minHeight: 7,
                  borderRadius: BorderRadius.circular(10),
                ),
                const SizedBox(height: 6),
                Container(
                  height: 7,
                  width: 95,
                  decoration: BoxDecoration(
                    color: scheme.outlineVariant,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Live transcript banner while the mic is open.
class _ListeningBanner extends StatelessWidget {
  const _ListeningBanner({required this.transcript});

  final String transcript;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(
            Icons.fiber_manual_record_rounded,
            size: 12,
            color: scheme.error,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              transcript,
              style: TextStyle(color: scheme.onErrorContainer),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

/// Mic toggle button.
class _MicButton extends StatelessWidget {
  const _MicButton({
    required this.listening,
    required this.busy,
    required this.onTap,
  });

  final bool listening;
  final bool busy;
  final Future<void> Function() onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return IconButton.filled(
      tooltip: listening ? 'Stop and send' : 'Answer by voice',
      style: IconButton.styleFrom(
        backgroundColor: listening ? scheme.error : scheme.primary,
        foregroundColor: listening ? scheme.onError : scheme.onPrimary,
      ),
      icon: Icon(listening ? Icons.stop_rounded : Icons.mic_rounded),
      onPressed: busy ? null : onTap,
    );
  }
}
