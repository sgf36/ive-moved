import 'dart:convert';

import 'package:ive_moved/mail/forward_headers.dart';
import 'package:ive_moved/mail/http_client.dart';
import 'package:ive_moved/mail/inventory.dart';
import 'package:ive_moved/mail/verification_mail.dart';
import 'package:ive_moved/models.dart';
import 'package:ive_moved/work_progress.dart';

const _gmailForwardMetaHeaders = [
  'From',
  'To',
  'Cc',
  'Delivered-To',
  'X-Forwarded-To',
  'X-Forwarded-For',
  'X-Original-To',
  'Resent-To',
  'Resent-From',
  'Envelope-To',
  'X-Envelope-To',
  'Apparently-To',
  'X-Apparently-To',
  'X-Gmail-Original-To',
  'Received',
];

class GmailClient {
  GmailClient({required this.http, required this.accessToken});

  final MailHttp http;
  final String accessToken;

  Map<String, String> get _headers => {
    'Authorization': 'Bearer $accessToken',
    'Content-Type': 'application/json',
  };

  /// Mailbox-wide: no `labelIds=INBOX`, so Archive and custom labels are included.
  /// Spam and Trash stay out unless `includeSpamTrash` is set.
  Future<List<MailCorrespondent>> listRecentCorrespondents({
    int maxResults = 400,
    String? originallyTo,
    String? deliveredTo,
    String? mailbox,
    WorkProgressCallback? onProgress,
  }) async {
    final leaving = originallyTo?.trim() ?? '';
    final arriving = deliveredTo?.trim() ?? '';
    final filterForwarded = leaving.isNotEmpty && arriving.isNotEmpty;
    final cap = filterForwarded ? 1200 : maxResults;
    const pageSize = 100;
    final tally = CorrespondentAccumulator();
    final pattern = ForwardHeaderPattern();
    var seen = 0;
    String? pageToken;
    while (seen < cap) {
      final token = pageToken == null || pageToken.isEmpty
          ? ''
          : '&pageToken=${Uri.encodeQueryComponent(pageToken)}';
      final list = await http.send(
        MailHttpRequest(
          method: 'GET',
          url:
              'https://gmail.googleapis.com/gmail/v1/users/me/messages?maxResults=$pageSize$token',
          headers: _headers,
        ),
      );
      if (list.statusCode < 200 || list.statusCode >= 300) {
        throw GmailException('list_failed', '${list.statusCode}');
      }
      final decoded = jsonDecode(list.body) as Map<String, Object?>;
      final messages = decoded['messages'];
      if (messages is! List || messages.isEmpty) break;
      for (final item in messages) {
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
        final id = item['id'] as String?;
        if (id == null) continue;
        final meta = await http.send(
          MailHttpRequest(
            method: 'GET',
            url: _gmailMetaUrl(id, forwarded: filterForwarded),
            headers: _headers,
          ),
        );
        if (meta.statusCode < 200 || meta.statusCode >= 300) continue;
        final payload = jsonDecode(meta.body) as Map<String, Object?>;
        final bag = _headerBagFromGmail(payload);
        final from = bag.fromMailbox();
        if (from == null) continue;
        if (filterForwarded &&
            !pattern.matches(
              headers: bag,
              leavingEmail: leaving,
              arrivingEmail: arriving,
            )) {
          continue;
        }
        final internal = payload['internalDate'];
        final ms = internal is String
            ? int.tryParse(internal)
            : internal is int
            ? internal
            : null;
        final when = ms == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true).toLocal();
        tally.add(email: from.$1, displayName: from.$2, lastSeen: when);
      }
      final next = decoded['nextPageToken'];
      if (next is! String || next.isEmpty) break;
      pageToken = next;
    }
    return tally.ranked();
  }

  /// Mailbox-wide verification lookup, not Inbox alone.
  Future<List<RecentMail>> listRecentMail({
    required String mailboxEmail,
    int maxResults = 40,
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
    final rows = <RecentMail>[];
    for (final item in messages.take(maxResults)) {
      if (item is! Map) continue;
      final id = item['id'] as String?;
      if (id == null) continue;
      final meta = await http.send(
        MailHttpRequest(
          method: 'GET',
          url: _gmailMetaUrl(
            id,
            forwarded: false,
            extraHeaders: const ['Subject'],
          ),
          headers: _headers,
        ),
      );
      if (meta.statusCode < 200 || meta.statusCode >= 300) continue;
      final payload = jsonDecode(meta.body) as Map<String, Object?>;
      final bag = _headerBagFromGmail(payload);
      final from = bag.fromMailbox();
      if (from == null) continue;
      final internal = payload['internalDate'] as String?;
      DateTime? when;
      if (internal != null) {
        final millis = int.tryParse(internal);
        if (millis != null) {
          when = DateTime.fromMillisecondsSinceEpoch(millis).toLocal();
        }
      }
      rows.add(
        RecentMail(
          mailboxEmail: mailboxEmail,
          from: from.$1,
          subject: bag.values('subject').join(' '),
          preview: payload['snippet'] as String? ?? '',
          received: when,
        ),
      );
    }
    return rows;
  }

  String _gmailMetaUrl(
    String id, {
    required bool forwarded,
    List<String> extraHeaders = const [],
  }) {
    final names = [
      ...(forwarded ? _gmailForwardMetaHeaders : const ['From']),
      ...extraHeaders,
    ];
    final extra = [
      for (final name in names)
        'metadataHeaders=${Uri.encodeQueryComponent(name)}',
    ].join('&');
    return 'https://gmail.googleapis.com/gmail/v1/users/me/messages/'
        '$id?format=metadata&$extra';
  }

  HeaderBag _headerBagFromGmail(Map<String, Object?> payload) {
    final bag = HeaderBag();
    final payloadMap = payload['payload'];
    if (payloadMap is! Map) return bag;
    final headers = payloadMap['headers'];
    if (headers is! List) return bag;
    for (final header in headers) {
      if (header is! Map) continue;
      bag.add(
        header['name'] as String? ?? '',
        header['value'] as String? ?? '',
      );
    }
    return bag;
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
    String replyTo = '',
  }) async {
    final reply = safeReplyToAddress(replyTo);
    final raw = [
      'To: $to',
      'From: $from',
      if (reply != null) 'Reply-To: $reply',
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
}

class GmailException implements Exception {
  const GmailException(this.code, [this.detail = '']);
  final String code;
  final String detail;
  @override
  String toString() => detail.isEmpty ? code : '$code: $detail';
}
