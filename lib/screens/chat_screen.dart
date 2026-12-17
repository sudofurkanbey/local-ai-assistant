import 'dart:ui';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';
import '../widgets/glass_header.dart';
import '../widgets/glass_input.dart';
import '../widgets/message_bubble.dart';
import '../widgets/glass_drawer.dart';
import '../services/lmstudio_service.dart';
import '../services/localization_service.dart';
import '../widgets/dynamic_typing_indicator.dart';
import 'settings_screen.dart'; 
import 'voice_screen.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final List<Map<String, dynamic>> _displayMessages = [];
  final TextEditingController _inputController = TextEditingController();
  bool _isGenerating = false;
  bool _isWaitingForFirstChunk = false;
  bool _isExplosionPlaying = false;
  String _pendingStreamBuffer = "";
  IndicatorState _indicatorState = IndicatorState.analyzing;
  final ScrollController _scrollController = ScrollController();
  bool _showScrollToBottom = false;
  bool _pointerDown = false;
  
  String? _currentSessionId;
  String? _currentSessionTitle;
  bool _isModelDropdownOpen = false;
  bool _isLoadingModels = false;
  List<Map<String, String>> _currentModels = [];

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_scrollListener);
  }

  void _scrollListener() {
    if (!_scrollController.hasClients) return;
    final distFromBottom = _scrollController.position.maxScrollExtent - _scrollController.offset;
    if (distFromBottom > 200 && !_showScrollToBottom) {
      setState(() {
        _showScrollToBottom = true;
      });
    } else if (distFromBottom <= 200 && _showScrollToBottom) {
      setState(() {
        _showScrollToBottom = false;
      });
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_scrollListener);
    _scrollController.dispose();
    _inputController.dispose();
    super.dispose();
  }

  Future<void> _saveCurrentChat() async {
    if (_displayMessages.isEmpty) return;

    if (_currentSessionId == null) {
      _currentSessionId = DateTime.now().millisecondsSinceEpoch.toString();
      final firstUserMsg = _displayMessages.lastWhere((m) => m["role"] == "user", orElse: () => {"content": LocalizationService.t('new_chat')});
      String title = firstUserMsg["content"] ?? LocalizationService.t('new_chat');
      if (title.length > 25) {
        title = "${title.substring(0, 25)}...";
      }
      _currentSessionTitle = title;
    }
    await LMStudioService.saveChat(_currentSessionId!, _currentSessionTitle!, _displayMessages);
    if (_currentFolderName != null) {
      await LMStudioService.setChatFolder(_currentSessionId!, _currentFolderName);
    }
  }

  String? _currentFolderName;

  void _startNewChat({String? folderName}) {
    LMStudioService.resetContext();
    setState(() {
      _currentSessionId = null;
      _currentSessionTitle = null;
      _currentFolderName = folderName;
      _displayMessages.clear();
    });
  }

  void _loadChat(String id, String title, List<Map<String, dynamic>> messages, {String? folderName}) {
    LMStudioService.resetContext();
    setState(() {
      _currentSessionId = id;
      _currentSessionTitle = title;
      _currentFolderName = folderName;
      _displayMessages.clear();
      _displayMessages.addAll(messages);
    });
    _scrollToBottom();
  }


  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200), 
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _openSettingsScreen() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const SettingsScreen()),
    ).then((_) {
      setState(() {});
    });
  }

  void _openVoiceScreen({bool alwaysShow3D = false}) async {
    if (LMStudioService.selectedModel == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(LocalizationService.t('please_select_model')),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    if (alwaysShow3D && LMStudioService.modelPath.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(LocalizationService.t('please_load_model')),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    final newMessages = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => VoiceScreen(alwaysShow3D: alwaysShow3D, folderName: _currentFolderName)),
    );
    if (newMessages != null && newMessages is List<dynamic> && newMessages.isNotEmpty) {
      setState(() {
        for (var msg in newMessages) {
          _displayMessages.insert(0, {
            "role": msg["sender"] == "user" ? "user" : "assistant", 
            "content": msg["text"]
          });
        }
      });
      await _saveCurrentChat();
      _scrollToBottom();
    }
  }

  Future<void> _loadModelsForDropdown({bool forceRefresh = false}) async {
    final activeProvider = LMStudioService.selectedProvider ?? 'local';
    if (mounted) {
      setState(() {
        _isLoadingModels = true;
      });
    }

    List<Map<String, String>> models = [];
    if (activeProvider == 'local') {
      try {
        final localModels = await LMStudioService.getLoadedModels();
        models = localModels.map((m) => {'id': m, 'provider': 'local', 'name': m}).toList();
      } catch (_) {
        models = [];
      }
    } else {
      models = await LMStudioService.getCloudModels(activeProvider, forceRefresh: forceRefresh);
    }

    if (mounted) {
      setState(() {
        _currentModels = models;
        _isLoadingModels = false;
      });
    }
  }

  void _toggleModelDropdown() {
    if (_isModelDropdownOpen) {
      setState(() {
        _isModelDropdownOpen = false;
      });
    } else {
      setState(() {
        _isModelDropdownOpen = true;
      });
      _loadModelsForDropdown();
    }
  }


  void _showProviderSelectionDialog() async {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final localModels = await LMStudioService.getLoadedModels().catchError((_) => <String>[]);

    final List<String> availableProviders = [];
    if (localModels.isNotEmpty) availableProviders.add('local');
    if (LMStudioService.openaiChatKey.isNotEmpty) availableProviders.add('openai');
    if (LMStudioService.geminiApiKey.isNotEmpty) availableProviders.add('gemini');
    if (LMStudioService.groqApiKey.isNotEmpty) availableProviders.add('groq');
    if (LMStudioService.nvidiaApiKey.isNotEmpty) availableProviders.add('nvidia');

    if (availableProviders.isEmpty) {
      if (mounted) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            backgroundColor: isDark ? const Color(0xFF16213e) : Colors.white,
            title: Text(
              LocalizationService.t('provider_selection'),
              style: TextStyle(color: isDark ? Colors.white : Colors.black),
            ),
            content: Text(
              LocalizationService.t('no_active_providers'),
              style: TextStyle(color: isDark ? Colors.white70 : Colors.black54),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(LocalizationService.t('ok')),
              ),
            ],
          ),
        );
      }
      return;
    }

    if (mounted) {
      showDialog(
        context: context,
        builder: (context) {
          return AlertDialog(
            backgroundColor: isDark ? const Color(0xFF16213e) : Colors.white,
            title: Text(
              LocalizationService.t('provider_selection'),
              style: TextStyle(color: isDark ? Colors.white : Colors.black),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: availableProviders.map((provider) {
                final isSelected = provider == LMStudioService.selectedProvider;
                String label = '';
                IconData icon;
                if (provider == 'local') {
                  label = LocalizationService.t('tab_local');
                  icon = Icons.computer_rounded;
                } else if (provider == 'openai') {
                  label = LocalizationService.t('tab_openai');
                  icon = Icons.language_rounded;
                } else if (provider == 'gemini') {
                  label = LocalizationService.t('tab_gemini');
                  icon = Icons.auto_awesome_rounded;
                } else if (provider == 'groq') {
                  label = LocalizationService.t('tab_groq');
                  icon = Icons.bolt_rounded;
                } else {
                  label = LocalizationService.t('tab_nvidia');
                  icon = Icons.developer_board_rounded;
                }

                return ListTile(
                  leading: Icon(icon, color: isSelected ? Colors.pinkAccent : (isDark ? Colors.white70 : Colors.black87)),
                  title: Text(
                    label,
                    style: TextStyle(
                      color: isDark ? Colors.white : Colors.black87,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                  trailing: isSelected ? const Icon(Icons.check_circle_rounded, color: Colors.pinkAccent) : null,
                  onTap: () async {
                    String defaultModel = '';
                    if (provider == 'local') {
                      defaultModel = localModels.first;
                    } else {
                      defaultModel = await LMStudioService.getDefaultModelForProvider(provider);
                    }

                    await LMStudioService.setSelectedModel(defaultModel, provider: provider);
                    if (!context.mounted) return;
                    setState(() {});
                    Navigator.pop(context);
                  },
                );
              }).toList(),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(LocalizationService.t('cancel'), style: TextStyle(color: isDark ? Colors.white70 : Colors.black54)),
              ),
            ],
          );
        },
      );
    }
  }

  Future<void> _handleSend(String text, List<XFile> images, List<File> documents) async {
    setState(() {
      _isGenerating = true;
      _isWaitingForFirstChunk = true;
      _indicatorState = IndicatorState.analyzing;
      _pointerDown = false;
    });

    if (!_showScrollToBottom) {
      _scrollToBottom();
    }

    // Inject folder resources if in a folder
    List<File> allDocs = List.from(documents);
    List<XFile> allImages = List.from(images);
    
    if (_currentFolderName != null) {
      final folders = await LMStudioService.getFolders();
      final folder = folders.firstWhere((f) => f['name'] == _currentFolderName, orElse: () => {});
      if (folder.isNotEmpty && folder['resources'] != null) {
        for (var res in folder['resources']) {
          if (res['type'] == 'image') {
            allImages.add(XFile(res['path']));
          } else {
            allDocs.add(File(res['path']));
          }
        }
      }
    }

    String extractedDocumentText = "";
    List<String> documentNames = [];

    for (var file in allDocs) {
      final name = file.path.split(Platform.isWindows ? '\\' : '/').last;
      documentNames.add(name);
      
      String content = "";
      if (file.path.toLowerCase().endsWith('.pdf')) {
        try {
          final bytes = await file.readAsBytes();
          final doc = PdfDocument(inputBytes: bytes);
          content = PdfTextExtractor(doc).extractText();
          doc.dispose();
        } catch (e) {
          content = "${LocalizationService.t('error_reading_file')}: $e";
        }
      } else {
        try {
          content = await file.readAsString();
        } catch (e) {
          content = "${LocalizationService.t('error_reading_file')}: $e";
        }
      }
      extractedDocumentText += "\n\n[Document: $name]\n\"\"\"\n$content\n\"\"\"";
    }

    final imagePaths = allImages.map((i) => i.path).toList();

    setState(() {
      _displayMessages.insert(0, {
        "role": "user", 
        "content": text,
        "hiddenContext": extractedDocumentText,
        "imagePaths": imagePaths,
        "imagePath": imagePaths.isNotEmpty ? imagePaths.first : null,
        "documentNames": documentNames,
      });
    });

    await _startGeneration();
  }

  void _regenerateResponse(int assistantIndex) {
    if (assistantIndex < 0 || assistantIndex >= _displayMessages.length) return;
    
    int userIndex = -1;
    for (int i = assistantIndex + 1; i < _displayMessages.length; i++) {
      if ((_displayMessages[i]["role"] ?? _displayMessages[i]["sender"]) == "user") {
        userIndex = i;
        break;
      }
    }
    
    if (userIndex != -1) {
      LMStudioService.resetContext();
      setState(() {
        _displayMessages.removeRange(0, assistantIndex + 1);
        _isGenerating = true;
        _isWaitingForFirstChunk = true;
        _indicatorState = IndicatorState.analyzing;
        _pointerDown = false;
      });
      if (!_showScrollToBottom) {
        _scrollToBottom();
      }
      _startGeneration();
    }
  }


  Future<void> _startGeneration() async {

    Future.delayed(const Duration(milliseconds: 2000), () {
      if (mounted && _indicatorState == IndicatorState.analyzing && _isWaitingForFirstChunk) {
        setState(() {
          _indicatorState = IndicatorState.thinking;
        });
      }
    });

    await _saveCurrentChat(); 

    DateTime? firstTokenTime;
    int chunkCount = 0;

    try {
      bool isFirstChunk = true;
      List<Map<String, dynamic>> messagesToSend = _displayMessages.reversed.map((msg) {
        String fullContent = (msg['content']?.toString() ?? '') + (msg['hiddenContext']?.toString() ?? '');
        Map<String, dynamic> newMsg = Map<String, dynamic>.from(msg);
        newMsg['content'] = fullContent;
        return newMsg;
      }).toList();
      
      String? folderPrompt;
      List<String>? folderMemories;
      if (_currentFolderName != null) {
        final folders = await LMStudioService.getFolders();
        final folder = folders.firstWhere((f) => f['name'] == _currentFolderName, orElse: () => {});
        if (folder.isNotEmpty) {
          folderPrompt = folder['systemPrompt']?.toString();
          if (folder['memories'] != null) {
            folderMemories = List<String>.from(folder['memories']);
          }
        }
      }

      final stream = LMStudioService.sendMessageStream(
        messagesToSend,
        folderSystemPrompt: folderPrompt,
        folderMemories: folderMemories,
        folderName: _currentFolderName,
      );

      await for (final chunk in stream) {
        if (mounted) {
          if (chunk == "[STATE:SEARCHING]") {
            setState(() {
              _indicatorState = IndicatorState.searching;
            });
            continue;
          }

          if (chunk != "[STATE:SEARCHING]") {
            firstTokenTime ??= DateTime.now();
            chunkCount++;
          }

          final hasClients = _scrollController.hasClients;
          final bool wasNearBottom = hasClients && 
              (_scrollController.position.maxScrollExtent - _scrollController.offset) < 50.0;

          setState(() {
            if (isFirstChunk) {
              _indicatorState = IndicatorState.exploding;
              isFirstChunk = false;
              _isExplosionPlaying = true;
              _pendingStreamBuffer = chunk;
              
              Future.delayed(const Duration(milliseconds: 350), () {
                if (mounted) {
                  setState(() {
                    _isExplosionPlaying = false;
                    _isWaitingForFirstChunk = false;
                    if (_pendingStreamBuffer.isNotEmpty) {
                      _displayMessages.insert(0, {
                        "role": "assistant",
                        "content": _pendingStreamBuffer
                      });
                      _pendingStreamBuffer = "";
                    }
                  });
                  // Scroll to bottom after first chunk appears
                  if (!_pointerDown) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (_scrollController.hasClients && !_pointerDown) {
                        _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
                      }
                    });
                  }
                }
              });
            } else if (_isExplosionPlaying) {
              _pendingStreamBuffer += chunk;
            } else {
              _displayMessages[0]["content"] += chunk;
            }
          });

          // Auto-scroll to bottom ONLY if user was already near bottom and not touching
          if (wasNearBottom && !_pointerDown) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (_scrollController.hasClients && !_pointerDown) {
                _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
              }
            });
          }
        }
      }
      
      
      if (isFirstChunk && mounted) {
        setState(() {
          _displayMessages.insert(0, {
            "role": "assistant",
            "content": "⚠️ No response from model."
          });
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _displayMessages.insert(0, {
            "role": "assistant",
            "content": "Error: $e"
          });
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isGenerating = false;
          _isWaitingForFirstChunk = false;
          _isExplosionPlaying = false;
          _pointerDown = false;
           if (_pendingStreamBuffer.isNotEmpty) {
             _displayMessages.insert(0, {
               "role": "assistant",
               "content": _pendingStreamBuffer
             });
             _pendingStreamBuffer = "";
           }
           
           if (LMStudioService.selectedProvider == 'local' && firstTokenTime != null && _displayMessages.isNotEmpty) {
             final elapsed = DateTime.now().difference(firstTokenTime).inMilliseconds;
             if (elapsed > 0) {
               final tps = (chunkCount / (elapsed / 1000.0));
               if ((_displayMessages[0]["role"] ?? _displayMessages[0]["sender"]) == "assistant") {
                 _displayMessages[0]["speed"] = "${tps.toStringAsFixed(1)} t/s";
               }
             }
           }
         });
         await _saveCurrentChat(); 
       }
      
      if (_displayMessages.length >= 2) {
        final lastAssistantMsg = _displayMessages.firstWhere((m) => m["role"] == "assistant", orElse: () => {});
        final lastUserMsg = _displayMessages.firstWhere((m) => m["role"] == "user", orElse: () => {});
        if (lastUserMsg.isNotEmpty && lastAssistantMsg.isNotEmpty) {
          final userText = lastUserMsg["content"] as String? ?? "";
          final assistantText = lastAssistantMsg["content"] as String? ?? "";

          // 1. Global User Memory (if enabled)
          if (LMStudioService.useMemory && userText.isNotEmpty && assistantText.isNotEmpty && LMStudioService.shouldExtractMemory(userText)) {
            LMStudioService.triggerBackgroundMemoryExtraction(userText, assistantText);
          }

          // 2. Folder Project Memory (if inside a folder)
          if (_currentFolderName != null && userText.isNotEmpty && assistantText.isNotEmpty) {
            LMStudioService.triggerFolderMemoryExtraction(_currentFolderName!, userText, assistantText);
          }

          // 3. Auto-Title Generation for new session
          if (_displayMessages.length == 2 && (_currentSessionTitle == null || _currentSessionTitle == LocalizationService.t('new_chat') || _currentSessionTitle!.endsWith('...'))) {
            LMStudioService.generateChatTitle(userText, assistantText).then((generatedTitle) {
              if (generatedTitle != null && generatedTitle.isNotEmpty && mounted) {
                setState(() {
                  _currentSessionTitle = generatedTitle;
                });
                _saveCurrentChat();
              }
            });
          }
        }
      }


    }
  }

  void _editUserMessage(int displayIndex) {
    if (displayIndex < 0 || displayIndex >= _displayMessages.length) return;
    LMStudioService.resetContext();
    final msg = _displayMessages[displayIndex];
    final fullContent = msg["content"] as String? ?? "";

    
    String cleanText = fullContent;
    final docIndex = fullContent.indexOf('\n\n[Document:');
    if (docIndex != -1) {
      cleanText = fullContent.substring(0, docIndex).trim();
    }
    
    setState(() {
      _inputController.text = cleanText;
      _displayMessages.removeRange(0, displayIndex + 1);
    });
  }

  Widget _buildEmptyState(bool isDark) {
    final List<Map<String, dynamic>> starters = [
      {
        "icon": Icons.lightbulb_outline_rounded,
        "title": LocalizationService.t('starter_idea_title'),
        "prompt": LocalizationService.t('starter_idea_prompt'),
      },
      {
        "icon": Icons.summarize_rounded,
        "title": LocalizationService.t('starter_email_title'),
        "prompt": LocalizationService.t('starter_email_prompt'),
      },
      {
        "icon": Icons.psychology_rounded,
        "title": LocalizationService.t('starter_explain_title'),
        "prompt": LocalizationService.t('starter_explain_prompt'),
      },
      {
        "icon": Icons.code_rounded,
        "title": LocalizationService.t('starter_code_title'),
        "prompt": LocalizationService.t('starter_code_prompt'),
      }
    ];

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [

            Text(
              LocalizationService.t('how_can_i_help'),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: isDark ? Colors.white70 : Colors.black87,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 32),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              alignment: WrapAlignment.center,
              children: starters.map((starter) {
                return GestureDetector(
                  onTap: () {
                    setState(() {
                      _inputController.text = starter["prompt"];
                    });
                  },
                  child: Container(
                    width: MediaQuery.of(context).size.width * 0.4,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.03),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: isDark ? Colors.white12 : Colors.black12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(starter["icon"], color: isDark ? Colors.pinkAccent : Colors.pink, size: 24),
                        const SizedBox(height: 12),
                        Text(
                          starter["title"],
                          style: TextStyle(
                            color: isDark ? Colors.white : Colors.black87,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      key: _scaffoldKey,
      drawerScrimColor: isDark ? Colors.black54 : Colors.black12, 
      drawer: GlassDrawer(
        isDark: isDark,
        currentChatId: _currentSessionId,
        onSettingsClick: _openSettingsScreen,
        onNewChat: (folderName) => _startNewChat(folderName: folderName),
        onChatSelected: _loadChat,
        onLiveChatClick: () => _openVoiceScreen(alwaysShow3D: true),
        onChatDeleted: (deletedId) {
          if (_currentSessionId == deletedId) {
            _startNewChat();
          }
        },
      ),
      body: Stack(
        children: [
          Container(
            decoration: BoxDecoration(
              color: isDark ? Colors.black : Colors.white,
              gradient: _displayMessages.isEmpty
                  ? (isDark
                      ? const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.black, Colors.black, Color(0xFF2A0812), Color(0xFF5D1229)], 
                          stops: [0.0, 0.50, 0.75, 1.0], 
                        )
                      : const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.white, Colors.white, Color(0xFFF2D1D8), Color(0xFFD95A75)], 
                          stops: [0.0, 0.50, 0.75, 1.0],
                        ))
                  : null,
            ),
          ),
          if (_displayMessages.isEmpty)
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
                const SizedBox(height: 60), 
                Expanded(
                  child: _displayMessages.isEmpty
                      ? _buildEmptyState(isDark)
                      : Listener(
                          onPointerDown: (_) { _pointerDown = true; },
                          onPointerUp: (_) {
                            _pointerDown = false;
                            Future.delayed(const Duration(milliseconds: 300), () {
                              if (mounted && !_pointerDown) {
                                setState(() {});
                              }
                            });
                          },
                          onPointerCancel: (_) { _pointerDown = false; },
                          child: ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.only(bottom: 20, top: 20),
                      itemCount: _displayMessages.length,
                      itemBuilder: (context, index) {
                        // Map display index: top=oldest, bottom=newest
                        final realIndex = _displayMessages.length - 1 - index;
                        final msg = _displayMessages[realIndex];
                        List<String>? imagePaths;
                        if (msg["imagePaths"] != null) {
                          imagePaths = List<String>.from(msg["imagePaths"]);
                        }
                        List<String>? documentNames;
                        if (msg["documentNames"] != null) {
                          documentNames = List<String>.from(msg["documentNames"]);
                        }
                        return MessageBubble(
                          text: msg["content"],
                          isMe: (msg["role"] ?? msg["sender"]) == "user",
                          imagePath: msg["imagePath"],
                          imagePaths: imagePaths,
                          documentNames: documentNames,
                          speed: msg["speed"]?.toString(),
                          onEdit: (msg["role"] ?? msg["sender"]) == "user"
                              ? () => _editUserMessage(realIndex)
                              : null,
                          isLatestAssistantMessage: realIndex == _displayMessages.indexWhere((m) => (m["role"] ?? m["sender"]) == "assistant"),
                          onRegenerate: (msg["role"] ?? msg["sender"]) == "assistant" 
                              ? () => _regenerateResponse(realIndex) 
                              : null,
                        );
                      },
                    ),
                  ),
                ),
                if (_isWaitingForFirstChunk)
                  Padding(
                    padding: const EdgeInsets.only(left: 24, bottom: 8),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: GestureDetector(
                        onTap: () {
                          LMStudioService.cancelGeneration();
                        },
                        child: DynamicTypingIndicator(
                          isDark: isDark,
                          state: _indicatorState,
                          onExploded: () {
                            if (mounted) {
                              setState(() {
                                _isWaitingForFirstChunk = false;
                              });
                            }
                          },
                        ),
                      ),
                    ),
                  ),
                GlassInput(
                  onSend: _handleSend,
                  onProviderClick: _showProviderSelectionDialog,
                  onLiveModeClick: _openVoiceScreen,
                  isGenerating: _isGenerating,
                  controller: _inputController,
                ),
              ],
            ),
          ),
          if (_showScrollToBottom && _displayMessages.isNotEmpty)
            Positioned(
              bottom: 150, 
              right: 20,
              child: GestureDetector(
                onTap: _scrollToBottom,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(30),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isDark ? Colors.black.withOpacity(0.5) : Colors.white.withOpacity(0.6),
                        border: Border.all(color: isDark ? Colors.white24 : Colors.black12),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.keyboard_arrow_down_rounded, color: isDark ? Colors.white : Colors.black87, size: 28),
                    ),
                  ),
                ),
              ),
            ),
          if (_isModelDropdownOpen)
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  setState(() {
                    _isModelDropdownOpen = false;
                  });
                },
                child: Container(color: Colors.transparent),
              ),
            ),
          if (_isModelDropdownOpen)
            Positioned(
              top: MediaQuery.of(context).padding.top + 65,
              left: 20,
              right: 20,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.0, end: 1.0),
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                builder: (context, value, child) {
                  return Opacity(
                    opacity: value,
                    child: Transform.translate(
                      offset: Offset(0, -8 * (1 - value)),
                      child: Transform.scale(
                        scale: 0.97 + (0.03 * value),
                        alignment: Alignment.topCenter,
                        child: child,
                      ),
                    ),
                  );
                },
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                    child: Container(
                      constraints: BoxConstraints(
                        maxHeight: (MediaQuery.of(context).size.height * 0.42).clamp(240.0, 380.0),
                      ),
                      decoration: BoxDecoration(
                        color: isDark ? Colors.black.withValues(alpha: 0.65) : Colors.white.withValues(alpha: 0.75),
                        border: Border.all(color: isDark ? Colors.white24 : Colors.black12),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.15),
                            blurRadius: 25,
                            offset: const Offset(0, 12),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  LocalizationService.t('tab_${LMStudioService.selectedProvider ?? 'local'}'),
                                  style: TextStyle(
                                    color: isDark ? Colors.white70 : Colors.black54,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 0.4,
                                  ),
                                ),
                                InkWell(
                                  borderRadius: BorderRadius.circular(16),
                                  onTap: _isLoadingModels ? null : () => _loadModelsForDropdown(forceRefresh: true),
                                  child: Tooltip(
                                    message: LocalizationService.t('refresh_models'),
                                    child: Padding(
                                      padding: const EdgeInsets.all(4),
                                      child: _isLoadingModels
                                          ? SizedBox(
                                              width: 16,
                                              height: 16,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                valueColor: AlwaysStoppedAnimation<Color>(
                                                  isDark ? Colors.white70 : Colors.black54,
                                                ),
                                              ),
                                            )
                                          : Icon(
                                              Icons.refresh_rounded,
                                              size: 18,
                                              color: isDark ? Colors.white70 : Colors.black54,
                                            ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Divider(
                            height: 1,
                            thickness: 1,
                            color: isDark ? Colors.white12 : Colors.black12,
                          ),
                          Flexible(
                            child: _isLoadingModels && _currentModels.isEmpty
                                ? Padding(
                                    padding: const EdgeInsets.all(24.0),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        SizedBox(
                                          width: 22,
                                          height: 22,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.2,
                                            valueColor: AlwaysStoppedAnimation<Color>(
                                              isDark ? Colors.white70 : Colors.black54,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 12),
                                        Text(
                                          LocalizationService.t('updating_models'),
                                          style: TextStyle(
                                            color: isDark ? Colors.white54 : Colors.black54,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                : _currentModels.isEmpty
                                    ? Padding(
                                        padding: const EdgeInsets.all(20.0),
                                        child: Text(
                                          LocalizationService.t('no_models_found_full'),
                                          style: TextStyle(color: isDark ? Colors.white54 : Colors.black54),
                                          textAlign: TextAlign.center,
                                        ),
                                      )
                                    : ListView.builder(
                                        shrinkWrap: true,
                                        padding: const EdgeInsets.symmetric(vertical: 8),
                                        itemCount: _currentModels.length,
                                        itemBuilder: (context, index) {
                                          final item = _currentModels[index];
                                          final modelId = item['id']!;
                                          final isSelected = modelId == LMStudioService.selectedModel &&
                                              item['provider'] == LMStudioService.selectedProvider;

                                          return ListTile(
                                            dense: true,
                                            contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
                                            title: Text(
                                              item['name']!,
                                              style: TextStyle(
                                                color: isDark ? Colors.white : Colors.black87,
                                                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                                fontSize: 14,
                                              ),
                                            ),
                                            subtitle: item['provider'] != 'local'
                                                ? Text(modelId,
                                                    style: TextStyle(
                                                        color: isDark ? Colors.white30 : Colors.black38, fontSize: 11))
                                                : null,
                                            trailing: isSelected
                                                ? const Icon(Icons.check_circle_rounded, color: Colors.pinkAccent, size: 20)
                                                : null,
                                            onTap: () async {
                                              await LMStudioService.setSelectedModel(modelId, provider: item['provider']!);
                                              setState(() {
                                                _isModelDropdownOpen = false;
                                              });
                                            },
                                          );
                                        },
                                      ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: GlassHeader(
              onMenuClick: () => _scaffoldKey.currentState?.openDrawer(),
              onModelClick: _toggleModelDropdown,
              isDark: isDark,
            ),
          ),
        ],
      ),
    );
  }
}




