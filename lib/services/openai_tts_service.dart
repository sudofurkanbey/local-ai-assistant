import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'lmstudio_service.dart';

class OpenAITtsService {
  static Future<Uint8List?> synthesize(String text) async {
    final apiKey = LMStudioService.openaiTtsKey;
    if (apiKey.isEmpty) return null;

    final voice = LMStudioService.openaiTtsVoice;
    
    try {
      final response = await http.post(
        Uri.parse('https://api.openai.com/v1/audio/speech'),
        headers: {
          'Authorization': 'Bearer $apiKey',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'model': 'tts-1',
          'input': text,
          'voice': voice,
          'response_format': 'mp3',
        }),
      );

      if (response.statusCode == 200) {
        return response.bodyBytes;
      } else {
        return null;
      }
    } catch (e) {
      return null;
    }
  }
}
