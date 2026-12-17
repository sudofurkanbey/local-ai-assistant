import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';

/// Voice recording overlay with sound-reactive wave animation.
/// Three phases:
///   1. LISTENING  – sound-reactive wave bars + red square stop button
///   2. PREVIEW    – shows recognised text + Send button
class VoiceInputOverlay extends StatefulWidget {
  final String recognisedText;
  final bool isListening;        // true while actively recording
  final double soundLevel;       // dB level from speech_to_text (-2 to ~10)
  final VoidCallback onCancel;
  final VoidCallback onCommit;
  final VoidCallback onSend;
  final bool isDark;

  const VoiceInputOverlay({
    super.key,
    required this.recognisedText,
    required this.isListening,
    required this.soundLevel,
    required this.onCancel,
    required this.onCommit,
    required this.onSend,
    required this.isDark,
  });

  @override
  State<VoiceInputOverlay> createState() => _VoiceInputOverlayState();
}

class _VoiceInputOverlayState extends State<VoiceInputOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _waveController;

  static const int _barCount = 24;
  final _rand = math.Random(42);
  late final List<double> _phases;
  late final List<double> _baseAmplitudes;

  @override
  void initState() {
    super.initState();
    _phases = List.generate(_barCount, (_) => _rand.nextDouble() * 2 * math.pi);
    _baseAmplitudes = List.generate(_barCount, (_) => 0.3 + _rand.nextDouble() * 0.7);
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
  }

  @override
  void dispose() {
    _waveController.dispose();
    super.dispose();
  }

  bool get _isPreview => !widget.isListening && widget.recognisedText.trim().isNotEmpty;

  /// Normalize dB level (-2..10) to 0..1 range
  double get _normalizedLevel {
    final clamped = widget.soundLevel.clamp(-2.0, 10.0);
    return ((clamped + 2.0) / 12.0).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.isDark ? Colors.purpleAccent : Colors.pinkAccent;
    final bg = widget.isDark
        ? Colors.black.withOpacity(0.35)
        : Colors.white.withOpacity(0.45);
    final border = widget.isDark
        ? Colors.white.withOpacity(0.1)
        : Colors.black.withOpacity(0.1);

    return Padding(
      padding: const EdgeInsets.only(bottom: 24, left: 16, right: 16, top: 8),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(32),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: bg,
              border: Border.all(color: border, width: 1.5),
              borderRadius: BorderRadius.circular(32),
            ),
            child: Row(
              children: [
                // Cancel X
                GestureDetector(
                  onTap: widget.onCancel,
                  child: Container(
                    width: 36, height: 36,
                    decoration: BoxDecoration(
                      color: Colors.red.withOpacity(0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.close, color: Colors.redAccent, size: 18),
                  ),
                ),
                const SizedBox(width: 12),
                // Centre
                Expanded(child: _buildCentre(accent)),
                const SizedBox(width: 12),
                // Right button
                _buildRightButton(accent),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCentre(Color accent) {
    if (_isPreview) {
      return Text(
        widget.recognisedText,
        style: TextStyle(
          color: widget.isDark ? Colors.white : Colors.black87,
          fontSize: 15,
        ),
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
      );
    }

    // Sound-reactive wave bars
    final level = _normalizedLevel;
    return SizedBox(
      height: 36,
      child: AnimatedBuilder(
        animation: _waveController,
        builder: (context, child) => Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: List.generate(_barCount, (i) {
            final t = _waveController.value * 2 * math.pi + _phases[i];
            // Base sine wave (small idle movement) + voice-reactive boost
            final idleWave = (math.sin(t) * 0.5 + 0.5) * 0.25;
            final voiceBoost = level * _baseAmplitudes[i];
            final combined = idleWave + voiceBoost;
            final h = 3.0 + combined * 28.0;
            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 1.2),
              width: 3,
              height: h,
              decoration: BoxDecoration(
                color: accent.withOpacity(0.4 + combined * 0.6),
                borderRadius: BorderRadius.circular(2),
              ),
            );
          }),
        ),
      ),
    );
  }

  Widget _buildRightButton(Color accent) {
    if (_isPreview) {
      return GestureDetector(
        onTap: widget.onSend,
        child: Container(
          width: 44, height: 44,
          decoration: BoxDecoration(
            color: accent.withOpacity(0.2),
            shape: BoxShape.circle,
          ),
          child: Icon(Icons.send_rounded, color: accent, size: 20),
        ),
      );
    }

    // Listening – red square stop button
    return GestureDetector(
      onTap: widget.onCommit,
      child: Container(
        width: 44, height: 44,
        decoration: BoxDecoration(
          color: Colors.redAccent.withOpacity(0.2),
          shape: BoxShape.circle,
          border: Border.all(
            color: Colors.redAccent.withOpacity(0.4),
            width: 1.5,
          ),
        ),
        child: Center(
          child: Container(
            width: 16, height: 16,
            decoration: BoxDecoration(
              color: Colors.redAccent,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ),
      ),
    );
  }
}
