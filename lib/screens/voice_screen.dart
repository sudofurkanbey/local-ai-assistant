import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:flutter_edge_tts/flutter_edge_tts.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_3d_controller/flutter_3d_controller.dart';
import 'package:record/record.dart';
import 'package:path_provider/path_provider.dart';
import '../services/lmstudio_service.dart';
import '../services/localization_service.dart';
import '../services/openai_tts_service.dart';
import '../services/gemini_tts_service.dart';
import '../services/groq_stt_service.dart';

enum VoiceState { idle, listening, thinking, speaking, error }

class VoiceScreen extends StatefulWidget {
  final bool alwaysShow3D;
  final String? folderName;

  const VoiceScreen({super.key, this.alwaysShow3D = false, this.folderName});

  @override
  State<VoiceScreen> createState() => _VoiceScreenState();
}

class _VoiceScreenState extends State<VoiceScreen> with SingleTickerProviderStateMixin {
  late stt.SpeechToText _speech;
  final AudioRecorder _audioRecorder = AudioRecorder();
  String? _recordPath;
  bool _useGroqStt = false;

  final AudioPlayer _audioPlayer = AudioPlayer();
  Flutter3DController? _threeDController;
  
  VoiceState _currentState = VoiceState.idle;
  String _recognizedText = "";
  String _aiResponse = "";
  bool _isInitialized = false;
  bool _showSubtitles = true;
  bool _isModelLoaded = false;
  bool _modelLoadError = false;
  double _modelLoadProgress = 0.0;
  
  String _accumulatedText = "";
  bool _isProcessingVoice = false;

  final List<Map<String, String>> _sessionMessages = [];
  
  Timer? _silenceTimer;
  final ScrollController _scrollController = ScrollController();
  
  late AnimationController _pulseController;
  double _soundLevel = 0.0; 

  @override
  void initState() {
    super.initState();
    _speech = stt.SpeechToText();
    
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..repeat(reverse: true);

    if (!widget.alwaysShow3D) {
      _isModelLoaded = true;
      _initVoiceServices();
    }
  }

  Future<void> _initVoiceServices() async {
    _useGroqStt = LMStudioService.groqApiKey.isNotEmpty;
    
    _audioPlayer.onPlayerStateChanged.listen((state) {
      if (state == PlayerState.completed || state == PlayerState.stopped) {
        if (mounted && _currentState == VoiceState.speaking) {
          setState(() {
            _recognizedText = "";
            _aiResponse = "";
          });
          _changeState(VoiceState.idle);
          _startListening();
        }
      }
    });

    if (_useGroqStt) {
      if (await _audioRecorder.hasPermission()) {
        setState(() {
          _isInitialized = true;
        });
        _startListening();
      } else {
        _changeState(VoiceState.error);
      }
    } else {
      bool available = await _speech.initialize(
        onStatus: (status) {
        if ((status == 'done' || status == 'notListening') && _currentState == VoiceState.listening && !_isProcessingVoice) {
          _processVoiceToAI();
        }
      },
      onError: (errorNotification) {
        if (mounted && !_isProcessingVoice) {
          if (errorNotification.errorMsg == 'error_speech_timeout' || errorNotification.errorMsg == 'error_no_match') {
            final text = _accumulatedText.trim();
            if (text.isNotEmpty) {
              _processVoiceToAI();
            } else {
              _restartListeningSilently();
            }
          } else {
            _changeState(VoiceState.error);
          }
        }
      },
    );

      if (available) {
        setState(() {
          _isInitialized = true;
        });
        _startListening();
      } else {
        _changeState(VoiceState.error);
      }
    }
  }

  void _restartListeningSilently() {
    if (!_isInitialized || _currentState == VoiceState.thinking || _currentState == VoiceState.speaking || _isProcessingVoice) return;
    
    _speech.listen(
      onResult: _onSpeechResult,
      onSoundLevelChange: (level) {
        if (mounted && _currentState == VoiceState.listening) {
          setState(() {
            _soundLevel = level;
          });
        }
      },
      localeId: LocalizationService.currentLanguage == 'tr' ? 'tr_TR' : 'en_US',
      listenMode: stt.ListenMode.dictation,
      pauseFor: const Duration(seconds: 10),
      listenFor: const Duration(minutes: 5),
      partialResults: true,
    );
  }

  void _startListening() async {
    if (!_isInitialized || _currentState == VoiceState.thinking || _currentState == VoiceState.speaking || _isProcessingVoice) return;
    _pulseController.stop();
    _soundLevel = 0.0;
    _accumulatedText = "";
    _isProcessingVoice = false;

    setState(() {
      _recognizedText = LocalizationService.t('i_am_listening');
    });
    _changeState(VoiceState.listening);

    if (_useGroqStt) {
      final dir = await getTemporaryDirectory();
      _recordPath = '${dir.path}/groq_voice_chat_${DateTime.now().millisecondsSinceEpoch}.m4a';

      if (await _audioRecorder.hasPermission()) {
        await _audioRecorder.start(const RecordConfig(encoder: AudioEncoder.aacLc), path: _recordPath!);

        _audioRecorder.onAmplitudeChanged(const Duration(milliseconds: 100)).listen((amp) {
          if (mounted && _currentState == VoiceState.listening) {
            double val = amp.current + 40;
            if (val.isNaN || val.isInfinite || val < 0) val = 0;
            setState(() {
              _soundLevel = val / 4;
            });

            if (val > 1.5) { 
              _silenceTimer?.cancel();
              _silenceTimer = Timer(const Duration(milliseconds: 1500), () {
                if (mounted && _currentState == VoiceState.listening && !_isProcessingVoice) {
                  _processVoiceToAI();
                }
              });
            }
          }
        });
      }
    } else {

      _speech.listen(
        onResult: _onSpeechResult,
        onSoundLevelChange: (level) {
          if (mounted && _currentState == VoiceState.listening) {
            double safeLevel = (level.isNaN || level.isInfinite) ? 0.0 : level;
            setState(() {
              _soundLevel = safeLevel;
            });
          }
        },
        localeId: LocalizationService.currentLanguage == 'tr' ? 'tr_TR' : 'en_US',
        listenMode: stt.ListenMode.dictation,
        pauseFor: const Duration(seconds: 10),
        listenFor: const Duration(minutes: 5),
        partialResults: true,
      );
    }
  }

  void _onSpeechResult(dynamic val) {
    if (!mounted || _isProcessingVoice) return;
    
    _silenceTimer?.cancel();
    _silenceTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && _currentState == VoiceState.listening && !_isProcessingVoice) {
        _processVoiceToAI();
      }
    });

    final words = val.recognizedWords;
    if (words.isNotEmpty) {
      if (val.finalResult) {
        _accumulatedText = words;
      }
      
      setState(() {
        _recognizedText = words;
      });
    }
    
    if (_scrollController.hasClients) {
      _scrollController.position.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _processVoiceToAI() async {
    _silenceTimer?.cancel();
    if (_currentState != VoiceState.listening || _isProcessingVoice) return;
    
    _isProcessingVoice = true;
    _changeState(VoiceState.thinking);
    
    String finalMessage = "";

    if (_useGroqStt) {
      final path = await _audioRecorder.stop();
      if (path != null) {
        setState(() { _recognizedText = "İşleniyor..."; });
        final text = await GroqSttService.transcribeAudio(path);
        if (text != null && text.isNotEmpty) {
          finalMessage = text.trim();
        }
      }
    } else {
      finalMessage = _accumulatedText.isNotEmpty ? _accumulatedText.trim() : _recognizedText.trim();
      await _speech.stop();
    }
    
    if (finalMessage.isEmpty || finalMessage == LocalizationService.t('i_am_listening') || finalMessage == "İşleniyor...") {
      _isProcessingVoice = false;
      _changeState(VoiceState.idle);
      Future.delayed(const Duration(milliseconds: 1000), () {
        if (mounted && _currentState == VoiceState.idle) {
          _startListening(); 
        }
      });
      return;
    }
    
    _pulseController.duration = const Duration(milliseconds: 300);
    _pulseController.repeat(reverse: true);

    setState(() {
      _recognizedText = finalMessage;
    });
    _accumulatedText = "";

    final userMessage = finalMessage;
    _sessionMessages.add({"sender": "user", "text": userMessage});
    
    setState(() {
      _aiResponse = "";
    });
    
    List<Map<String, dynamic>> messagesToSend = List.from(_sessionMessages);
    
    if (widget.folderName != null) {
      final folders = await LMStudioService.getFolders();
      final folder = folders.firstWhere((f) => f['name'] == widget.folderName, orElse: () => {});
      if (folder.isNotEmpty && folder['systemPrompt'] != null && folder['systemPrompt'].toString().trim().isNotEmpty) {
        messagesToSend.insert(0, {"role": "system", "content": folder['systemPrompt'].toString().trim()});
      }
    }
    
    final stream = LMStudioService.sendMessageStream(messagesToSend);
    String fullResponse = "";
    String currentSentence = "";
    bool isSpeakingInitiated = false;

    List<String> audioQueue = [];
    bool isPlayingQueue = false;

    Future<void> playNextInQueue() async {
      if (isPlayingQueue || audioQueue.isEmpty || !mounted) return;
      isPlayingQueue = true;
      
      while (audioQueue.isNotEmpty && mounted) {
        final textChunk = audioQueue.removeAt(0);
        if (textChunk.trim().isEmpty) continue;
        
        try {
          Uint8List? audioBytes;
          if (LMStudioService.activeTtsProvider == 'openai' && LMStudioService.openaiTtsKey.isNotEmpty) {
            audioBytes = await OpenAITtsService.synthesize(textChunk);
          } else if (LMStudioService.activeTtsProvider == 'gemini' && LMStudioService.geminiApiKey.isNotEmpty) {
            audioBytes = await GeminiTtsService.synthesize(textChunk);
          } else {
            final lang = LocalizationService.currentLanguage == 'tr' ? 'tr-TR' : 'en-US';
            final voiceId = lang == 'tr-TR' ? 'tr-TR-EmelNeural' : 'en-US-AriaNeural';
            final edgeTts = FlutterEdgeTts(
              voice: voiceId,
              voiceLocale: lang,
              outputFormat: EdgeTtsOutputFormat.audio24Khz96KbitrateMonoMp3,
            );
            final result = await edgeTts.synthesize(textChunk);
            await edgeTts.close();
            audioBytes = result.audioBytes;
          }
          
          if (audioBytes != null && mounted) {
            await _audioPlayer.play(BytesSource(audioBytes));
            await _audioPlayer.onPlayerComplete.first;
          }
        } catch (e) {
          // Ignore
        }
      }
      isPlayingQueue = false;
    }

    await for (final chunk in stream) {
      if (!mounted) break;
      if (chunk == "[STATE:SEARCHING]") continue;
      
      fullResponse += chunk;
      currentSentence += chunk;
      
      setState(() {
        _aiResponse = fullResponse;
      });
      
      if (!isSpeakingInitiated) {
        isSpeakingInitiated = true;
        _changeState(VoiceState.speaking);
        _isProcessingVoice = false;
        _pulseController.duration = const Duration(seconds: 1);
        _pulseController.repeat(reverse: true);
      }
      
      if (currentSentence.contains(RegExp(r'[.!?]\s+')) || currentSentence.contains('\n')) {
        audioQueue.add(currentSentence);
        currentSentence = "";
        playNextInQueue(); // trigger non-blocking queue processing
      }
    }
    
    // Add the final remaining sentence
    if (currentSentence.trim().isNotEmpty) {
      audioQueue.add(currentSentence);
      currentSentence = "";
      playNextInQueue();
    }
    
    if (mounted) {
      _sessionMessages.add({"sender": "ai", "text": fullResponse});
    }
  }

  void _stopAndClose() async {
    await _speech.stop();
    await _audioPlayer.stop();
    if (mounted) {
      Navigator.pop(context, _sessionMessages); 
    }
  }

  @override
  void dispose() {
    _silenceTimer?.cancel();
    _scrollController.dispose();
    _pulseController.dispose();
    if (_useGroqStt) {
      _audioRecorder.dispose();
    } else {
      _speech.stop();
    }
    _audioPlayer.dispose();
    super.dispose();
  }

  void _updateThreeDAnimation() {
    if (!(LMStudioService.use3dAvatar || widget.alwaysShow3D) || _threeDController == null) return;

    final random = Random();
    String animName;
    
    switch (_currentState) {
      case VoiceState.thinking:
        final options = ['thinking', 'look_around'];
        animName = options[random.nextInt(options.length)];
        break;
      case VoiceState.speaking:
        final options = ['talking', 'talking_1', 'standing_arguing', 'excited'];
        animName = options[random.nextInt(options.length)];
        break;
      case VoiceState.listening:
      case VoiceState.idle:
      case VoiceState.error:
        final options = ['idle', 'female_standing_pose', 'female_standing_pose_1'];
        animName = options[random.nextInt(options.length)];
        break;
    }

    try {
      _threeDController!.playAnimation(animationName: animName);
    } catch (e) {
      // Ignore
    }
  }

  void _changeState(VoiceState newState) {
    if (!mounted) return;
    setState(() {
      _currentState = newState;
    });
    _updateThreeDAnimation();
  }

  Color _getStateColor() {
    switch (_currentState) {
      case VoiceState.listening:
        return Colors.blueAccent;
      case VoiceState.thinking:
        return Colors.purpleAccent;
      case VoiceState.speaking:
        return Colors.greenAccent;
      case VoiceState.error:
        return Colors.redAccent;
      default:
        return Colors.grey;
    }
  }

  String _getStateText() {
    switch (_currentState) {
      case VoiceState.listening:
        return LocalizationService.t('voice_listening');
      case VoiceState.thinking:
        return LocalizationService.t('voice_thinking');
      case VoiceState.speaking:
        return LocalizationService.t('voice_speaking');
      case VoiceState.error:
        return LocalizationService.t('connection_error');
      default:
        return LocalizationService.t('tap_to_start');
    }
  }

  Widget _buildLiveChatUI(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    
    final textColor = isDark ? Colors.white : Colors.black87;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        extendBodyBehindAppBar: true,
        backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
        body: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onVerticalDragEnd: (details) {
            if (details.primaryVelocity! < -300) {
              _threeDController?.setCameraOrbit(0, 80, 4.0);
              _threeDController?.setCameraTarget(0, 1.0, 0);
            } else if (details.primaryVelocity! > 300) {
              _threeDController?.setCameraOrbit(0, 80, 2.0);
              _threeDController?.setCameraTarget(0, 1.2, 0);
            }
          },
          child: Stack(
            children: [
            if (LMStudioService.use3dAvatar || widget.alwaysShow3D)
              Positioned.fill(
                child: Flutter3DViewer(
                  src: LMStudioService.modelPath,
                  controller: _threeDController ??= Flutter3DController(),
                  enableTouch: false,
                  onProgress: (double progress) {
                    if (mounted) {
                      setState(() {
                        _modelLoadProgress = progress;
                      });
                    }
                  },
                  onLoad: (String modelAddress) {
                    if (mounted) {
                      setState(() {
                        _isModelLoaded = true;
                      });
                    }
                    _updateThreeDAnimation();
                    Future.delayed(const Duration(milliseconds: 100), () {
                      _threeDController?.setCameraOrbit(0, 80, 2.0);
                      _threeDController?.setCameraTarget(0, 1.2, 0);
                    });
                    if (!_isInitialized) {
                      _initVoiceServices();
                    }
                  },
                  onError: (String error) {
                    if (mounted) {
                      setState(() {
                        _modelLoadError = true;
                      });
                    }
                    if (!_isInitialized) {
                      _initVoiceServices();
                    }
                  },
                ),
              ),

            if ((LMStudioService.use3dAvatar || widget.alwaysShow3D) && _modelLoadError)
              Positioned.fill(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24.0),
                    child: Text(
                      LocalizationService.t('please_load_model_error'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white70, 
                        fontSize: 16, 
                        height: 1.5,
                      ),
                    ),
                  ),
                ),
              ),
            
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              height: MediaQuery.of(context).size.height * 0.25,
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _pulseController,
                  builder: (context, child) {
                    final stateColor = _getStateColor();
                    double waveHeight = 0.0;
                    
                    if (_currentState == VoiceState.listening) {
                       double safeLevel = _soundLevel.isNaN || _soundLevel.isInfinite ? 0.0 : _soundLevel;
                       double normalizedLevel = ((safeLevel + 30) / 60).clamp(0.0, 1.0);
                       waveHeight = normalizedLevel * 0.3; 
                    } else {
                       waveHeight = _pulseController.value * (_currentState == VoiceState.thinking ? 0.05 : 0.20);
                    }
                    if (waveHeight.isNaN || waveHeight.isInfinite) waveHeight = 0.0;
                    
                    return Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            stateColor.withOpacity(0.1),
                            stateColor.withOpacity(0.5),
                            stateColor.withOpacity(0.8),
                          ],
                          stops: [0.0, 0.40, (0.80 - waveHeight).clamp(0.41, 0.99), 1.0],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),

            SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          widget.alwaysShow3D 
                              ? LocalizationService.t('live_chat') 
                              : LocalizationService.t('voice_chat'),
                          style: TextStyle(
                            color: textColor, 
                            fontSize: 24, 
                            fontWeight: FontWeight.bold,
                            shadows: const [Shadow(color: Colors.black26, blurRadius: 10)],
                          ),
                        ),
                        Row(
                          children: [
                            IconButton(
                              icon: Icon(_showSubtitles ? Icons.subtitles_rounded : Icons.subtitles_off_rounded, color: textColor, size: 30, shadows: const [Shadow(color: Colors.black26, blurRadius: 10)]),
                              onPressed: () {
                                setState(() {
                                  _showSubtitles = !_showSubtitles;
                                });
                              },
                            ),
                            IconButton(
                              icon: Icon(Icons.close_rounded, color: textColor, size: 30, shadows: const [Shadow(color: Colors.black26, blurRadius: 10)]),
                              onPressed: _stopAndClose,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  
                  const Spacer(),

                  GestureDetector(
                    onTap: () async {
                      if (_currentState == VoiceState.idle || _currentState == VoiceState.error) {
                        _startListening();
                      } else if (_currentState == VoiceState.speaking) {
                        await _audioPlayer.stop();
                        _changeState(VoiceState.idle);
                        _startListening();
                      }
                    },
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 20),
                      color: Colors.transparent, 
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _getStateText(),
                            style: TextStyle(
                              color: _getStateColor(), 
                              fontSize: 22, 
                              fontWeight: FontWeight.bold,
                              shadows: const [Shadow(color: Colors.black87, blurRadius: 8)],
                            ),
                          ),
                          if (_showSubtitles || _currentState == VoiceState.error) ...[
                            const SizedBox(height: 20),
                            Container(
                            constraints: BoxConstraints(
                              maxHeight: MediaQuery.of(context).size.height * 0.35,
                            ),
                            child: SingleChildScrollView(
                              controller: _scrollController,
                              physics: const BouncingScrollPhysics(),
                              child: Text(
                                _currentState == VoiceState.speaking ? _aiResponse : _recognizedText,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.white, 
                                  fontSize: 20, 
                                  height: 1.5,
                                  shadows: [Shadow(color: Colors.black87, blurRadius: 10)],
                                ),
                              ),
                            ),
                            ),
                          ],
                          const SizedBox(height: 10),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            if (!_isModelLoaded)
              Positioned.fill(
                child: Container(
                  color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 60,
                          height: 60,
                          child: CircularProgressIndicator(
                            value: _modelLoadProgress > 0 ? _modelLoadProgress : null,
                            strokeWidth: 3,
                            color: Colors.pinkAccent,
                            backgroundColor: isDark ? Colors.white12 : Colors.black12,
                          ),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          LocalizationService.currentLanguage == 'tr' ? 'Model yükleniyor...' : 'Loading model...',
                          style: TextStyle(
                            color: textColor,
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (_modelLoadProgress > 0) ...[
                          const SizedBox(height: 8),
                          Text(
                            '${(_modelLoadProgress * 100).toInt()}%',
                            style: TextStyle(
                              color: isDark ? Colors.white38 : Colors.black38,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
        ),
      ),
    );
  }

  Widget _buildVoiceChatUI(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    
    final textColor = isDark ? Colors.white : Colors.black87;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        extendBodyBehindAppBar: true,
        backgroundColor: Colors.transparent,
        body: Stack(
          children: [
            AnimatedBuilder(
              animation: _pulseController,
              builder: (context, child) {
                final stateColor = _getStateColor();
                double waveHeight = 0.0;
                
                if (_currentState == VoiceState.listening) {
                   double safeLevel = _soundLevel.isNaN || _soundLevel.isInfinite ? 0.0 : _soundLevel;
                   double normalizedLevel = ((safeLevel + 30) / 60).clamp(0.0, 1.0);
                   waveHeight = normalizedLevel * 0.3; 
                } else {
                   waveHeight = _pulseController.value * (_currentState == VoiceState.thinking ? 0.05 : 0.20);
                }
                if (waveHeight.isNaN || waveHeight.isInfinite) waveHeight = 0.0;
                
                return Container(
                  decoration: BoxDecoration(
                    gradient: isDark
                        ? LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.black, Colors.black, stateColor.withOpacity(0.5), stateColor],
                            stops: [0.0, 0.50, (0.90 - waveHeight).clamp(0.51, 0.99), 1.0],
                          )
                        : LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.white, Colors.white, stateColor.withOpacity(0.4), stateColor.withOpacity(0.8)],
                            stops: [0.0, 0.50, (0.90 - waveHeight).clamp(0.51, 0.99), 1.0],
                          ),
                  ),
                );
              },
            ),
            Container(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0.0, -0.5), 
                  radius: 1.15, 
                  colors: isDark
                      ? const [Colors.black, Colors.black, Color(0x00000000)] 
                      : const [Colors.white, Colors.white, Color(0x00FFFFFF)], 
                  stops: const [0.0, 0.70, 0.95], 
                ),
              ),
            ),
            SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          LocalizationService.t('voice_chat'),
                          style: TextStyle(color: textColor, fontSize: 24, fontWeight: FontWeight.bold),
                        ),
                        IconButton(
                          icon: Icon(Icons.close_rounded, color: textColor, size: 30),
                          onPressed: _stopAndClose,
                        ),
                      ],
                    ),
                  ),
                  
                  const Spacer(),
                  GestureDetector(
                    onTap: () async {
                      if (_currentState == VoiceState.idle || _currentState == VoiceState.error) {
                        _startListening();
                      } else if (_currentState == VoiceState.speaking) {
                        await _audioPlayer.stop();
                        setState(() => _currentState = VoiceState.idle);
                        _startListening();
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 30),
                      color: Colors.transparent, 
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _getStateText(),
                            style: TextStyle(color: _getStateColor(), fontSize: 22, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 20),
                          Container(
                            constraints: BoxConstraints(
                              maxHeight: MediaQuery.of(context).size.height * 0.4,
                            ),
                            child: SingleChildScrollView(
                              controller: _scrollController,
                              physics: const BouncingScrollPhysics(),
                              child: Text(
                                _currentState == VoiceState.speaking ? _aiResponse : _recognizedText,
                                textAlign: TextAlign.center,
                                style: TextStyle(color: isDark ? Colors.white70 : Colors.black87, fontSize: 18, height: 1.5),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const Spacer(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (LMStudioService.use3dAvatar || widget.alwaysShow3D) {
      return _buildLiveChatUI(context);
    }
    return _buildVoiceChatUI(context);
  }
}
