import 'dart:convert';

import 'package:ive_moved/ai/key_store.dart';
import 'package:ive_moved/ai/providers.dart';
import 'package:ive_moved/ai/suggestion.dart';
import 'package:ive_moved/ai/transport.dart';

class AiClientException implements Exception {
  const AiClientException(this.message);

  final String message;

  @override
  String toString() => message;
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
    final model = settings.model.trim().isEmpty
        ? provider.defaultModel
        : settings.model.trim();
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

    final response = await transport.send(request);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw AiClientException('Provider returned ${response.statusCode}.');
    }
    return _parseSuggestion(provider.kind, response.body);
  }

  static String _resolveBaseUrl(AiProvider provider, AiSettings settings) {
    final custom = settings.baseUrl.trim();
    if (custom.isNotEmpty) return _stripTrailingSlash(custom);
    if (provider.defaultBaseUrl.isEmpty) {
      throw const AiClientException('A base URL is required for this provider.');
    }
    return _stripTrailingSlash(provider.defaultBaseUrl);
  }

  static String _stripTrailingSlash(String value) {
    if (value.endsWith('/')) return value.substring(0, value.length - 1);
    return value;
  }

  static String _buildPrompt({
    required String host,
    required List<String> inventoryHosts,
  }) {
    final buffer = StringBuffer()
      ..writeln(
        'Suggest how to change the login email on this website. Reply with JSON only:',
      )
      ..writeln('{"path":"/settings/email","steps":["Open settings","Email"],"summary":"..."}')
      ..writeln('Host: $host');
    if (inventoryHosts.isNotEmpty) {
      buffer.writeln('Other hosts in inventory: ${inventoryHosts.join(', ')}');
    }
    buffer.writeln('Do not include any email address, name, or account number.');
    return buffer.toString();
  }

  static AiHttpRequest _openaiRequest({
    required String baseUrl,
    required String model,
    required String apiKey,
    required String prompt,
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
        'temperature': 0.2,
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
      headers: {
        'x-goog-api-key': apiKey,
        'Content-Type': 'application/json',
      },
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
    return message['content']?.toString() ?? '';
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
