import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'localization_service.dart';

class LMStudioService {
  static String _baseUrl = 'http://10.0.x.x:1234';
  static String _systemPrompt = LocalizationService.t(LocalizationService.currentLanguage == 'tr' ? 'system_prompt_tr' : 'system_prompt_en');
  static bool _useSystemPrompt = true;
  static String? _selectedModel;
  static String? _selectedProvider = 'local';
  static String? _previousResponseId;
  static String _botName = LocalizationService.t('default_bot_name');
  static String? _avatarPath;
  static String _apiToken = '';
  static bool _isSetupCompleted = false;
  static bool _useMcp = false;
  static String _mcpPluginId = 'mcp/tavily-mcp';
  static http.Client? _activeClient;
  static String _openaiTtsKey = '';
  static String _openaiTtsVoice = 'nova';
  static String _openaiChatKey = '';
  static String _geminiTtsVoice = 'Aoede';
  static String _activeTtsProvider = 'openai';
  static String _geminiApiKey = '';
  static bool _use3dAvatar = false;
  static String _modelPath = 'assets/models/model.glb';
  static String _groqApiKey = '';
  static String _nvidiaApiKey = '';
  static bool _useMemory = false;
  static List<String> _automatedMemories = [];
  static int? _maxTokens = 1000;

  static const String _chatsKey = 'saved_chats';
  static const String _foldersKey = 'saved_folders';
  static const List<String> _cloudProviders = ['openai', 'gemini', 'groq', 'nvidia'];
  static const Duration _modelCacheTtl = Duration(hours: 12);
  static final Map<String, List<Map<String, String>>> _memoryModelCache = {};
  static final Map<String, int> _memoryModelCacheTs = {};

  static const Map<String, String> _retiredModelMigrations = {
    'gpt-5.5-pro': 'gpt-6.3-astra',
    'gpt-5.4-pro': 'gpt-6.2-sol',
    'gpt-5.5': 'gpt-6.2-sol',
    'gemini-3.5-flash': 'gemini-4-hydrogen',
    'gemini-2.5-flash': 'gemini-3.8-flash',
    'gemini-3.1-pro-preview': 'gemini-4-carbon',
    'gemini-3.1-flash-lite': 'gemini-3.5-flash-lite',
    'minimaxai/minimax-m2.7': 'openai/gpt-oss-120b',
    'qwen/qwen3.6-27b': 'qwen/qwen3.8-27b',
    'deepseek-ai/deepseek-v4-flash': 'deepseek-ai/deepseek-v4.1-flash',
  };

  /// Clears in-memory and persisted cloud model cache for [provider] or all cloud providers.
  static Future<void> clearCloudModelCache([String? provider]) async {
    final targets = provider != null ? [provider] : _cloudProviders;
    final prefs = await SharedPreferences.getInstance();
    for (final p in targets) {
      _memoryModelCache.remove(p);
      _memoryModelCacheTs.remove(p);
      await prefs.remove('cloud_models_cache_$p');
      await prefs.remove('cloud_models_ts_$p');
    }
  }

  /// Returns curated fallback models for [provider] when offline or without an API key.
  static List<Map<String, String>> getFallbackCloudModels(String provider) {
    switch (provider) {
      case 'openai':
        return [
          {'id': 'gpt-6.3-astra', 'provider': 'openai', 'name': 'GPT-6.3 Astra (${LocalizationService.t('flagship')})'},
          {'id': 'gpt-6.2-sol', 'provider': 'openai', 'name': 'GPT-6.2 Sol (${LocalizationService.t('balanced')})'},
          {'id': 'gpt-6.1-terra', 'provider': 'openai', 'name': 'GPT-6.1 Terra (${LocalizationService.t('fast')})'},
          {'id': 'gpt-6-luna', 'provider': 'openai', 'name': 'GPT-6 Luna (${LocalizationService.t('lightweight')})'},
          {'id': 'gpt-5.4', 'provider': 'openai', 'name': 'GPT-5.4 (${LocalizationService.t('standard')})'},
          {'id': 'gpt-5.4-mini', 'provider': 'openai', 'name': 'GPT-5.4 Mini (${LocalizationService.t('lightweight')})'},
          {'id': 'gpt-5.4-nano', 'provider': 'openai', 'name': 'GPT-5.4 Nano (${LocalizationService.t('fast')})'},
        ];
      case 'gemini':
        return [
          {'id': 'gemini-4-carbon', 'provider': 'gemini', 'name': 'Gemini 4 Carbon (${LocalizationService.t('flagship')})'},
          {'id': 'gemini-4-neon', 'provider': 'gemini', 'name': 'Gemini 4 Neon (${LocalizationService.t('advanced')})'},
          {'id': 'gemini-4-argon', 'provider': 'gemini', 'name': 'Gemini 4 Argon (${LocalizationService.t('balanced')})'},
          {'id': 'gemini-4-hydrogen', 'provider': 'gemini', 'name': 'Gemini 4 Hydrogen (${LocalizationService.t('agent_fast')})'},
          {'id': 'gemini-3.8-flash', 'provider': 'gemini', 'name': 'Gemini 3.8 Flash (${LocalizationService.t('stable')})'},
          {'id': 'gemini-3.5-flash-lite', 'provider': 'gemini', 'name': 'Gemini 3.5 Flash-Lite (${LocalizationService.t('lightweight')})'},
        ];
      case 'groq':
        return [
          {'id': 'openai/gpt-oss-120b', 'provider': 'groq', 'name': 'GPT-OSS 120B (500 T/s)'},
          {'id': 'openai/gpt-oss-20b', 'provider': 'groq', 'name': 'GPT-OSS 20B (1000 T/s)'},
          {'id': 'qwen/qwen3.8-27b', 'provider': 'groq', 'name': 'Qwen 3.8 27B'},
          {'id': 'llama-3.3-70b-versatile', 'provider': 'groq', 'name': 'Llama 3.3 70B (280 T/s)'},
          {'id': 'llama-3.1-8b-instant', 'provider': 'groq', 'name': 'Llama 3.1 8B (560 T/s)'},
        ];
      case 'nvidia':
        return [
          {'id': 'deepseek-ai/deepseek-v4.1-flash', 'provider': 'nvidia', 'name': 'DeepSeek V4.1 Flash'},
          {'id': 'qwen/qwen-4-35b-a3b', 'provider': 'nvidia', 'name': 'Qwen 4 35B'},
          {'id': 'qwen/qwen3.5-122b-a10b', 'provider': 'nvidia', 'name': 'Qwen 3.5 122B'},
          {'id': 'openai/gpt-oss-120b', 'provider': 'nvidia', 'name': 'GPT-OSS 120B (OpenAI)'},
          {'id': 'meta/llama-3.3-70b-instruct', 'provider': 'nvidia', 'name': 'Llama 3.3 70B (Meta)'},
          {'id': 'google/gemma-4-31b-it', 'provider': 'nvidia', 'name': 'Gemma 4 31B (Google)'},
          {'id': 'mistralai/mistral-large-4', 'provider': 'nvidia', 'name': 'Mistral Large 4 (Mistral)'},
          {'id': 'nvidia/llama-3.3-nemotron-super-49b-v1.5', 'provider': 'nvidia', 'name': 'Llama 3.3 Nemotron 49B'},
          {'id': 'z-ai/glm-5.2', 'provider': 'nvidia', 'name': 'GLM 5.2 (Z-AI)'},
        ];
      default:
        return [];
    }
  }

  /// Formats a human-readable model label from its provider ID or API display name.
  static String formatCloudModelName(String provider, String id, {String? apiDisplayName}) {
    for (final item in getFallbackCloudModels(provider)) {
      if (item['id'] == id) {
        return item['name']!;
      }
    }
    if (apiDisplayName != null && apiDisplayName.trim().isNotEmpty) {
      return apiDisplayName.trim();
    }

    String vendor = '';
    String raw = id;
    if (id.contains('/')) {
      final idx = id.indexOf('/');
      vendor = id.substring(0, idx);
      raw = id.substring(idx + 1);
    }

    const tokenMap = <String, String>{
      'gpt': 'GPT',
      'oss': 'OSS',
      'glm': 'GLM',
      'ai': 'AI',
      'deepseek': 'DeepSeek',
      'qwen': 'Qwen',
      'llama': 'Llama',
      'gemma': 'Gemma',
      'mistral': 'Mistral',
      'gemini': 'Gemini',
      'chatgpt': 'ChatGPT',
      'nemotron': 'Nemotron',
      'kimi': 'Kimi',
      'claude': 'Claude',
      'phi': 'Phi',
      'pro': 'Pro',
      'flash': 'Flash',
      'lite': 'Lite',
      'mini': 'Mini',
      'nano': 'Nano',
      'instant': 'Instant',
      'versatile': 'Versatile',
      'instruct': 'Instruct',
      'preview': 'Preview',
    };

    final parts = raw.split(RegExp(r'[-_]')).where((p) => p.isNotEmpty).toList();
    final formatted = <String>[];
    for (final part in parts) {
      final lower = part.toLowerCase();
      if (lower == 'it' || lower == 'chat') continue;
      if (tokenMap.containsKey(lower)) {
        formatted.add(tokenMap[lower]!);
      } else if (RegExp(r'^[va]?\d+([.]\d+)?[bm]?$', caseSensitive: false).hasMatch(part)) {
        formatted.add(part.toUpperCase());
      } else {
        formatted.add(part[0].toUpperCase() + part.substring(1));
      }
    }

    final baseName = formatted.isEmpty ? raw : formatted.join(' ');
    if (provider == 'nvidia' && vendor.isNotEmpty) {
      const vendorLabels = {
        'meta': 'Meta',
        'google': 'Google',
        'mistralai': 'Mistral',
        'openai': 'OpenAI',
        'z-ai': 'Z-AI',
        'moonshotai': 'Moonshot',
        'minimaxai': 'MiniMax',
        'microsoft': 'Microsoft',
        'cohere': 'Cohere',
      };
      final vLabel = vendorLabels[vendor.toLowerCase()];
      if (vLabel != null) {
        return '$baseName ($vLabel)';
      }
    }
    return baseName;
  }

  static (int, int) _extractVersionTuple(String id) {
    final m = RegExp(r'(\d+)(?:\.(\d+))?').firstMatch(id);
    if (m == null) return (0, 0);
    final major = int.tryParse(m.group(1) ?? '') ?? 0;
    final minor = int.tryParse(m.group(2) ?? '') ?? 0;
    return (major, minor);
  }

  static int _geminiTierRank(String id) {
    final lower = id.toLowerCase();
    if (lower.contains('carbon') || lower.contains('ultra') || lower.contains('pro')) return 5;
    if (lower.contains('neon') || lower.contains('thinking')) return 4;
    if (lower.contains('argon')) return 3;
    if (lower.contains('hydrogen') || (lower.contains('flash') && !lower.contains('lite'))) return 2;
    if (lower.contains('lite')) return 1;
    return 0;
  }

  /// Parses and filters raw provider `/models` JSON into clean chat-capable entries.
  static List<Map<String, String>> parseAndFilterCloudModels(String provider, Map<String, dynamic> json) {
    final snapshotDateRe = RegExp(r'-\d{4}-\d{2}-\d{2}$');
    final snapshotShortDateRe = RegExp(r'-\d{2}-\d{2}$');
    final snapshotFourDigitsRe = RegExp(r'-\d{4}$');

    if (provider == 'gemini') {
      final rawList = (json['models'] as List<dynamic>?) ?? [];
      final candidates = <({String id, String name, int major, int minor, int rank})>[];
      final seen = <String>{};
      const excluded = [
        'embedding', 'aqa', 'imagen', 'veo', 'tts', 'audio', 'live',
        'robotics', 'computer-use', 'deep-research', 'vision', 'tuning',
        'learnlm', 'exp-', '-001', '-002', 'gemini-1.0', 'gemini-1.5', 'gemini-2.0',
      ];

      for (final item in rawList) {
        if (item is! Map) continue;
        final methods = (item['supportedGenerationMethods'] as List<dynamic>?)
                ?.map((e) => e.toString())
                .toList() ??
            const <String>[];
        if (!methods.contains('generateContent')) continue;

        final rawName = item['name']?.toString() ?? '';
        final id = rawName.startsWith('models/') ? rawName.substring(7) : rawName;
        final lower = id.toLowerCase();
        if (!lower.startsWith('gemini-')) continue;
        if (excluded.any((kw) => lower.contains(kw))) continue;
        if (snapshotDateRe.hasMatch(lower) || snapshotShortDateRe.hasMatch(lower) || snapshotFourDigitsRe.hasMatch(lower)) {
          continue;
        }
        if (!seen.add(id)) continue;

        final (major, minor) = _extractVersionTuple(lower.substring(7));
        candidates.add((
          id: id,
          name: formatCloudModelName('gemini', id, apiDisplayName: item['displayName']?.toString()),
          major: major,
          minor: minor,
          rank: _geminiTierRank(lower),
        ));
      }

      candidates.sort((a, b) {
        final majCmp = b.major.compareTo(a.major);
        if (majCmp != 0) return majCmp;
        final minCmp = b.minor.compareTo(a.minor);
        if (minCmp != 0) return minCmp;
        final rankCmp = b.rank.compareTo(a.rank);
        if (rankCmp != 0) return rankCmp;
        return a.id.compareTo(b.id);
      });

      return candidates
          .take(20)
          .map((c) => {'id': c.id, 'provider': 'gemini', 'name': c.name})
          .toList();
    }

    final rawList = (json['data'] as List<dynamic>?) ?? [];
    final seen = <String>{};

    if (provider == 'openai') {
      const excluded = [
        'audio', 'realtime', 'transcribe', 'tts', 'whisper', 'embedding',
        'moderation', 'dall-e', 'sora', 'image', 'instruct', 'babbage',
        'davinci', 'diarize', 'computer-use', 'search-preview', 'video', 'codex-mini',
      ];
      final candidates = <({String id, int created})>[];

      for (final item in rawList) {
        if (item is! Map) continue;
        final id = item['id']?.toString() ?? '';
        final lower = id.toLowerCase();
        if (!(lower.startsWith('gpt-') ||
            lower.startsWith('o1') ||
            lower.startsWith('o3') ||
            lower.startsWith('o4') ||
            lower.startsWith('chatgpt-'))) {
          continue;
        }
        if (excluded.any((kw) => lower.contains(kw))) continue;
        if (snapshotDateRe.hasMatch(lower) || snapshotFourDigitsRe.hasMatch(lower)) continue;
        if (!seen.add(id)) continue;

        final created = (item['created'] is int)
            ? item['created'] as int
            : int.tryParse(item['created']?.toString() ?? '') ?? 0;
        candidates.add((id: id, created: created));
      }

      candidates.sort((a, b) {
        final cmp = b.created.compareTo(a.created);
        return cmp != 0 ? cmp : b.id.compareTo(a.id);
      });

      return candidates
          .take(25)
          .map((c) => {'id': c.id, 'provider': 'openai', 'name': formatCloudModelName('openai', c.id)})
          .toList();
    }

    if (provider == 'groq') {
      const excluded = [
        'whisper', 'tts', 'playai', 'guard', 'safeguard', 'prompt-guard',
        'orpheus', 'embedding', 'rerank', 'moderation', 'speech', 'compound-beta-mini',
      ];
      final candidates = <({String id, int created})>[];

      for (final item in rawList) {
        if (item is! Map) continue;
        if (item['active'] == false) continue;
        final id = item['id']?.toString() ?? '';
        final lower = id.toLowerCase();
        if (id.isEmpty || excluded.any((kw) => lower.contains(kw))) continue;
        if (!seen.add(id)) continue;

        final created = (item['created'] is int)
            ? item['created'] as int
            : int.tryParse(item['created']?.toString() ?? '') ?? 0;
        candidates.add((id: id, created: created));
      }

      candidates.sort((a, b) {
        final cmp = b.created.compareTo(a.created);
        return cmp != 0 ? cmp : a.id.compareTo(b.id);
      });

      return candidates
          .take(25)
          .map((c) => {'id': c.id, 'provider': 'groq', 'name': formatCloudModelName('groq', c.id)})
          .toList();
    }

    if (provider == 'nvidia') {
      const excluded = [
        'embed', 'rerank', 'bge-', 'nv-embed', 'e5-', 'retriever', 'guard',
        'shield', 'safety', 'moderation', 'content-safety', 'topic-control',
        'stable-diffusion', 'sdxl', 'flux', 'consistory', 'edify', 'cosmos',
        'vila', 'neva', 'deplot', 'paligemma', 'kosmos', 'fuyu', 'ocr', 'parse',
        'paddleocr', 'parakeet', 'canary', 'whisper', 'riva', 'fastpitch',
        'magpie', 'speech', 'audio', 'tts', 'asr', 'alphafold', 'esm', 'molmim',
        'diffdock', 'bionemo', 'evo2', 'genmol', 'corrdiff', 'fourcastnet',
        'earth', 'usd', 'streampetr', 'bevformer', 'reward', 'steerlm',
        'gliner', 'vision-', 'clip',
      ];
      const allowedFamilies = [
        'deepseek', 'qwen', 'openai/', 'meta/llama', 'google/gemma',
        'mistralai/', 'nvidia/llama', 'nvidia/nemotron', 'z-ai/glm',
        'moonshotai/', 'minimaxai/', 'microsoft/phi', 'cohere/',
      ];

      final fallbackOrder = <String, int>{};
      final fallback = getFallbackCloudModels('nvidia');
      for (var i = 0; i < fallback.length; i++) {
        fallbackOrder[fallback[i]['id']!] = i;
      }

      final curatedHits = <({String id, int order})>[];
      final others = <({String id, int created})>[];

      for (final item in rawList) {
        if (item is! Map) continue;
        final id = item['id']?.toString() ?? '';
        final lower = id.toLowerCase();
        if (id.isEmpty) continue;
        if (excluded.any((kw) => lower.contains(kw))) continue;
        if (!allowedFamilies.any((fam) => lower.startsWith(fam))) continue;
        if (!seen.add(id)) continue;

        final order = fallbackOrder[id];
        if (order != null) {
          curatedHits.add((id: id, order: order));
        } else {
          final created = (item['created'] is int)
              ? item['created'] as int
              : int.tryParse(item['created']?.toString() ?? '') ?? 0;
          others.add((id: id, created: created));
        }
      }

      curatedHits.sort((a, b) => a.order.compareTo(b.order));
      others.sort((a, b) {
        final cmp = b.created.compareTo(a.created);
        return cmp != 0 ? cmp : a.id.compareTo(b.id);
      });

      final combined = <String>[
        ...curatedHits.map((e) => e.id),
        ...others.map((e) => e.id),
      ].take(25);

      return combined
          .map((id) => {'id': id, 'provider': 'nvidia', 'name': formatCloudModelName('nvidia', id)})
          .toList();
    }

    return [];
  }

  /// Fetches available chat models for [provider] using a 12h cache and curated fallbacks.
  static Future<List<Map<String, String>>> getCloudModels(
    String provider, {
    bool forceRefresh = false,
  }) async {
    String url = '';
    final headers = <String, String>{};

    if (provider == 'openai') {
      if (_openaiChatKey.isEmpty) return getFallbackCloudModels(provider);
      url = 'https://api.openai.com/v1/models';
      headers['Authorization'] = 'Bearer $_openaiChatKey';
    } else if (provider == 'gemini') {
      if (_geminiApiKey.isEmpty) return getFallbackCloudModels(provider);
      url = 'https://generativelanguage.googleapis.com/v1beta/models?pageSize=200';
      headers['x-goog-api-key'] = _geminiApiKey;
    } else if (provider == 'groq') {
      if (_groqApiKey.isEmpty) return getFallbackCloudModels(provider);
      url = 'https://api.groq.com/openai/v1/models';
      headers['Authorization'] = 'Bearer $_groqApiKey';
    } else if (provider == 'nvidia') {
      if (_nvidiaApiKey.isEmpty) return getFallbackCloudModels(provider);
      url = 'https://integrate.api.nvidia.com/v1/models';
      headers['Authorization'] = 'Bearer $_nvidiaApiKey';
    } else {
      return [];
    }

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final ttlMs = _modelCacheTtl.inMilliseconds;

    if (!forceRefresh) {
      final memList = _memoryModelCache[provider];
      final memTs = _memoryModelCacheTs[provider];
      if (memList != null && memList.isNotEmpty && memTs != null && (nowMs - memTs) < ttlMs) {
        return List<Map<String, String>>.from(memList);
      }
    }

    final prefs = await SharedPreferences.getInstance();
    List<Map<String, String>>? staleCached;
    final cachedStr = prefs.getString('cloud_models_cache_$provider');
    final cachedTs = prefs.getInt('cloud_models_ts_$provider');

    if (cachedStr != null) {
      try {
        final decoded = jsonDecode(cachedStr) as List<dynamic>;
        final parsedCache = decoded
            .whereType<Map>()
            .map((e) => e.map((k, v) => MapEntry(k.toString(), v.toString())))
            .where((e) => e['id'] != null && e['name'] != null && e['provider'] != null)
            .toList();
        if (parsedCache.isNotEmpty) {
          staleCached = parsedCache;
          if (!forceRefresh && cachedTs != null && (nowMs - cachedTs) < ttlMs) {
            _memoryModelCache[provider] = parsedCache;
            _memoryModelCacheTs[provider] = cachedTs;
            return List<Map<String, String>>.from(parsedCache);
          }
        }
      } catch (_) {}
    }

    try {
      final response = await http.get(Uri.parse(url), headers: headers).timeout(const Duration(seconds: 8));
      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        final parsed = parseAndFilterCloudModels(provider, data);
        if (parsed.isNotEmpty) {
          final ts = DateTime.now().millisecondsSinceEpoch;
          _memoryModelCache[provider] = parsed;
          _memoryModelCacheTs[provider] = ts;
          await prefs.setString('cloud_models_cache_$provider', jsonEncode(parsed));
          await prefs.setInt('cloud_models_ts_$provider', ts);
          return List<Map<String, String>>.from(parsed);
        }
      }
    } catch (_) {}

    if (staleCached != null && staleCached.isNotEmpty) {
      return staleCached;
    }
    return getFallbackCloudModels(provider);
  }

  /// Resolves a sensible default model ID for [provider] from cached/live lists.
  static Future<String> getDefaultModelForProvider(String provider) async {
    final models = await getCloudModels(provider);
    if (models.isEmpty) {
      final fallback = getFallbackCloudModels(provider);
      return fallback.isNotEmpty ? fallback.first['id']! : '';
    }
    const preferredDefaults = {
      'openai': 'gpt-6.2-sol',
      'gemini': 'gemini-4-hydrogen',
      'groq': 'openai/gpt-oss-120b',
      'nvidia': 'deepseek-ai/deepseek-v4.1-flash',
    };
    final preferred = preferredDefaults[provider];
    if (preferred != null && models.any((m) => m['id'] == preferred)) {
      return preferred;
    }
    return models.first['id']!;
  }

  /// Adjusts [body] when a provider rejects sampling or token-limit fields with HTTP 400.
  static bool adjustBodyForParamError(Map<String, dynamic> body, String errorBody) {
    final err = errorBody.toLowerCase();
    bool modified = false;

    if (body.containsKey('temperature') &&
        err.contains('temperature') &&
        (err.contains('unsupported') ||
            err.contains('not support') ||
            err.contains('only the default') ||
            err.contains('invalid'))) {
      body.remove('temperature');
      modified = true;
    }

    if (body.containsKey('max_tokens') &&
        err.contains('max_tokens') &&
        err.contains('max_completion_tokens')) {
      body['max_completion_tokens'] = body.remove('max_tokens');
      modified = true;
    } else if (body.containsKey('max_completion_tokens') &&
        err.contains('max_completion_tokens') &&
        (err.contains('unsupported') ||
            err.contains('unknown') ||
            err.contains('unrecognized') ||
            err.contains('not support') ||
            err.contains('extra_forbidden'))) {
      body['max_tokens'] = body.remove('max_completion_tokens');
      modified = true;
    }

    if (body.containsKey('top_p') &&
        err.contains('top_p') &&
        (err.contains('unsupported') || err.contains('not support'))) {
      body.remove('top_p');
      modified = true;
    }

    return modified;
  }

  static Future<http.Response> _postJsonWithParamRetry(
    Uri uri,
    Map<String, String> headers,
    Map<String, dynamic> body, {
    required bool isCloud,
    required Duration timeout,
  }) async {
    var response = await http
        .post(uri, headers: headers, body: jsonEncode(body))
        .timeout(timeout);
    if (isCloud && response.statusCode == 400 && adjustBodyForParamError(body, response.body)) {
      response = await http
          .post(uri, headers: headers, body: jsonEncode(body))
          .timeout(timeout);
    }
    return response;
  }

  /// Applies provider-compatible sampling and token limit parameters.
  static void _applyCloudParams(
    Map<String, dynamic> body,
    String? provider, {
    required double temperature,
    int? maxTokens,
  }) {
    if (provider != 'openai' && provider != 'gemini') {
      body['temperature'] = temperature;
    }
    if (maxTokens != null && provider != 'local') {
      if (provider == 'openai') {
        body['max_completion_tokens'] = maxTokens;
      } else {
        body['max_tokens'] = maxTokens;
      }
    }
  }

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    String savedUrl = prefs.getString('lmstudio_url') ?? 'http://10.0.x.x:1234';
    if (savedUrl.endsWith('/v1')) {
      savedUrl = savedUrl.substring(0, savedUrl.length - 3);
    }
    _baseUrl = savedUrl;
    
    _apiToken = prefs.getString('lmstudio_api_token') ?? '';
    _systemPrompt = prefs.getString('lmstudio_system_prompt') ?? LocalizationService.t(LocalizationService.currentLanguage == 'tr' ? 'system_prompt_tr' : 'system_prompt_en');
    _useSystemPrompt = prefs.getBool('lmstudio_use_system_prompt') ?? true;
    _selectedModel = prefs.getString('lmstudio_selected_model');
    _selectedProvider = prefs.getString('lmstudio_selected_provider') ?? 'local';
    if (_selectedProvider != 'local' && _selectedModel != null) {
      final migrated = _retiredModelMigrations[_selectedModel];
      if (migrated != null) {
        _selectedModel = migrated;
        await prefs.setString('lmstudio_selected_model', migrated);
      }
    }
    _botName = prefs.getString('lmstudio_bot_name') ?? LocalizationService.t('default_bot_name');
    _avatarPath = prefs.getString('lmstudio_avatar_path');
    _isSetupCompleted = prefs.getBool('is_setup_completed') ?? false;
    _useMcp = prefs.getBool('lmstudio_use_mcp') ?? false;
    _mcpPluginId = prefs.getString('lmstudio_mcp_plugin_id') ?? 'mcp/tavily-mcp';
    _openaiTtsKey = prefs.getString('lmstudio_openai_tts_key') ?? '';
    _openaiTtsVoice = prefs.getString('lmstudio_openai_tts_voice') ?? 'nova';
    _openaiChatKey = prefs.getString('lmstudio_openai_chat_key') ?? '';
    _geminiApiKey = prefs.getString('lmstudio_gemini_api_key') ?? '';
    _geminiTtsVoice = prefs.getString('lmstudio_gemini_tts_voice') ?? 'Aoede';
    _activeTtsProvider = prefs.getString('lmstudio_active_tts_provider') ?? 'openai';
    _use3dAvatar = prefs.getBool('lmstudio_use_3d_avatar') ?? false;
    _modelPath = prefs.getString('lmstudio_3d_model_path') ?? 'assets/models/model.glb';
    _groqApiKey = prefs.getString('lmstudio_groq_api_key') ?? '';
    _nvidiaApiKey = prefs.getString('lmstudio_nvidia_api_key') ?? '';
    _useMemory = prefs.getBool('lmstudio_use_memory') ?? false;
    _automatedMemories = prefs.getStringList('lmstudio_automated_memories') ?? [];
    if (prefs.containsKey('lmstudio_max_tokens')) {
      final val = prefs.getInt('lmstudio_max_tokens');
      _maxTokens = val == -1 ? null : val;
    } else {
      _maxTokens = 1000;
    }
    await migrateFolders();
  }

  static String get baseUrl => _baseUrl;
  static String get systemPrompt => _systemPrompt;
  static bool get useSystemPrompt => _useSystemPrompt;
  static String? get selectedModel => _selectedModel;
  static String? get selectedProvider => _selectedProvider;
  static String get botName => _botName;
  static String? get avatarPath => _avatarPath;
  static String get apiToken => _apiToken;
  static bool get isSetupCompleted => _isSetupCompleted;
  static bool get useMcp => _useMcp;
  static String get mcpPluginId => _mcpPluginId;
  static bool get isGenerating => _activeClient != null;
  static String get openaiTtsKey => _openaiTtsKey;
  static String get openaiTtsVoice => _openaiTtsVoice;
  static String get openaiChatKey => _openaiChatKey;
  static String get geminiApiKey => _geminiApiKey;
  static String get geminiTtsVoice => _geminiTtsVoice;
  static String get activeTtsProvider => _activeTtsProvider;
  static bool get use3dAvatar => _use3dAvatar;
  static String get modelPath => _modelPath;
  static String get groqApiKey => _groqApiKey;
  static String get nvidiaApiKey => _nvidiaApiKey;
  static bool get useMemory => _useMemory;
  static List<String> get automatedMemories => _automatedMemories;
  static int? get maxTokens => _maxTokens;

  static String getEffectiveSystemPrompt({String? folderSystemPrompt, List<String>? folderMemories, String? folderName}) {
    List<String> sections = [];

    // 1. Folder Persona or Global Persona
    if (folderSystemPrompt != null && folderSystemPrompt.trim().isNotEmpty) {
      sections.add(folderSystemPrompt.trim());
    } else if (_useSystemPrompt && _systemPrompt.trim().isNotEmpty) {
      sections.add(_systemPrompt.trim());
    }

    // 2. Folder Project Memories
    if (folderMemories != null && folderMemories.isNotEmpty) {
      String folderMem = "[KLASÖR PROJE HAFIZASI / PERSISTENT FOLDER CONTEXT]\nKlasör: ${folderName ?? ''}\n";
      for (var memory in folderMemories) {
        folderMem += "- $memory\n";
      }
      folderMem += "Bu klasördeki projeye ait yukarıdaki kuralları ve bağlamı yanıtlarında dikkate al.";
      sections.add(folderMem);
    }

    // 3. User Personal Fact Memories (Global)
    if (_useMemory && _automatedMemories.isNotEmpty) {
      String userMem = "[USER PERSONAL FACT MEMORIES (LOCALLY STORED)]\n";
      for (var memory in _automatedMemories) {
        userMem += "- $memory\n";
      }
      userMem += "Use these facts to personalize your responses. Do not explicitly tell the user that you know these facts unless they ask.";
      sections.add(userMem);
    }

    return sections.join('\n\n');
  }


  static void resetContext() {
    _previousResponseId = null;
  }

  static Future<void> setBaseUrl(String url) async {
    if (url.endsWith('/v1')) {
      url = url.substring(0, url.length - 3);
    }
    _baseUrl = url;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('lmstudio_url', url);
  }

  static Future<void> setSelectedModel(String modelId, {String provider = 'local'}) async {
    _selectedModel = modelId;
    _selectedProvider = provider;
    _previousResponseId = null; // Always reset context when model/provider changes
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('lmstudio_selected_model', modelId);
    await prefs.setString('lmstudio_selected_provider', provider);
  }


  static Future<void> setSystemPrompt(String prompt) async {
    _systemPrompt = prompt;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('lmstudio_system_prompt', prompt);
  }

  static Future<void> setUseSystemPrompt(bool use) async {
    _useSystemPrompt = use;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('lmstudio_use_system_prompt', use);
  }
  
  static Future<void> setBotName(String name) async {
    _botName = name.isEmpty ? LocalizationService.t('default_bot_name') : name;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('lmstudio_bot_name', _botName);
  }

  static Future<void> setAvatarPath(String? path) async {
    _avatarPath = path;
    final prefs = await SharedPreferences.getInstance();
    if (path != null) {
      await prefs.setString('lmstudio_avatar_path', path);
    } else {
      await prefs.remove('lmstudio_avatar_path');
    }
  }

  static Future<void> setApiToken(String token) async {
    _apiToken = token.trim();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('lmstudio_api_token', _apiToken);
  }
  
  static Future<void> setUseMcp(bool use) async {
    _useMcp = use;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('lmstudio_use_mcp', use);
  }
  
  static Future<void> setMcpPluginId(String id) async {
    _mcpPluginId = id.trim();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('lmstudio_mcp_plugin_id', _mcpPluginId);
  }

  static Future<void> setOpenaiTtsKey(String key) async {
    _openaiTtsKey = key.trim();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('lmstudio_openai_tts_key', _openaiTtsKey);
  }

  static Future<void> setOpenaiTtsVoice(String voice) async {
    _openaiTtsVoice = voice;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('lmstudio_openai_tts_voice', _openaiTtsVoice);
  }

  static Future<void> setActiveTtsProvider(String provider) async {
    _activeTtsProvider = provider;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('lmstudio_active_tts_provider', _activeTtsProvider);
  }

  static Future<void> setOpenaiChatKey(String key) async {
    final trimmed = key.trim();
    final changed = _openaiChatKey != trimmed;
    _openaiChatKey = trimmed;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('lmstudio_openai_chat_key', _openaiChatKey);
    if (changed) await clearCloudModelCache('openai');
  }

    static Future<void> setGeminiTtsVoice(String voice) async {
    _geminiTtsVoice = voice;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('lmstudio_gemini_tts_voice', _geminiTtsVoice);
  }


  static Future<void> setGeminiApiKey(String key) async {
    final trimmed = key.trim();
    final changed = _geminiApiKey != trimmed;
    _geminiApiKey = trimmed;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('lmstudio_gemini_api_key', _geminiApiKey);
    if (changed) await clearCloudModelCache('gemini');
  }

  static Future<void> setGroqApiKey(String key) async {
    final trimmed = key.trim();
    final changed = _groqApiKey != trimmed;
    _groqApiKey = trimmed;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('lmstudio_groq_api_key', _groqApiKey);
    if (changed) await clearCloudModelCache('groq');
  }

  static Future<void> setNvidiaApiKey(String key) async {
    final trimmed = key.trim();
    final changed = _nvidiaApiKey != trimmed;
    _nvidiaApiKey = trimmed;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('lmstudio_nvidia_api_key', _nvidiaApiKey);
    if (changed) await clearCloudModelCache('nvidia');
  }

  static Future<void> setUseMemory(bool use) async {
    _useMemory = use;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('lmstudio_use_memory', use);
  }

  static Future<void> setMaxTokens(int? value) async {
    _maxTokens = value;
    final prefs = await SharedPreferences.getInstance();
    if (value == null) {
      await prefs.setInt('lmstudio_max_tokens', -1);
    } else {
      await prefs.setInt('lmstudio_max_tokens', value);
    }
  }

  static Future<void> addAutomatedMemories(List<String> memories) async {
    for (var memory in memories) {
      if (!_automatedMemories.contains(memory)) {
        _automatedMemories.add(memory);
      }
    }
    if (_automatedMemories.length > 30) {
      _automatedMemories = _automatedMemories.sublist(_automatedMemories.length - 30);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('lmstudio_automated_memories', _automatedMemories);
  }

  static Future<void> removeAutomatedMemory(int index) async {
    if (index >= 0 && index < _automatedMemories.length) {
      _automatedMemories.removeAt(index);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('lmstudio_automated_memories', _automatedMemories);
    }
  }

  static bool shouldExtractMemory(String text) {
    final trimmed = text.trim();
    if (trimmed.length < 8) return false;
    final lower = trimmed.toLowerCase();
    final singleWords = {
      'merhaba', 'selam', 'hey', 'hi', 'hello', 'evet', 'hayır', 'tamam',
      'ok', 'anladım', 'devam et', 'teşekkürler', 'sağol', 'devam', 'yeniden yaz',
      'peki', 'aynen', 'olur', 'hadi', 'yaz', 'çöz', 'anlat', 'nasılsın'
    };
    if (singleWords.contains(lower)) return false;
    return true;
  }

  static Future<void> clearAutomatedMemories() async {
    _automatedMemories.clear();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('lmstudio_automated_memories');
  }

  static Future<void> triggerBackgroundMemoryExtraction(String userContent, String assistantContent) async {
    try {
      String targetUrl = '';
      String authHeader = '';

      if (_selectedProvider == 'openai') {
        targetUrl = 'https://api.openai.com/v1/chat/completions';
        authHeader = 'Bearer $_openaiChatKey';
      } else if (_selectedProvider == 'gemini') {
        targetUrl = 'https://generativelanguage.googleapis.com/v1beta/openai/chat/completions';
        authHeader = 'Bearer $_geminiApiKey';
      } else if (_selectedProvider == 'groq') {
        targetUrl = 'https://api.groq.com/openai/v1/chat/completions';
        authHeader = 'Bearer $_groqApiKey';
      } else if (_selectedProvider == 'nvidia') {
        targetUrl = 'https://integrate.api.nvidia.com/v1/chat/completions';
        authHeader = 'Bearer $_nvidiaApiKey';
      } else if (_selectedProvider == 'local') {
        targetUrl = '$_baseUrl/v1/chat/completions';
        authHeader = _apiToken.isNotEmpty ? 'Bearer $_apiToken' : '';
      }

      if (targetUrl.isEmpty) return;

      final extractionBody = <String, dynamic>{
        'model': _selectedModel,
        'messages': [
          {
            'role': 'system',
            'content': 'You are an advanced cognitive profiling and memory extraction agent. Your objective is to deep-analyze the conversation snippet and extract persistent personal facts, behavioral patterns, technical preferences, goals, or identity details explicitly stated by the user.\n\n'
                       'CRITICAL RULES:\n'
                       '- The user might paste code, templates, or articles. DO NOT extract facts from fictional scenarios or pasted third-party articles.\n'
                       '- ONLY extract facts that the user explicitly states about their OWN life, preferences, tech stacks, or identity.\n'
                       '- If a new fact CONFLICTS with or UPDATES an already known fact (e.g. user moved cities, switched frameworks/languages, changed jobs), output a REPLACE command.\n'
                       '- Output format (strict):\n'
                       '  - NEW: <concise Turkish bullet point>\n'
                       '  - REPLACE: <old memory to replace> -> <new concise Turkish bullet point>\n'
                       '  - If there is nothing new or useful to profile, output EXACTLY: NONE\n'
                       '- DO NOT output conversational text, formatting, or explanations.\n'
                       '${_automatedMemories.isNotEmpty ? '\nALREADY KNOWN FACTS:\n${_automatedMemories.map((m) => '- $m').join('\n')}' : ''}'
          },
          {
            'role': 'user',
            'content': 'User: $userContent\nAssistant: $assistantContent'
          }
        ],
        'stream': false,
      };
      _applyCloudParams(
        extractionBody,
        _selectedProvider,
        temperature: 0.1,
        maxTokens: _selectedProvider == 'openai' ? 500 : 200,
      );
      if (_selectedProvider == 'local') {
        extractionBody['max_tokens'] = 200;
      }

      final response = await _postJsonWithParamRetry(
        Uri.parse(targetUrl),
        {
          'Content-Type': 'application/json',
          if (authHeader.isNotEmpty) 'Authorization': authHeader,
        },
        extractionBody,
        isCloud: _selectedProvider != 'local',
        timeout: const Duration(seconds: 10),
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        final choices = data['choices'] as List<dynamic>?;
        if (choices != null && choices.isNotEmpty) {
          final content = choices[0]['message']['content'] as String?;
          if (content != null && content.trim().isNotEmpty && !content.toUpperCase().contains('NONE')) {
            final lines = content.split('\n');
            List<String> newMemories = [];
            bool changed = false;

            for (var line in lines) {
              final trimmed = line.trim();
              if (trimmed.toUpperCase().contains('REPLACE:')) {
                final replaceContent = trimmed.replaceFirst(RegExp(r'^[-\s*]*REPLACE:\s*', caseSensitive: false), '');
                final parts = replaceContent.split('->');
                if (parts.length == 2) {
                  final oldPart = parts[0].trim().toLowerCase();
                  final newPart = parts[1].trim();
                  _automatedMemories.removeWhere((m) => m.toLowerCase().contains(oldPart) || oldPart.contains(m.toLowerCase()));
                  if (newPart.isNotEmpty) {
                    newMemories.add(newPart);
                  }
                  changed = true;
                }
              } else if (trimmed.startsWith('-') || trimmed.startsWith('*') || trimmed.toUpperCase().startsWith('NEW:')) {
                final cleaned = trimmed.replaceFirst(RegExp(r'^[-\s*]*(NEW:\s*)?', caseSensitive: false), '').trim();
                if (cleaned.isNotEmpty && !cleaned.toUpperCase().contains('NONE')) {
                  newMemories.add(cleaned);
                }
              }
            }

            if (changed || newMemories.isNotEmpty) {
              await addAutomatedMemories(newMemories);
            }
          }
        }
      }
    } catch (_) {
      // Ignore background errors
    }
  }


  static Future<void> setUse3dAvatar(bool use) async {
    _use3dAvatar = use;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('lmstudio_use_3d_avatar', use);
  }

  static Future<void> setModelPath(String path) async {
    _modelPath = path.trim();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('lmstudio_3d_model_path', _modelPath);
  }

  static Future<void> completeSetup() async {
    _isSetupCompleted = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('is_setup_completed', true);
  }

  static Future<bool> isServerReachable() async {
    try {
      final Map<String, String> headers = {};
      if (_apiToken.isNotEmpty) {
        headers['Authorization'] = 'Bearer $_apiToken';
      }
      final response = await http.get(
        Uri.parse('$_baseUrl/api/v1/models'),
        headers: headers,
      ).timeout(const Duration(seconds: 5));
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  static Future<List<String>> getLoadedModels() async {
    try {
      final Map<String, String> headers = {};
      if (_apiToken.isNotEmpty) {
        headers['Authorization'] = 'Bearer $_apiToken';
      }
      final response = await http.get(
        Uri.parse('$_baseUrl/api/v1/models'),
        headers: headers,
      ).timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        final List<dynamic> dataList = data['data'] ?? data['models'] ?? [];
        
        List<String> models = [];
        for (var model in dataList) {
          if (model is Map) {
            String? id = model['id']?.toString() ?? model['key']?.toString();
            if (id == null && model['loaded_instances'] is List && (model['loaded_instances'] as List).isNotEmpty) {
              id = model['loaded_instances'][0]['id']?.toString();
            }
            if (id != null) {
              models.add(id);
            }
          }
        }
        
        if (models.isNotEmpty && _selectedModel == null) {
          await setSelectedModel(models.first, provider: 'local');
        }
        
        return models;
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  static void cancelGeneration() {
    if (_activeClient != null) {
      _activeClient!.close();
      _activeClient = null;
    }
  }

  static Stream<String> sendMessageStream(
    List<Map<String, dynamic>> messages, {
    String? folderSystemPrompt,
    List<String>? folderMemories,
    String? folderName,
  }) async* {
    if (selectedModel == null) {
      yield LocalizationService.t('please_select_model');
      return;
    }

    try {
      String targetUrl = '';
      String authHeader = '';
      Map<String, dynamic> body = {};

      final unifiedSystemPrompt = getEffectiveSystemPrompt(
        folderSystemPrompt: folderSystemPrompt,
        folderMemories: folderMemories,
        folderName: folderName,
      );

      if (_selectedProvider == 'local') {
        targetUrl = '$_baseUrl/api/v1/chat';
        authHeader = _apiToken.isNotEmpty ? 'Bearer $_apiToken' : '';
        
        dynamic inputData;
        final lastMsg = messages.last;
        List<String> lastMsgImagePathsList = [];
        if (lastMsg["imagePaths"] != null && lastMsg["imagePaths"] is List) {
          lastMsgImagePathsList = List<String>.from(lastMsg["imagePaths"]);
        } else if (lastMsg["imagePath"] != null) {
          lastMsgImagePathsList = [lastMsg["imagePath"] as String];
        }

        if (lastMsgImagePathsList.isNotEmpty) {
          List<Map<String, dynamic>> contentList = [
            {
              "type": "text",
              "content": (lastMsg["content"] as String? ?? "").isEmpty ? "Describe these images" : lastMsg["content"]
            }
          ];
          for (var path in lastMsgImagePathsList) {
            final bytes = await File(path).readAsBytes();
            final base64String = base64Encode(bytes);
            String mimeType = 'image/jpeg';
            if (path.toLowerCase().endsWith('.png')) {
              mimeType = 'image/png';
            } else if (path.toLowerCase().endsWith('.webp')) {
              mimeType = 'image/webp';
            }
            contentList.add({
              "type": "image",
              "data_url": "data:$mimeType;base64,$base64String"
            });
          }
          inputData = contentList;
        } else {
          inputData = lastMsg["content"];
        }

        body = {
          'model': _selectedModel,
          'input': inputData,
          'temperature': 0.3,
          'stream': true,
        };

        if (_useMcp && _mcpPluginId.isNotEmpty) {
          body['integrations'] = [
            {"type": "plugin", "id": _mcpPluginId}
          ];
        }

        if (unifiedSystemPrompt.isNotEmpty) {
          body['system_prompt'] = unifiedSystemPrompt;
        }
        if (_previousResponseId != null) {
          body['previous_response_id'] = _previousResponseId;
        }

      } else {
        List<Map<String, dynamic>> formattedMessages = [];
        if (unifiedSystemPrompt.isNotEmpty) {
          formattedMessages.add({"role": "system", "content": unifiedSystemPrompt});
        }

        for (var msg in messages) {
          String rawRole = msg["role"] ?? msg["sender"] ?? "user";
          if (rawRole == "system") continue; // Skip existing system messages to avoid duplicates
          String senderRole = rawRole == "user" ? "user" : "assistant";
          
          List<String> imagePathsList = [];
          if (msg["imagePaths"] != null && msg["imagePaths"] is List) {
            imagePathsList = List<String>.from(msg["imagePaths"]);
          } else if (msg["imagePath"] != null) {
            imagePathsList = [msg["imagePath"] as String];
          }

          if (imagePathsList.isNotEmpty) {
            List<Map<String, dynamic>> contentList = [
              {
                "type": "text",
                "text": (msg["content"] as String? ?? "").isEmpty ? "Describe these images" : msg["content"]
              }
            ];

            for (var path in imagePathsList) {
              final bytes = await File(path).readAsBytes();
              final base64String = base64Encode(bytes);
              String mimeType = 'image/jpeg';
              if (path.toLowerCase().endsWith('.png')) {
                mimeType = 'image/png';
              } else if (path.toLowerCase().endsWith('.webp')) {
                mimeType = 'image/webp';
              }
              contentList.add({
                "type": "image_url",
                "image_url": {"url": "data:$mimeType;base64,$base64String"}
              });
            }

            formattedMessages.add({
              "role": senderRole,
              "content": contentList
            });
          } else {
            formattedMessages.add({
              "role": senderRole,
              "content": msg["content"] ?? msg["text"] ?? ""
            });
          }
        }


        body = {
          'model': _selectedModel,
          'messages': formattedMessages,
          'stream': true,
        };
        _applyCloudParams(
          body,
          _selectedProvider,
          temperature: 0.3,
          maxTokens: _maxTokens,
        );

        if (_selectedProvider == 'openai') {
          targetUrl = 'https://api.openai.com/v1/chat/completions';
          authHeader = 'Bearer $_openaiChatKey';
        } else if (_selectedProvider == 'gemini') {
          targetUrl = 'https://generativelanguage.googleapis.com/v1beta/openai/chat/completions';
          authHeader = 'Bearer $_geminiApiKey';
        } else if (_selectedProvider == 'groq') {
          targetUrl = 'https://api.groq.com/openai/v1/chat/completions';
          authHeader = 'Bearer $_groqApiKey';
        } else if (_selectedProvider == 'nvidia') {
          targetUrl = 'https://integrate.api.nvidia.com/v1/chat/completions';
          authHeader = 'Bearer $_nvidiaApiKey';
        }
      }

      _activeClient = http.Client();
      http.Request buildChatRequest() {
        final req = http.Request('POST', Uri.parse(targetUrl));
        req.headers['Content-Type'] = 'application/json';
        if (authHeader.isNotEmpty) {
          req.headers['Authorization'] = authHeader;
        }
        req.body = jsonEncode(body);
        return req;
      }

      var response = await _activeClient!.send(buildChatRequest());
      String? cachedErrorBody;

      if (_selectedProvider != 'local' && response.statusCode == 400) {
        final errText = await response.stream.bytesToString();
        if (adjustBodyForParamError(body, errText)) {
          response = await _activeClient!.send(buildChatRequest());
        } else {
          cachedErrorBody = errText;
        }
      }

      if (response.statusCode == 200) {
        final stream = response.stream.transform(utf8.decoder).transform(const LineSplitter());
        bool inThinkBlock = false;
        String thinkBuffer = '';
        String? currentEvent;

        await for (final line in stream) {
          final trimmed = line.trim();
          if (trimmed.isEmpty) continue;

          if (trimmed.startsWith('event: ')) {
            currentEvent = trimmed.substring(7).trim();
            continue;
          }

          String dataStr = '';
          if (trimmed.startsWith('data: ')) {
            dataStr = trimmed.substring(6).trim();
          } else if (trimmed.startsWith('{') && trimmed.endsWith('}')) {
            dataStr = trimmed;
          }

          if (dataStr.isEmpty) continue;
          if (dataStr == '[DONE]') break;
          
          try {
            final data = jsonDecode(dataStr);
            
            if (data['error'] != null) {
              _previousResponseId = null;
              final errorMsg = data['error']?['message'] ?? LocalizationService.t('unknown_error');
              yield "\n\n⚠️ **${LocalizationService.t('system_error')}:** $errorMsg\n";
              continue;
            }
              
              if (_selectedProvider == 'local') {
                final String? eventType = currentEvent ?? data['type'];
                currentEvent = null;
                if (eventType == 'message.delta') {
                  if (data['content'] != null) {
                    final String chunk = data['content'];
                    thinkBuffer += chunk;
                    if (!inThinkBlock && thinkBuffer.contains('<think>')) {
                      inThinkBlock = true;
                      final parts = thinkBuffer.split('<think>');
                      if (parts[0].isNotEmpty) yield parts[0];
                      thinkBuffer = parts.length > 1 ? parts.sublist(1).join('<think>') : '';
                    }
                    if (inThinkBlock && thinkBuffer.contains('</think>')) {
                      inThinkBlock = false;
                      final parts = thinkBuffer.split('</think>');
                      thinkBuffer = parts.length > 1 ? parts.sublist(1).join('</think>') : '';
                    }
                    if (!inThinkBlock) {
                      if (!thinkBuffer.contains('<') || thinkBuffer.contains(RegExp(r'<[^t]'))) {
                        if (thinkBuffer.isNotEmpty) {
                          yield thinkBuffer;
                          thinkBuffer = '';
                        }
                      } else if (thinkBuffer.length > 15) {
                        yield thinkBuffer;
                        thinkBuffer = '';
                      }
                    }
                  }
                } else if (eventType != null && eventType.startsWith('tool_call')) {
                  if (eventType == 'tool_call.start') {
                    yield "[STATE:SEARCHING]";
                  }
                  final toolCall = data['tool_call'] ?? data['data'];
                  String? toolName;
                  if (toolCall is Map) {
                    toolName = toolCall['name']?.toString() ?? toolCall['function']?['name']?.toString();
                  }
                  toolName ??= data['name']?.toString() ?? data['function_name']?.toString();
                  if (toolName != null && toolName.isNotEmpty) {
                    yield "[STATE:SEARCHING]";
                  }
                } else if (eventType == 'error') {
                  _previousResponseId = null;
                  final errorMsg = data['error']?['message'] ?? LocalizationService.t('unknown_error');
                  yield "\n\n⚠️ **${LocalizationService.t('system_error')}:** $errorMsg\n";
                } else if (eventType == 'chat.end') {
                  if (data['result'] != null && data['result']['response_id'] != null) {
                    _previousResponseId = data['result']['response_id'];
                  }
                }
              } else {
                final choices = data['choices'] as List<dynamic>?;
                if (choices != null && choices.isNotEmpty) {
                  final delta = choices[0]['delta'];
                  if (delta != null && delta['content'] != null) {
                    final String chunk = delta['content'];
                    thinkBuffer += chunk;
                    if (!inThinkBlock && thinkBuffer.contains('<think>')) {
                      inThinkBlock = true;
                      final parts = thinkBuffer.split('<think>');
                      if (parts[0].isNotEmpty) yield parts[0];
                      thinkBuffer = parts.length > 1 ? parts.sublist(1).join('<think>') : '';
                    }
                    if (inThinkBlock && thinkBuffer.contains('</think>')) {
                      inThinkBlock = false;
                      final parts = thinkBuffer.split('</think>');
                      thinkBuffer = parts.length > 1 ? parts.sublist(1).join('</think>') : '';
                    }
                    if (!inThinkBlock) {
                      if (!thinkBuffer.contains('<') || thinkBuffer.contains(RegExp(r'<[^t]'))) {
                        if (thinkBuffer.isNotEmpty) {
                          yield thinkBuffer;
                          thinkBuffer = '';
                        }
                      } else if (thinkBuffer.length > 15) {
                        yield thinkBuffer;
                        thinkBuffer = '';
                      }
                    }
                  }
                }
              }
            } catch (e) {
            }
        }
        if (thinkBuffer.isNotEmpty) {
          yield thinkBuffer;
          thinkBuffer = '';
        }
      } else {
        _previousResponseId = null;
        final errorBody = cachedErrorBody ?? await response.stream.bytesToString();
        yield "${LocalizationService.t('error_occurred')} (${LocalizationService.t('code')}: ${response.statusCode})\n${LocalizationService.t('detail')}: $errorBody";
      }
    } catch (e) {
      _previousResponseId = null;
      if (e is http.ClientException && e.message.contains('Connection closed')) {
        yield LocalizationService.t('cancelled'); 
      } else {
        yield "${LocalizationService.t('error_occurred')} ($e)";
      }
    } finally {
      _activeClient?.close();
      _activeClient = null;
    }
  }

  static Future<String> sendMessage(List<Map<String, dynamic>> messages) async {
    final stream = sendMessageStream(messages);
    final buffer = StringBuffer();
    await for (final chunk in stream) {
      buffer.write(chunk);
    }
    return buffer.toString();
  }

  static Future<List<Map<String, dynamic>>> getSavedChats() async {
    final prefs = await SharedPreferences.getInstance();
    final String? chatsJson = prefs.getString(_chatsKey);
    if (chatsJson != null) {
      try {
        final List<dynamic> decoded = jsonDecode(chatsJson);
        return decoded.map((e) => Map<String, dynamic>.from(e)).toList();
      } catch (e) {
        return [];
      }
    }
    return [];
  }

  static Future<void> saveChat(String id, String title, List<Map<String, dynamic>> messages) async {
    final prefs = await SharedPreferences.getInstance();
    List<Map<String, dynamic>> chats = await getSavedChats();
    
    int existingIndex = chats.indexWhere((c) => c["id"] == id);
    if (existingIndex >= 0) {
      final existingChat = chats.removeAt(existingIndex);
      existingChat["title"] = title;
      existingChat["messages"] = messages;
      chats.insert(0, existingChat);
    } else {
      chats.insert(0, {
        "id": id,
        "title": title,
        "messages": messages
      });
    }
    await prefs.setString(_chatsKey, jsonEncode(chats));
  }
  
  static Future<void> deleteChat(String id) async {
    final prefs = await SharedPreferences.getInstance();
    List<Map<String, dynamic>> chats = await getSavedChats();
    chats.removeWhere((c) => c["id"] == id);
    await prefs.setString(_chatsKey, jsonEncode(chats));
  }

  static Future<void> renameChat(String id, String newTitle) async {
    final prefs = await SharedPreferences.getInstance();
    List<Map<String, dynamic>> chats = await getSavedChats();
    int existingIndex = chats.indexWhere((c) => c["id"] == id);
    if (existingIndex >= 0) {
      chats[existingIndex]["title"] = newTitle;
      await prefs.setString(_chatsKey, jsonEncode(chats));
    }
  }

  static Future<void> togglePinChat(String id) async {
    final prefs = await SharedPreferences.getInstance();
    List<Map<String, dynamic>> chats = await getSavedChats();
    int existingIndex = chats.indexWhere((c) => c["id"] == id);
    if (existingIndex >= 0) {
      bool currentPin = chats[existingIndex]["isPinned"] ?? false;
      chats[existingIndex]["isPinned"] = !currentPin;
      await prefs.setString(_chatsKey, jsonEncode(chats));
    }
  }

  static Future<void> setChatFolder(String id, String? folderName) async {
    final prefs = await SharedPreferences.getInstance();
    List<Map<String, dynamic>> chats = await getSavedChats();
    int existingIndex = chats.indexWhere((c) => c["id"] == id);
    if (existingIndex >= 0) {
      if (folderName == null || folderName.isEmpty) {
        chats[existingIndex].remove("folderName");
      } else {
        chats[existingIndex]["folderName"] = folderName;
      }
      await prefs.setString(_chatsKey, jsonEncode(chats));
    }
  }

  // --- FOLDERS ---
  
  static Future<List<Map<String, dynamic>>> getFolders() async {
    final prefs = await SharedPreferences.getInstance();
    final String? foldersJson = prefs.getString(_foldersKey);
    if (foldersJson != null) {
      try {
        final List<dynamic> decoded = jsonDecode(foldersJson);
        return decoded.map((e) => Map<String, dynamic>.from(e)).toList();
      } catch (e) {
        return [];
      }
    }
    return [];
  }

  static Future<void> _saveFolders(List<Map<String, dynamic>> folders) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_foldersKey, jsonEncode(folders));
  }

  static Future<void> addFolder(String folderName) async {
    if (folderName.trim().isEmpty) return;
    List<Map<String, dynamic>> folders = await getFolders();
    if (folders.any((f) => f['name'] == folderName.trim())) return; // Already exists
    
    folders.add({
      'name': folderName.trim(),
      'createdAt': DateTime.now().toIso8601String(),
      'resources': [],
    });
    
    folders.sort((a, b) => (a['name'] as String).compareTo(b['name'] as String));
    await _saveFolders(folders);
  }

  static Future<void> setFolderSystemPrompt(String folderName, String prompt) async {
    List<Map<String, dynamic>> folders = await getFolders();
    int index = folders.indexWhere((f) => f['name'] == folderName);
    if (index >= 0) {
      folders[index]['systemPrompt'] = prompt.trim();
      await _saveFolders(folders);
    }
  }

  static Future<void> renameFolder(String oldName, String newName) async {
    if (newName.trim().isEmpty) return;
    List<Map<String, dynamic>> folders = await getFolders();
    int index = folders.indexWhere((f) => f['name'] == oldName);
    if (index >= 0) {
      folders[index]['name'] = newName.trim();
      folders.sort((a, b) => (a['name'] as String).compareTo(b['name'] as String));
      await _saveFolders(folders);

      // Update all chats that had this folderName
      List<Map<String, dynamic>> chats = await getSavedChats();
      bool chatsChanged = false;
      for (var chat in chats) {
        if (chat['folderName'] == oldName) {
          chat['folderName'] = newName.trim();
          chatsChanged = true;
        }
      }
      if (chatsChanged) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_chatsKey, jsonEncode(chats));
      }
    }
  }

  static Future<void> deleteFolder(String folderName) async {
    List<Map<String, dynamic>> folders = await getFolders();
    folders.removeWhere((f) => f['name'] == folderName);
    await _saveFolders(folders);

    // Remove folderName from chats (put them back to root)
    List<Map<String, dynamic>> chats = await getSavedChats();
    bool chatsChanged = false;
    for (var chat in chats) {
      if (chat['folderName'] == folderName) {
        chat.remove('folderName');
        chatsChanged = true;
      }
    }
    if (chatsChanged) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_chatsKey, jsonEncode(chats));
    }
  }

  static Future<void> addFolderResource(String folderName, String filePath, String type) async {
    List<Map<String, dynamic>> folders = await getFolders();
    int index = folders.indexWhere((f) => f['name'] == folderName);
    if (index >= 0) {
      List<dynamic> resources = folders[index]['resources'] ?? [];
      // Don't add duplicate paths
      if (!resources.any((r) => r['path'] == filePath)) {
        resources.add({
          'path': filePath,
          'name': filePath.split(Platform.pathSeparator).last,
          'type': type, // 'image', 'document', etc.
          'addedAt': DateTime.now().toIso8601String(),
        });
        folders[index]['resources'] = resources;
        await _saveFolders(folders);
      }
    }
  }

  static Future<void> removeFolderResource(String folderName, String filePath) async {
    List<Map<String, dynamic>> folders = await getFolders();
    int index = folders.indexWhere((f) => f['name'] == folderName);
    if (index >= 0) {
      List<dynamic> resources = folders[index]['resources'] ?? [];
      resources.removeWhere((r) => r['path'] == filePath);
      folders[index]['resources'] = resources;
      await _saveFolders(folders);
    }
  }

  // --- FOLDER MEMORIES ---

  static Future<List<String>> getFolderMemories(String folderName) async {
    final folders = await getFolders();
    final folder = folders.firstWhere((f) => f['name'] == folderName, orElse: () => {});
    if (folder.isNotEmpty && folder['memories'] != null) {
      return List<String>.from(folder['memories']);
    }
    return [];
  }

  static Future<void> addFolderMemories(String folderName, List<String> newMemories) async {
    List<Map<String, dynamic>> folders = await getFolders();
    int index = folders.indexWhere((f) => f['name'] == folderName);
    if (index >= 0) {
      List<String> memories = List<String>.from(folders[index]['memories'] ?? []);
      for (var memory in newMemories) {
        if (!memories.contains(memory)) {
          memories.add(memory);
        }
      }
      if (memories.length > 25) {
        memories = memories.sublist(memories.length - 25);
      }
      folders[index]['memories'] = memories;
      await _saveFolders(folders);
    }
  }

  static Future<void> removeFolderMemory(String folderName, int memoryIndex) async {
    List<Map<String, dynamic>> folders = await getFolders();
    int index = folders.indexWhere((f) => f['name'] == folderName);
    if (index >= 0) {
      List<String> memories = List<String>.from(folders[index]['memories'] ?? []);
      if (memoryIndex >= 0 && memoryIndex < memories.length) {
        memories.removeAt(memoryIndex);
        folders[index]['memories'] = memories;
        await _saveFolders(folders);
      }
    }
  }

  static Future<void> clearFolderMemories(String folderName) async {
    List<Map<String, dynamic>> folders = await getFolders();
    int index = folders.indexWhere((f) => f['name'] == folderName);
    if (index >= 0) {
      folders[index]['memories'] = [];
      await _saveFolders(folders);
    }
  }

  static Future<void> triggerFolderMemoryExtraction(String folderName, String userContent, String assistantContent) async {
    try {
      String targetUrl = '';
      String authHeader = '';

      if (_selectedProvider == 'openai') {
        targetUrl = 'https://api.openai.com/v1/chat/completions';
        authHeader = 'Bearer $_openaiChatKey';
      } else if (_selectedProvider == 'gemini') {
        targetUrl = 'https://generativelanguage.googleapis.com/v1beta/openai/chat/completions';
        authHeader = 'Bearer $_geminiApiKey';
      } else if (_selectedProvider == 'groq') {
        targetUrl = 'https://api.groq.com/openai/v1/chat/completions';
        authHeader = 'Bearer $_groqApiKey';
      } else if (_selectedProvider == 'nvidia') {
        targetUrl = 'https://integrate.api.nvidia.com/v1/chat/completions';
        authHeader = 'Bearer $_nvidiaApiKey';
      } else if (_selectedProvider == 'local') {
        targetUrl = '$_baseUrl/v1/chat/completions';
        authHeader = _apiToken.isNotEmpty ? 'Bearer $_apiToken' : '';
      }

      if (targetUrl.isEmpty) return;

      final existingMemories = await getFolderMemories(folderName);

      final folderBody = <String, dynamic>{
        'model': _selectedModel,
        'messages': [
          {
            'role': 'system',
            'content': 'You are a project memory extraction agent for the folder/topic "$folderName". Your objective is to analyze the conversation snippet and extract critical project decisions, key formulas, architectural rules, technical stacks, domain constraints, or ongoing project context that should be remembered across all chats inside this folder.\n\n'
                       'CRITICAL RULES:\n'
                       '- Focus STRICTLY on persistent project rules, formulas, schemas, requirements, or decisions related to "$folderName".\n'
                       '- If a new project decision CONFLICTS with or UPDATES an old decision, output a REPLACE command.\n'
                       '- Output format (strict):\n'
                       '  - NEW: <concise Turkish bullet point>\n'
                       '  - REPLACE: <old decision to replace> -> <new concise Turkish bullet point>\n'
                       '  - If there are no clear, actionable project facts or decisions, output EXACTLY: NONE\n'
                       '- DO NOT output conversational text, formatting, or explanations.\n'
                       '${existingMemories.isNotEmpty ? '\nALREADY KNOWN FOLDER MEMORIES:\n${existingMemories.map((m) => '- $m').join('\n')}' : ''}'
          },
          {
            'role': 'user',
            'content': 'User: $userContent\nAssistant: $assistantContent'
          }
        ],
        'stream': false,
      };
      _applyCloudParams(
        folderBody,
        _selectedProvider,
        temperature: 0.1,
        maxTokens: _selectedProvider == 'openai' ? 500 : 200,
      );
      if (_selectedProvider == 'local') {
        folderBody['max_tokens'] = 200;
      }

      final response = await _postJsonWithParamRetry(
        Uri.parse(targetUrl),
        {
          'Content-Type': 'application/json',
          if (authHeader.isNotEmpty) 'Authorization': authHeader,
        },
        folderBody,
        isCloud: _selectedProvider != 'local',
        timeout: const Duration(seconds: 10),
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        final choices = data['choices'] as List<dynamic>?;
        if (choices != null && choices.isNotEmpty) {
          final content = choices[0]['message']['content'] as String?;
          if (content != null && content.trim().isNotEmpty && !content.toUpperCase().contains('NONE')) {
            final lines = content.split('\n');
            List<Map<String, dynamic>> folders = await getFolders();
            int index = folders.indexWhere((f) => f['name'] == folderName);

            if (index >= 0) {
              List<String> currentMemories = List<String>.from(folders[index]['memories'] ?? []);
              bool changed = false;

              for (var line in lines) {
                final trimmed = line.trim();
                if (trimmed.toUpperCase().contains('REPLACE:')) {
                  final replaceContent = trimmed.replaceFirst(RegExp(r'^[-\s*]*REPLACE:\s*', caseSensitive: false), '');
                  final parts = replaceContent.split('->');
                  if (parts.length == 2) {
                    final oldPart = parts[0].trim().toLowerCase();
                    final newPart = parts[1].trim();
                    currentMemories.removeWhere((m) => m.toLowerCase().contains(oldPart) || oldPart.contains(m.toLowerCase()));
                    if (newPart.isNotEmpty) {
                      currentMemories.add(newPart);
                    }
                    changed = true;
                  }
                } else if (trimmed.startsWith('-') || trimmed.startsWith('*') || trimmed.toUpperCase().startsWith('NEW:')) {
                  final cleaned = trimmed.replaceFirst(RegExp(r'^[-\s*]*(NEW:\s*)?', caseSensitive: false), '').trim();
                  if (cleaned.isNotEmpty && !cleaned.toUpperCase().contains('NONE')) {
                    if (!currentMemories.contains(cleaned)) {
                      currentMemories.add(cleaned);
                      changed = true;
                    }
                  }
                }
              }

              if (changed) {
                if (currentMemories.length > 25) {
                  currentMemories = currentMemories.sublist(currentMemories.length - 25);
                }
                folders[index]['memories'] = currentMemories;
                await _saveFolders(folders);
              }
            }
          }
        }
      }
    } catch (_) {
      // Ignore background errors
    }
  }

  /// Generates a clean 2-4 word title for a new conversation based on the first turn
  static Future<String?> generateChatTitle(String userPrompt, String assistantResponse) async {
    try {
      String targetUrl = '';
      String authHeader = '';

      if (_selectedProvider == 'openai') {
        targetUrl = 'https://api.openai.com/v1/chat/completions';
        authHeader = 'Bearer $_openaiChatKey';
      } else if (_selectedProvider == 'gemini') {
        targetUrl = 'https://generativelanguage.googleapis.com/v1beta/openai/chat/completions';
        authHeader = 'Bearer $_geminiApiKey';
      } else if (_selectedProvider == 'groq') {
        targetUrl = 'https://api.groq.com/openai/v1/chat/completions';
        authHeader = 'Bearer $_groqApiKey';
      } else if (_selectedProvider == 'nvidia') {
        targetUrl = 'https://integrate.api.nvidia.com/v1/chat/completions';
        authHeader = 'Bearer $_nvidiaApiKey';
      } else if (_selectedProvider == 'local') {
        targetUrl = '$_baseUrl/v1/chat/completions';
        authHeader = _apiToken.isNotEmpty ? 'Bearer $_apiToken' : '';
      }

      if (targetUrl.isEmpty) return null;

      final titleBody = <String, dynamic>{
        'model': _selectedModel,
        'messages': [
          {
            'role': 'system',
            'content': 'You are a concise title generator. Generate a short, informative, 2-4 word Turkish title summarizing the main topic of the conversation. DO NOT use quotation marks, punctuation, or preamble. Output ONLY the title text.',
          },
          {
            'role': 'user',
            'content': 'User: $userPrompt\nAssistant: ${assistantResponse.length > 200 ? assistantResponse.substring(0, 200) : assistantResponse}',
          }
        ],
        'stream': false,
      };
      _applyCloudParams(
        titleBody,
        _selectedProvider,
        temperature: 0.3,
        maxTokens: _selectedProvider == 'openai' ? 100 : 20,
      );
      if (_selectedProvider == 'local') {
        titleBody['max_tokens'] = 20;
      }

      final response = await _postJsonWithParamRetry(
        Uri.parse(targetUrl),
        {
          'Content-Type': 'application/json',
          if (authHeader.isNotEmpty) 'Authorization': authHeader,
        },
        titleBody,
        isCloud: _selectedProvider != 'local',
        timeout: const Duration(seconds: 8),
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        final choices = data['choices'] as List<dynamic>?;
        if (choices != null && choices.isNotEmpty) {
          final content = choices[0]['message']['content'] as String?;
          if (content != null && content.trim().isNotEmpty) {
            String title = content.trim().replaceAll('"', '').replaceAll("'", "").replaceAll('.', '');
            if (title.isNotEmpty) {
              return title;
            }
          }
        }
      }
    } catch (_) {}
    return null;
  }


  /// One-time migration: creates folders from existing chats
  static Future<void> migrateFolders() async {
    List<Map<String, dynamic>> folders = await getFolders();
    List<Map<String, dynamic>> chats = await getSavedChats();
    bool foldersChanged = false;
    
    Set<String> existingFolderNames = folders.map((f) => f['name'].toString()).toSet();
    
    for (var chat in chats) {
      String? fn = chat['folderName'];
      if (fn != null && fn.trim().isNotEmpty) {
        String trimmed = fn.trim();
        if (!existingFolderNames.contains(trimmed)) {
          folders.add({
            'name': trimmed,
            'createdAt': DateTime.now().toIso8601String(),
            'resources': [],
          });
          existingFolderNames.add(trimmed);
          foldersChanged = true;
        }
      }
    }

    if (foldersChanged) {
      folders.sort((a, b) => (a['name'] as String).compareTo(b['name'] as String));
      await _saveFolders(folders);
    }
  }
}


