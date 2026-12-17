import 'dart:ui';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:flutter_edge_tts/flutter_edge_tts.dart';
import 'package:audioplayers/audioplayers.dart';
import '../services/localization_service.dart';
import '../services/lmstudio_service.dart';
import '../services/openai_tts_service.dart';
import '../services/gemini_tts_service.dart';
import 'math_markdown.dart';


class MessageBubble extends StatefulWidget {
  final String text;
  final bool isMe;
  final String? imagePath;
  final List<String>? imagePaths;
  final List<String>? documentNames;
  final VoidCallback? onEdit;
  final VoidCallback? onRegenerate;
  final bool isLatestAssistantMessage;
  final String? speed;

  const MessageBubble({
    super.key,
    required this.text,
    required this.isMe,
    this.imagePath,
    this.imagePaths,
    this.documentNames,
    this.onEdit,
    this.onRegenerate,
    this.isLatestAssistantMessage = false,
    this.speed,
  });

  @override
  State<MessageBubble> createState() => _MessageBubbleState();
}

class _MessageBubbleState extends State<MessageBubble> with SingleTickerProviderStateMixin {
  final AudioPlayer _audioPlayer = AudioPlayer();
  bool _isSpeaking = false;
  late AnimationController _shimmerController;

  @override
  void initState() {
    super.initState();
    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    )..repeat();
    
    _audioPlayer.onPlayerStateChanged.listen((state) {
      if (state == PlayerState.completed || state == PlayerState.stopped) {
        if (mounted) {
          setState(() {
            _isSpeaking = false;
          });
        }
      }
    });
  }

  @override
  void dispose() {
    _shimmerController.dispose();
    _audioPlayer.dispose();
    super.dispose();
  }

  void _toggleSpeak() async {
    HapticFeedback.lightImpact();
    if (_isSpeaking) {
      await _audioPlayer.stop();
      if (mounted) {
        setState(() {
          _isSpeaking = false;
        });
      }
    } else {
      if (mounted) {
        setState(() {
          _isSpeaking = true;
        });
      }
      
      try {
        bool played = false;
        if (LMStudioService.activeTtsProvider == 'openai' && LMStudioService.openaiTtsKey.isNotEmpty) {
          final audioBytes = await OpenAITtsService.synthesize(widget.text);
          if (audioBytes != null) {
            await _audioPlayer.play(BytesSource(audioBytes));
            played = true;
          }
        } else if (LMStudioService.activeTtsProvider == 'gemini' && LMStudioService.geminiApiKey.isNotEmpty) {
          final audioBytes = await GeminiTtsService.synthesize(widget.text);
          if (audioBytes != null) {
            await _audioPlayer.play(BytesSource(audioBytes));
            played = true;
          }
        }

        if (!played) {
          final lang = LocalizationService.currentLanguage == 'tr' ? 'tr-TR' : 'en-US';
        final voiceId = lang == 'tr-TR' ? 'tr-TR-EmelNeural' : 'en-US-AriaNeural';

        final tts = FlutterEdgeTts(
          voice: voiceId,
          voiceLocale: lang,
          outputFormat: EdgeTtsOutputFormat.audio24Khz96KbitrateMonoMp3,
        );

          final result = await tts.synthesize(widget.text);
          await tts.close();

          await _audioPlayer.play(BytesSource(result.audioBytes));
        }
        
      } catch (e) {
        if (mounted) {
          setState(() {
            _isSpeaking = false;
          });
        }
      }
    }
  }

  void _showFullImage(BuildContext context, String path) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withOpacity(0.85),
      builder: (context) {
        return GestureDetector(
          onTap: () => Navigator.pop(context),
          child: Dialog(
            backgroundColor: Colors.transparent,
            elevation: 0,
            insetPadding: const EdgeInsets.all(16),
            child: InteractiveViewer(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.file(
                  File(path),
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final hasImages = (widget.imagePaths != null && widget.imagePaths!.isNotEmpty) || widget.imagePath != null;
    final hasDocs = widget.documentNames != null && widget.documentNames!.isNotEmpty;

    if (hasImages || hasDocs) {
      final List<String> paths = widget.imagePaths != null
          ? List<String>.from(widget.imagePaths!)
          : (widget.imagePath != null ? [widget.imagePath!] : []);

      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Align(
          alignment: Alignment.centerRight,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (paths.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8.0),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.end,
                    children: paths.map((path) {
                      return GestureDetector(
                        onTap: () => _showFullImage(context, path),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.file(
                            File(path),
                            width: paths.length == 1 ? 180 : 80,
                            height: paths.length == 1 ? 180 : 80,
                            fit: BoxFit.cover,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              if (hasDocs)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8.0),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.end,
                    children: widget.documentNames!.map((name) {
                      final isPdf = name.toLowerCase().endsWith('.pdf');
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: isDark ? Colors.tealAccent.withOpacity(0.1) : Colors.teal.withOpacity(0.15),
                          border: Border.all(
                            color: isDark ? Colors.tealAccent.withOpacity(0.3) : Colors.teal.withOpacity(0.3),
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isPdf ? Icons.picture_as_pdf_rounded : Icons.description_rounded,
                              color: isDark ? Colors.tealAccent : Colors.teal[700],
                              size: 16,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              name,
                              style: TextStyle(
                                color: isDark ? Colors.white70 : Colors.black87,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
              if (widget.text.isNotEmpty) ...[
                const SizedBox(height: 6),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.of(context).size.width * 0.85 > 550.0 
                        ? 550.0 
                        : MediaQuery.of(context).size.width * 0.85, 
                  ),
                  child: ClipRRect(
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(20),
                      topRight: Radius.circular(20),
                      bottomLeft: Radius.circular(20),
                      bottomRight: Radius.circular(4),
                    ),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
                      child: AnimatedBuilder(
                        animation: _shimmerController,
                        builder: (context, child) {
                          return CustomPaint(
                            foregroundPainter: GlassBorderPainter(
                              animationValue: _shimmerController.value,
                              isDark: isDark,
                              borderRadius: const BorderRadius.only(
                                topLeft: Radius.circular(20),
                                topRight: Radius.circular(20),
                                bottomLeft: Radius.circular(20),
                                bottomRight: Radius.circular(4),
                              ),
                            ),
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: isDark
                                      ? [
                                          Colors.blueAccent.withOpacity(0.25),
                                          Colors.blueAccent.withOpacity(0.10),
                                        ]
                                      : [
                                          Colors.blue.withOpacity(0.40),
                                          Colors.blue.withOpacity(0.20),
                                        ],
                                ),
                                borderRadius: const BorderRadius.only(
                                  topLeft: Radius.circular(20),
                                  topRight: Radius.circular(20),
                                  bottomLeft: Radius.circular(20),
                                  bottomRight: Radius.circular(4),
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                child: GestureDetector(
                                  onLongPressStart: (details) {
                                    HapticFeedback.mediumImpact(); 
                                    final RenderBox overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
                                    final offset = details.globalPosition;
                                    
                                    showMenu(
                                      context: context,
                                      position: RelativeRect.fromRect(
                                        Rect.fromPoints(
                                          Offset(offset.dx, offset.dy + 10), 
                                          Offset(offset.dx, offset.dy + 10),
                                        ),
                                        Offset.zero & overlay.size,
                                      ),
                                      color: Colors.transparent, 
                                      elevation: 0,
                                      items: <PopupMenuEntry<dynamic>>[
                                        PopupMenuItem(
                                          padding: EdgeInsets.zero,
                                          enabled: false,
                                          child: ClipRRect(
                                            borderRadius: BorderRadius.circular(16),
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                                              decoration: BoxDecoration(
                                                color: isDark ? const Color(0xFF16213e) : Colors.white,
                                                borderRadius: BorderRadius.circular(16),
                                                boxShadow: [
                                                  BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 10, offset: const Offset(0, 4))
                                                ],
                                              ),
                                                child: Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    GestureDetector(
                                                      behavior: HitTestBehavior.opaque,
                                                      onTap: () {
                                                        final messenger = ScaffoldMessenger.of(context);
                                                        Navigator.pop(context);
                                                        HapticFeedback.lightImpact();
                                                        Clipboard.setData(ClipboardData(text: widget.text));
                                                        messenger.showSnackBar(
                                                          SnackBar(
                                                            content: Text(LocalizationService.t('copied')),
                                                            duration: const Duration(seconds: 1),
                                                            backgroundColor: Colors.purpleAccent,
                                                          ),
                                                        );
                                                      },
                                                      child: Container(
                                                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                                        child: Row(
                                                          children: [
                                                            Icon(Icons.copy_rounded, color: isDark ? Colors.white : Colors.black87, size: 18),
                                                            const SizedBox(width: 8),
                                                            Text(
                                                              LocalizationService.t('copy'),
                                                              style: TextStyle(
                                                                color: isDark ? Colors.white : Colors.black87,
                                                                fontSize: 14,
                                                                fontWeight: FontWeight.w600,
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                    ),
                                                    if (widget.onEdit != null) ...[
                                                      Container(
                                                        width: 1,
                                                        height: 20,
                                                        color: isDark ? Colors.white24 : Colors.black12,
                                                      ),
                                                      GestureDetector(
                                                        behavior: HitTestBehavior.opaque,
                                                        onTap: () {
                                                          Navigator.pop(context);
                                                          widget.onEdit?.call();
                                                        },
                                                        child: Container(
                                                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                                          child: Row(
                                                            children: [
                                                              Icon(Icons.edit_rounded, color: isDark ? Colors.white : Colors.black87, size: 18),
                                                              const SizedBox(width: 8),
                                                              Text(
                                                                LocalizationService.t('edit'),
                                                                style: TextStyle(
                                                                  color: isDark ? Colors.white : Colors.black87,
                                                                  fontSize: 14,
                                                                  fontWeight: FontWeight.w600,
                                                                ),
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                      ],
                                    );
                                  },
                                  child: Text(
                                    widget.text,
                                    style: TextStyle(
                                      color: isDark ? Colors.white : Colors.black87,
                                      fontSize: 16,
                                      height: 1.3,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }

    if (!widget.isMe) {
      if (widget.text.trim().isEmpty) {
        return const SizedBox.shrink();
      }
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MarkdownBody(
              data: preprocessMathText(widget.text),
              selectable: false,
              extensionSet: md.ExtensionSet.gitHubFlavored,
              builders: {
                'code': CodeBlockBuilder(isDark: isDark),
                'blockquote': BlockquoteBuilder(isDark: isDark),
              },
              styleSheet: MarkdownStyleSheet(
                p: TextStyle(
                  color: isDark ? Colors.white : Colors.black87,
                  fontSize: 16,
                  height: 1.5,
                ),
                h1: TextStyle(color: isDark ? Colors.white : Colors.black87, height: 1.5),
                h2: TextStyle(color: isDark ? Colors.white : Colors.black87, height: 1.5),
                h3: TextStyle(color: isDark ? Colors.white : Colors.black87, height: 1.5),
                h4: TextStyle(color: isDark ? Colors.white : Colors.black87, height: 1.5),
                h5: TextStyle(color: isDark ? Colors.white : Colors.black87, height: 1.5),
                h6: TextStyle(color: isDark ? Colors.white : Colors.black87, height: 1.5),
                code: TextStyle(
                  color: isDark ? const Color(0xFF93C5FD) : const Color(0xFF1E40AF),
                  backgroundColor: isDark ? const Color(0x223B82F6) : const Color(0x121E40AF),
                  fontFamily: 'monospace',
                  fontSize: 14.0,
                  fontWeight: FontWeight.w600,
                ),
                codeblockPadding: EdgeInsets.zero,
                codeblockDecoration: const BoxDecoration(color: Colors.transparent),
                blockquotePadding: EdgeInsets.zero,
                blockquoteDecoration: const BoxDecoration(color: Colors.transparent),
                blockquote: TextStyle(
                  color: isDark ? Colors.white70 : Colors.black54,
                  fontStyle: FontStyle.italic,
                  fontSize: 15,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GestureDetector(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        _toggleSpeak();
                      },
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.05),
                        ),
                        child: Icon(
                          _isSpeaking ? Icons.stop_circle_rounded : Icons.volume_up_rounded,
                          color: isDark ? Colors.white70 : Colors.black54,
                          size: 18,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        Clipboard.setData(ClipboardData(text: widget.text));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(LocalizationService.t('copied')),
                            duration: const Duration(seconds: 1),
                            backgroundColor: Colors.purpleAccent,
                          ),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.05),
                        ),
                        child: Icon(
                          Icons.copy_rounded,
                          color: isDark ? Colors.white70 : Colors.black54,
                          size: 18,
                        ),
                      ),
                    ),
                    if (widget.isLatestAssistantMessage && widget.onRegenerate != null) ...[
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: () {
                          HapticFeedback.lightImpact();
                          widget.onRegenerate?.call();
                        },
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.05),
                          ),
                          child: Icon(
                            Icons.refresh_rounded,
                            color: isDark ? Colors.white70 : Colors.black54,
                            size: 18,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (widget.speed != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white.withOpacity(0.04) : Colors.black.withOpacity(0.03),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.03),
                      ),
                    ),
                    child: Text(
                      widget.speed!,
                      style: TextStyle(
                        color: isDark ? Colors.white38 : Colors.black38,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Align(
        alignment: Alignment.centerRight,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.85, 
          ),
          child: ClipRRect(
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(20),
              topRight: Radius.circular(20),
              bottomLeft: Radius.circular(20),
              bottomRight: Radius.circular(4),
            ),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
              child: AnimatedBuilder(
              animation: _shimmerController,
              builder: (context, child) {
                return CustomPaint(
                  foregroundPainter: GlassBorderPainter(
                    animationValue: _shimmerController.value,
                    isDark: isDark,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(20),
                      topRight: Radius.circular(20),
                      bottomLeft: Radius.circular(20),
                      bottomRight: Radius.circular(4),
                    ),
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: isDark
                            ? [
                                Colors.blueAccent.withOpacity(0.25),
                                Colors.blueAccent.withOpacity(0.10),
                              ]
                            : [
                                Colors.blue.withOpacity(0.40),
                                Colors.blue.withOpacity(0.20),
                              ],
                      ),
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(20),
                        topRight: Radius.circular(20),
                        bottomLeft: Radius.circular(20),
                        bottomRight: Radius.circular(4),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      child: GestureDetector(
                        onLongPressStart: (details) {
                          HapticFeedback.mediumImpact(); 
                          final RenderBox overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
                          final offset = details.globalPosition;
                          
                          showMenu(
                            context: context,
                            position: RelativeRect.fromRect(
                              Rect.fromPoints(
                                Offset(offset.dx, offset.dy + 10), 
                                Offset(offset.dx, offset.dy + 10),
                              ),
                              Offset.zero & overlay.size,
                            ),
                            color: Colors.transparent, 
                            elevation: 0,
                            items: <PopupMenuEntry<dynamic>>[
                              PopupMenuItem(
                                padding: EdgeInsets.zero,
                                enabled: false,
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(16),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: isDark ? const Color(0xFF16213e) : Colors.white,
                                      borderRadius: BorderRadius.circular(16),
                                      boxShadow: [
                                        BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 10, offset: const Offset(0, 4))
                                      ],
                                    ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          GestureDetector(
                                            behavior: HitTestBehavior.opaque,
                                            onTap: () {
                                              final messenger = ScaffoldMessenger.of(context);
                                              Navigator.pop(context);
                                              HapticFeedback.lightImpact();
                                              Clipboard.setData(ClipboardData(text: widget.text));
                                              messenger.showSnackBar(
                                                SnackBar(
                                                  content: Text(LocalizationService.t('copied')),
                                                  duration: const Duration(seconds: 1),
                                                  backgroundColor: Colors.purpleAccent,
                                                ),
                                              );
                                            },
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                              child: Row(
                                                children: [
                                                  Icon(Icons.copy_rounded, color: isDark ? Colors.white : Colors.black87, size: 18),
                                                  const SizedBox(width: 8),
                                                  Text(
                                                    LocalizationService.t('copy'),
                                                    style: TextStyle(
                                                      color: isDark ? Colors.white : Colors.black87,
                                                      fontSize: 14,
                                                      fontWeight: FontWeight.w600,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                          if (widget.onEdit != null) ...[
                                            Container(
                                              width: 1,
                                              height: 20,
                                              color: isDark ? Colors.white24 : Colors.black12,
                                            ),
                                            GestureDetector(
                                              behavior: HitTestBehavior.opaque,
                                              onTap: () {
                                                Navigator.pop(context);
                                                widget.onEdit?.call();
                                              },
                                              child: Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                                child: Row(
                                                  children: [
                                                    Icon(Icons.edit_rounded, color: isDark ? Colors.white : Colors.black87, size: 18),
                                                    const SizedBox(width: 8),
                                                    Text(
                                                      LocalizationService.t('edit'),
                                                      style: TextStyle(
                                                        color: isDark ? Colors.white : Colors.black87,
                                                        fontSize: 14,
                                                        fontWeight: FontWeight.w600,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                        child: Text(
                          widget.text,
                          style: TextStyle(
                            color: isDark ? Colors.white : Colors.black87,
                            fontSize: 16,
                            height: 1.3,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
            ),
          ),
        ),
      ),
    );
  }
}

class GlassBorderPainter extends CustomPainter {
  final double animationValue;
  final bool isDark;
  final BorderRadius borderRadius;

  GlassBorderPainter({
    required this.animationValue,
    required this.isDark,
    required this.borderRadius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(0.75);
    final rrect = borderRadius.toRRect(rect);
    
    final double opacityFactor = math.sin(animationValue * math.pi);
    
    final paint = Paint()
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke
      ..shader = LinearGradient(
        begin: Alignment(-2.0 + animationValue * 4.0, -1.0),
        end: Alignment(-1.0 + animationValue * 4.0, 1.0),
        colors: isDark
            ? [
                Colors.white.withOpacity(0.08),
                Colors.white.withOpacity(0.08 + 0.37 * opacityFactor),
                Colors.white.withOpacity(0.08),
              ]
            : [
                Colors.white.withOpacity(0.25),
                Colors.white.withOpacity(0.25 + 0.60 * opacityFactor),
                Colors.white.withOpacity(0.25),
              ],
        stops: const [0.0, 0.5, 1.0],
      ).createShader(rect);

    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(covariant GlassBorderPainter oldDelegate) {
    return oldDelegate.animationValue != animationValue || oldDelegate.isDark != isDark;
  }
}

class CodeBlockBuilder extends MarkdownElementBuilder {
  final bool isDark;
  
  CodeBlockBuilder({required this.isDark});

  @override
  Widget? visitElementAfter(md.Element element, TextStyle? preferredStyle) {
    try {
      final String rawContent = element.textContent;
      if (!rawContent.contains('\n')) {
        return null;
      }
      final String codeContent = rawContent.trimRight();

      String language = "";
      if (element.attributes.containsKey('class')) {
        final className = element.attributes['class']!;
        if (className.startsWith('language-')) {
          language = className.substring(9).toLowerCase();
        }
      }

      if (language == 'math' || language == 'latex' || language == 'tex') {
        return MathCardWidget(
          mathCode: codeContent,
          isDark: isDark,
        );
      }


      bool isCopied = false;

      return StatefulBuilder(
        builder: (context, setState) {

          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 8.0),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Container(
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF141414) : const Color(0xFFF8F8F8),
                  border: Border.all(
                    color: isDark ? Colors.white10 : Colors.black.withOpacity(0.06),
                    width: 1.5,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      color: isDark ? const Color(0xFF1E1E1E) : const Color(0xFFEFEFEF),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(width: 8, height: 8, decoration: const BoxDecoration(color: Colors.redAccent, shape: BoxShape.circle)),
                              const SizedBox(width: 4),
                              Container(width: 8, height: 8, decoration: const BoxDecoration(color: Colors.amber, shape: BoxShape.circle)),
                              const SizedBox(width: 4),
                              Container(width: 8, height: 8, decoration: const BoxDecoration(color: Colors.green, shape: BoxShape.circle)),
                              if (language.isNotEmpty) ...[
                                const SizedBox(width: 12),
                                Text(
                                  language.toUpperCase(),
                                  style: TextStyle(
                                    color: isDark ? Colors.white38 : Colors.black38,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          GestureDetector(
                            onTap: () {
                              HapticFeedback.lightImpact();
                              Clipboard.setData(ClipboardData(text: codeContent));
                              setState(() {
                                isCopied = true;
                              });
                              Future.delayed(const Duration(seconds: 2), () {
                                if (context.mounted) {
                                  setState(() {
                                    isCopied = false;
                                  });
                                }
                              });
                            },
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 200),
                              child: isCopied
                                  ? const Row(
                                      key: ValueKey("copied"),
                                      children: [
                                        Icon(Icons.check_rounded, color: Colors.green, size: 14),
                                        SizedBox(width: 4),
                                        Text(
                                          "Copied!",
                                          style: TextStyle(color: Colors.green, fontSize: 11, fontWeight: FontWeight.w600),
                                        ),
                                      ],
                                    )
                                  : Row(
                                      key: const ValueKey("copy"),
                                      children: [
                                        Icon(
                                          Icons.copy_rounded,
                                          color: isDark ? Colors.white54 : Colors.black54,
                                          size: 14,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          "Copy",
                                          style: TextStyle(
                                            color: isDark ? Colors.white54 : Colors.black54,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(16),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Text(
                          codeContent,
                          style: TextStyle(
                            color: isDark ? const Color(0xFFF8F8F2) : const Color(0xFF27272A),
                            fontFamily: 'monospace',
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    } catch (e) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E1E2E) : const Color(0xFFF3F3F7),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          element.textContent,
          style: TextStyle(
            color: isDark ? Colors.white70 : Colors.black87,
            fontFamily: 'monospace',
            fontSize: 13,
          ),
        ),
      );
    }
  }
}

class BlockquoteBuilder extends MarkdownElementBuilder {
  final bool isDark;

  BlockquoteBuilder({required this.isDark});

  @override
  Widget? visitElementAfter(md.Element element, TextStyle? preferredStyle) {
    try {
      final String quoteContent = element.textContent.trim();
      bool isCopied = false;

      return StatefulBuilder(
        builder: (context, setState) {
          final gradientColors = isDark 
              ? [const Color(0xFF1E293B).withOpacity(0.9), const Color(0xFF0F172A).withOpacity(0.9)]
              : [Colors.blue.shade50.withOpacity(0.9), Colors.white];
          
          final accentGradient = isDark
              ? const LinearGradient(
                  colors: [Colors.purpleAccent, Colors.blueAccent],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                )
              : LinearGradient(
                  colors: [Colors.blue.shade600, Colors.blue.shade400],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                );

          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 12.0),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark ? Colors.white.withOpacity(0.08) : Colors.black.withOpacity(0.05),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: isDark ? Colors.black.withOpacity(0.25) : Colors.black.withOpacity(0.03),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: gradientColors,
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: Stack(
                    children: [
                      // Large background quote mark
                      Positioned(
                        top: -15,
                        left: -10,
                        child: Icon(
                          Icons.format_quote_rounded,
                          size: 90,
                          color: isDark ? Colors.white.withOpacity(0.04) : Colors.blue.withOpacity(0.03),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 40, 16),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Beautiful rounded vertical gradient accent bar
                            Container(
                              width: 4,
                              height: 48,
                              margin: const EdgeInsets.only(top: 4, right: 16),
                              decoration: BoxDecoration(
                                gradient: accentGradient,
                                borderRadius: BorderRadius.circular(2),
                                boxShadow: [
                                  if (isDark)
                                    BoxShadow(
                                      color: Colors.blueAccent.withOpacity(0.3),
                                      blurRadius: 4,
                                      spreadRadius: 1,
                                    ),
                                ],
                              ),
                            ),
                            // Content column
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Small uppercase badge
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: isDark ? Colors.purpleAccent.withOpacity(0.15) : Colors.blue.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      LocalizationService.currentLanguage == 'tr' ? 'ALINTI' : 'QUOTE',
                                      style: TextStyle(
                                        color: isDark ? Colors.purpleAccent : Colors.blue.shade700,
                                        fontSize: 9,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 1.5,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    quoteContent,
                                    style: TextStyle(
                                      color: isDark ? Colors.white.withOpacity(0.9) : Colors.black87,
                                      fontStyle: FontStyle.italic,
                                      fontSize: 14.5,
                                      height: 1.6,
                                      letterSpacing: 0.1,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Copy Button in top right
                      Positioned(
                        top: 12,
                        right: 12,
                        child: GestureDetector(
                          onTap: () {
                            HapticFeedback.lightImpact();
                            Clipboard.setData(ClipboardData(text: quoteContent));
                            setState(() {
                              isCopied = true;
                            });
                            Future.delayed(const Duration(seconds: 2), () {
                              if (context.mounted) {
                                setState(() {
                                  isCopied = false;
                                });
                              }
                            });
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: isCopied 
                                  ? (isDark ? Colors.green.withOpacity(0.2) : Colors.green.withOpacity(0.1))
                                  : (isDark ? Colors.white.withOpacity(0.08) : Colors.black.withOpacity(0.05)),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              isCopied ? Icons.check_rounded : Icons.copy_rounded,
                              size: 16,
                              color: isCopied 
                                  ? (isDark ? Colors.greenAccent : Colors.green)
                                  : (isDark ? Colors.white70 : Colors.black54),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      );
    } catch (e) {
      return Text(element.textContent);
    }
  }
}
