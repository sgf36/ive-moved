/// Injectable HTTP for mailbox APIs (same pattern as AI transport).
abstract class MailHttp {
  Future<MailHttpResponse> send(MailHttpRequest request);
}

class MailHttpRequest {
  const MailHttpRequest({
    required this.method,
    required this.url,
    this.headers = const {},
    this.body,
  });

  final String method;
  final String url;
  final Map<String, String> headers;
  final String? body;
}

class MailHttpResponse {
  const MailHttpResponse({
    required this.statusCode,
    required this.body,
    this.headers = const {},
  });

  final int statusCode;
  final String body;
  final Map<String, String> headers;
}
