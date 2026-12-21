import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/mail/graph_client.dart';
import 'package:ive_moved/mail/http_client.dart';

class _RecordingMailHttp implements MailHttp {
  MailHttpRequest? last;
  @override
  Future<MailHttpResponse> send(MailHttpRequest request) async {
    last = request;
    return const MailHttpResponse(statusCode: 200, body: '{"value":[]}');
  }
}

void main() {
  test('Graph sends Bearer access token', () async {
    final http = _RecordingMailHttp();
    final client = GraphClient(http: http, accessToken: 'tok-123');
    await client.listRecentCorrespondents();
    expect(http.last!.headers['Authorization'], 'Bearer tok-123');
    expect(http.last!.url.contains('graph.microsoft.com'), isTrue);
    expect(http.last!.url.contains('/me/messages'), isTrue);
    expect(http.last!.url.contains('/mailFolders/'), isFalse);
  });

  test('Graph send sets Reply-To to the new address', () async {
    final http = _RecordingMailHttp();
    final client = GraphClient(http: http, accessToken: 'tok-123');
    await client.sendMail(
      to: 'support@faa.gov',
      subject: 'Request',
      bodyText: 'Please update',
      from: 'alex@oldmail.example',
      replyTo: 'alex@newmail.example',
    );
    expect(http.last!.url.contains('/me/sendMail'), isTrue);
    expect(http.last!.body, contains('alex@oldmail.example'));
    expect(http.last!.body, contains('"from"'));
    expect(http.last!.body, contains('alex@newmail.example'));
    expect(http.last!.body, contains('replyTo'));
  });

  test('Graph verification lookup is mailbox-wide', () async {
    final http = _RecordingMailHttp();
    final client = GraphClient(http: http, accessToken: 'tok-123');
    await client.listRecentMail(mailboxEmail: 'me@outlook.com');
    expect(http.last!.url.contains('/me/messages'), isTrue);
    expect(http.last!.url.contains('/mailFolders/'), isFalse);
  });
}
