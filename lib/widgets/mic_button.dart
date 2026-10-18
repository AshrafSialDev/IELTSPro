import 'package:flutter/material.dart';

/// The main record control: a large circular mic button that pulses gently
/// while recording.
class MicButton extends StatefulWidget {
  final bool isRecording;
  final VoidCallback onTap;
  final double size;

  const MicButton({
    super.key,
    required this.isRecording,
    required this.onTap,
    this.size = 84,
  });

  @override
  State<MicButton> createState() => _MicButtonState();
}

class _MicButtonState extends State<MicButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    if (widget.isRecording) _pulse.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(MicButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isRecording && !_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    } else if (!widget.isRecording && _pulse.isAnimating) {
      _pulse.stop();
      _pulse.reset();
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = widget.isRecording ? scheme.error : scheme.primary;
    final fg = widget.isRecording ? scheme.onError : scheme.onPrimary;

    return GestureDetector(
      onTap: widget.onTap,
      child: AnimatedBuilder(
        animation: _pulse,
        builder: (context, child) {
          final scale =
              widget.isRecording ? 1.0 + _pulse.value * 0.12 : 1.0;
          return Transform.scale(
            scale: scale,
            child: Container(
              width: widget.size,
              height: widget.size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: bg,
                boxShadow: [
                  BoxShadow(
                    color: bg.withValues(alpha: 0.35),
                    blurRadius: widget.isRecording ? 24 : 12,
                    spreadRadius: widget.isRecording ? 4 : 0,
                  ),
                ],
              ),
              child: Icon(
                widget.isRecording ? Icons.stop_rounded : Icons.mic_rounded,
                color: fg,
                size: widget.size * 0.42,
              ),
            ),
          );
        },
      ),
    );
  }
}
