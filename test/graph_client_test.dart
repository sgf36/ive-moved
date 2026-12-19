import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/mail/graph_client.dart';
import 'package:ive_moved/mail/http_client.dart';

class _RecordingMailHttp implements MailHttp {
  MailHttpRequest? last;
  @override
  Future<MailHttpResponse> send(MailHttpRequest request) async {
    last = request;
    return const MailHttpResponse(
      statusCode: 200,
      body: '{"value":[]}',
    );
  }
}

void main() {
  test('Graph sends Bearer access token', () async {
    final http = _RecordingMailHttp();
    final client = GraphClient(http: http, accessToken: 'tok-123');
    await client.listRecentCorrespondents();
    expect(http.last!.headers['Authorization'], 'Bearer tok-123');
    expect(http.last!.url.contains('graph.microsoft.com'), isTrue);
  });
}
