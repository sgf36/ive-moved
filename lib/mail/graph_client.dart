import 'dart:convert';

import 'package:ive_moved/mail/forward_headers.dart';
import 'package:ive_moved/mail/http_client.dart';
import 'package:ive_moved/mail/inventory.dart';
import 'package:ive_moved/mail/verification_mail.dart';
import 'package:ive_moved/models.dart';
import 'package:ive_moved/work_progress.dart';

class GraphClient {
  GraphClient({required this.http, required this.accessToken});

  final MailHttp http;
  final String accessToken;

  Map<String, String> get _headers => {
    'Authorization': 'Bearer $accessToken',
    'Content-Type': 'application/json',
  };

  /// Mailbox-wide: `/me/messages` covers every folder, not Inbox alone.
  /// Pages recent mail and, for forwards, fetches full headers when needed.
  Future<List<MailCorrespondent>> listRecentCorrespondents({
    int top = 600,
    String? originallyTo,
    String? deliveredTo,
    String? mailbox,
    WorkProgressCallback? onProgress,
  }) async {
    final leaving = originallyTo?.trim() ?? '';
    final arriving = deliveredTo?.trim() ?? '';
    final filterForwarded = leaving.isNotEmpty && arriving.isNotEmpty;
    final select = filterForwarded
        ? 'id,from,toRecipients,ccRecipients,internetMessageHeaders,receivedDateTime'
        : 'from,subject,receivedDateTime';
    final cap = filterForwarded ? 1500 : top;
    const pageSize = 100;
    final tally = CorrespondentAccumulator();
    final pattern = ForwardHeaderPattern();
    var seen = 0;
    var url =
        'https://graph.microsoft.com/v1.0/me/messages?\$select=$select&\$top=$pageSize&\$orderby=receivedDateTime%20desc';
    while (url.isNotEmpty && seen < cap) {
      final response = await http.send(
        MailHttpRequest(method: 'GET', url: url, headers: _headers),
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw GraphException('list_failed', '${response.statusCode}');
      }
      final json = jsonDecode(response.body) as Map<String, Object?>;
      final values = json['value'];
      if (values is! List) break;
      for (final item in values) {
        if (seen >= cap) break;
        seen += 1;
        onProgress?.call(
          WorkTick(
            phase: filterForwarded
                ? WorkPhase.readingHeaders
                : WorkPhase.readingMail,
            mailbox: mailbox,
            done: seen,
            total: cap,
          ),
        );
        if (item is! Map) continue;
        final from = item['from'];
        if (from is! Map) continue;
        final emailAddress = from['emailAddress'];
        if (emailAddress is! Map) continue;
        final address = (emailAddress['address'] as String? ?? '')
            .trim()
            .toLowerCase();
        if (address.isEmpty) continue;
        var payload = item;
        if (filterForwarded) {
          var bag = _headerBagFromGraph(payload);
          var matched = pattern.matches(
            headers: bag,
            leavingEmail: leaving,
            arrivingEmail: arriving,
          );
          if (!matched) {
            final detailed = await _graphMessageHeaders(
              payload['id'] as String? ?? '',
            );
            if (detailed == null) continue;
            payload = detailed;
            bag = _headerBagFromGraph(payload);
            matched = pattern.matches(
              headers: bag,
              leavingEmail: leaving,
              arrivingEmail: arriving,
            );
          }
          if (!matched) continue;
        }
        final received = DateTime.tryParse(
          payload['receivedDateTime'] as String? ??
              item['receivedDateTime'] as String? ??
              '',
        );
        tally.add(
          email: address,
          displayName: emailAddress['name'] as String? ?? address,
          lastSeen: received?.toLocal(),
        );
      }
      final next = json['@odata.nextLink'];
      url = next is String ? next : '';
    }
    return tally.ranked();
  }

  /// Graph list calls omit internetMessageHeaders. Fetch them per message.
  Future<Map<dynamic, dynamic>?> _graphMessageHeaders(String id) async {
    final trimmed = id.trim();
    if (trimmed.isEmpty) return null;
    final response = await http.send(
      MailHttpRequest(
        method: 'GET',
        url:
            'https://graph.microsoft.com/v1.0/me/messages/${Uri.encodeComponent(trimmed)}?\$select=from,toRecipients,ccRecipients,internetMessageHeaders,receivedDateTime',
        headers: _headers,
      ),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) return null;
    final decoded = jsonDecode(response.body);
    return decoded is Map ? decoded : null;
  }

  /// Mailbox-wide verification lookup, not Inbox alone.
  Future<List<RecentMail>> listRecentMail({
    required String mailboxEmail,
    int top = 40,
  }) async {
    final response = await http.send(
      MailHttpRequest(
        method: 'GET',
        url:
            'https://graph.microsoft.com/v1.0/me/messages?\$select=from,subject,bodyPreview,receivedDateTime&\$top=$top&\$orderby=receivedDateTime%20desc',
        headers: _headers,
      ),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw GraphException('list_failed', '${response.statusCode}');
    }
    final json = jsonDecode(response.body) as Map<String, Object?>;
    final values = json['value'];
    if (values is! List) return const [];
    final rows = <RecentMail>[];
    for (final item in values) {
      if (item is! Map) continue;
      final from = item['from'];
      var address = '';
      if (from is Map) {
        final emailAddress = from['emailAddress'];
        if (emailAddress is Map) {
          address = (emailAddress['address'] as String? ?? '')
              .trim()
              .toLowerCase();
        }
      }
      if (address.isEmpty) continue;
      final received = DateTime.tryParse(
        item['receivedDateTime'] as String? ?? '',
      );
      rows.add(
        RecentMail(
          mailboxEmail: mailboxEmail,
          from: address,
          subject: item['subject'] as String? ?? '',
          preview: item['bodyPreview'] as String? ?? '',
          received: received?.toLocal(),
        ),
      );
    }
    return rows;
  }

  HeaderBag _headerBagFromGraph(Map<dynamic, dynamic> item) {
    final bag = HeaderBag();
    void addRecipients(String field, String headerName) {
      final rows = item[field];
      if (rows is! List) return;
      for (final row in rows) {
        if (row is! Map) continue;
        final emailAddress = row['emailAddress'];
        if (emailAddress is! Map) continue;
        bag.add(headerName, emailAddress['address'] as String? ?? '');
      }
    }

    addRecipients('toRecipients', 'to');
    addRecipients('ccRecipients', 'cc');
    final from = item['from'];
    if (from is Map) {
      final emailAddress = from['emailAddress'];
      if (emailAddress is Map) {
        final address = emailAddress['address'] as String? ?? '';
        final name = emailAddress['name'] as String? ?? '';
        if (address.isNotEmpty) {
          bag.add('from', name.trim().isEmpty ? address : '$name <$address>');
        }
      }
    }
    final headers = item['internetMessageHeaders'];
    if (headers is List) {
      for (final header in headers) {
        if (header is! Map) continue;
        bag.add(
          header['name'] as String? ?? '',
          header['value'] as String? ?? '',
        );
      }
    }
    return bag;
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
      'conditions': {'sentToMe': true},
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
    String from = '',
    String replyTo = '',
  }) async {
    final reply = safeReplyToAddress(replyTo);
    final fromBox = from.trim();
    final body = {
      'message': {
        'subject': subject,
        'body': {'contentType': 'Text', 'content': bodyText},
        'toRecipients': [
          {
            'emailAddress': {'address': to},
          },
        ],
        if (fromBox.contains('@'))
          'from': {
            'emailAddress': {'address': fromBox},
          },
        if (reply != null)
          'replyTo': [
            {
              'emailAddress': {'address': reply},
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
