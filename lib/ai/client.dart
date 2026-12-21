import 'dart:convert';

import 'package:ive_moved/ai/key_store.dart';
import 'package:ive_moved/ai/providers.dart';
import 'package:ive_moved/ai/suggestion.dart';
import 'package:ive_moved/ai/transport.dart';
import 'package:ive_moved/login/change_channel.dart';

class AiClientException implements Exception {
  const AiClientException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Result of exercising every AI call the app makes.
class AiConnectionCheck {
  const AiConnectionCheck.ok() : ok = true, detail = '';

  const AiConnectionCheck.failed(this.detail) : ok = false;

  final bool ok;
  final String detail;
}

/// Models this key can use on the chosen provider. Never a guessed default.
class AiModelList {
  const AiModelList({
    required this.providerId,
    required this.providerLabel,
    required this.models,
  });

  final String providerId;
  final String providerLabel;
  final List<String> models;
}

/// Builds provider requests and parses suggestions. Never logs the key.
class AiClient {
  AiClient({required this.transport});

  final AiTransport transport;

  /// [host] and optional [inventoryHosts] only — never pass email addresses.
  Future<AiSuggestion> suggestSteps({
    required AiSettings settings,
    required String host,
    List<String> inventoryHosts = const [],
  }) async {
    if (host.contains('@') ||
        inventoryHosts.any((item) => item.contains('@'))) {
      throw const AiClientException('Prompt must not include email addresses.');
    }
    if (!settings.hasKey) {
      throw const AiClientException('API key is missing.');
    }

    final provider = providerById(settings.providerId);
    final model = _resolveModel(settings);
    final baseUrl = _resolveBaseUrl(provider, settings);
    final prompt = _buildPrompt(host: host, inventoryHosts: inventoryHosts);

    final request = switch (provider.kind) {
      AiProviderKind.openaiCompatible => _openaiRequest(
        baseUrl: baseUrl,
        model: model,
        apiKey: settings.apiKey,
        prompt: prompt,
      ),
      AiProviderKind.anthropic => _anthropicRequest(
        baseUrl: baseUrl,
        model: model,
        apiKey: settings.apiKey,
        prompt: prompt,
      ),
      AiProviderKind.gemini => _geminiRequest(
        baseUrl: baseUrl,
        model: model,
        apiKey: settings.apiKey,
        prompt: prompt,
      ),
    };

    final response = await _sendChat(
      provider: provider,
      baseUrl: baseUrl,
      model: model,
      apiKey: settings.apiKey,
      prompt: prompt,
      request: request,
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw AiClientException(_providerFailure(response));
    }
    return _parseSuggestion(provider.kind, response.body);
  }

  /// Classifies whether [host] needs a website change or a provider email.
  ///
  /// Never pass a person's mailbox. The JSON may name a role address on
  /// the same host (`support@` of that domain).
  Future<ProviderChangeHint> researchChangeChannel({
    required AiSettings settings,
    required String host,
  }) async {
    if (host.contains('@')) {
      throw const AiClientException('Prompt must not include email addresses.');
    }
    if (!settings.hasKey) {
      throw const AiClientException('API key is missing.');
    }

    final provider = providerById(settings.providerId);
    final model = _resolveModel(settings);
    final baseUrl = _resolveBaseUrl(provider, settings);
    final prompt = _buildChannelPrompt(host: host);

    final request = switch (provider.kind) {
      AiProviderKind.openaiCompatible => _openaiRequest(
        baseUrl: baseUrl,
        model: model,
        apiKey: settings.apiKey,
        prompt: prompt,
      ),
      AiProviderKind.anthropic => _anthropicRequest(
        baseUrl: baseUrl,
        model: model,
        apiKey: settings.apiKey,
        prompt: prompt,
      ),
      AiProviderKind.gemini => _geminiRequest(
        baseUrl: baseUrl,
        model: model,
        apiKey: settings.apiKey,
        prompt: prompt,
      ),
    };

    final response = await _sendChat(
      provider: provider,
      baseUrl: baseUrl,
      model: model,
      apiKey: settings.apiKey,
      prompt: prompt,
      request: request,
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw AiClientException(_providerFailure(response));
    }
    final suggestion = _parseSuggestion(provider.kind, response.body);
    return _hintFromSuggestion(suggestion: suggestion);
  }

  /// OpenAI-compatible chat. Some current models reject sampling fields, so the
  /// first request stays minimal and a 400 retries with an output budget.
  Future<AiHttpResponse> _sendChat({
    required AiProvider provider,
    required String baseUrl,
    required String model,
    required String apiKey,
    required String prompt,
    required AiHttpRequest request,
  }) async {
    final response = await transport.send(request);
    if (provider.kind != AiProviderKind.openaiCompatible ||
        response.statusCode != 400) {
      return response;
    }
    return transport.send(
      _openaiRequest(
        baseUrl: baseUrl,
        model: model,
        apiKey: apiKey,
        prompt: prompt,
        maxTokens: 1024,
      ),
    );
  }

  /// Asks this connection which models it offers right now. Pages through the
  /// provider's live models API so retired or newly added models stay current.
  Future<AiModelList> listModels({required AiSettings settings}) async {
    if (!settings.hasKey) {
      throw const AiClientException('API key is missing.');
    }
    final provider = providerById(settings.providerId);
    final baseUrl = _resolveBaseUrl(provider, settings);
    AiClientException? lastError;
    for (final listUrl in _modelListUrls(provider, baseUrl)) {
      try {
        final models = await _pageModels(
          provider: provider,
          listUrl: listUrl,
          apiKey: settings.apiKey,
        );
        if (models.isEmpty) {
          lastError = const AiClientException(
            'This connection returned no models.',
          );
          continue;
        }
        return AiModelList(
          providerId: provider.id,
          providerLabel: provider.label,
          models: models,
        );
      } on AiClientException catch (error) {
        lastError = error;
        if (error.message.contains('401') || error.message.contains('403')) {
          rethrow;
        }
      }
    }
    throw lastError ??
        const AiClientException('This connection returned no models.');
  }

  Future<List<String>> _pageModels({
    required AiProvider provider,
    required String listUrl,
    required String apiKey,
  }) async {
    final ids = <String>{};
    String? cursor;
    final seen = <String>{};
    for (var page = 0; page < 20; page++) {
      final request = _modelsRequest(
        provider: provider,
        listUrl: listUrl,
        apiKey: apiKey,
        cursor: cursor,
      );
      final response = await transport.send(request);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw AiClientException(_providerFailure(response));
      }
      ids.addAll(_parseModelIds(provider.kind, response.body));
      final next = _nextModelCursor(provider.kind, response.body);
      if (next == null || !seen.add(next)) break;
      cursor = next;
    }
    return ids.toList()..sort();
  }

  /// Dummy hosts only — never a mailbox. Exercises both app AI wires:
  /// login-step suggestions (with inventory hosts) and provider-channel research.
  Future<AiConnectionCheck> testConnection({
    required AiSettings settings,
  }) async {
    if (!settings.hasKey) {
      return const AiConnectionCheck.failed('API key is missing.');
    }
    if (!settings.hasModel) {
      return const AiConnectionCheck.failed('Choose a model first.');
    }
    try {
      final listed = await listModels(settings: settings);
      if (!listed.models.contains(settings.model.trim())) {
        return AiConnectionCheck.failed(
          '${listed.providerLabel} does not offer ${settings.model.trim()} on this connection.',
        );
      }
    } on AiClientException catch (error) {
      return AiConnectionCheck.failed(error.message);
    }

    try {
      final suggestion = await suggestSteps(
        settings: settings,
        host: 'example.com',
        inventoryHosts: const ['example.org'],
      );
      if (suggestion.path.trim().isEmpty &&
          suggestion.steps.isEmpty &&
          suggestion.summary.trim().isEmpty) {
        return const AiConnectionCheck.failed(
          'Login-step suggestion returned no usable JSON.',
        );
      }
    } on AiClientException catch (error) {
      return AiConnectionCheck.failed(
        'Login-step suggestion failed: ${error.message}',
      );
    } catch (error) {
      return AiConnectionCheck.failed('Login-step suggestion failed: $error');
    }

    try {
      final hint = await researchChangeChannel(
        settings: settings,
        host: 'example.com',
      );
      if (hint.channel == ChangeChannel.unknown &&
          hint.path.trim().isEmpty &&
          hint.steps.isEmpty) {
        return const AiConnectionCheck.failed(
          'Provider research returned no usable JSON.',
        );
      }
    } on AiClientException catch (error) {
      return AiConnectionCheck.failed(
        'Provider research failed: ${error.message}',
      );
    } catch (error) {
      return AiConnectionCheck.failed('Provider research failed: $error');
    }

    return const AiConnectionCheck.ok();
  }

  static String _resolveModel(AiSettings settings) {
    final model = settings.model.trim();
    if (model.isEmpty) {
      throw const AiClientException('Choose a model first.');
    }
    return model;
  }

  static String _resolveBaseUrl(AiProvider provider, AiSettings settings) {
    final custom = settings.baseUrl.trim();
    final resolved = custom.isNotEmpty
        ? _stripTrailingSlash(custom)
        : provider.defaultBaseUrl.isEmpty
        ? throw const AiClientException(
            'A base URL is required for this provider.',
          )
        : _stripTrailingSlash(provider.defaultBaseUrl);
    if (provider.id == 'azure') {
      final root = _azureResourceRoot(resolved);
      if (root != null) {
        final path = Uri.parse(resolved).path.replaceAll(RegExp(r'/+$'), '');
        if (path.isEmpty || path == '/openai' || path == '/openai/v1') {
          return '$root/openai/v1';
        }
      }
    }
    return resolved;
  }

  static List<String> _modelListUrls(AiProvider provider, String baseUrl) {
    final urls = <String>[];
    void add(String url) {
      if (url.isNotEmpty && !urls.contains(url)) urls.add(url);
    }

    switch (provider.kind) {
      case AiProviderKind.anthropic:
        add('$baseUrl/v1/models');
      case AiProviderKind.gemini:
        add('$baseUrl/models');
      case AiProviderKind.openaiCompatible:
        if (provider.id == 'azure') {
          final root = _azureResourceRoot(baseUrl);
          if (root != null) {
            add('$root/openai/v1/models');
            add('$root/openai/models?api-version=2024-10-21');
            break;
          }
        }
        add('$baseUrl/models');
        if (provider.id == 'perplexity') {
          final uri = Uri.tryParse(baseUrl);
          if (uri != null && uri.host.toLowerCase().contains('perplexity.ai')) {
            final origin = '${uri.scheme}://${uri.authority}';
            add('$origin/v1/models');
            add('$origin/orchestrator/v1/models');
          }
        }
    }
    return urls;
  }

  static AiHttpRequest _modelsRequest({
    required AiProvider provider,
    required String listUrl,
    required String apiKey,
    String? cursor,
  }) {
    final azure = provider.id == 'azure' && _azureResourceRoot(listUrl) != null;
    switch (provider.kind) {
      case AiProviderKind.openaiCompatible:
        final query = <String, String>{
          'after': ?cursor,
        };
        return AiHttpRequest(
          method: 'GET',
          url: _withQuery(listUrl, query),
          headers: {
            'Authorization': 'Bearer $apiKey',
            if (azure) 'api-key': apiKey,
            'Content-Type': 'application/json',
          },
        );
      case AiProviderKind.anthropic:
        return AiHttpRequest(
          method: 'GET',
          url: _withQuery(listUrl, {
            'limit': '1000',
            'after_id': ?cursor,
          }),
          headers: {
            'x-api-key': apiKey,
            'anthropic-version': '2023-06-01',
            'Content-Type': 'application/json',
          },
        );
      case AiProviderKind.gemini:
        return AiHttpRequest(
          method: 'GET',
          url: _withQuery(listUrl, {
            'pageSize': '1000',
            'pageToken': ?cursor,
          }),
          headers: {
            'x-goog-api-key': apiKey,
            'Content-Type': 'application/json',
          },
        );
    }
  }

  static String? _azureResourceRoot(String baseUrl) {
    final uri = Uri.tryParse(baseUrl);
    if (uri == null || uri.host.isEmpty) return null;
    final host = uri.host.toLowerCase();
    if (!host.contains('openai.azure.com') &&
        !host.contains('cognitiveservices.azure.com') &&
        !host.contains('services.ai.azure.com')) {
      return null;
    }
    return Uri(
      scheme: uri.scheme.isEmpty ? 'https' : uri.scheme,
      host: uri.host,
      port: uri.hasPort ? uri.port : null,
    ).toString();
  }

  static String _withQuery(String url, Map<String, String> extra) {
    if (extra.isEmpty) return url;
    final uri = Uri.parse(url);
    return uri
        .replace(queryParameters: {...uri.queryParameters, ...extra})
        .toString();
  }

  static String? _nextModelCursor(AiProviderKind kind, String body) {
    final Object? decoded;
    try {
      decoded = jsonDecode(body);
    } on FormatException {
      return null;
    }
    if (decoded is! Map) return null;
    if (kind == AiProviderKind.gemini) {
      final token = decoded['nextPageToken']?.toString().trim() ?? '';
      return token.isEmpty ? null : token;
    }
    if (decoded['has_more'] == true) {
      final last = decoded['last_id']?.toString().trim() ?? '';
      if (last.isNotEmpty) return last;
      final data = decoded['data'];
      if (data is List && data.isNotEmpty) {
        final tail = data.last;
        if (tail is Map) {
          final id = tail['id']?.toString().trim() ?? '';
          if (id.isNotEmpty) return id;
        }
      }
    }
    return null;
  }

  static String _stripTrailingSlash(String value) {
    if (value.endsWith('/')) return value.substring(0, value.length - 1);
    return value;
  }

  static List<String> _parseModelIds(AiProviderKind kind, String body) {
    final Object? decoded;
    try {
      decoded = jsonDecode(body);
    } on FormatException {
      throw const AiClientException('Provider response was not JSON.');
    }
    final raw = <String>[];
    void take(Object? item) {
      if (item is String) {
        raw.add(item);
        return;
      }
      if (item is! Map) return;
      if (kind == AiProviderKind.gemini) {
        final methods = item['supportedGenerationMethods'];
        if (methods is List &&
            methods.isNotEmpty &&
            !methods.map((m) => m.toString()).contains('generateContent')) {
          return;
        }
      }
      final capabilities = item['capabilities'];
      if (capabilities is Map && capabilities['chat_completion'] == false) {
        return;
      }
      final id = item['id'] ?? item['name'];
      if (id != null) raw.add(id.toString());
    }

    if (decoded is Map) {
      final data = decoded['data'] ?? decoded['models'];
      if (data is List) {
        for (final item in data) {
          take(item);
        }
      }
    } else if (decoded is List) {
      for (final item in decoded) {
        take(item);
      }
    }

    final cleaned = <String>{};
    for (final item in raw) {
      var id = item.trim();
      if (id.startsWith('models/')) id = id.substring('models/'.length);
      if (id.isNotEmpty) cleaned.add(id);
    }
    final chat = [
      for (final id in cleaned)
        if (_chatModelId(id)) id,
    ]..sort();
    if (chat.isNotEmpty) return chat;
    return cleaned.toList()..sort();
  }

  static bool _chatModelId(String id) {
    if (id.length < 2) return false;
    if (!RegExp(r'[A-Za-z0-9]').hasMatch(id)) return false;
    final lower = id.toLowerCase();
    const skip = [
      'embedding',
      'whisper',
      'tts-',
      'tts/',
      'dall-e',
      'dalle',
      'moderation',
      'transcribe',
      'flux',
      'imagen',
      'gpt-image',
      'seedream',
      'seedance',
      'midjourney',
      'stable-diffusion',
      'sora',
      'veo-',
      'kling',
      'runway',
      'aleph',
    ];
    return !skip.any(lower.contains);
  }

  static String _providerFailure(AiHttpResponse response) {
    final detail = _errorDetail(response.body);
    if (detail.isEmpty) {
      return 'Provider returned ${response.statusCode}.';
    }
    return 'Provider returned ${response.statusCode}: $detail';
  }

  static String _errorDetail(String body) {
    final Object? decoded;
    try {
      decoded = jsonDecode(body);
    } on FormatException {
      return '';
    }
    if (decoded is! Map) return '';
    final error = decoded['error'];
    if (error is Map) {
      final message = error['message']?.toString().trim() ?? '';
      if (message.isNotEmpty) return _clipError(message);
    }
    if (error is String && error.trim().isNotEmpty) {
      return _clipError(error.trim());
    }
    final message = decoded['message']?.toString().trim() ?? '';
    return message.isEmpty ? '' : _clipError(message);
  }

  static String _clipError(String message) {
    if (message.length <= 240) return message;
    return '${message.substring(0, 240)}…';
  }

  static String _buildPrompt({
    required String host,
    required List<String> inventoryHosts,
  }) {
    final buffer = StringBuffer()
      ..writeln(
        'Suggest how to change the login email on this website. Reply with JSON only:',
      )
      ..writeln(
        '{"path":"/settings/email","steps":["Open settings","Email"],"summary":"..."}',
      )
      ..writeln('Host: $host');
    if (inventoryHosts.isNotEmpty) {
      buffer.writeln('Other hosts in inventory: ${inventoryHosts.join(', ')}');
    }
    buffer.writeln(
      'Do not include any email address, name, or account number.',
    );
    return buffer.toString();
  }

  static String _buildChannelPrompt({required String host}) {
    return [
      'How does someone change the login email on this website?',
      'Reply with JSON only:',
      '{"channel":"web","path":"/settings/email","steps":["Open settings"],"supportEmail":""}',
      'channel is web if they can change it in account settings,',
      'email if they must write to the provider or an administrator,',
      'impossible if the login email cannot be changed.',
      'If channel is email, supportEmail may be a role address on that same host',
      '(support, help, helpdesk, or similar). Never a person\'s mailbox.',
      'Host: $host',
      'Do not include any person name, account number, or private mailbox.',
    ].join('\n');
  }

  static ProviderChangeHint _hintFromSuggestion({
    required AiSuggestion suggestion,
  }) {
    final channelRaw = suggestion.channel.trim().isNotEmpty
        ? suggestion.channel
        : suggestion.summary;
    var channel = changeChannelFromWire(channelRaw);
    if (channel == ChangeChannel.unknown) {
      final lower = channelRaw.toLowerCase();
      if (lower.contains('email') || lower.contains('support')) {
        channel = ChangeChannel.email;
      } else if (lower.contains('impossible')) {
        channel = ChangeChannel.impossible;
      } else if (suggestion.path.trim().isNotEmpty) {
        channel = ChangeChannel.web;
      }
    }
    final support = suggestion.supportEmail;
    return ProviderChangeHint(
      channel: channel,
      supportEmail: support,
      path: suggestion.path,
      steps: suggestion.steps,
      source: changeChannelSourceResearch,
    );
  }

  static AiHttpRequest _openaiRequest({
    required String baseUrl,
    required String model,
    required String apiKey,
    required String prompt,
    int? maxTokens,
  }) {
    return AiHttpRequest(
      method: 'POST',
      url: '$baseUrl/chat/completions',
      headers: {
        'Authorization': 'Bearer $apiKey',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'model': model,
        'messages': [
          {'role': 'user', 'content': prompt},
        ],
        'max_tokens': ?maxTokens,
      }),
    );
  }

  static AiHttpRequest _anthropicRequest({
    required String baseUrl,
    required String model,
    required String apiKey,
    required String prompt,
  }) {
    return AiHttpRequest(
      method: 'POST',
      url: '$baseUrl/v1/messages',
      headers: {
        'x-api-key': apiKey,
        'anthropic-version': '2023-06-01',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'model': model,
        'max_tokens': 1024,
        'messages': [
          {'role': 'user', 'content': prompt},
        ],
      }),
    );
  }

  static AiHttpRequest _geminiRequest({
    required String baseUrl,
    required String model,
    required String apiKey,
    required String prompt,
  }) {
    return AiHttpRequest(
      method: 'POST',
      url: '$baseUrl/models/$model:generateContent',
      headers: {'x-goog-api-key': apiKey, 'Content-Type': 'application/json'},
      body: jsonEncode({
        'contents': [
          {
            'parts': [
              {'text': prompt},
            ],
          },
        ],
      }),
    );
  }

  static AiSuggestion _parseSuggestion(AiProviderKind kind, String body) {
    final Object? decoded;
    try {
      decoded = jsonDecode(body);
    } on FormatException {
      throw const AiClientException('Provider response was not JSON.');
    }
    if (decoded is! Map) {
      throw const AiClientException('Provider response was not an object.');
    }
    final text = switch (kind) {
      AiProviderKind.openaiCompatible => _openaiText(decoded),
      AiProviderKind.anthropic => _anthropicText(decoded),
      AiProviderKind.gemini => _geminiText(decoded),
    };
    return _suggestionFromText(text);
  }

  static String _openaiText(Map<Object?, Object?> decoded) {
    final choices = decoded['choices'];
    if (choices is! List || choices.isEmpty) {
      throw const AiClientException('No choices in response.');
    }
    final first = choices.first;
    if (first is! Map) {
      throw const AiClientException('Invalid choice.');
    }
    final message = first['message'];
    if (message is! Map) {
      throw const AiClientException('Invalid message.');
    }
    return _openaiContent(message['content']);
  }

  static String _openaiContent(Object? content) {
    if (content == null) return '';
    if (content is String) return content;
    if (content is List) {
      final parts = <String>[];
      for (final part in content) {
        if (part is String && part.trim().isNotEmpty) {
          parts.add(part);
        } else if (part is Map) {
          final text = part['text']?.toString() ?? '';
          if (text.trim().isNotEmpty) parts.add(text);
        }
      }
      return parts.join('\n');
    }
    return content.toString();
  }

  static String _anthropicText(Map<Object?, Object?> decoded) {
    final content = decoded['content'];
    if (content is! List || content.isEmpty) {
      throw const AiClientException('No content in response.');
    }
    final first = content.first;
    if (first is! Map) {
      throw const AiClientException('Invalid content block.');
    }
    return first['text']?.toString() ?? '';
  }

  static String _geminiText(Map<Object?, Object?> decoded) {
    final candidates = decoded['candidates'];
    if (candidates is! List || candidates.isEmpty) {
      throw const AiClientException('No candidates in response.');
    }
    final first = candidates.first;
    if (first is! Map) {
      throw const AiClientException('Invalid candidate.');
    }
    final content = first['content'];
    if (content is! Map) {
      throw const AiClientException('Invalid content.');
    }
    final parts = content['parts'];
    if (parts is! List || parts.isEmpty) {
      throw const AiClientException('Invalid parts.');
    }
    final part = parts.first;
    if (part is! Map) {
      throw const AiClientException('Invalid part.');
    }
    return part['text']?.toString() ?? '';
  }

  static AiSuggestion _suggestionFromText(String text) {
    final jsonBlob = _extractJsonObject(text);
    if (jsonBlob == null) {
      throw const AiClientException('Suggestion was not JSON.');
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(jsonBlob);
    } on FormatException {
      throw const AiClientException('Suggestion JSON was invalid.');
    }
    if (decoded is! Map) {
      throw const AiClientException('Suggestion JSON was not an object.');
    }
    return AiSuggestion.fromJson(decoded.cast<String, Object?>());
  }

  static String? _extractJsonObject(String text) {
    final trimmed = text.trim();
    if (trimmed.startsWith('{') && trimmed.endsWith('}')) return trimmed;
    final start = trimmed.indexOf('{');
    final end = trimmed.lastIndexOf('}');
    if (start >= 0 && end > start) return trimmed.substring(start, end + 1);
    return null;
  }
}
