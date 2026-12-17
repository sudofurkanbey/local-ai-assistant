import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'screens/chat_screen.dart';
import 'screens/setup_screen.dart';
import 'services/lmstudio_service.dart';
import 'services/localization_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LocalizationService.init();
  await LMStudioService.init();
  runApp(const AIAssistantApp());
}

class AIAssistantApp extends StatefulWidget {
  const AIAssistantApp({super.key});

  @override
  State<AIAssistantApp> createState() => _AIAssistantAppState();
}

class _AIAssistantAppState extends State<AIAssistantApp> {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AI Assistant',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.system, 
      theme: ThemeData(
        brightness: Brightness.light,
        fontFamily: GoogleFonts.inter().fontFamily,
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        brightness: Brightness.dark,
        fontFamily: GoogleFonts.inter().fontFamily,
        useMaterial3: true,
      ),
      home: LMStudioService.isSetupCompleted ? const ChatScreen() : const SetupScreen(),
    );
  }
}
