import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'lmstudio_service.dart';

class GeminiTtsService {
  static Future<Uint8List?> synthesize(String text) async {
    final apiKey = LMStudioService.geminiApiKey;
    if (apiKey.isEmpty) return null;

    final voice = LMStudioService.geminiTtsVoice;
    
    try {
      final response = await http.post(
        Uri.parse('https://generativelanguage.googleapis.com/v1beta/interactions'),
        headers: {
          'Content-Type': 'application/json',
          'x-goog-api-key': apiKey,
        },
        body: jsonEncode({
          'model': 'gemini-3.8-flash-tts',
          'input': [
            {
              'type': 'user_input',
              'content': [
                {'type': 'text', 'text': text}
              ],
            }
          ],
          'response_format': {'type': 'audio'},
          'generation_config': {
            'speech_config': [
              {'voice': voice}
            ],
          },
        }),
      ).timeout(const Duration(seconds: 20));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        String? base64Audio = data['output_audio']?['data'] as String?;

        if (base64Audio == null && data['steps'] is List) {
          final steps = data['steps'] as List<dynamic>;
          for (var i = steps.length - 1; i >= 0; i--) {
            final step = steps[i];
            if (step is Map && step['type'] == 'model_output' && step['content'] is List) {
              for (final item in (step['content'] as List<dynamic>).reversed) {
                if (item is Map && item['type'] == 'audio' && item['data'] is String) {
                  base64Audio = item['data'] as String;
                  break;
                }
              }
            }
            if (base64Audio != null) break;
          }
        }

        if (base64Audio != null && base64Audio.isNotEmpty) {
          final audioBytes = base64Decode(base64Audio);
          if (audioBytes.length >= 4 &&
              audioBytes[0] == 0x52 &&
              audioBytes[1] == 0x49 &&
              audioBytes[2] == 0x46 &&
              audioBytes[3] == 0x46) {
            return audioBytes;
          }
          return _addWavHeader(audioBytes);
        }
        return null;
      } else {
        return null;
      }
    } catch (e) {
      return null;
    }
  }

  static Uint8List _addWavHeader(Uint8List pcmBytes) {
    const int sampleRate = 24000;
    const int channels = 1;
    const int bitsPerSample = 16;
    final int byteRate = sampleRate * channels * (bitsPerSample ~/ 8);
    final int blockAlign = channels * (bitsPerSample ~/ 8);

    final int dataSize = pcmBytes.length;
    final int fileSize = 36 + dataSize;

    final ByteData headerData = ByteData(44);

    headerData.setUint8(0, 0x52); 
    headerData.setUint8(1, 0x49); 
    headerData.setUint8(2, 0x46);
    headerData.setUint8(3, 0x46); 
    headerData.setUint32(4, fileSize, Endian.little);
    headerData.setUint8(8, 0x57);  
    headerData.setUint8(9, 0x41);  
    headerData.setUint8(10, 0x56); 
    headerData.setUint8(11, 0x45); 
    headerData.setUint8(12, 0x66); 
    headerData.setUint8(13, 0x6D); 
    headerData.setUint8(14, 0x74); 
    headerData.setUint8(15, 0x20); 
    headerData.setUint32(16, 16, Endian.little); 
    headerData.setUint16(20, 1, Endian.little); 
    headerData.setUint16(22, channels, Endian.little); 
    headerData.setUint32(24, sampleRate, Endian.little); 
    headerData.setUint32(28, byteRate, Endian.little); 
    headerData.setUint16(32, blockAlign, Endian.little); 
    headerData.setUint16(34, bitsPerSample, Endian.little); 
    headerData.setUint8(36, 0x64);
    headerData.setUint8(37, 0x61); 
    headerData.setUint8(38, 0x74); 
    headerData.setUint8(39, 0x61); 
    headerData.setUint32(40, dataSize, Endian.little); 

    final BytesBuilder bytesBuilder = BytesBuilder();
    bytesBuilder.add(headerData.buffer.asUint8List());
    bytesBuilder.add(pcmBytes);

    return bytesBuilder.toBytes();
  }
}
