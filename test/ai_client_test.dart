import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/ai/client.dart';
import 'package:ive_moved/ai/key_store.dart';
import 'package:ive_moved/ai/providers.dart';
import 'package:ive_moved/ai/transport.dart';
import 'package:ive_moved/models.dart';
import 'package:ive_moved/store.dart';

class RecordingTransport implements AiTransport {
  AiHttpRequest? last;
  final requests = <AiHttpRequest>[];
  AiHttpResponse next = const AiHttpResponse(
    statusCode: 200,
    body:
        '{"choices":[{"message":{"content":"{\\"path\\":\\"/email\\",\\"steps\\":[\\"Open\\"],\\"summary\\":\\"ok\\"}"}}]}',
  );
  AiHttpResponse models = const AiHttpResponse(
    statusCode: 200,
    body:
        '{"data":[{"id":"test-model"},{"id":"auto"},{"id":"-"},{"id":"black-forest-labs/flux-1.1-pro"},{"id":"text-embedding-3-small"}]}',
  );
  AiHttpResponse Function(AiHttpRequest request)? respond;

  @override
  Future<AiHttpResponse> send(AiHttpRequest request) async {
    last = request;
    requests.add(request);
    if (respond != null) return respond!(request);
    if (request.method == 'GET') return models;
    return next;
  }
}

const _ready = AiSettings(
  providerId: 'openai',
  apiKey: 'sk-test',
  model: 'test-model',
);

void main() {
  test('OpenAI-compatible sends Authorization Bearer', () async {
    final transport = RecordingTransport();
    final client = AiClient(transport: transport);
    await client.suggestSteps(settings: _ready, host: 'example.com');
    expect(transport.last!.headers['Authorization'], 'Bearer sk-test');
    expect(transport.last!.url, contains('api.openai.com'));
    expect(transport.last!.body, isNot(contains('temperature')));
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
        model: 'test-model',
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
        model: 'test-model',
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
        model: 'test-model',
      ),
      host: 'example.com',
    );
    expect(transport.last!.url, 'https://llm.example.net/v1/chat/completions');
    expect(transport.last!.headers['Authorization'], 'Bearer k');
  });

  test(
    'researchChangeChannel classifies email vs web without user mailboxes',
    () async {
      final transport = RecordingTransport()
        ..next = const AiHttpResponse(
          statusCode: 200,
          body:
              '{"choices":[{"message":{"content":"{\\"channel\\":\\"email\\",\\"supportEmail\\":\\"support@bank.example\\",\\"path\\":\\"\\",\\"steps\\":[\\"Email support\\"]}"}}]}',
        );
      final client = AiClient(transport: transport);
      final hint = await client.researchChangeChannel(
        settings: const AiSettings(apiKey: 'k', model: 'test-model'),
        host: 'bank.example',
      );
      expect(hint.channel, ChangeChannel.email);
      expect(hint.supportEmail, 'support@bank.example');
      expect(transport.last!.body, isNot(contains('old@')));
      expect(transport.last!.body, isNot(contains('new@')));
      expect(
        () => client.researchChangeChannel(
          settings: const AiSettings(apiKey: 'k', model: 'test-model'),
          host: 'user@bank.example',
        ),
        throwsA(isA<AiClientException>()),
      );
    },
  );

  test('prompt rejects email addresses', () async {
    final client = AiClient(transport: RecordingTransport());
    expect(
      () => client.suggestSteps(
        settings: const AiSettings(apiKey: 'k', model: 'test-model'),
        host: 'user@example.com',
      ),
      throwsA(isA<AiClientException>()),
    );
  });

  test('prompt body does not include email', () async {
    final transport = RecordingTransport();
    final client = AiClient(transport: transport);
    await client.suggestSteps(
      settings: const AiSettings(apiKey: 'secret-key', model: 'test-model'),
      host: 'github.com',
      inventoryHosts: const ['gitlab.com'],
    );
    final body = transport.last!.body!;
    expect(body.contains('@'), isFalse);
    expect(body.contains('secret-key'), isFalse);
    expect(body, contains('github.com'));
  });

  test(
    'testConnection exercises suggestion and research without mailboxes',
    () async {
      final transport = RecordingTransport();
      final client = AiClient(transport: transport);
      final result = await client.testConnection(settings: _ready);
      expect(result.ok, isTrue);
      expect(transport.requests, hasLength(3));
      expect(transport.requests.first.method, 'GET');
      expect(transport.requests.first.url, contains('/models'));
      for (final request in transport.requests.skip(1)) {
        expect(request.body, contains('example.com'));
        expect(request.body, isNot(contains('@')));
        expect(request.body, isNot(contains('sk-test')));
        expect(request.headers['Authorization'], 'Bearer sk-test');
      }
      expect(transport.requests[1].body, contains('example.org'));
      expect(transport.requests.last.body, contains('channel'));
    },
  );

  test('testConnection fails when the key is missing', () async {
    final transport = RecordingTransport();
    final client = AiClient(transport: transport);
    final result = await client.testConnection(
      settings: const AiSettings(providerId: 'openai'),
    );
    expect(result.ok, isFalse);
    expect(result.detail, contains('API key'));
    expect(transport.requests, isEmpty);
  });

  test('testConnection fails when research cannot be parsed', () async {
    const ok = AiHttpResponse(
      statusCode: 200,
      body:
          '{"choices":[{"message":{"content":"{\\"path\\":\\"/email\\",\\"steps\\":[\\"Open\\"],\\"summary\\":\\"ok\\"}"}}]}',
    );
    final transport = RecordingTransport();
    transport.respond = (request) {
      if (request.method == 'GET') {
        return transport.models;
      }
      if (request.body!.contains('channel')) {
        return const AiHttpResponse(
          statusCode: 200,
          body: '{"choices":[{"message":{"content":"not json"}}]}',
        );
      }
      return ok;
    };
    final client = AiClient(transport: transport);
    final result = await client.testConnection(
      settings: const AiSettings(apiKey: 'k', model: 'test-model'),
    );
    expect(result.ok, isFalse);
    expect(result.detail, contains('Provider research failed'));
    expect(transport.requests, hasLength(3));
  });

  test('OpenAI-compatible chat retries a 400 with max_tokens', () async {
    var posts = 0;
    final transport = RecordingTransport();
    transport.respond = (request) {
      if (request.method != 'POST') return transport.models;
      posts += 1;
      if (posts == 1) {
        expect(request.body, isNot(contains('temperature')));
        expect(request.body, isNot(contains('max_tokens')));
        return const AiHttpResponse(
          statusCode: 400,
          body:
              '{"error":{"message":"claude-haiku-5-5 does not support non-default temperature"}}',
        );
      }
      expect(request.body, contains('max_tokens'));
      return transport.next;
    };
    final client = AiClient(transport: transport);
    final suggestion = await client.suggestSteps(
      settings: const AiSettings(
        providerId: 'cometapi',
        apiKey: 'ck-test',
        model: 'claude-haiku-5-5',
      ),
      host: 'example.com',
    );
    expect(suggestion.path, '/email');
    expect(posts, 2);
  });

  test('suggestSteps refuses an empty model instead of defaulting', () async {
    final client = AiClient(transport: RecordingTransport());
    expect(
      () => client.suggestSteps(
        settings: const AiSettings(apiKey: 'k'),
        host: 'example.com',
      ),
      throwsA(isA<AiClientException>()),
    );
  });

  test('listModels asks every supported provider and drops embeddings', () async {
    for (final provider in aiProviders) {
      final transport = RecordingTransport();
      if (provider.kind == AiProviderKind.anthropic) {
        transport.models = const AiHttpResponse(
          statusCode: 200,
          body: '{"data":[{"id":"claude-test"},{"id":"test-model"}]}',
        );
      } else if (provider.kind == AiProviderKind.gemini) {
        transport.models = const AiHttpResponse(
          statusCode: 200,
          body:
              '{"models":[{"name":"models/gemini-test","supportedGenerationMethods":["generateContent"]},{"name":"models/embed-only","supportedGenerationMethods":["embedContent"]}]}',
        );
      }
      final client = AiClient(transport: transport);
      final listed = await client.listModels(
        settings: AiSettings(
          providerId: provider.id,
          apiKey: 'k',
          baseUrl: provider.defaultBaseUrl.isEmpty
              ? 'https://llm.example.net/v1'
              : '',
        ),
      );
      expect(listed.providerId, provider.id);
      expect(listed.providerLabel, provider.label);
      expect(listed.models, isNot(contains('text-embedding-3-small')));
      expect(listed.models, isNot(contains('embed-only')));
      expect(listed.models, isNot(contains('-')));
      expect(listed.models, isNot(contains('black-forest-labs/flux-1.1-pro')));
      expect(listed.models, isNotEmpty);
      expect(transport.last!.method, 'GET');
      expect(transport.last!.url, contains('models'));
      switch (provider.kind) {
        case AiProviderKind.openaiCompatible:
          expect(transport.last!.headers['Authorization'], 'Bearer k');
        case AiProviderKind.anthropic:
          expect(transport.last!.url, contains('limit=1000'));
          expect(transport.last!.headers['x-api-key'], 'k');
        case AiProviderKind.gemini:
          expect(transport.last!.url, contains('pageSize=1000'));
          expect(transport.last!.headers['x-goog-api-key'], 'k');
      }
      if (provider.id == 'perplexity') {
        expect(
          transport.requests.first.url,
          'https://api.perplexity.ai/orchestrator/v1/models',
        );
      }
    }
  });

  test('listModels pages Anthropic and Gemini live catalogs', () async {
    final anthropic = RecordingTransport();
    anthropic.respond = (request) {
      if (request.url.contains('after_id=claude-a')) {
        return const AiHttpResponse(
          statusCode: 200,
          body: '{"data":[{"id":"claude-b"}],"has_more":false}',
        );
      }
      return const AiHttpResponse(
        statusCode: 200,
        body:
            '{"data":[{"id":"claude-a"}],"has_more":true,"last_id":"claude-a"}',
      );
    };
    final anthropicListed = await AiClient(transport: anthropic).listModels(
      settings: const AiSettings(providerId: 'anthropic', apiKey: 'k'),
    );
    expect(anthropicListed.models, ['claude-a', 'claude-b']);
    expect(anthropic.requests, hasLength(2));
    expect(anthropic.requests.last.url, contains('after_id=claude-a'));

    final gemini = RecordingTransport();
    gemini.respond = (request) {
      if (request.url.contains('pageToken=page-2')) {
        return const AiHttpResponse(
          statusCode: 200,
          body:
              '{"models":[{"name":"models/gemini-b","supportedGenerationMethods":["generateContent"]}]}',
        );
      }
      return const AiHttpResponse(
        statusCode: 200,
        body:
            '{"models":[{"name":"models/gemini-a","supportedGenerationMethods":["generateContent"]}],"nextPageToken":"page-2"}',
      );
    };
    final geminiListed = await AiClient(transport: gemini).listModels(
      settings: const AiSettings(providerId: 'gemini', apiKey: 'k'),
    );
    expect(geminiListed.models, ['gemini-a', 'gemini-b']);
    expect(gemini.requests, hasLength(2));
    expect(gemini.requests.last.url, contains('pageToken=page-2'));
  });

  test('listModels uses Azure and Perplexity live model endpoints', () async {
    final azure = RecordingTransport();
    azure.models = const AiHttpResponse(
      statusCode: 200,
      body:
          '{"data":[{"id":"gpt-chat","capabilities":{"chat_completion":true}},{"id":"curie","capabilities":{"chat_completion":false}}]}',
    );
    final azureListed = await AiClient(transport: azure).listModels(
      settings: const AiSettings(
        providerId: 'azure',
        apiKey: 'az-key',
        baseUrl: 'https://demo.openai.azure.com',
      ),
    );
    expect(azureListed.models, ['gpt-chat']);
    expect(
      azure.requests.first.url,
      'https://demo.openai.azure.com/openai/v1/models',
    );
    expect(azure.requests.first.headers['api-key'], 'az-key');

    final perplexity = RecordingTransport();
    perplexity.respond = (request) {
      if (request.url.endsWith('/models') &&
          !request.url.contains('/v1/models')) {
        return const AiHttpResponse(statusCode: 404, body: '{}');
      }
      return const AiHttpResponse(
        statusCode: 200,
        body: '{"data":[{"id":"perplexity/sonar"},{"id":"openai/gpt-live"}]}',
      );
    };
    final listed = await AiClient(transport: perplexity).listModels(
      settings: const AiSettings(
        providerId: 'perplexity',
        apiKey: 'p-key',
        baseUrl: 'https://api.perplexity.ai',
      ),
    );
    expect(listed.models, ['openai/gpt-live', 'perplexity/sonar']);
    expect(
      perplexity.requests.map((request) => request.url),
      contains('https://api.perplexity.ai/v1/models'),
    );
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
