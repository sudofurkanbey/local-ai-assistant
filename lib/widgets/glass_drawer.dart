import 'dart:ui';
import 'dart:io';
import 'package:flutter/material.dart';
import '../services/lmstudio_service.dart';
import '../services/localization_service.dart';
import '../screens/folder_screen.dart';

class GlassDrawer extends StatefulWidget {
  final bool isDark;
  final VoidCallback onSettingsClick;
  final Function(String id, String title, List<Map<String, dynamic>> messages, {String? folderName}) onChatSelected;
  final Function(String? folderName)? onNewChat;
  final String? currentChatId;
  final Function(String) onChatDeleted;
  
  final VoidCallback onLiveChatClick;
  
  const GlassDrawer({
    super.key, 
    required this.isDark,
    required this.onSettingsClick,
    required this.onChatSelected,
    required this.onNewChat,
    required this.onLiveChatClick,
    this.currentChatId,
    required this.onChatDeleted,
  });

  @override
  State<GlassDrawer> createState() => _GlassDrawerState();
}

class _GlassDrawerState extends State<GlassDrawer> {
  List<Map<String, dynamic>> _folders = [];
  List<dynamic> _flattenedItems = [];

  String _searchQuery = "";

  @override
  void initState() {
    super.initState();
    _loadChats();
  }

  Future<void> _loadChats() async {
    final folders = await LMStudioService.getFolders();
    final allChats = await LMStudioService.getSavedChats();
    
    List<Map<String, dynamic>> root = [];
    List<Map<String, dynamic>> pinned = [];

    for (var c in allChats) {
      if (c["isPinned"] == true) {
        pinned.add(c);
      } else if (c["folderName"] == null || c["folderName"].toString().trim().isEmpty) {
        root.add(c);
      }
    }

    // Apply Search Filter
    final query = _searchQuery.toLowerCase().trim();
    
    final filteredFolders = query.isEmpty 
        ? folders 
        : folders.where((f) => f["name"].toString().toLowerCase().contains(query)).toList();
        
    final filteredPinned = query.isEmpty 
        ? pinned 
        : pinned.where((c) => (c["title"] ?? "").toString().toLowerCase().contains(query)).toList();
        
    final filteredRoot = query.isEmpty 
        ? root 
        : root.where((c) => (c["title"] ?? "").toString().toLowerCase().contains(query)).toList();

    List<dynamic> items = [];
    
    if (filteredFolders.isNotEmpty || query.isEmpty) {
      items.add({
        "isSectionHeader": true, 
        "key": "folders_header", 
        "title": LocalizationService.t('folders').toUpperCase()
      });
      for (var f in filteredFolders) {
        items.add({"isFolderHeader": true, "folderName": f["name"]});
      }
    }

    if (filteredPinned.isNotEmpty || filteredRoot.isNotEmpty || query.isEmpty) {
      items.add({
        "isSectionHeader": true, 
        "key": "chats_header", 
        "title": LocalizationService.t('folder_chats_title').toUpperCase()
      });
      items.addAll(filteredPinned);
      items.addAll(filteredRoot);
    }

    if (mounted) {
      setState(() {
        _folders = folders;
        _flattenedItems = items;
      });
    }
  }

  void _showCreateFolderDialog() {
    final TextEditingController newFolderCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: widget.isDark ? const Color(0xFF1C1C1C) : Colors.white,
          title: Text(LocalizationService.t('create_folder'), style: TextStyle(color: widget.isDark ? Colors.white : Colors.black)),
          content: TextField(
            controller: newFolderCtrl,
            style: TextStyle(color: widget.isDark ? Colors.white : Colors.black),
            decoration: InputDecoration(
              hintText: LocalizationService.t('folder_hint'),
              hintStyle: TextStyle(color: widget.isDark ? Colors.white30 : Colors.black38),
              enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: widget.isDark ? Colors.white24 : Colors.black26)),
              focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: widget.isDark ? Colors.purpleAccent : Colors.pinkAccent)),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(LocalizationService.t('cancel'), style: TextStyle(color: widget.isDark ? Colors.white70 : Colors.black54)),
            ),
            TextButton(
              onPressed: () async {
                if (newFolderCtrl.text.trim().isNotEmpty) {
                  Navigator.pop(context);
                  await LMStudioService.addFolder(newFolderCtrl.text.trim());
                  _loadChats(); // Reload drawer
                }
              },
              child: Text(LocalizationService.t('save'), style: const TextStyle(color: Colors.pinkAccent)),
            ),
          ],
        );
      }
    );
  }

  void _showChatOptions(Map<String, dynamic> chat) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final isPinned = chat["isPinned"] ?? false;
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
                      width: 40, height: 4, margin: const EdgeInsets.only(bottom: 20),
                      decoration: BoxDecoration(color: widget.isDark ? Colors.white24 : Colors.black12, borderRadius: BorderRadius.circular(2)),
                    ),
                    ListTile(
                      leading: Icon(isPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined, color: widget.isDark ? Colors.white70 : Colors.black87),
                      title: Text(isPinned ? LocalizationService.t('unpin_chat') : LocalizationService.t('pin_chat'), style: TextStyle(color: widget.isDark ? Colors.white : Colors.black87)),
                      onTap: () async {
                        Navigator.pop(context);
                        await LMStudioService.togglePinChat(chat["id"]);
                        _loadChats();
                      },
                    ),
                    ListTile(
                      leading: Icon(Icons.create_new_folder_outlined, color: widget.isDark ? Colors.white70 : Colors.black87),
                      title: Text(LocalizationService.t('move_to_folder'), style: TextStyle(color: widget.isDark ? Colors.white : Colors.black87)),
                      onTap: () {
                        Navigator.pop(context);
                        _showFolderDialog(chat["id"], chat["folderName"]);
                      },
                    ),
                    ListTile(
                      leading: Icon(Icons.edit_rounded, color: widget.isDark ? Colors.white70 : Colors.black87),
                      title: Text(LocalizationService.t('rename_chat'), style: TextStyle(color: widget.isDark ? Colors.white : Colors.black87)),
                      onTap: () {
                        Navigator.pop(context);
                        _showRenameDialog(chat["id"], chat["title"] ?? "");
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.delete_rounded, color: Colors.redAccent),
                      title: Text(LocalizationService.t('delete'), style: const TextStyle(color: Colors.redAccent)),
                      onTap: () {
                        Navigator.pop(context);
                        _showDeleteDialog(chat["id"]);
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

  void _showFolderDialog(String chatId, String? currentFolder) {
    Set<String> allFolders = _folders.map((f) => f['name'].toString()).toSet();

    final TextEditingController newFolderCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: widget.isDark ? const Color(0xFF1C1C1C) : Colors.white,
              title: Text(LocalizationService.t('move_to_folder'), style: TextStyle(color: widget.isDark ? Colors.white : Colors.black)),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ListTile(
                      leading: Icon(Icons.close_rounded, color: currentFolder == null ? Colors.pinkAccent : (widget.isDark ? Colors.white70 : Colors.black54)),
                      title: Text(LocalizationService.t('none'), style: TextStyle(color: currentFolder == null ? Colors.pinkAccent : (widget.isDark ? Colors.white : Colors.black))),
                      onTap: () async {
                        Navigator.pop(context);
                        await LMStudioService.setChatFolder(chatId, null);
                        _loadChats();
                      },
                    ),
                    const Divider(),
                    ...allFolders.map((fn) => ListTile(
                      leading: Icon(Icons.folder_rounded, color: currentFolder == fn ? Colors.pinkAccent : (widget.isDark ? Colors.white70 : Colors.black54)),
                      title: Text(fn, style: TextStyle(color: currentFolder == fn ? Colors.pinkAccent : (widget.isDark ? Colors.white : Colors.black))),
                      onTap: () async {
                        Navigator.pop(context);
                        await LMStudioService.setChatFolder(chatId, fn);
                        _loadChats();
                      },
                    )),
                    const Divider(),
                    TextField(
                      controller: newFolderCtrl,
                      style: TextStyle(color: widget.isDark ? Colors.white : Colors.black),
                      decoration: InputDecoration(
                        hintText: LocalizationService.t('create_folder'),
                        hintStyle: TextStyle(color: widget.isDark ? Colors.white30 : Colors.black38),
                        enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: widget.isDark ? Colors.white24 : Colors.black26)),
                        focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: widget.isDark ? Colors.purpleAccent : Colors.pinkAccent)),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(LocalizationService.t('cancel'), style: TextStyle(color: widget.isDark ? Colors.white70 : Colors.black54)),
                ),
                TextButton(
                  onPressed: () async {
                    if (newFolderCtrl.text.trim().isNotEmpty) {
                      Navigator.pop(context);
                      await LMStudioService.setChatFolder(chatId, newFolderCtrl.text.trim());
                      _loadChats();
                    }
                  },
                  child: Text(LocalizationService.t('save'), style: const TextStyle(color: Colors.blueAccent)),
                ),
              ],
            );
          }
        );
      },
    );
  }

  void _showRenameDialog(String chatId, String currentTitle) {
    final TextEditingController controller = TextEditingController(text: currentTitle);
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: widget.isDark ? const Color(0xFF1C1C1C) : Colors.white,
          title: Text(LocalizationService.t('rename_chat'), style: TextStyle(color: widget.isDark ? Colors.white : Colors.black)),
          content: TextField(
            controller: controller,
            style: TextStyle(color: widget.isDark ? Colors.white : Colors.black),
            decoration: InputDecoration(
              enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: widget.isDark ? Colors.white24 : Colors.black26)),
              focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: widget.isDark ? Colors.purpleAccent : Colors.pinkAccent)),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(LocalizationService.t('cancel'), style: TextStyle(color: widget.isDark ? Colors.white70 : Colors.black54)),
            ),
            TextButton(
              onPressed: () async {
                Navigator.pop(context);
                if (controller.text.trim().isNotEmpty) {
                  await LMStudioService.renameChat(chatId, controller.text.trim());
                  _loadChats();
                }
              },
              child: Text(LocalizationService.t('save'), style: const TextStyle(color: Colors.blueAccent)),
            ),
          ],
        );
      },
    );
  }

  void _showDeleteDialog(String chatId) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: widget.isDark ? const Color(0xFF1C1C1C) : Colors.white,
          title: Text(LocalizationService.t('delete_chat_title'), style: TextStyle(color: widget.isDark ? Colors.white : Colors.black)),
          content: Text(LocalizationService.t('delete_chat_content'), style: TextStyle(color: widget.isDark ? Colors.white70 : Colors.black87)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(LocalizationService.t('cancel'), style: TextStyle(color: widget.isDark ? Colors.white70 : Colors.black54)),
            ),
            TextButton(
              onPressed: () async {
                Navigator.pop(context);
                await LMStudioService.deleteChat(chatId);
                widget.onChatDeleted(chatId);
                _loadChats();
              },
              child: Text(LocalizationService.t('delete'), style: const TextStyle(color: Colors.redAccent)),
            ),
          ],
        );
      },
    );
  }



  @override
  Widget build(BuildContext context) {
    return Drawer(
      backgroundColor: Colors.transparent,
      elevation: 0,
      width: MediaQuery.of(context).size.width * 0.75, // slightly narrower
      child: ClipRRect(
        borderRadius: const BorderRadius.only(
          topRight: Radius.circular(30),
          bottomRight: Radius.circular(30),
        ),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 40, sigmaY: 40),
          child: Container(
            decoration: BoxDecoration(
              color: widget.isDark ? const Color(0xFF0F1014).withOpacity(0.5) : Colors.white.withOpacity(0.5),
              borderRadius: const BorderRadius.only(
                topRight: Radius.circular(30),
                bottomRight: Radius.circular(30),
              ),
              border: Border.all(
                color: widget.isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.05),
                width: 1,
              ),
            ),
            child: SafeArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Profile Section
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: const LinearGradient(
                              colors: [Colors.purpleAccent, Colors.pinkAccent],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            boxShadow: [
                              BoxShadow(color: Colors.pinkAccent.withOpacity(0.3), blurRadius: 8, offset: const Offset(0, 4)),
                            ],
                          ),
                          child: CircleAvatar(
                            radius: 20,
                            backgroundColor: widget.isDark ? Colors.black87 : Colors.white,
                            backgroundImage: LMStudioService.avatarPath != null 
                                ? FileImage(File(LMStudioService.avatarPath!)) 
                                : null,
                            child: LMStudioService.avatarPath == null
                                ? Icon(Icons.smart_toy_rounded, size: 22, color: widget.isDark ? Colors.white : Colors.black87)
                                : null,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                LMStudioService.botName,
                                style: TextStyle(
                                  color: widget.isDark ? Colors.white : Colors.black87,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: -0.5,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                              Row(
                                children: [
                                  Container(
                                    width: 6, height: 6,
                                    decoration: const BoxDecoration(color: Colors.greenAccent, shape: BoxShape.circle),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    "AI Assistant",
                                    style: TextStyle(color: widget.isDark ? Colors.white54 : Colors.black54, fontSize: 11, fontWeight: FontWeight.w500),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Search Bar
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                    child: Container(
                      decoration: BoxDecoration(
                        color: widget.isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.03),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: widget.isDark ? Colors.white.withOpacity(0.08) : Colors.black.withOpacity(0.05)),
                      ),
                      child: TextField(
                        style: TextStyle(color: widget.isDark ? Colors.white : Colors.black87, fontSize: 13),
                        onChanged: (value) {
                          setState(() {
                            _searchQuery = value;
                          });
                          _loadChats();
                        },
                        decoration: InputDecoration(
                          hintText: LocalizationService.t('search'),
                          hintStyle: TextStyle(color: widget.isDark ? Colors.white30 : Colors.black38, fontSize: 13),
                          prefixIcon: Icon(Icons.search_rounded, color: widget.isDark ? Colors.white54 : Colors.black54, size: 18),
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                  ),

                  // Action Buttons (New Chat & Live Chat)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0),
                    child: Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () {
                              Navigator.pop(context);
                              if (widget.onNewChat != null) widget.onNewChat!(null);
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                color: widget.isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.03),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: widget.isDark ? Colors.white.withOpacity(0.08) : Colors.black.withOpacity(0.05)),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.add_rounded, color: widget.isDark ? Colors.white : Colors.black87, size: 18),
                                  const SizedBox(width: 6),
                                  Text(
                                    LocalizationService.t('new_chat'),
                                    style: TextStyle(color: widget.isDark ? Colors.white : Colors.black87, fontSize: 13, fontWeight: FontWeight.w600),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: () {
                            Navigator.pop(context); 
                            widget.onLiveChatClick();
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Colors.purpleAccent, Colors.pinkAccent],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: [
                                BoxShadow(color: Colors.pinkAccent.withOpacity(0.25), blurRadius: 10, offset: const Offset(0, 4)),
                              ],
                            ),
                            child: const Icon(Icons.video_chat_rounded, color: Colors.white, size: 20),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12), 

                  // Chat List
                  Expanded(
                    child: _flattenedItems.isEmpty
                      ? Center(
                          child: Text(
                            LocalizationService.t('no_chats'),
                            style: TextStyle(color: widget.isDark ? Colors.white30 : Colors.black38, fontSize: 13),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.only(top: 4, bottom: 20),
                          itemCount: _flattenedItems.length,
                          itemBuilder: (context, index) {
                            final item = _flattenedItems[index];

                            if (item is Map && item["isSectionHeader"] == true) {
                              final isFolders = item["key"] == "folders_header";
                              return Padding(
                                padding: const EdgeInsets.only(left: 24.0, right: 16.0, top: 16.0, bottom: 8.0),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      item["title"],
                                      style: TextStyle(
                                        color: widget.isDark ? Colors.white30 : Colors.black38,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 1.2,
                                      ),
                                    ),
                                    if (isFolders)
                                      InkWell(
                                        onTap: _showCreateFolderDialog,
                                        borderRadius: BorderRadius.circular(20),
                                        child: Padding(
                                          padding: const EdgeInsets.all(4.0),
                                          child: Icon(Icons.create_new_folder_outlined, size: 18, color: widget.isDark ? Colors.white54 : Colors.black54),
                                        ),
                                      ),
                                  ],
                                ),
                              );
                            }

                            if (item is Map && item["isFolderHeader"] == true) {
                              final String folderName = item["folderName"];
                              return Container(
                                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                                decoration: BoxDecoration(
                                  color: widget.isDark ? Colors.white.withOpacity(0.02) : Colors.black.withOpacity(0.02),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: ListTile(
                                  leading: Icon(Icons.folder_rounded, color: widget.isDark ? Colors.pinkAccent : Colors.pink, size: 24),
                                  title: Text(
                                    folderName,
                                    style: TextStyle(
                                      color: widget.isDark ? Colors.white : Colors.black87,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  trailing: const Icon(Icons.chevron_right_rounded, color: Colors.grey, size: 20),
                                  onTap: () {
                                    Navigator.pop(context); // Close Drawer
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) => FolderScreen(
                                          folderName: folderName,
                                          isDark: widget.isDark,
                                          onChatSelected: widget.onChatSelected,
                                          onChatDeleted: widget.onChatDeleted,
                                        ),
                                      ),
                                    ).then((result) {
                                      if (result is Map && result['action'] == 'new_chat') {
                                        if (widget.onNewChat != null) {
                                          widget.onNewChat!(result['folderName']);
                                        }
                                      }
                                      _loadChats();
                                    });
                                  },
                                  onLongPress: () {
                                    showDialog(
                                      context: context,
                                      builder: (context) => AlertDialog(
                                        backgroundColor: widget.isDark ? const Color(0xFF1C1C1C) : Colors.white,
                                        title: Text(LocalizationService.t('delete_folder_title'), style: TextStyle(color: widget.isDark ? Colors.white : Colors.black87)),
                                        content: Text(LocalizationService.t('delete_folder_desc'), style: TextStyle(color: widget.isDark ? Colors.white70 : Colors.black54)),
                                        actions: [
                                          TextButton(
                                            onPressed: () => Navigator.pop(context),
                                            child: Text(LocalizationService.t('cancel'), style: const TextStyle(color: Colors.grey)),
                                          ),
                                          TextButton(
                                            onPressed: () async {
                                              await LMStudioService.deleteFolder(folderName);
                                              if (context.mounted) {
                                                Navigator.pop(context);
                                                _loadChats();
                                              }
                                            },
                                            child: Text(LocalizationService.t('delete'), style: const TextStyle(color: Colors.redAccent)),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                              );
                            }

                            final chat = item as Map<String, dynamic>;
                            final isSelected = chat["id"] == widget.currentChatId;
                            final isPinned = chat["isPinned"] == true;
                            final isInFolder = chat["folderName"] != null && chat["folderName"].toString().trim().isNotEmpty && !isPinned;

                            return Container(
                              margin: EdgeInsets.only(
                                left: isInFolder ? 32 : 16, 
                                right: 16, 
                                top: 6, 
                                bottom: 6
                              ),
                              decoration: BoxDecoration(
                                gradient: isSelected
                                    ? (widget.isDark 
                                        ? LinearGradient(colors: [Colors.pinkAccent.withOpacity(0.15), Colors.purpleAccent.withOpacity(0.05)])
                                        : LinearGradient(colors: [Colors.pinkAccent.withOpacity(0.08), Colors.purpleAccent.withOpacity(0.02)]))
                                    : null,
                                borderRadius: BorderRadius.circular(16),
                                border: isSelected
                                    ? Border.all(color: Colors.pinkAccent.withOpacity(0.3), width: 1)
                                    : Border.all(color: Colors.transparent, width: 1),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(16),
                                child: Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    splashColor: Colors.transparent,
                                    highlightColor: widget.isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.03),
                                    onLongPress: () => _showChatOptions(chat),
                                    onTap: () {
                                      Navigator.pop(context); 
                                      List<Map<String, dynamic>> msgs = [];
                                      if (chat["messages"] != null) {
                                        msgs = List<dynamic>.from(chat["messages"]).map((e) => Map<String, dynamic>.from(e)).toList();
                                      }
                                      widget.onChatSelected(chat["id"], chat["title"], msgs, folderName: chat["folderName"]);
                                    },
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(vertical: 16.0, horizontal: 16.0),
                                      child: Row(
                                        children: [
                                          Icon(
                                            isPinned 
                                                ? Icons.push_pin_rounded
                                                : (isSelected 
                                                    ? Icons.chat_bubble_rounded 
                                                    : Icons.chat_bubble_outline_rounded), 
                                            color: isPinned 
                                                ? Colors.orangeAccent
                                                : (isSelected 
                                                    ? Colors.pinkAccent 
                                                    : (widget.isDark ? Colors.white30 : Colors.black38)), 
                                            size: 20,
                                          ),
                                          const SizedBox(width: 14),
                                          Expanded(
                                            child: Text(
                                              chat["title"] ?? LocalizationService.t('new_chat'), 
                                              style: TextStyle(
                                                color: isSelected 
                                                    ? (widget.isDark ? Colors.white : Colors.black87) 
                                                    : (widget.isDark ? Colors.white70 : Colors.black87), 
                                                fontSize: 15,
                                                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                  ),
                  
                  // Settings Footer
                  Container(
                    margin: const EdgeInsets.all(16.0),
                    decoration: BoxDecoration(
                      color: widget.isDark ? Colors.white.withOpacity(0.03) : Colors.black.withOpacity(0.02),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: widget.isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.03)),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () {
                            Navigator.pop(context);
                            widget.onSettingsClick();
                          },
                          splashColor: widget.isDark ? Colors.white12 : Colors.black12,
                          highlightColor: widget.isDark ? Colors.white10 : Colors.black12,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.settings_rounded, color: widget.isDark ? Colors.white70 : Colors.black87, size: 18),
                                const SizedBox(width: 8),
                                Text(
                                  LocalizationService.t('settings'), 
                                  style: TextStyle(
                                    color: widget.isDark ? Colors.white : Colors.black87, 
                                    fontSize: 13, 
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
