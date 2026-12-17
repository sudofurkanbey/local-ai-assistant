import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:record/record.dart';
import 'package:path_provider/path_provider.dart';
import 'package:file_picker/file_picker.dart';
import '../services/lmstudio_service.dart';
import '../services/localization_service.dart';
import '../services/groq_stt_service.dart';
import 'voice_input_overlay.dart';

class GlassInput extends StatefulWidget {
  final Function(String, List<XFile>, List<File>) onSend;
  final VoidCallback onProviderClick;
  final VoidCallback onLiveModeClick;
  final bool isGenerating;
  final TextEditingController? controller;

  const GlassInput({
    super.key,
    required this.onSend,
    required this.onProviderClick,
    required this.onLiveModeClick,
    required this.isGenerating,
    this.controller,
  });

  @override
  State<GlassInput> createState() => _GlassInputState();
}

class _GlassInputState extends State<GlassInput> {
  late final TextEditingController _controller;
  final ImagePicker _picker = ImagePicker();
  final List<XFile> _selectedImages = [];
  final List<File> _selectedDocuments = [];
  bool _hasTextOrImage = false;

  stt.SpeechToText? _speech;
  final AudioRecorder _audioRecorder = AudioRecorder();
  String? _recordPath;
  bool _useGroqStt = false;

  bool _isListening = false;       // overlay is showing
  bool _isActivelyRecording = false; // mic is actively capturing
  double _soundLevel = 0.0;       // dB from speech_to_text
  String _accumulatedText = "";    // collected silently while recording
  String _previewText = "";        // shown after user hits stop
  String _textBeforeDictation = "";

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? TextEditingController();
    _controller.addListener(_updateButtonState);
  }

  void _updateButtonState() {
    final hasContent = _controller.text.isNotEmpty || _selectedImages.isNotEmpty || _selectedDocuments.isNotEmpty;
    if (_hasTextOrImage != hasContent) {
      setState(() {
        _hasTextOrImage = hasContent;
      });
    }
  }

  Future<void> _initSpeech() async {
    if (_speech != null) return;
    _speech = stt.SpeechToText();
    try {
      await _speech!.initialize(
        onStatus: (status) {
          // Don't auto-close on status changes — user controls stop
        },
        onError: (error) {
          // Speech engine error — keep overlay open but stop recording
          if (mounted && _isActivelyRecording) {
            setState(() {
              _isActivelyRecording = false;
            });
          }
        },
      );
    } catch (e) {
      // ignore
    }
  }

  void _toggleListening() async {
    HapticFeedback.lightImpact();
    if (_isListening) {
      _cancelVoice();
      return;
    }

    _useGroqStt = LMStudioService.groqApiKey.isNotEmpty;

    var status = await Permission.microphone.request();
    if (!status.isGranted) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(LocalizationService.t('mic_denied'))),
        );
      }
      return;
    }

    _textBeforeDictation = _controller.text.trim();

    if (_useGroqStt) {
      final dir = await getTemporaryDirectory();
      _recordPath = '${dir.path}/groq_audio_${DateTime.now().millisecondsSinceEpoch}.m4a';

      if (await _audioRecorder.hasPermission()) {
        await _audioRecorder.start(const RecordConfig(encoder: AudioEncoder.aacLc), path: _recordPath!);
        
        _audioRecorder.onAmplitudeChanged(const Duration(milliseconds: 100)).listen((amp) {
          if (mounted && _isActivelyRecording) {
            setState(() {
              double val = amp.current + 40;
              if (val < 0) val = 0;
              _soundLevel = val / 4; 
            });
          }
        });

        setState(() {
          _isListening = true;
          _isActivelyRecording = true;
          _soundLevel = 0.0;
          _accumulatedText = "Dinliyor...";
          _previewText = "";
        });
      }
    } else {
      await _initSpeech();
      if (_speech != null && _speech!.isAvailable) {
        setState(() {
          _isListening = true;
          _isActivelyRecording = true;
          _soundLevel = 0.0;
          _accumulatedText = "";
          _previewText = "";
        });
        await _speech!.listen(
          onResult: (result) {
            if (mounted) {
              setState(() {
                _accumulatedText = result.recognizedWords;
              });
            }
          },
          onSoundLevelChange: (level) {
            if (mounted) {
              setState(() {
                _soundLevel = level;
              });
            }
          },
          listenMode: stt.ListenMode.dictation,
          pauseFor: const Duration(seconds: 60),
          listenFor: const Duration(minutes: 30),
          partialResults: true,
          localeId: LocalizationService.currentLanguage == 'tr' ? 'tr_TR' : 'en_US',
        );
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(LocalizationService.t('speech_init_failed'))),
          );
        }
      }
    }
  }

  /// User tapped the square stop button — stop recording, drop text into input
  void _commitVoice() async {
    if (_useGroqStt) {
      final path = await _audioRecorder.stop();
      if (mounted) {
        setState(() {
          _isActivelyRecording = false;
          _accumulatedText = LocalizationService.t('processing');
        });
      }

      if (path != null) {
        final text = await GroqSttService.transcribeAudio(path);
        if (mounted) {
          setState(() {
            _isListening = false;
            if (text != null && text.isNotEmpty) {
              final combined = _textBeforeDictation.isEmpty ? text : "$_textBeforeDictation $text";
              _controller.text = combined;
              _controller.selection = TextSelection.fromPosition(TextPosition(offset: _controller.text.length));
            }
            _updateButtonState();
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _isListening = false;
          });
        }
      }
    } else {
      await _speech?.stop();
      if (mounted) {
        final text = _accumulatedText.trim();
        final combined = _textBeforeDictation.isEmpty
            ? text
            : "$_textBeforeDictation $text";
        setState(() {
          _isListening = false;
          _isActivelyRecording = false;
          _soundLevel = 0.0;
          _accumulatedText = "";
          _previewText = "";
          _controller.text = combined;
          _controller.selection = TextSelection.fromPosition(
            TextPosition(offset: _controller.text.length),
          );
          _updateButtonState();
        });
      }
    }
  }

  /// User tapped Send in preview phase
  void _sendVoice() {
    final combined = _textBeforeDictation.isEmpty
        ? _previewText
        : "$_textBeforeDictation $_previewText";
    if (combined.trim().isNotEmpty) {
      widget.onSend(combined.trim(), [], []);
    }
    setState(() {
      _isListening = false;
      _isActivelyRecording = false;
      _soundLevel = 0.0;
      _accumulatedText = "";
      _previewText = "";
    });
  }

  /// User tapped X cancel
  void _cancelVoice() async {
    if (_useGroqStt) {
      await _audioRecorder.stop();
    } else {
      await _speech?.stop();
    }
    
    if (mounted) {
      setState(() {
        _isListening = false;
        _isActivelyRecording = false;
        _soundLevel = 0.0;
        _accumulatedText = "";
        _previewText = "";
      });
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_updateButtonState);
    if (widget.controller == null) {
      _controller.dispose();
    }
    if (_isListening) {
      _speech?.stop();
      _audioRecorder.stop();
    }
    _audioRecorder.dispose();
    super.dispose();
  }

  void _pickImage() {
    _showAttachmentOptions();
  }

  void _showAttachmentOptions() {
    HapticFeedback.lightImpact();
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: isDark ? Colors.black.withOpacity(0.1) : Colors.black.withOpacity(0.05),
      builder: (context) {
        return ClipRRect(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(24),
            topRight: Radius.circular(24),
          ),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              decoration: BoxDecoration(
                color: isDark ? Colors.black.withOpacity(0.3) : Colors.white.withOpacity(0.4),
                border: Border(
                  top: BorderSide(
                    color: isDark ? Colors.white.withOpacity(0.1) : Colors.black.withOpacity(0.1),
                    width: 1.5,
                  ),
                ),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(24),
                  topRight: Radius.circular(24),
                ),
              ),
              child: SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 20),
                      decoration: BoxDecoration(
                        color: isDark ? Colors.white24 : Colors.black12,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    Column(
                      children: [
                        _buildOptionListItem(
                          icon: Icons.camera_alt_rounded,
                          title: LocalizationService.t('camera'),
                          description: LocalizationService.t('camera_desc'),
                          isDark: isDark,
                          onTap: () {
                            HapticFeedback.lightImpact();
                            Navigator.pop(context);
                            _processImage(ImageSource.camera);
                          },
                        ),
                        _buildOptionListItem(
                          icon: Icons.photo_library_rounded,
                          title: LocalizationService.t('gallery'),
                          description: LocalizationService.t('gallery_desc'),
                          isDark: isDark,
                          onTap: () {
                            HapticFeedback.lightImpact();
                            Navigator.pop(context);
                            _processImage(ImageSource.gallery);
                          },
                        ),
                        _buildOptionListItem(
                          icon: Icons.insert_drive_file_rounded,
                          title: LocalizationService.t('document_upload'),
                          description: LocalizationService.t('document_upload_desc'),
                          isDark: isDark,
                          onTap: () {
                            HapticFeedback.lightImpact();
                            Navigator.pop(context);
                            _pickDocument();
                          },
                        ),
                        _buildOptionListItem(
                          icon: Icons.dns_rounded,
                          title: LocalizationService.t('provider'),
                          description: LocalizationService.t('provider_desc'),
                          isDark: isDark,
                          onTap: () {
                            HapticFeedback.lightImpact();
                            Navigator.pop(context);
                            widget.onProviderClick();
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildOptionListItem({
    required IconData icon,
    required String title,
    required String description,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: isDark ? Colors.white.withOpacity(0.03) : Colors.black.withOpacity(0.02),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isDark ? Colors.white.withOpacity(0.08) : Colors.black.withOpacity(0.05),
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isDark ? Colors.white.withOpacity(0.08) : Colors.black.withOpacity(0.06),
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                color: isDark ? Colors.white70 : Colors.black87,
                size: 22,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: isDark ? Colors.white : Colors.black87,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    description,
                    style: TextStyle(
                      color: isDark ? Colors.white54 : Colors.black54,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: isDark ? Colors.white30 : Colors.black26,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _processImage(ImageSource source) async {
    try {
      bool isGranted = false;
      if (source == ImageSource.camera) {
        var status = await Permission.camera.request();
        isGranted = status.isGranted;
      } else {
        var photosStatus = await Permission.photos.request();
        var storageStatus = await Permission.storage.request();
        isGranted = photosStatus.isGranted || photosStatus.isLimited || storageStatus.isGranted;
      }

      if (isGranted) {
        if (source == ImageSource.camera) {
          final XFile? image = await _picker.pickImage(source: source);
          if (image != null) {
            setState(() {
              _selectedImages.add(image);
              _updateButtonState();
            });
          }
        } else {
          final List<XFile> images = await _picker.pickMultiImage();
          if (images.isNotEmpty) {
            setState(() {
              _selectedImages.addAll(images);
              _updateButtonState();
            });
          }
        }
      }
    } catch (e) {
    }
  }

  Future<void> _pickDocument() async {
    try {
      FilePickerResult? result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'txt', 'md', 'json', 'js', 'dart', 'py', 'css', 'html'],
      );

      if (result != null && result.files.single.path != null) {
        setState(() {
          _selectedDocuments.add(File(result.files.single.path!));
          _updateButtonState();
        });
      }
    } catch (e) {
    }
  }

  void _handleSend() {
    HapticFeedback.lightImpact();
    if ((_controller.text.trim().isNotEmpty || _selectedImages.isNotEmpty || _selectedDocuments.isNotEmpty) && !widget.isGenerating) {
      widget.onSend(
        _controller.text.trim(),
        List<XFile>.from(_selectedImages),
        List<File>.from(_selectedDocuments),
      );
      _controller.clear();
      setState(() {
        _selectedImages.clear();
        _selectedDocuments.clear();
        _updateButtonState();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    // ── Voice recording overlay ──────────────────────────────────────────
    if (_isListening) {
      return VoiceInputOverlay(
        recognisedText: _previewText,
        isListening: _isActivelyRecording,
        soundLevel: _soundLevel,
        onCancel: _cancelVoice,
        onCommit: _commitVoice,
        onSend: _sendVoice,
        isDark: isDark,
      );
    }

    // ── Normal input bar ─────────────────────────────────────────────────
    return Padding(
      padding: const EdgeInsets.only(bottom: 24, left: 16, right: 16, top: 8),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(40),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            padding: const EdgeInsets.only(left: 8, right: 8, top: 8, bottom: 8),
            decoration: BoxDecoration(
              color: isDark ? Colors.black.withOpacity(0.3) : Colors.white.withOpacity(0.4),
              border: Border.all(
                color: isDark ? Colors.white.withOpacity(0.1) : Colors.black.withOpacity(0.1),
                width: 1.5,
              ),
              borderRadius: BorderRadius.circular(40),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_selectedImages.isNotEmpty || _selectedDocuments.isNotEmpty)
                  Container(
                    height: 80,
                    padding: const EdgeInsets.only(bottom: 8.0, left: 16, top: 8),
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        ..._selectedImages.map((image) {
                          return Padding(
                            padding: const EdgeInsets.only(right: 12.0),
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                GestureDetector(
                                  onTap: () {
                                    showDialog(
                                      context: context,
                                      barrierColor: Colors.black.withOpacity(0.85),
                                      builder: (context) => GestureDetector(
                                        onTap: () => Navigator.pop(context),
                                        child: Dialog(
                                          backgroundColor: Colors.transparent,
                                          elevation: 0,
                                          child: InteractiveViewer(
                                            child: ClipRRect(
                                              borderRadius: BorderRadius.circular(16),
                                              child: Image.file(File(image.path), fit: BoxFit.contain),
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: Image.file(
                                      File(image.path),
                                      width: 60,
                                      height: 60,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                ),
                                Positioned(
                                  top: -8,
                                  right: -8,
                                  child: GestureDetector(
                                    onTap: () {
                                      setState(() {
                                        _selectedImages.remove(image);
                                        _updateButtonState();
                                      });
                                    },
                                    child: Container(
                                      decoration: const BoxDecoration(
                                        color: Colors.black87,
                                        shape: BoxShape.circle,
                                      ),
                                      padding: const EdgeInsets.all(4),
                                      child: const Icon(Icons.close, color: Colors.white, size: 14),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                        ..._selectedDocuments.map((doc) {
                          final name = doc.path.split(Platform.isWindows ? '\\' : '/').last;
                          return Padding(
                            padding: const EdgeInsets.only(right: 12.0),
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Container(
                                  width: 120,
                                  height: 60,
                                  decoration: BoxDecoration(
                                    color: isDark ? Colors.tealAccent.withOpacity(0.1) : Colors.teal.withOpacity(0.15),
                                    border: Border.all(
                                      color: isDark ? Colors.tealAccent.withOpacity(0.3) : Colors.teal.withOpacity(0.3),
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        doc.path.toLowerCase().endsWith('.pdf')
                                            ? Icons.picture_as_pdf_rounded
                                            : Icons.description_rounded,
                                        color: isDark ? Colors.tealAccent : Colors.teal[700],
                                        size: 20,
                                      ),
                                      const SizedBox(height: 4),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 4.0),
                                        child: Text(
                                          name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: isDark ? Colors.white70 : Colors.black87,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Positioned(
                                  top: -8,
                                  right: -8,
                                  child: GestureDetector(
                                    onTap: () {
                                      setState(() {
                                        _selectedDocuments.remove(doc);
                                        _updateButtonState();
                                      });
                                    },
                                    child: Container(
                                      decoration: const BoxDecoration(
                                        color: Colors.black87,
                                        shape: BoxShape.circle,
                                      ),
                                      padding: const EdgeInsets.all(4),
                                      child: const Icon(Icons.close, color: Colors.white, size: 14),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                Row(
                  children: [
                    IconButton(
                      icon: Icon(
                        Icons.add,
                        color: (isDark ? Colors.white70 : Colors.black54).withOpacity(widget.isGenerating ? 0.3 : 1.0),
                      ),
                      onPressed: widget.isGenerating ? null : _pickImage,
                    ),
                    Expanded(
                      child: TextField(
                        controller: _controller,
                        enabled: !widget.isGenerating,
                        maxLines: 4,
                        minLines: 1,
                        style: TextStyle(color: isDark ? Colors.white : Colors.black87),
                        decoration: InputDecoration(
                          hintText: widget.isGenerating ? "${LMStudioService.botName} ${LocalizationService.t('voice_thinking').toLowerCase()}" : LocalizationService.t('chat_hint'),
                          hintStyle: TextStyle(
                            color: isDark ? Colors.white54 : Colors.black54,
                          ),
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
                        ),
                        onSubmitted: (_) => _handleSend(),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.mic_rounded),
                      color: (isDark ? Colors.white70 : Colors.black54).withOpacity(widget.isGenerating ? 0.3 : 1.0),
                      tooltip: LocalizationService.t('voice_typing'),
                      onPressed: widget.isGenerating ? null : _toggleListening,
                    ),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      transitionBuilder: (Widget child, Animation<double> animation) {
                        return ScaleTransition(scale: animation, child: child);
                      },
                      child: widget.isGenerating
                          ? Container(
                              key: const ValueKey('stop_button'),
                              margin: const EdgeInsets.only(right: 8, left: 4),
                              decoration: BoxDecoration(
                                color: isDark ? Colors.redAccent.withOpacity(0.2) : Colors.red.withOpacity(0.1),
                                shape: BoxShape.circle,
                              ),
                              child: IconButton(
                                icon: const Icon(Icons.stop_rounded),
                                color: Colors.redAccent,
                                onPressed: () {
                                  HapticFeedback.lightImpact();
                                  LMStudioService.cancelGeneration();
                                },
                              ),
                            )
                          : _hasTextOrImage
                              ? Container(
                                  key: const ValueKey('send_button'),
                                  margin: const EdgeInsets.only(right: 8, left: 4),
                                  decoration: BoxDecoration(
                                    color: isDark ? Colors.purpleAccent.withOpacity(0.2) : Colors.pink.withOpacity(0.1),
                                    shape: BoxShape.circle,
                                  ),
                                  child: IconButton(
                                    icon: const Icon(Icons.send_rounded),
                                    color: Colors.pinkAccent,
                                    onPressed: _handleSend,
                                  ),
                                )
                              : Container(
                                  key: const ValueKey('live_button'),
                                  margin: const EdgeInsets.only(right: 8, left: 4),
                                  decoration: BoxDecoration(
                                    color: isDark ? Colors.blueAccent.withOpacity(0.2) : Colors.blue.withOpacity(0.1),
                                    shape: BoxShape.circle,
                                  ),
                                  child: IconButton(
                                    icon: const Icon(Icons.graphic_eq_rounded),
                                    color: Colors.blueAccent,
                                    onPressed: () {
                                      HapticFeedback.lightImpact();
                                      widget.onLiveModeClick();
                                    },
                                  ),
                                ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}


