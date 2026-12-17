import 'dart:ui';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import '../services/lmstudio_service.dart';
import '../services/localization_service.dart';
import 'memory_list_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late TextEditingController _urlController;
  late TextEditingController _tokenController;
  late TextEditingController _mcpPluginIdController;
  bool _useMcp = false;
  

  late TextEditingController _openaiTtsKeyController;
  late TextEditingController _openaiChatKeyController;
  late TextEditingController _geminiApiKeyController;
  late TextEditingController _groqApiKeyController;
  late TextEditingController _nvidiaApiKeyController;
  bool _useMemory = false;
  int? _selectedMaxTokens;
  String _selectedVoice = 'nova';
  String _selectedGeminiVoice = 'Aoede';
  late String _activeTtsProvider;

  List<Map<String, String>> get _openaiVoices => [
    {'id': 'alloy', 'label': LocalizationService.t('alloy_voice')},
    {'id': 'echo', 'label': LocalizationService.t('echo_voice')},
    {'id': 'fable', 'label': LocalizationService.t('fable_voice')},
    {'id': 'onyx', 'label': LocalizationService.t('onyx_voice')},
    {'id': 'nova', 'label': LocalizationService.t('nova_voice')},
    {'id': 'shimmer', 'label': LocalizationService.t('shimmer_voice')},
  ];

  List<Map<String, String>> get _geminiVoices => [
    {'id': 'Puck', 'label': LocalizationService.t('puck_voice')},
    {'id': 'Charon', 'label': LocalizationService.t('charon_voice')},
    {'id': 'Kore', 'label': LocalizationService.t('kore_voice')},
    {'id': 'Fenrir', 'label': LocalizationService.t('fenrir_voice')},
    {'id': 'Aoede', 'label': LocalizationService.t('aoede_voice')},
  ];

  late TextEditingController _promptController;
  late TextEditingController _botNameController;
  
  bool _useSystemPrompt = true;
  String? _avatarPath;

  @override
  void initState() {
    super.initState();
    _urlController = TextEditingController(text: LMStudioService.baseUrl);
    _tokenController = TextEditingController(text: LMStudioService.apiToken);
    _mcpPluginIdController = TextEditingController(text: LMStudioService.mcpPluginId);
    
    _openaiTtsKeyController = TextEditingController(text: LMStudioService.openaiTtsKey);
    
    bool voiceExists = _openaiVoices.any((v) => v['id'] == LMStudioService.openaiTtsVoice);
    _selectedVoice = voiceExists ? LMStudioService.openaiTtsVoice : 'nova';

    _openaiChatKeyController = TextEditingController(text: LMStudioService.openaiChatKey);
    _geminiApiKeyController = TextEditingController(text: LMStudioService.geminiApiKey);
    _groqApiKeyController = TextEditingController(text: LMStudioService.groqApiKey);
    _nvidiaApiKeyController = TextEditingController(text: LMStudioService.nvidiaApiKey);

    _promptController = TextEditingController(text: LMStudioService.systemPrompt);
    _botNameController = TextEditingController(text: LMStudioService.botName);
    
    _useSystemPrompt = LMStudioService.useSystemPrompt;
    _useMcp = LMStudioService.useMcp;
    _avatarPath = LMStudioService.avatarPath;
    _activeTtsProvider = LMStudioService.activeTtsProvider;
    _useMemory = LMStudioService.useMemory;
    _selectedMaxTokens = LMStudioService.maxTokens;
  }

  @override
  void dispose() {
    _urlController.dispose();
    _tokenController.dispose();
    _mcpPluginIdController.dispose();
    _openaiTtsKeyController.dispose();
    _openaiChatKeyController.dispose();
    _geminiApiKeyController.dispose();
    _groqApiKeyController.dispose();
    _nvidiaApiKeyController.dispose();
    _promptController.dispose();
    _botNameController.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    var photosStatus = await Permission.photos.request();
    var storageStatus = await Permission.storage.request();

    if (photosStatus.isGranted || photosStatus.isLimited || storageStatus.isGranted) {
      final ImagePicker picker = ImagePicker();
      final XFile? image = await picker.pickImage(source: ImageSource.gallery);
      if (image != null) {
        setState(() {
          _avatarPath = image.path;
        });
      }
    }
  }

  Future<void> _saveSettings() async {
    FocusScope.of(context).unfocus(); 
    
    await LMStudioService.setBaseUrl(_urlController.text.trim());
    await LMStudioService.setApiToken(_tokenController.text.trim());
    await LMStudioService.setUseMcp(_useMcp);
    await LMStudioService.setMcpPluginId(_mcpPluginIdController.text.trim());
    
    await LMStudioService.setOpenaiTtsKey(_openaiTtsKeyController.text.trim());
    await LMStudioService.setOpenaiTtsVoice(_selectedVoice);
    await LMStudioService.setActiveTtsProvider(_activeTtsProvider);

    await LMStudioService.setOpenaiChatKey(_openaiChatKeyController.text.trim());
    await LMStudioService.setGeminiApiKey(_geminiApiKeyController.text.trim());
    await LMStudioService.setGroqApiKey(_groqApiKeyController.text.trim());
    await LMStudioService.setNvidiaApiKey(_nvidiaApiKeyController.text.trim());

    await LMStudioService.setSystemPrompt(_promptController.text.trim());
    await LMStudioService.setUseSystemPrompt(_useSystemPrompt);
    await LMStudioService.setBotName(_botNameController.text.trim());
    await LMStudioService.setAvatarPath(_avatarPath);
    await LMStudioService.setUseMemory(_useMemory);
    await LMStudioService.setMaxTokens(_selectedMaxTokens);
    
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(LocalizationService.t('settings_saved')), backgroundColor: Colors.green),
      );
      Navigator.pop(context); 
    }
  }

  Widget _buildSectionCard({
    required String title,
    required IconData icon,
    required List<Widget> children,
    required bool isDark,
    required Color containerColor,
    required Color borderColor,
    required Color textColor,
    bool initiallyExpanded = false,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      decoration: BoxDecoration(
        color: containerColor,
        border: Border.all(color: borderColor, width: 1.5),
        borderRadius: BorderRadius.circular(24),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              initiallyExpanded: initiallyExpanded,
              tilePadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
              childrenPadding: const EdgeInsets.only(left: 24, right: 24, bottom: 24),
              iconColor: isDark ? Colors.pinkAccent : Colors.pink,
              collapsedIconColor: isDark ? Colors.white54 : Colors.black54,
              title: Row(
                children: [
                  Icon(icon, color: isDark ? Colors.pinkAccent : Colors.pink, size: 24),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(color: textColor, fontSize: 18, fontWeight: FontWeight.bold),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              children: children,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTextField({
    required String label,
    required TextEditingController controller,
    required String hintText,
    required IconData prefixIcon,
    required bool isDark,
    required Color textColor,
    required Color hintColor,
    bool obscureText = false,
    int maxLines = 1,
    int? maxLength,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(color: hintColor, fontSize: 14)),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          style: TextStyle(color: textColor),
          obscureText: obscureText,
          maxLines: maxLines,
          maxLength: maxLength,
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: TextStyle(color: isDark ? Colors.white30 : Colors.black38),
            filled: true,
            fillColor: isDark ? Colors.black.withOpacity(0.2) : Colors.white.withOpacity(0.5),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            prefixIcon: Icon(prefixIcon, color: hintColor),
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Colors.black87;
    final hintColor = isDark ? Colors.white54 : Colors.black54;
    final containerColor = isDark ? Colors.black.withOpacity(0.3) : Colors.white.withOpacity(0.4);
    final borderColor = isDark ? Colors.white.withOpacity(0.1) : Colors.black.withOpacity(0.1);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0, 
        systemOverlayStyle: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark, 
        iconTheme: IconThemeData(color: textColor),
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: textColor),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(LocalizationService.t('settings'), style: TextStyle(color: textColor, fontWeight: FontWeight.bold)),
      ),
      body: Stack(
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: isDark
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
                    ),
            ),
          ),
          
          Column(
            children: [
              Expanded(
                child: SafeArea(
                  bottom: false,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.only(left: 20, right: 20, top: 20, bottom: 10),
                    child: Column(
                      children: [
                  _buildSectionCard(
                    title: LocalizationService.t('local_ai_settings'),
                    icon: Icons.computer_rounded,
                    isDark: isDark,
                    containerColor: containerColor,
                    borderColor: borderColor,
                    textColor: textColor,
                    children: [
                      _buildTextField(
                        label: LocalizationService.t('server_url'),
                        controller: _urlController,
                        hintText: "http://192.168.x.x:1234",
                        prefixIcon: Icons.link_rounded,
                        isDark: isDark,
                        textColor: textColor,
                        hintColor: hintColor,
                      ),
                      _buildTextField(
                        label: LocalizationService.t('api_token'),
                        controller: _tokenController,
                        hintText: LocalizationService.t('api_token_hint'),
                        prefixIcon: Icons.key_rounded,
                        obscureText: true,
                        isDark: isDark,
                        textColor: textColor,
                        hintColor: hintColor,
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(LocalizationService.t('use_web_search_mcp'), style: TextStyle(color: textColor, fontSize: 16, fontWeight: FontWeight.w600)),
                          Switch(
                            value: _useMcp,
                            onChanged: (val) => setState(() => _useMcp = val),
                            activeThumbColor: Colors.pinkAccent,
                          ),
                        ],
                      ),
                      if (_useMcp) ...[
                        const SizedBox(height: 16),
                        _buildTextField(
                          label: LocalizationService.t('mcp_plugin_id'),
                          controller: _mcpPluginIdController,
                          hintText: "mcp/tavily-mcp",
                          prefixIcon: Icons.extension_rounded,
                          isDark: isDark,
                          textColor: textColor,
                          hintColor: hintColor,
                        ),
                      ],
                    ],
                  ),

                  _buildSectionCard(
                    title: LocalizationService.t('personalization_settings'),
                    icon: Icons.psychology_rounded,
                    isDark: isDark,
                    containerColor: containerColor,
                    borderColor: borderColor,
                    textColor: textColor,
                    children: [
                      SwitchListTile(
                        title: Text(
                          LocalizationService.t('enable_memory'),
                          style: TextStyle(color: textColor, fontSize: 16, fontWeight: FontWeight.w600),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 4.0),
                          child: Text(
                            LocalizationService.t('enable_memory_hint'),
                            style: TextStyle(color: hintColor, fontSize: 12),
                          ),
                        ),
                        value: _useMemory,
                        activeColor: Colors.pinkAccent,
                        contentPadding: EdgeInsets.zero,
                        onChanged: (val) {
                          setState(() {
                            _useMemory = val;
                          });
                        },
                      ),
                      if (_useMemory) ...[
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.pinkAccent.withOpacity(0.15),
                              foregroundColor: Colors.pinkAccent,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                                side: BorderSide(color: Colors.pinkAccent.withOpacity(0.3)),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            icon: const Icon(Icons.settings_suggest_rounded),
                            label: Text(
                              LocalizationService.t('manage_memory'),
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(builder: (context) => const MemoryListScreen()),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.redAccent.withOpacity(0.15),
                              foregroundColor: Colors.redAccent,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                                side: BorderSide(color: Colors.redAccent.withOpacity(0.3)),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            icon: const Icon(Icons.delete_sweep_rounded),
                            label: Text(
                              LocalizationService.t('clear_memory'),
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            onPressed: () async {
                              final confirm = await showDialog<bool>(
                                context: context,
                                builder: (context) => AlertDialog(
                                  backgroundColor: isDark ? const Color(0xFF16213e) : Colors.white,
                                  title: Text(
                                    LocalizationService.t('clear_memory'),
                                    style: TextStyle(color: textColor),
                                  ),
                                  content: Text(
                                    LocalizationService.t('clear_memory'),
                                    style: TextStyle(color: isDark ? Colors.white70 : Colors.black87),
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(context, false),
                                      child: Text(LocalizationService.t('cancel')),
                                    ),
                                    TextButton(
                                      onPressed: () => Navigator.pop(context, true),
                                      child: Text(
                                        LocalizationService.t('ok'),
                                        style: const TextStyle(color: Colors.redAccent),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                              if (confirm == true) {
                                await LMStudioService.clearAutomatedMemories();
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(LocalizationService.t('memory_cleared')),
                                      backgroundColor: Colors.green,
                                    ),
                                  );
                                }
                              }
                            },
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      Text(LocalizationService.t('max_response_length'), style: TextStyle(color: hintColor, fontSize: 14)),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          color: isDark ? Colors.black.withOpacity(0.2) : Colors.white.withOpacity(0.5),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<int?>(
                            value: _selectedMaxTokens,
                            isExpanded: true,
                            dropdownColor: isDark ? Colors.grey[900] : Colors.white,
                            style: TextStyle(color: textColor, fontSize: 16),
                            icon: Icon(Icons.arrow_drop_down, color: hintColor),
                            onChanged: (int? newValue) {
                              setState(() {
                                _selectedMaxTokens = newValue;
                              });
                            },
                            items: [
                              DropdownMenuItem(value: 500, child: Text(LocalizationService.t('token_500'))),
                              DropdownMenuItem(value: 1000, child: Text(LocalizationService.t('token_1000'))),
                              DropdownMenuItem(value: 2000, child: Text(LocalizationService.t('token_2000'))),
                              DropdownMenuItem(value: null, child: Text(LocalizationService.t('token_unlimited'))),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        LocalizationService.t('max_response_length_hint'),
                        style: TextStyle(color: hintColor, fontSize: 12),
                      ),
                    ],
                  ),

                  _buildSectionCard(
                    title: LocalizationService.t('cloud_ai_settings'),
                    icon: Icons.cloud_done_rounded,
                    isDark: isDark,
                    containerColor: containerColor,
                    borderColor: borderColor,
                    textColor: textColor,
                    children: [
                      _buildTextField(
                        label: LocalizationService.t('openai_chat_key'),
                        controller: _openaiChatKeyController,
                        hintText: "sk-proj-...",
                        prefixIcon: Icons.api_rounded,
                        obscureText: true,
                        isDark: isDark,
                        textColor: textColor,
                        hintColor: hintColor,
                      ),
                      _buildTextField(
                        label: LocalizationService.t('gemini_api_key'),
                        controller: _geminiApiKeyController,
                        hintText: "AIza...",
                        prefixIcon: Icons.api_rounded,
                        obscureText: true,
                        isDark: isDark,
                        textColor: textColor,
                        hintColor: hintColor,
                      ),
                      _buildTextField(
                        label: LocalizationService.t('groq_api_key'),
                        controller: _groqApiKeyController,
                        hintText: "gsk_...",
                        prefixIcon: Icons.api_rounded,
                        obscureText: true,
                        isDark: isDark,
                        textColor: textColor,
                        hintColor: hintColor,
                      ),
                      _buildTextField(
                        label: LocalizationService.t('nvidia_api_key'),
                        controller: _nvidiaApiKeyController,
                        hintText: "nvapi-...",
                        prefixIcon: Icons.api_rounded,
                        obscureText: true,
                        isDark: isDark,
                        textColor: textColor,
                        hintColor: hintColor,
                      ),
                    ],
                  ),

                  _buildSectionCard(
                    title: LocalizationService.t('premium_tts_settings'),
                    icon: Icons.record_voice_over_rounded,
                    isDark: isDark,
                    containerColor: containerColor,
                    borderColor: borderColor,
                    textColor: textColor,
                    children: [
                      Text(LocalizationService.t('active_tts_engine'), style: TextStyle(color: hintColor, fontSize: 14)),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          color: isDark ? Colors.black.withOpacity(0.2) : Colors.white.withOpacity(0.5),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: (_activeTtsProvider == 'none' || _activeTtsProvider.isEmpty) ? 'edge' : _activeTtsProvider,
                            isExpanded: true,
                            dropdownColor: isDark ? Colors.grey[900] : Colors.white,
                            style: TextStyle(color: textColor, fontSize: 16),
                            icon: Icon(Icons.arrow_drop_down, color: hintColor),
                            onChanged: (String? newValue) {
                              if (newValue != null) {
                                setState(() {
                                  _activeTtsProvider = newValue;
                                });
                              }
                            },
                            items: [
                              DropdownMenuItem(value: 'edge', child: Text(LocalizationService.t('edge_tts_free'))),
                              DropdownMenuItem(value: 'openai', child: Text('OpenAI TTS (Nova, Echo...)')),
                              DropdownMenuItem(value: 'gemini', child: Text('Gemini TTS (Puck, Kore...)')),
                            ],
                          ),
                        ),
                      ),
                      
                      if (_activeTtsProvider == 'openai') ...[
                        const SizedBox(height: 16),
                        Text("${LocalizationService.t('tts_voice')} (OpenAI)", style: TextStyle(color: hintColor, fontSize: 14)),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          decoration: BoxDecoration(
                            color: isDark ? Colors.black.withOpacity(0.2) : Colors.white.withOpacity(0.5),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: _selectedVoice,
                              isExpanded: true,
                              dropdownColor: isDark ? Colors.grey[900] : Colors.white,
                              style: TextStyle(color: textColor, fontSize: 16),
                              icon: Icon(Icons.arrow_drop_down, color: hintColor),
                              onChanged: (String? newValue) {
                                if (newValue != null) {
                                  setState(() {
                                    _selectedVoice = newValue;
                                  });
                                }
                              },
                              items: _openaiVoices.map<DropdownMenuItem<String>>((voice) {
                                return DropdownMenuItem<String>(
                                  value: voice['id']!,
                                  child: Text(voice['label']!),
                                );
                              }).toList(),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        _buildTextField(
                          label: 'OpenAI TTS API Key',
                          controller: _openaiTtsKeyController,
                          hintText: "sk-...",
                          prefixIcon: Icons.api_rounded,
                          obscureText: true,
                          isDark: isDark,
                          textColor: textColor,
                          hintColor: hintColor,
                        ),
                      ],

                      if (_activeTtsProvider == 'gemini') ...[
                        const SizedBox(height: 16),
                        Text("${LocalizationService.t('tts_voice')} (Gemini)", style: TextStyle(color: hintColor, fontSize: 14)),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          decoration: BoxDecoration(
                            color: isDark ? Colors.black.withOpacity(0.2) : Colors.white.withOpacity(0.5),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: _selectedGeminiVoice,
                              isExpanded: true,
                              dropdownColor: isDark ? Colors.grey[900] : Colors.white,
                              style: TextStyle(color: textColor, fontSize: 16),
                              icon: Icon(Icons.arrow_drop_down, color: hintColor),
                              onChanged: (String? newValue) {
                                if (newValue != null) {
                                  setState(() {
                                    _selectedGeminiVoice = newValue;
                                  });
                                }
                              },
                              items: _geminiVoices.map<DropdownMenuItem<String>>((voice) {
                                return DropdownMenuItem<String>(
                                  value: voice['id']!,
                                  child: Text(voice['label']!),
                                );
                              }).toList(),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),

                  _buildSectionCard(
                    title: LocalizationService.t('assistant_prefs'),
                    icon: Icons.face_retouching_natural_rounded,
                    isDark: isDark,
                    containerColor: containerColor,
                    borderColor: borderColor,
                    textColor: textColor,
                    children: [
                      Row(
                        children: [
                          GestureDetector(
                            onTap: _pickAvatar,
                            child: Stack(
                              alignment: Alignment.bottomRight,
                              children: [
                                CircleAvatar(
                                  radius: 30,
                                  backgroundColor: isDark ? Colors.black45 : Colors.white54,
                                  backgroundImage: _avatarPath != null ? FileImage(File(_avatarPath!)) : null,
                                  child: _avatarPath == null
                                      ? Icon(Icons.smart_toy_rounded, size: 30, color: textColor)
                                      : null,
                                ),
                                Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: const BoxDecoration(
                                    color: Colors.pinkAccent,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(Icons.edit, size: 12, color: Colors.white),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: _buildTextField(
                              label: LocalizationService.t('bot_name'),
                              controller: _botNameController,
                              hintText: LocalizationService.t('default_bot_name'),
                              prefixIcon: Icons.badge_rounded,
                              isDark: isDark,
                              textColor: textColor,
                              hintColor: hintColor,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(LocalizationService.t('use_system_prompt'), style: TextStyle(color: textColor, fontSize: 16, fontWeight: FontWeight.w600)),
                          ),
                          Switch(
                            value: _useSystemPrompt,
                            onChanged: (val) => setState(() => _useSystemPrompt = val),
                            activeThumbColor: Colors.pinkAccent,
                          ),
                        ],
                      ),
                      if (_useSystemPrompt) ...[
                        const SizedBox(height: 16),
                        _buildTextField(
                          label: LocalizationService.t('system_prompt'),
                          controller: _promptController,
                          hintText: LocalizationService.t('system_prompt'),
                          prefixIcon: Icons.text_snippet_rounded,
                          maxLines: 6,
                          isDark: isDark,
                          textColor: textColor,
                          hintColor: hintColor,
                        ),
                      ],
                    ],
                  ),

                      ],
                    ),
                  ),
                ),
              ),
              SafeArea(
                top: false,
                child: Container(
                  padding: const EdgeInsets.only(left: 20, right: 20, bottom: 20, top: 10),
                  child: SizedBox(
                    width: double.infinity,
                    height: 55,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isDark ? Colors.white : Colors.black87,
                        foregroundColor: isDark ? Colors.black : Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        elevation: 0,
                      ),
                      onPressed: _saveSettings,
                      child: Text(
                        LocalizationService.t('save'),
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}


