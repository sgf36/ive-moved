import 'dart:convert';

import 'package:ive_moved/mail/http_client.dart';
import 'package:ive_moved/mail/inventory.dart';

class GraphClient {
  GraphClient({required this.http, required this.accessToken});

  final MailHttp http;
  final String accessToken;

  Map<String, String> get _headers => {
        'Authorization': 'Bearer $accessToken',
        'Content-Type': 'application/json',
      };

  Future<List<MailCorrespondent>> listRecentCorrespondents({
    int top = 120,
  }) async {
    final response = await http.send(
      MailHttpRequest(
        method: 'GET',
        url:
            'https://graph.microsoft.com/v1.0/me/messages?\$select=from,subject,receivedDateTime&\$top=$top&\$orderby=receivedDateTime%20desc',
        headers: _headers,
      ),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw GraphException('list_failed', '${response.statusCode}');
    }
    final json = jsonDecode(response.body) as Map<String, Object?>;
    final values = json['value'];
    if (values is! List) return const [];
    final counts = <String, int>{};
    final names = <String, String>{};
    final lastSeen = <String, DateTime>{};
    for (final item in values) {
      if (item is! Map) continue;
      final from = item['from'];
      if (from is! Map) continue;
      final emailAddress = from['emailAddress'];
      if (emailAddress is! Map) continue;
      final address =
          (emailAddress['address'] as String? ?? '').trim().toLowerCase();
      if (address.isEmpty ||
          address.contains('noreply') ||
          address.contains('no-reply')) {
        continue;
      }
      counts[address] = (counts[address] ?? 0) + 1;
      names[address] = emailAddress['name'] as String? ?? address;
      final received = DateTime.tryParse(
        item['receivedDateTime'] as String? ?? '',
      );
      if (received != null) {
        final existing = lastSeen[address];
        if (existing == null || received.isAfter(existing)) {
          lastSeen[address] = received.toLocal();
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

  Future<void> setAutomaticReply({
    required String newAddress,
    required bool enabled,
  }) async {
    final body = {
      'automaticRepliesSetting': {
        'status': enabled ? 'alwaysEnabled' : 'disabled',
        'externalAudience': 'all',
        'internalReplyMessage':
            '<p>I have a new email address: $newAddress</p>',
        'externalReplyMessage':
            '<p>I have a new email address: $newAddress</p>',
      },
    };
    final response = await http.send(
      MailHttpRequest(
        method: 'PATCH',
        url: 'https://graph.microsoft.com/v1.0/me/mailboxSettings',
        headers: _headers,
        body: jsonEncode(body),
      ),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw GraphException('auto_reply_failed', '${response.statusCode}');
    }
  }

  /// Creates an inbox rule that forwards to [newAddress]. May fail when tenant
  /// policy blocks external forwarding (NDR 5.7.520) — caller must handle.
  Future<void> createForwardRule({required String newAddress}) async {
    final body = {
      'displayName': "I've Moved forward",
      'sequence': 1,
      'isEnabled': true,
      'conditions': {
        'sentToMe': true,
      },
      'actions': {
        'forwardTo': [
          {
            'emailAddress': {'address': newAddress},
          },
        ],
      },
    };
    final response = await http.send(
      MailHttpRequest(
        method: 'POST',
        url:
            'https://graph.microsoft.com/v1.0/me/mailFolders/inbox/messageRules',
        headers: _headers,
        body: jsonEncode(body),
      ),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw GraphException('forward_rule_failed', '${response.statusCode}');
    }
  }

  Future<void> sendMail({
    required String to,
    required String subject,
    required String bodyText,
  }) async {
    final body = {
      'message': {
        'subject': subject,
        'body': {'contentType': 'Text', 'content': bodyText},
        'toRecipients': [
          {
            'emailAddress': {'address': to},
          },
        ],
      },
      'saveToSentItems': true,
    };
    final response = await http.send(
      MailHttpRequest(
        method: 'POST',
        url: 'https://graph.microsoft.com/v1.0/me/sendMail',
        headers: _headers,
        body: jsonEncode(body),
      ),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw GraphException('send_failed', '${response.statusCode}');
    }
  }
}

class GraphException implements Exception {
  const GraphException(this.code, [this.detail = '']);
  final String code;
  final String detail;
  @override
  String toString() => detail.isEmpty ? code : '$code: $detail';
}
