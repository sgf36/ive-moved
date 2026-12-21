import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/mail/gmail_client.dart';
import 'package:ive_moved/mail/http_client.dart';

class _RecordingMailHttp implements MailHttp {
  final urls = <String>[];

  @override
  Future<MailHttpResponse> send(MailHttpRequest request) async {
    urls.add(request.url);
    return const MailHttpResponse(statusCode: 200, body: '{"messages":[]}');
  }
}

class _SendMailHttp implements MailHttp {
  MailHttpRequest? last;

  @override
  Future<MailHttpResponse> send(MailHttpRequest request) async {
    last = request;
    return const MailHttpResponse(statusCode: 200, body: '{}');
  }
}

void main() {
  test('Gmail send sets Reply-To to the new address', () async {
    final http = _SendMailHttp();
    final client = GmailClient(http: http, accessToken: 'tok');
    await client.sendMail(
      to: 'support@faa.gov',
      subject: 'Request',
      bodyText: 'Please update',
      from: 'alex@oldmail.example',
      replyTo: 'alex@newmail.example',
    );
    expect(http.last!.url.contains('/messages/send'), isTrue);
    final payload = jsonDecode(http.last!.body ?? '{}') as Map;
    final encoded = '${payload['raw']}';
    final padded = encoded.padRight((encoded.length + 3) ~/ 4 * 4, '=');
    final raw = utf8.decode(base64Url.decode(padded));
    expect(raw, contains('From: alex@oldmail.example'));
    expect(raw, contains('Reply-To: alex@newmail.example'));
  });

  test('Gmail inventory lists the whole mailbox, not Inbox alone', () async {
    final http = _RecordingMailHttp();
    final client = GmailClient(http: http, accessToken: 'tok');
    await client.listRecentCorrespondents();
    expect(http.urls, isNotEmpty);
    expect(http.urls.first.contains('/users/me/messages'), isTrue);
    expect(http.urls.first.contains('labelIds=INBOX'), isFalse);
    expect(http.urls.first.contains('in%3Ainbox'), isFalse);
  });

  test('Gmail forwarded header scan is mailbox-wide', () async {
    final http = _RecordingMailHttp();
    final client = GmailClient(http: http, accessToken: 'tok');
    await client.listRecentCorrespondents(
      originallyTo: 'alex@oldmail.example',
      deliveredTo: 'alex@newmail.example',
    );
    expect(http.urls.first.contains('/users/me/messages'), isTrue);
    expect(http.urls.first.contains('labelIds=INBOX'), isFalse);
    expect(http.urls.first.contains('q='), isFalse);
  });

  test('Gmail verification lookup is mailbox-wide', () async {
    final http = _RecordingMailHttp();
    final client = GmailClient(http: http, accessToken: 'tok');
    await client.listRecentMail(mailboxEmail: 'me@gmail.com');
    expect(http.urls.first.contains('/users/me/messages'), isTrue);
    expect(http.urls.first.contains('labelIds=INBOX'), isFalse);
  });
}
