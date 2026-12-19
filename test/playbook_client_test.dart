import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/ai/transport.dart';
import 'package:ive_moved/playbook/playbook_client.dart';

class _RecordingTransport implements AiTransport {
  AiHttpRequest? last;
  @override
  Future<AiHttpResponse> send(AiHttpRequest request) async {
    last = request;
    return const AiHttpResponse(statusCode: 200, body: '{"ok":true}');
  }
}

void main() {
  test('push is blocked when card contains @', () async {
    final client = PlaybookClient(
      transport: _RecordingTransport(),
      baseUrl: 'https://playbook.example',
    );
    final result = await client.pushCard({
      'host': 'example.com',
      'path': '/settings',
      'steps': ['email me@x.com'],
      'result': 'changed',
    });
    expect(result.ok, isFalse);
    expect(result.code, 'blocked');
  });

  test('push posts sanitized card when configured', () async {
    final transport = _RecordingTransport();
    final client = PlaybookClient(
      transport: transport,
      baseUrl: 'https://playbook.example/',
    );
    final result = await client.pushCard({
      'host': 'example.com',
      'path': '/settings/email',
      'steps': ['Open settings'],
      'result': 'changed',
    });
    expect(result.ok, isTrue);
    expect(transport.last!.url, 'https://playbook.example/v1/cards');
    expect(transport.last!.body!.contains('@'), isFalse);
  });

  test('empty base URL means not connected', () async {
    final client = PlaybookClient(
      transport: _RecordingTransport(),
      baseUrl: '',
    );
    final result = await client.pushCard({
      'host': 'example.com',
      'path': '/a',
      'steps': <String>[],
      'result': 'changed',
    });
    expect(result.code, 'not_connected');
  });

  test('lookup returns guidance only when present', () async {
    final transport = _GuidanceTransport();
    final client = PlaybookClient(
      transport: transport,
      baseUrl: 'https://playbook.example',
    );
    final hit = await client.lookup(host: 'example.com', path: '/settings');
    expect(hit?['path'], '/settings/email');
    expect(hit?['steps'], ['Open settings']);
    transport.body = '{"host":"example.com","guidance":null}';
    expect(await client.lookup(host: 'example.com', path: '/'), isNull);
  });
}

class _GuidanceTransport implements AiTransport {
  String body =
      '{"host":"example.com","path":"/settings","guidance":{"path":"/settings/email","steps":["Open settings"],"result":"changed","count":3}}';

  @override
  Future<AiHttpResponse> send(AiHttpRequest request) async {
    return AiHttpResponse(statusCode: 200, body: body);
  }
}
