import 'dart:ui';
import 'dart:io';
import 'package:flutter/material.dart';
import 'glass_menu_button.dart';
import '../services/lmstudio_service.dart';
import '../services/localization_service.dart';

class GlassHeader extends StatelessWidget {
  final VoidCallback onMenuClick;
  final VoidCallback onModelClick;
  final bool isDark;

  const GlassHeader({
    super.key,
    required this.onMenuClick,
    required this.onModelClick,
    required this.isDark,
  });

  String _getTruncatedModelName() {
    final name = LMStudioService.selectedModel ?? LocalizationService.t('no_model_selected');
    if (name.length > 22) {
      return "${name.substring(0, 20)}...";
    }
    return name;
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
        child: Container(
          padding: EdgeInsets.only(
            top: MediaQuery.of(context).padding.top + 10,
            bottom: 10,
            left: 20,
            right: 20,
          ),
          decoration: const BoxDecoration(
            color: Colors.transparent,
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                left: 60,
                child: GestureDetector(
                  onTap: onModelClick,
                  behavior: HitTestBehavior.opaque,
                  child: const SizedBox.expand(),
                ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: GlassMenuButton(onPressed: onMenuClick, isDark: isDark),
              ),
              IgnorePointer(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: isDark ? Colors.black45 : Colors.white54,
                      backgroundImage: LMStudioService.avatarPath != null 
                          ? FileImage(File(LMStudioService.avatarPath!)) 
                          : null,
                      child: LMStudioService.avatarPath == null
                          ? Icon(Icons.smart_toy_rounded, size: 20, color: isDark ? Colors.white : Colors.black87)
                          : null,
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            LMStudioService.botName,
                            style: TextStyle(color: isDark ? Colors.white : Colors.black87, fontSize: 16, fontWeight: FontWeight.bold),
                            overflow: TextOverflow.ellipsis,
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  _getTruncatedModelName(),
                                  style: TextStyle(
                                    color: LMStudioService.selectedModel == null 
                                        ? Colors.redAccent 
                                        : (isDark ? Colors.greenAccent : Colors.green[700]), 
                                    fontSize: 11,
                                    fontWeight: LMStudioService.selectedModel == null ? FontWeight.bold : FontWeight.normal,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 2),
                              Icon(
                                Icons.keyboard_arrow_down_rounded,
                                color: isDark ? Colors.white54 : Colors.black54,
                                size: 14,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
