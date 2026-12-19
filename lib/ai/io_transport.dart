import 'dart:convert';
import 'dart:io';

import 'package:ive_moved/ai/transport.dart';

/// Production transport using dart:io. Tests inject a fake instead.
class IoAiTransport implements AiTransport {
  @override
  Future<AiHttpResponse> send(AiHttpRequest request) async {
    final client = HttpClient();
    try {
      final httpRequest =
          await client.openUrl(request.method, Uri.parse(request.url));
      request.headers.forEach(httpRequest.headers.set);
      if (request.body != null) {
        final bytes = utf8.encode(request.body!);
        httpRequest.contentLength = bytes.length;
        httpRequest.add(bytes);
      }
      final response = await httpRequest.close();
      final body = await response.transform(utf8.decoder).join();
      return AiHttpResponse(statusCode: response.statusCode, body: body);
    } finally {
      client.close(force: true);
    }
  }
}
