import 'dart:convert';

import 'package:ive_moved/mail/http_client.dart';
import 'package:ive_moved/mail/inventory.dart';

class GmailClient {
  GmailClient({required this.http, required this.accessToken});

  final MailHttp http;
  final String accessToken;

  Map<String, String> get _headers => {
        'Authorization': 'Bearer $accessToken',
        'Content-Type': 'application/json',
      };

  Future<List<MailCorrespondent>> listRecentCorrespondents({
    int maxResults = 100,
  }) async {
    final list = await http.send(
      MailHttpRequest(
        method: 'GET',
        url:
            'https://gmail.googleapis.com/gmail/v1/users/me/messages?maxResults=$maxResults',
        headers: _headers,
      ),
    );
    if (list.statusCode < 200 || list.statusCode >= 300) {
      throw GmailException('list_failed', '${list.statusCode}');
    }
    final decoded = jsonDecode(list.body) as Map<String, Object?>;
    final messages = decoded['messages'];
    if (messages is! List) return const [];

    final counts = <String, int>{};
    final names = <String, String>{};
    final lastSeen = <String, DateTime>{};
    for (final item in messages.take(maxResults)) {
      if (item is! Map) continue;
      final id = item['id'] as String?;
      if (id == null) continue;
      final meta = await http.send(
        MailHttpRequest(
          method: 'GET',
          url:
              'https://gmail.googleapis.com/gmail/v1/users/me/messages/$id?format=metadata&metadataHeaders=From',
          headers: _headers,
        ),
      );
      if (meta.statusCode < 200 || meta.statusCode >= 300) continue;
      final payload = jsonDecode(meta.body) as Map<String, Object?>;
      final from = _fromHeader(payload);
      if (from == null) continue;
      final address = from.$1;
      if (address.contains('noreply') || address.contains('no-reply')) continue;
      counts[address] = (counts[address] ?? 0) + 1;
      names[address] = from.$2;
      final internal = payload['internalDate'];
      final ms = internal is String
          ? int.tryParse(internal)
          : internal is int
              ? internal
              : null;
      if (ms != null) {
        final when =
            DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true).toLocal();
        final existing = lastSeen[address];
        if (existing == null || when.isAfter(existing)) {
          lastSeen[address] = when;
        }
      }
    }
    final ranked = counts.keys.toList()
      ..sort((a, b) => counts[b]!.compareTo(counts[a]!));
    return [
      for (final address in ranked)
        MailCorrespondent(
          email: address,
          displayName: names[address] ?? address,
          messageCount: counts[address] ?? 0,
          lastSeen: lastSeen[address],
        ),
    ];
  }

  /// Consumer OAuth can set vacation; it cannot create forwarding addresses.
  Future<void> setVacation({
    required String newAddress,
    required bool enabled,
  }) async {
    final body = {
      'enableAutoReply': enabled,
      'responseSubject': "I've moved",
      'responseBodyPlainText': 'I have a new email address: $newAddress',
      'responseBodyHtml': '<p>I have a new email address: $newAddress</p>',
    };
    final response = await http.send(
      MailHttpRequest(
        method: 'PUT',
        url: 'https://gmail.googleapis.com/gmail/v1/users/me/settings/vacation',
        headers: _headers,
        body: jsonEncode(body),
      ),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw GmailException('vacation_failed', '${response.statusCode}');
    }
  }

  Future<void> sendMail({
    required String to,
    required String subject,
    required String bodyText,
    required String from,
  }) async {
    final raw = [
      'To: $to',
      'From: $from',
      'Subject: $subject',
      'Content-Type: text/plain; charset=utf-8',
      '',
      bodyText,
    ].join('\r\n');
    final encoded = base64Url.encode(utf8.encode(raw)).replaceAll('=', '');
    final response = await http.send(
      MailHttpRequest(
        method: 'POST',
        url: 'https://gmail.googleapis.com/gmail/v1/users/me/messages/send',
        headers: _headers,
        body: jsonEncode({'raw': encoded}),
      ),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw GmailException('send_failed', '${response.statusCode}');
    }
  }

  (String, String)? _fromHeader(Map<String, Object?> payload) {
    final payloadMap = payload['payload'];
    if (payloadMap is! Map) return null;
    final headers = payloadMap['headers'];
    if (headers is! List) return null;
    for (final header in headers) {
      if (header is! Map) continue;
      if ((header['name'] as String?)?.toLowerCase() != 'from') continue;
      final value = header['value'] as String? ?? '';
      final match = RegExp(r'(?:"?([^"]*)"?\s)?<?([^>]+@[^>]+)>?').firstMatch(value);
      if (match == null) return null;
      final email = (match.group(2) ?? '').trim().toLowerCase();
      final name = (match.group(1) ?? email).trim();
      if (email.isEmpty) return null;
      return (email, name);
    }
    return null;
  }
}

class GmailException implements Exception {
  const GmailException(this.code, [this.detail = '']);
  final String code;
  final String detail;
  @override
  String toString() => detail.isEmpty ? code : '$code: $detail';
}
