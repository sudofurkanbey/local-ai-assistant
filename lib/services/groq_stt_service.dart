import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:ai_chat/services/lmstudio_service.dart';

class GroqSttService {
  static const String _endpoint = 'https://api.groq.com/openai/v1/audio/transcriptions';

  static Future<String?> transcribeAudio(String filePath) async {
    final apiKey = LMStudioService.groqApiKey;
    if (apiKey.isEmpty) {
      return null;
    }

    try {
      var request = http.MultipartRequest('POST', Uri.parse(_endpoint));
      request.headers.addAll({
        'Authorization': 'Bearer $apiKey',
      });

      request.fields['model'] = 'whisper-large-v3-turbo';

      var file = await http.MultipartFile.fromPath('file', filePath);
      request.files.add(file);

      var response = await request.send();

      if (response.statusCode == 200) {
        var responseBody = await response.stream.bytesToString();
        var jsonResponse = jsonDecode(responseBody);
        return jsonResponse['text'];
      } else {
        var responseBody = await response.stream.bytesToString();
        print('Groq STT Error: ${response.statusCode} - $responseBody');
        return null;
      }
    } catch (e) {
      print('Groq STT Exception: $e');
      return null;
    }
  }
}
