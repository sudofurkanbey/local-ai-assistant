import 'dart:ui';
import 'package:flutter/material.dart';
import '../services/lmstudio_service.dart';
import '../services/localization_service.dart';

class MemoryListScreen extends StatefulWidget {
  const MemoryListScreen({super.key});

  @override
  State<MemoryListScreen> createState() => _MemoryListScreenState();
}

class _MemoryListScreenState extends State<MemoryListScreen> {
  List<String> _memories = [];

  @override
  void initState() {
    super.initState();
    _loadMemories();
  }

  void _loadMemories() {
    setState(() {
      _memories = List<String>.from(LMStudioService.automatedMemories);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Colors.black87;
    final hintColor = isDark ? Colors.white54 : Colors.black54;
    final containerColor = isDark ? Colors.black.withOpacity(0.4) : Colors.white.withOpacity(0.55);
    final borderColor = isDark ? Colors.white12 : Colors.black.withOpacity(0.08);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(
          LocalizationService.t('memory_list'),
          style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 20),
        ),
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, color: textColor),
          onPressed: () => Navigator.pop(context),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
      ),
      body: Stack(
        children: [
          Container(
            decoration: BoxDecoration(
              color: isDark ? Colors.black : Colors.white,
            ),
          ),
          SafeArea(
            child: _memories.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.psychology_rounded, size: 64, color: hintColor),
                        const SizedBox(height: 16),
                        Text(
                          LocalizationService.t('no_memories'),
                          style: TextStyle(color: hintColor, fontSize: 16),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                    itemCount: _memories.length,
                    itemBuilder: (context, index) {
                      final item = _memories[index];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12.0),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                              decoration: BoxDecoration(
                                color: containerColor,
                                border: Border.all(color: borderColor, width: 1.5),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.psychology_rounded, color: Colors.pinkAccent, size: 24),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      item,
                                      style: TextStyle(
                                        color: textColor,
                                        fontSize: 14,
                                        height: 1.3,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 22),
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
                                            LocalizationService.t('delete_memory_confirm'),
                                            style: TextStyle(color: hintColor),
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
                                        await LMStudioService.removeAutomatedMemory(index);
                                        _loadMemories();
                                        if (mounted) {
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(
                                              content: Text(LocalizationService.t('memory_deleted')),
                                              backgroundColor: Colors.redAccent,
                                              duration: const Duration(seconds: 1),
                                            ),
                                          );
                                        }
                                      }
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
