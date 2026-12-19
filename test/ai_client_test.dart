import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/ai/client.dart';
import 'package:ive_moved/ai/key_store.dart';
import 'package:ive_moved/ai/transport.dart';
import 'package:ive_moved/models.dart';
import 'package:ive_moved/store.dart';

class RecordingTransport implements AiTransport {
  AiHttpRequest? last;
  AiHttpResponse next = const AiHttpResponse(
    statusCode: 200,
    body: '{"choices":[{"message":{"content":"{\\"path\\":\\"/email\\",\\"steps\\":[\\"Open\\"],\\"summary\\":\\"ok\\"}"}}]}',
  );

  @override
  Future<AiHttpResponse> send(AiHttpRequest request) async {
    last = request;
    return next;
  }
}

void main() {
  test('OpenAI-compatible sends Authorization Bearer', () async {
    final transport = RecordingTransport();
    final client = AiClient(transport: transport);
    await client.suggestSteps(
      settings: const AiSettings(
        providerId: 'openai',
        apiKey: 'sk-test',
      ),
      host: 'example.com',
    );
    expect(transport.last!.headers['Authorization'], 'Bearer sk-test');
    expect(transport.last!.url, contains('api.openai.com'));
  });

  test('Anthropic sends x-api-key and anthropic-version', () async {
    final transport = RecordingTransport()
      ..next = const AiHttpResponse(
        statusCode: 200,
        body:
            '{"content":[{"type":"text","text":"{\\"path\\":\\"/a\\",\\"steps\\":[],\\"summary\\":\\"\\"}"}]}',
      );
    final client = AiClient(transport: transport);
    await client.suggestSteps(
      settings: const AiSettings(
        providerId: 'anthropic',
        apiKey: 'ant-key',
      ),
      host: 'example.com',
    );
    expect(transport.last!.headers['x-api-key'], 'ant-key');
    expect(transport.last!.headers['anthropic-version'], '2023-06-01');
  });

  test('Gemini sends x-goog-api-key header', () async {
    final transport = RecordingTransport()
      ..next = const AiHttpResponse(
        statusCode: 200,
        body:
            '{"candidates":[{"content":{"parts":[{"text":"{\\"path\\":\\"/g\\",\\"steps\\":[],\\"summary\\":\\"\\"}"}]}}]}',
      );
    final client = AiClient(transport: transport);
    await client.suggestSteps(
      settings: const AiSettings(
        providerId: 'gemini',
        apiKey: 'gem-key',
      ),
      host: 'example.com',
    );
    expect(transport.last!.headers['x-goog-api-key'], 'gem-key');
  });

  test('custom base URL is used', () async {
    final transport = RecordingTransport();
    final client = AiClient(transport: transport);
    await client.suggestSteps(
      settings: const AiSettings(
        providerId: 'custom',
        apiKey: 'k',
        baseUrl: 'https://llm.example.net/v1',
      ),
      host: 'example.com',
    );
    expect(transport.last!.url, 'https://llm.example.net/v1/chat/completions');
    expect(transport.last!.headers['Authorization'], 'Bearer k');
  });

  test('prompt rejects email addresses', () async {
    final client = AiClient(transport: RecordingTransport());
    expect(
      () => client.suggestSteps(
        settings: const AiSettings(apiKey: 'k'),
        host: 'user@example.com',
      ),
      throwsA(isA<AiClientException>()),
    );
  });

  test('prompt body does not include email', () async {
    final transport = RecordingTransport();
    final client = AiClient(transport: transport);
    await client.suggestSteps(
      settings: const AiSettings(apiKey: 'secret-key'),
      host: 'github.com',
      inventoryHosts: const ['gitlab.com'],
    );
    final body = transport.last!.body!;
    expect(body.contains('@'), isFalse);
    expect(body.contains('secret-key'), isFalse);
    expect(body, contains('github.com'));
  });

  test('key and email stay out of moves.json and playbook', () async {
    const key = 'super-secret-key-xyz';
    const email = 'old@school.edu';
    final store = MemoryStore();
    final keys = MemoryAiKeyStore(
      const AiSettings(providerId: 'openai', apiKey: key),
    );
    await keys.save(keys.settings);

    final run = MigrationRun(
      id: 'm1',
      oldEmail: email,
      newEmail: 'new@example.com',
      startedOn: DateTime(2026, 12, 17),
      accounts: const [
        AccountItem(
          id: 'a0',
          name: 'GitHub',
          host: 'github.com',
          username: email,
          outcome: Outcome.changed,
          path: '/settings/emails',
          steps: ['Open settings'],
        ),
      ],
    );
    await store.save([run]);
    await store.savePlaybookCard(run.accounts.first.playbookCard());

    final movesJson = encodeMoves(store.runs);
    final playbookJson = jsonEncode(store.cards);
    final keyJson = jsonEncode((await keys.load()).toJson());

    expect(keyJson, contains(key));
    expect(movesJson, isNot(contains(key)));
    expect(playbookJson, isNot(contains(key)));
    expect(playbookJson, isNot(contains(email)));
    expect(playbookJson, isNot(contains('@')));
    expect(store.cards.first['result'], 'changed');
  });
}
