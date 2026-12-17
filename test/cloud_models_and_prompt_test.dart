import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ai_chat/services/lmstudio_service.dart';
import 'package:ai_chat/services/localization_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    LocalizationService.currentLanguage = 'tr';
    await LMStudioService.init();
    await LMStudioService.clearCloudModelCache();
  });

  group('parseAndFilterCloudModels', () {
    test('filters OpenAI chat models and excludes non-chat or dated snapshots', () {
      final json = {
        'data': [
          {'id': 'gpt-6.4-nova', 'created': 1790000000},
          {'id': 'gpt-6.2-sol', 'created': 1785000000},
          {'id': 'gpt-6.2-sol-2026-08-12', 'created': 1786000000},
          {'id': 'gpt-4o-realtime-preview', 'created': 1789000000},
          {'id': 'gpt-4o-mini-tts', 'created': 1789000000},
          {'id': 'whisper-1', 'created': 1700000000},
          {'id': 'text-embedding-3-large', 'created': 1710000000},
          {'id': 'dall-e-3', 'created': 1710000000},
          {'id': 'o4-mini', 'created': 1780000000},
          {'id': 'o4-mini-0416', 'created': 1781000000},
        ],
      };

      final models = LMStudioService.parseAndFilterCloudModels('openai', json);
      final ids = models.map((m) => m['id']).toList();

      expect(ids, ['gpt-6.4-nova', 'gpt-6.2-sol', 'o4-mini']);
      expect(models.first['name'], 'GPT 6.4 Nova');
      expect(models[1]['name'], contains('GPT-6.2 Sol'));
    });

    test('filters Gemini models by generateContent and excludes media/legacy', () {
      final json = {
        'models': [
          {
            'name': 'models/gemini-4.5-pro',
            'displayName': 'Gemini 4.5 Pro',
            'supportedGenerationMethods': ['generateContent', 'countTokens'],
          },
          {
            'name': 'models/gemini-4-hydrogen',
            'displayName': 'Gemini 4 Hydrogen',
            'supportedGenerationMethods': ['generateContent'],
          },
          {
            'name': 'models/gemini-3.8-flash-tts',
            'displayName': 'Gemini 3.8 Flash TTS',
            'supportedGenerationMethods': ['generateContent'],
          },
          {
            'name': 'models/gemini-embedding-001',
            'displayName': 'Gemini Embedding',
            'supportedGenerationMethods': ['embedContent'],
          },
          {
            'name': 'models/imagen-4.0-generate-001',
            'displayName': 'Imagen 4',
            'supportedGenerationMethods': ['predict'],
          },
          {
            'name': 'models/gemini-1.5-pro',
            'displayName': 'Gemini 1.5 Pro',
            'supportedGenerationMethods': ['generateContent'],
          },
        ],
      };

      final models = LMStudioService.parseAndFilterCloudModels('gemini', json);
      final ids = models.map((m) => m['id']).toList();

      expect(ids, ['gemini-4.5-pro', 'gemini-4-hydrogen']);
      expect(models.first['name'], 'Gemini 4.5 Pro');
    });

    test('filters Groq active chat models only', () {
      final json = {
        'data': [
          {'id': 'openai/gpt-oss-120b', 'active': true, 'created': 1780000000},
          {'id': 'llama-3.3-70b-versatile', 'active': true, 'created': 1770000000},
          {'id': 'whisper-large-v3-turbo', 'active': true, 'created': 1790000000},
          {'id': 'meta-llama/llama-guard-4-12b', 'active': true, 'created': 1790000000},
          {'id': 'retired-model', 'active': false, 'created': 1790000000},
        ],
      };

      final models = LMStudioService.parseAndFilterCloudModels('groq', json);
      expect(models.map((m) => m['id']).toList(), ['openai/gpt-oss-120b', 'llama-3.3-70b-versatile']);
    });

    test('filters Nvidia NIM chat models and enforces max 25 cap', () {
      final data = <Map<String, dynamic>>[
        {'id': 'nvidia/nv-embedqa-e5-v5', 'created': 1790000000},
        {'id': 'nvidia/cosmos-nemotron-34b', 'created': 1790000000},
        {'id': 'deepseek-ai/deepseek-v4.1-flash', 'created': 1780000000},
      ];
      for (int i = 0; i < 40; i++) {
        data.add({'id': 'qwen/qwen-model-$i', 'created': 1770000000 + i});
      }

      final models = LMStudioService.parseAndFilterCloudModels('nvidia', {'data': data});
      expect(models.length, 25);
      expect(models.first['id'], 'deepseek-ai/deepseek-v4.1-flash');
      expect(models.any((m) => m['id']!.contains('embed')), isFalse);
      expect(models.any((m) => m['id']!.contains('cosmos')), isFalse);
    });
  });

  group('formatCloudModelName', () {
    test('preserves curated names and humanizes unseen IDs', () {
      expect(
        LMStudioService.formatCloudModelName('openai', 'gpt-6.2-sol'),
        contains('GPT-6.2 Sol'),
      );
      expect(
        LMStudioService.formatCloudModelName('nvidia', 'meta/llama-4-maverick-17b-it'),
        'Llama 4 Maverick 17B (Meta)',
      );
      expect(
        LMStudioService.formatCloudModelName('openai', 'gpt-7-aurora-mini'),
        'GPT 7 Aurora Mini',
      );
    });
  });

  group('adjustBodyForParamError', () {
    test('strips unsupported temperature and avoids infinite second retry', () {
      final body = <String, dynamic>{
        'model': 'gpt-6.2-sol',
        'temperature': 0.3,
        'max_completion_tokens': 1000,
      };
      const errorJson =
          '{"error":{"message":"Unsupported value: \'temperature\' does not support 0.3 with this model. Only the default (1) value is supported.","type":"invalid_request_error","param":"temperature","code":"unsupported_value"}}';

      expect(LMStudioService.adjustBodyForParamError(body, errorJson), isTrue);
      expect(body.containsKey('temperature'), isFalse);
      expect(body['max_completion_tokens'], 1000);

      // Second pass must return false
      expect(LMStudioService.adjustBodyForParamError(body, errorJson), isFalse);
    });

    test('converts max_tokens <-> max_completion_tokens on provider rejection', () {
      final body1 = <String, dynamic>{'model': 'x', 'max_tokens': 500};
      expect(
        LMStudioService.adjustBodyForParamError(
          body1,
          "Unsupported parameter: 'max_tokens' is not supported with this model. Use 'max_completion_tokens' instead.",
        ),
        isTrue,
      );
      expect(body1.containsKey('max_tokens'), isFalse);
      expect(body1['max_completion_tokens'], 500);

      final body2 = <String, dynamic>{'model': 'y', 'max_completion_tokens': 500};
      expect(
        LMStudioService.adjustBodyForParamError(
          body2,
          'Extra inputs are not permitted: max_completion_tokens is unknown parameter',
        ),
        isTrue,
      );
      expect(body2.containsKey('max_completion_tokens'), isFalse);
      expect(body2['max_tokens'], 500);
    });

    test('returns false on unrelated 400 errors', () {
      final body = <String, dynamic>{'model': 'x', 'temperature': 0.3};
      expect(LMStudioService.adjustBodyForParamError(body, 'Invalid image format'), isFalse);
      expect(body['temperature'], 0.3);
    });
  });

  group('cloud model cache & fallbacks', () {
    test('returns curated fallback when API key is empty', () async {
      final models = await LMStudioService.getCloudModels('openai');
      expect(models, isNotEmpty);
      expect(models.first['id'], 'gpt-6.3-astra');
    });

    test('reads fresh cache and clears cache on API key change', () async {
      await LMStudioService.setOpenaiChatKey('sk-test-12345');
      final prefs = await SharedPreferences.getInstance();
      final cachedPayload = [
        {'id': 'gpt-cached-latest', 'provider': 'openai', 'name': 'GPT Cached Latest'},
      ];
      await prefs.setString('cloud_models_cache_openai', jsonEncode(cachedPayload));
      await prefs.setInt('cloud_models_ts_openai', DateTime.now().millisecondsSinceEpoch);

      final fromCache = await LMStudioService.getCloudModels('openai');
      expect(fromCache.map((m) => m['id']).toList(), ['gpt-cached-latest']);

      // Changing API key invalidates cache
      await LMStudioService.setOpenaiChatKey('sk-test-99999');
      expect(prefs.getString('cloud_models_cache_openai'), isNull);
    });
  });
}
