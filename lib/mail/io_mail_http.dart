import 'dart:convert';
import 'dart:io';

import 'package:ive_moved/mail/http_client.dart';

class IoMailHttp implements MailHttp {
  @override
  Future<MailHttpResponse> send(MailHttpRequest request) async {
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
      final headers = <String, String>{};
      response.headers.forEach((name, values) {
        headers[name] = values.join(',');
      });
      return MailHttpResponse(
        statusCode: response.statusCode,
        body: body,
        headers: headers,
      );
    } finally {
      client.close(force: true);
    }
  }
}
