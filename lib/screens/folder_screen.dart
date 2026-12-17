import 'dart:async';
import 'package:flutter/material.dart';
import '../services/lmstudio_service.dart';
import '../services/localization_service.dart';

import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';

class FolderScreen extends StatefulWidget {
  final String folderName;
  final bool isDark;
  final Function(String id, String title, List<Map<String, dynamic>> messages, {String? folderName}) onChatSelected;
  final Function(String) onChatDeleted;

  const FolderScreen({
    super.key,
    required this.folderName,
    required this.isDark,
    required this.onChatSelected,
    required this.onChatDeleted,
  });

  @override
  State<FolderScreen> createState() => _FolderScreenState();
}

class _FolderScreenState extends State<FolderScreen> {
  List<Map<String, dynamic>> _folderChats = [];
  List<dynamic> _resources = [];
  List<String> _memories = [];
  bool _isLoading = true;
  final TextEditingController _systemPromptController = TextEditingController();
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    _loadFolderData();
  }

  @override
  void dispose() {
    _systemPromptController.dispose();
    _debounceTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadFolderData() async {
    final allChats = await LMStudioService.getSavedChats();
    final allFolders = await LMStudioService.getFolders();
    
    List<Map<String, dynamic>> chats = [];
    for (var c in allChats) {
      if (c['folderName'] == widget.folderName) {
        chats.add(c);
      }
    }
    
    final folder = allFolders.firstWhere((f) => f['name'] == widget.folderName, orElse: () => {});
    
    if (folder.isNotEmpty) {
      _resources = folder['resources'] ?? [];
      _memories = List<String>.from(folder['memories'] ?? []);
      _systemPromptController.text = folder['systemPrompt'] ?? "";
    }
    
    if (mounted) {
      setState(() {
        _folderChats = chats;
        _isLoading = false;
      });
    }
  }

  Future<void> _addDocument() async {
    FilePickerResult? result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'txt', 'doc', 'docx'],
    );
    if (result != null && result.files.single.path != null) {
      await LMStudioService.addFolderResource(widget.folderName, result.files.single.path!, 'document');
      _loadFolderData();
    }
  }

  Future<void> _addImage() async {
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.gallery);
    if (image != null) {
      await LMStudioService.addFolderResource(widget.folderName, image.path, 'image');
      _loadFolderData();
    }
  }

  void _showAddResourceOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          decoration: BoxDecoration(
            color: widget.isDark ? const Color(0xFF1C1C1C) : Colors.white,
            borderRadius: const BorderRadius.only(topLeft: Radius.circular(24), topRight: Radius.circular(24)),
          ),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40, height: 4, margin: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(color: widget.isDark ? Colors.white24 : Colors.black12, borderRadius: BorderRadius.circular(2)),
                ),
                ListTile(
                  leading: const Icon(Icons.picture_as_pdf_rounded, color: Colors.redAccent),
                  title: Text(LocalizationService.t('add_document_type'), style: TextStyle(color: widget.isDark ? Colors.white : Colors.black)),
                  onTap: () {
                    Navigator.pop(context);
                    _addDocument();
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.image_rounded, color: Colors.blueAccent),
                  title: Text(LocalizationService.t('add_photo'), style: TextStyle(color: widget.isDark ? Colors.white : Colors.black)),
                  onTap: () {
                    Navigator.pop(context);
                    _addImage();
                  },
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bgColor = widget.isDark ? Colors.black : Colors.white;
    final textColor = widget.isDark ? Colors.white : Colors.black87;
    final hintColor = widget.isDark ? Colors.white54 : Colors.black54;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        elevation: 0,
        iconTheme: IconThemeData(color: textColor),
        title: Row(
          children: [
            Icon(Icons.folder_rounded, color: widget.isDark ? Colors.pinkAccent : Colors.pink),
            const SizedBox(width: 8),
            Text(widget.folderName, style: TextStyle(color: textColor, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.pop(context, {'action': 'new_chat', 'folderName': widget.folderName});
        },
        backgroundColor: Colors.pinkAccent,
        icon: const Icon(Icons.add_comment_rounded, color: Colors.white),
        label: Text(LocalizationService.t('new_chat'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
      body: _isLoading 
        ? const Center(child: CircularProgressIndicator(color: Colors.pinkAccent))
        : SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                // System Prompt Header
                Text(LocalizationService.t('persona_title'), style: TextStyle(color: hintColor, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.2)),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: widget.isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.03),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: widget.isDark ? Colors.white10 : Colors.black12),
                  ),
                  child: TextField(
                    controller: _systemPromptController,
                    maxLines: 3,
                    minLines: 1,
                    style: TextStyle(color: textColor, fontSize: 14),
                    onChanged: (val) {
                      _debounceTimer?.cancel();
                      _debounceTimer = Timer(const Duration(milliseconds: 500), () {
                        LMStudioService.setFolderSystemPrompt(widget.folderName, val);
                      });
                    },
                    decoration: InputDecoration(
                      hintText: LocalizationService.t('persona_hint'),
                      hintStyle: TextStyle(color: hintColor, fontSize: 13),
                      border: InputBorder.none,
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // Resources Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(LocalizationService.t('resources_title'), style: TextStyle(color: hintColor, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.2)),
                    TextButton.icon(
                      onPressed: _showAddResourceOptions,
                      icon: const Icon(Icons.add_circle_outline_rounded, size: 16, color: Colors.pinkAccent),
                      label: Text(LocalizationService.t('add_resource'), style: const TextStyle(color: Colors.pinkAccent)),
                    )
                  ],
                ),
                const SizedBox(height: 8),
                if (_resources.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: widget.isDark ? Colors.white.withOpacity(0.02) : Colors.black.withOpacity(0.02),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: widget.isDark ? Colors.white10 : Colors.black12),
                    ),
                    child: Center(
                      child: Text(LocalizationService.t('no_resources_desc'), 
                        textAlign: TextAlign.center,
                        style: TextStyle(color: hintColor, fontSize: 13),
                      ),
                    ),
                  )
                else
                  ..._resources.map((r) {
                    final bool isImg = r['type'] == 'image';
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: (isImg ? Colors.blueAccent : Colors.redAccent).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(isImg ? Icons.image_rounded : Icons.picture_as_pdf_rounded, color: isImg ? Colors.blueAccent : Colors.redAccent),
                      ),
                      title: Text(r['name'], style: TextStyle(color: textColor, fontWeight: FontWeight.w600)),
                      subtitle: Text(isImg ? LocalizationService.t('photo') : LocalizationService.t('document'), style: TextStyle(color: hintColor, fontSize: 12)),
                      trailing: IconButton(
                        icon: const Icon(Icons.close_rounded, color: Colors.grey),
                        onPressed: () async {
                          await LMStudioService.removeFolderResource(widget.folderName, r['path']);
                          _loadFolderData();
                        },
                      ),
                    );
                  }),
                
                const SizedBox(height: 28),

                // Folder Memory / Context Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.psychology_rounded,
                          size: 16,
                          color: widget.isDark ? Colors.purpleAccent : Colors.purple[700],
                        ),
                        const SizedBox(width: 6),
                        Text(
                          LocalizationService.t('folder_memory_title'),
                          style: TextStyle(
                            color: hintColor,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ],
                    ),
                    if (_memories.isNotEmpty)
                      TextButton.icon(
                        onPressed: () {
                          showDialog(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              backgroundColor: widget.isDark ? const Color(0xFF1E1E2E) : Colors.white,
                              title: Text(
                                LocalizationService.t('clear_folder_memory'),
                                style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 16),
                              ),
                              content: Text(
                                LocalizationService.t('delete_memory_confirm'),
                                style: TextStyle(color: hintColor, fontSize: 14),
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(ctx),
                                  child: Text(LocalizationService.t('cancel'), style: TextStyle(color: hintColor)),
                                ),
                                TextButton(
                                  onPressed: () async {
                                    Navigator.pop(ctx);
                                    await LMStudioService.clearFolderMemories(widget.folderName);
                                    _loadFolderData();
                                    if (mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text(LocalizationService.t('folder_memory_cleared')),
                                          backgroundColor: Colors.purpleAccent,
                                        ),
                                      );
                                    }
                                  },
                                  child: Text(
                                    LocalizationService.t('clear_memory'),
                                    style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                        icon: const Icon(Icons.delete_sweep_rounded, size: 16, color: Colors.purpleAccent),
                        label: Text(
                          LocalizationService.t('clear_memory'),
                          style: const TextStyle(color: Colors.purpleAccent, fontSize: 12),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  LocalizationService.t('folder_memory_subtitle'),
                  style: TextStyle(color: hintColor.withOpacity(0.7), fontSize: 11),
                ),
                const SizedBox(height: 10),
                if (_memories.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: widget.isDark ? Colors.white.withOpacity(0.02) : Colors.black.withOpacity(0.02),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: widget.isDark ? Colors.white10 : Colors.black12),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.auto_awesome_rounded,
                          size: 18,
                          color: widget.isDark ? Colors.purpleAccent.withOpacity(0.6) : Colors.purple.withOpacity(0.5),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            LocalizationService.t('folder_memory_empty'),
                            style: TextStyle(color: hintColor, fontSize: 12.5, height: 1.4),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  ..._memories.asMap().entries.map((entry) {
                    final index = entry.key;
                    final memoryText = entry.value;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: widget.isDark ? const Color(0xFF1E1E2E).withOpacity(0.6) : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: widget.isDark ? Colors.purpleAccent.withOpacity(0.15) : Colors.purple.withOpacity(0.1),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            margin: const EdgeInsets.only(top: 6),
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: widget.isDark ? Colors.purpleAccent : Colors.purple[700],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              memoryText,
                              style: TextStyle(
                                color: textColor,
                                fontSize: 13.5,
                                height: 1.4,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          GestureDetector(
                            onTap: () async {
                              await LMStudioService.removeFolderMemory(widget.folderName, index);
                              _loadFolderData();
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(2.0),
                              child: Icon(
                                Icons.close_rounded,
                                size: 16,
                                color: hintColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),

                const SizedBox(height: 28),
                
                // Chats Header
                Text(LocalizationService.t('folder_chats_title'), style: TextStyle(color: hintColor, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.2)),
                const SizedBox(height: 12),

                
                if (_folderChats.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: Center(
                      child: Text(LocalizationService.t('no_chats_in_folder'), style: TextStyle(color: hintColor, fontSize: 13)),
                    ),
                  )
                else
                  ..._folderChats.map((chat) {
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: widget.isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.03),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: ListTile(
                        leading: Icon(Icons.chat_bubble_outline_rounded, color: widget.isDark ? Colors.white54 : Colors.black54),
                        title: Text(chat['title'] ?? LocalizationService.t('new_chat'), style: TextStyle(color: textColor, fontWeight: FontWeight.w600)),
                        trailing: const Icon(Icons.chevron_right_rounded, color: Colors.grey),
                        onTap: () {
                          widget.onChatSelected(chat['id'], chat['title'], List<Map<String, dynamic>>.from(chat['messages'] ?? []), folderName: widget.folderName);
                          Navigator.pop(context);
                        },
                      ),
                    );
                  })
              ],
            ),
          ),
    );
  }
}