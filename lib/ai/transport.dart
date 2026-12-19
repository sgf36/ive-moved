/// Injectable HTTP transport so tests assert the request without a network.
abstract class AiTransport {
  Future<AiHttpResponse> send(AiHttpRequest request);
}

class AiHttpRequest {
  const AiHttpRequest({
    required this.method,
    required this.url,
    required this.headers,
    this.body,
  });

  final String method;
  final String url;
  final Map<String, String> headers;
  final String? body;
}

class AiHttpResponse {
  const AiHttpResponse({
    required this.statusCode,
    required this.body,
  });

  final int statusCode;
  final String body;
}
