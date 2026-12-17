import 'dart:ui';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import '../services/lmstudio_service.dart';
import '../services/localization_service.dart';
import 'chat_screen.dart';

class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  late TextEditingController _urlController;
  late TextEditingController _promptController;
  late TextEditingController _botNameController;
  bool _useSystemPrompt = true;
  String? _avatarPath;

  @override
  void initState() {
    super.initState();
    _urlController = TextEditingController(text: LMStudioService.baseUrl);
    _promptController = TextEditingController(text: LMStudioService.systemPrompt);
    _botNameController = TextEditingController(text: LMStudioService.botName);
    _useSystemPrompt = LMStudioService.useSystemPrompt;
    _avatarPath = LMStudioService.avatarPath;
  }

  @override
  void dispose() {
    _urlController.dispose();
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

  Future<void> _completeSetup() async {
    if (_urlController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(LocalizationService.t('enter_api_url')), backgroundColor: Colors.redAccent),
      );
      return;
    }

    await LMStudioService.setBaseUrl(_urlController.text.trim());
    await LMStudioService.setSystemPrompt(_promptController.text.trim());
    await LMStudioService.setUseSystemPrompt(_useSystemPrompt);
    await LMStudioService.setBotName(_botNameController.text.trim());
    await LMStudioService.setAvatarPath(_avatarPath);
    await LMStudioService.completeSetup(); 
    
    if (mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const ChatScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    
    final textColor = isDark ? Colors.white : Colors.black87;
    final hintColor = isDark ? Colors.white54 : Colors.black54;
    final containerColor = isDark ? Colors.black.withOpacity(0.3) : Colors.white.withOpacity(0.4);
    final borderColor = isDark ? Colors.white.withOpacity(0.1) : Colors.black.withOpacity(0.1);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark, 
      child: Scaffold(
        extendBodyBehindAppBar: true,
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
          
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const SizedBox(height: 40),
                  Text(
                    LocalizationService.t('setup_title'),
                    style: TextStyle(color: textColor, fontSize: 32, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    LocalizationService.t('setup_welcome'),
                    style: TextStyle(color: hintColor, fontSize: 16),
                  ),
                  const SizedBox(height: 40),
                  
                  ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                      child: Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: containerColor,
                          border: Border.all(color: borderColor, width: 1.5),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Center(
                              child: GestureDetector(
                                onTap: _pickAvatar,
                                child: Stack(
                                  alignment: Alignment.bottomRight,
                                  children: [
                                    CircleAvatar(
                                      radius: 50,
                                      backgroundColor: isDark ? Colors.black45 : Colors.white54,
                                      backgroundImage: _avatarPath != null ? FileImage(File(_avatarPath!)) : null,
                                      child: _avatarPath == null
                                          ? Icon(Icons.smart_toy_rounded, size: 50, color: textColor)
                                          : null,
                                    ),
                                    Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: const BoxDecoration(
                                        color: Colors.pinkAccent,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(Icons.add_a_photo, size: 18, color: Colors.white),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 32),
                            
                            Text(LocalizationService.t('bot_name'), style: TextStyle(color: hintColor, fontSize: 14)),
                            const SizedBox(height: 8),
                            TextField(
                              controller: _botNameController,
                              style: TextStyle(color: textColor),
                              decoration: InputDecoration(
                                hintText: LocalizationService.t('bot_name'),
                                hintStyle: TextStyle(color: isDark ? Colors.white30 : Colors.black38),
                                filled: true,
                                fillColor: isDark ? Colors.black.withOpacity(0.2) : Colors.white.withOpacity(0.5),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                            ),
                            
                            const SizedBox(height: 24),
                            
                            const SizedBox(height: 24),
                            
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(LocalizationService.t('use_system_prompt'), style: TextStyle(color: textColor, fontSize: 16, fontWeight: FontWeight.bold)),
                                Switch(
                                  value: _useSystemPrompt,
                                  onChanged: (val) {
                                    setState(() {
                                      _useSystemPrompt = val;
                                    });
                                  },
                                  activeThumbColor: Colors.pinkAccent,
                                ),
                              ],
                            ),
                            
                            if (_useSystemPrompt) ...[
                              const SizedBox(height: 16),
                              Text(LocalizationService.t('system_prompt'), style: TextStyle(color: hintColor, fontSize: 14)),
                              const SizedBox(height: 8),
                              TextField(
                                controller: _promptController,
                                style: TextStyle(color: textColor),
                                maxLines: 5,
                                decoration: InputDecoration(
                                  hintText: LocalizationService.t('system_prompt'),
                                  hintStyle: TextStyle(color: isDark ? Colors.white30 : Colors.black38),
                                  filled: true,
                                  fillColor: isDark ? Colors.black.withOpacity(0.2) : Colors.white.withOpacity(0.5),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide.none,
                                  ),
                                ),
                              ),
                            ],

                            const SizedBox(height: 16),
                            Divider(color: borderColor),
                            const SizedBox(height: 16),

                            Text(LocalizationService.t('server_url'), style: TextStyle(color: hintColor, fontSize: 14)),
                            const SizedBox(height: 8),
                            TextField(
                              controller: _urlController,
                              style: TextStyle(color: textColor),
                              decoration: InputDecoration(
                                hintText: LocalizationService.t('server_url'),
                                hintStyle: TextStyle(color: isDark ? Colors.white30 : Colors.black38),
                                filled: true,
                                fillColor: isDark ? Colors.black.withOpacity(0.2) : Colors.white.withOpacity(0.5),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide.none,
                                ),
                                prefixIcon: Icon(Icons.link_rounded, color: hintColor),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  
                  const SizedBox(height: 40),
                  SizedBox(
                    width: double.infinity,
                    height: 60,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isDark ? Colors.white : Colors.black87,
                        foregroundColor: isDark ? Colors.black : Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        elevation: 0,
                      ),
                      onPressed: _completeSetup,
                      child: Text(LocalizationService.t('setup_complete'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }
}
