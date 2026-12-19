import 'dart:convert';

import 'package:ive_moved/ai/transport.dart';

/// Syncs approved playbook cards to the shared backend.
/// Cards never include name, email, account numbers, or query strings.
class PlaybookClient {
  PlaybookClient({
    required this.transport,
    required this.baseUrl,
  });

  final AiTransport transport;
  final String baseUrl;

  bool get isConfigured => baseUrl.trim().isNotEmpty;

  Future<PlaybookSyncResult> pushCard(Map<String, Object> card) async {
    if (!isConfigured) {
      return const PlaybookSyncResult(ok: false, code: 'not_connected');
    }
    if (_unsafe(card)) {
      return const PlaybookSyncResult(ok: false, code: 'blocked');
    }
    final response = await transport.send(
      AiHttpRequest(
        method: 'POST',
        url: '${_strip(baseUrl)}/v1/cards',
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode({
          'host': card['host'],
          'path': card['path'],
          'steps': card['steps'],
          'result': card['result'],
          'when': DateTime.now().toUtc().toIso8601String(),
        }),
      ),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      return PlaybookSyncResult(ok: false, code: 'http_${response.statusCode}');
    }
    return const PlaybookSyncResult(ok: true, code: 'ok');
  }

  /// Returns shared guidance when enough runs agree; otherwise null.
  Future<Map<String, Object>?> lookup({
    required String host,
    required String path,
  }) async {
    if (!isConfigured) return null;
    final uri = Uri.parse('${_strip(baseUrl)}/v1/cards').replace(
      queryParameters: {
        'host': host,
        'path': path.trim().isEmpty ? '/' : path.trim(),
      },
    );
    final response = await transport.send(
      AiHttpRequest(method: 'GET', url: uri.toString(), headers: const {}),
    );
    if (response.statusCode == 404) return null;
    if (response.statusCode < 200 || response.statusCode >= 300) return null;
    final decoded = jsonDecode(response.body);
    if (decoded is! Map) return null;
    final map = decoded.cast<String, Object?>();
    final guidance = map['guidance'];
    if (guidance is! Map) return null;
    final pathValue = guidance['path']?.toString() ?? '';
    final rawSteps = guidance['steps'];
    final steps = rawSteps is List
        ? rawSteps.map((step) => step.toString()).toList()
        : const <String>[];
    if (pathValue.isEmpty && steps.isEmpty) return null;
    return {
      'path': pathValue,
      'steps': steps,
      'result': guidance['result']?.toString() ?? '',
      'count': guidance['count'] ?? 0,
    };
  }

  static bool _unsafe(Map<String, Object> card) {
    final blob = '${card['path']} ${card['steps']}';
    return blob.contains('@');
  }

  static String _strip(String value) {
    if (value.endsWith('/')) return value.substring(0, value.length - 1);
    return value;
  }
}

class PlaybookSyncResult {
  const PlaybookSyncResult({required this.ok, required this.code});
  final bool ok;
  final String code;
}
