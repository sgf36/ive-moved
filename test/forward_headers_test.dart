import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/mail/forward_headers.dart';
import 'package:ive_moved/mail/graph_client.dart';
import 'package:ive_moved/mail/http_client.dart';
import 'package:ive_moved/mail/inventory.dart';

void main() {
  const leaving = 'alex@oldmail.example';
  const arriving = 'alex@newmail.example';

  test('Gmail-style auto-forward keeps original To and X-Forwarded-To', () {
    final bag = headerBagFromMap({
      'from': 'Jane Doe <jane.doe@gmail.com>',
      'to': 'Alex <alex@oldmail.example>',
      'delivered-to': arriving,
      'x-forwarded-to': arriving,
      'x-forwarded-for': leaving,
    });
    expect(
      isForwardedOriginallyToLeaving(
        headers: bag,
        leavingEmail: leaving,
        arrivingEmail: arriving,
      ),
      isTrue,
    );
    expect(bag.fromMailbox()?.$1, 'jane.doe@gmail.com');
  });

  test('Exchange rewrite still matches X-Original-To', () {
    final bag = headerBagFromMap({
      'from': 'richard.huffaker@quo.com',
      'to': arriving,
      'x-original-to': leaving,
    });
    expect(
      isForwardedOriginallyToLeaving(
        headers: bag,
        leavingEmail: leaving,
        arrivingEmail: arriving,
      ),
      isTrue,
    );
  });

  test('Received for old address counts when To was rewritten', () {
    final bag = headerBagFromMap({
      'from': 'Pat Friend <pat.friend@icloud.com>',
      'to': arriving,
      'received':
          'from mx.oldmail.example (mx.oldmail.example [192.0.2.10]) '
          'for <alex@oldmail.example>; Mon, 21 Dec 2026 12:00:00 +0000',
    });
    expect(
      isForwardedOriginallyToLeaving(
        headers: bag,
        leavingEmail: leaving,
        arrivingEmail: arriving,
      ),
      isTrue,
    );
  });

  test('learned header pattern still falls back to a full header check', () {
    final pattern = ForwardHeaderPattern();
    final first = headerBagFromMap({
      'from': 'Jane Doe <jane.doe@gmail.com>',
      'to': arriving,
      'x-original-to': leaving,
    });
    expect(
      pattern.matches(
        headers: first,
        leavingEmail: leaving,
        arrivingEmail: arriving,
      ),
      isTrue,
    );
    expect(pattern.names, contains('x-original-to'));
    final later = headerBagFromMap({
      'from': 'Pat Friend <pat.friend@icloud.com>',
      'to': arriving,
      'received':
          'from mx.oldmail.example (mx.oldmail.example [192.0.2.10]) '
          'for <alex@oldmail.example>; Mon, 21 Dec 2026 12:00:00 +0000',
    });
    expect(
      pattern.matches(
        headers: later,
        leavingEmail: leaving,
        arrivingEmail: arriving,
      ),
      isTrue,
    );
  });

  test('mail sent only to the new address is not a forward from the old one', () {
    final bag = headerBagFromMap({
      'from': 'Jane Doe <jane.doe@gmail.com>',
      'to': arriving,
      'delivered-to': arriving,
    });
    expect(
      isForwardedOriginallyToLeaving(
        headers: bag,
        leavingEmail: leaving,
        arrivingEmail: arriving,
      ),
      isFalse,
    );
  });

  test('manual self-forward from the old address is skipped', () {
    final bag = headerBagFromMap({
      'from': leaving,
      'to': arriving,
      'subject': 'Fwd: Hello',
    });
    expect(
      isForwardedOriginallyToLeaving(
        headers: bag,
        leavingEmail: leaving,
        arrivingEmail: arriving,
      ),
      isFalse,
    );
  });

  test('shouldScanForwardedHeaders only on the arriving mailbox', () {
    expect(
      shouldScanForwardedHeaders(
        mailboxEmail: arriving,
        leavingEmail: leaving,
        arrivingEmail: arriving,
        alreadyForwards: true,
      ),
      isTrue,
    );
    expect(
      shouldScanForwardedHeaders(
        mailboxEmail: leaving,
        leavingEmail: leaving,
        arrivingEmail: arriving,
        alreadyForwards: true,
      ),
      isFalse,
    );
    expect(
      shouldScanForwardedHeaders(
        mailboxEmail: 'other@example.com',
        leavingEmail: leaving,
        arrivingEmail: arriving,
        alreadyForwards: true,
      ),
      isFalse,
    );
    expect(
      shouldScanForwardedHeaders(
        mailboxEmail: 'spencer@newmail.example',
        leavingEmail: leaving,
        arrivingEmail: arriving,
        alreadyForwards: true,
      ),
      isFalse,
    );
    expect(
      shouldScanForwardedHeaders(
        mailboxEmail: 'spencer@newmail.example',
        leavingEmail: leaving,
        arrivingEmail: arriving,
        alreadyForwards: true,
        aliases: const {'spencer@newmail.example': 'arriving'},
      ),
      isTrue,
    );
  });

  test('header mining stays off until the user says forwarding is on', () {
    expect(
      shouldScanForwardedHeaders(
        mailboxEmail: arriving,
        leavingEmail: leaving,
        arrivingEmail: arriving,
      ),
      isFalse,
    );
    expect(
      shouldScanForwardedHeaders(
        mailboxEmail: arriving,
        leavingEmail: leaving,
        arrivingEmail: arriving,
        alreadyForwards: false,
      ),
      isFalse,
    );
  });

  test('mergeCorrespondents sums counts and keeps the later lastSeen', () {
    final merged = mergeCorrespondents([
      MailCorrespondent(
        email: 'Jane.Doe@gmail.com',
        displayName: 'Jane',
        messageCount: 2,
        lastSeen: DateTime.utc(2026, 12, 1),
      ),
      MailCorrespondent(
        email: 'jane.doe@gmail.com',
        displayName: 'Jane Doe',
        messageCount: 3,
        lastSeen: DateTime.utc(2026, 12, 20),
      ),
    ]);
    expect(merged, hasLength(1));
    expect(merged.single.messageCount, 5);
    expect(merged.single.lastSeen, DateTime.utc(2026, 12, 20));
    expect(merged.single.displayName, 'Jane Doe');
  });

  test('Graph forwarded scan requests headers and keeps original senders',
      () async {
    final http = _ScriptedMailHttp([
      MailHttpResponse(
        statusCode: 200,
        body: '''
{"value":[
  {"from":{"emailAddress":{"address":"jane.doe@gmail.com","name":"Jane Doe"}},
   "toRecipients":[{"emailAddress":{"address":"$arriving"}}],
   "internetMessageHeaders":[
     {"name":"X-Original-To","value":"$leaving"},
     {"name":"To","value":"$leaving"}
   ],
   "receivedDateTime":"2026-12-20T12:00:00Z"},
  {"id":"msg-shop",
   "from":{"emailAddress":{"address":"shop@store.example","name":"Shop"}},
   "toRecipients":[{"emailAddress":{"address":"$arriving"}}],
   "internetMessageHeaders":[{"name":"To","value":"$arriving"}],
   "receivedDateTime":"2026-12-19T12:00:00Z"}
]}
''',
      ),
      MailHttpResponse(
        statusCode: 200,
        body: '''
{"id":"msg-shop",
 "from":{"emailAddress":{"address":"shop@store.example","name":"Shop"}},
 "toRecipients":[{"emailAddress":{"address":"$arriving"}}],
 "internetMessageHeaders":[{"name":"To","value":"$arriving"}],
 "receivedDateTime":"2026-12-19T12:00:00Z"}
''',
      ),
    ]);
    final client = GraphClient(http: http, accessToken: 'tok');
    final rows = await client.listRecentCorrespondents(
      originallyTo: leaving,
      deliveredTo: arriving,
    );
    expect(http.urls.first.contains('internetMessageHeaders'), isTrue);
    expect(http.urls.first.contains('/me/messages'), isTrue);
    expect(http.urls.first.contains('/mailFolders/'), isFalse);
    expect(http.urls.first.contains('\$search='), isFalse);
    expect(rows, hasLength(1));
    expect(rows.single.email, 'jane.doe@gmail.com');
    expect(rows.single.messageCount, 1);
  });

  test('Graph forwarded scan fetches headers when the list omits them',
      () async {
    final http = _ScriptedMailHttp([
      MailHttpResponse(
        statusCode: 200,
        body: '''
{"value":[
  {"id":"msg-jane",
   "from":{"emailAddress":{"address":"jane.doe@gmail.com","name":"Jane Doe"}},
   "toRecipients":[{"emailAddress":{"address":"$arriving"}}],
   "receivedDateTime":"2026-12-20T12:00:00Z"},
  {"id":"msg-shop",
   "from":{"emailAddress":{"address":"shop@store.example","name":"Shop"}},
   "toRecipients":[{"emailAddress":{"address":"$arriving"}}],
   "receivedDateTime":"2026-12-19T12:00:00Z"}
]}
''',
      ),
      MailHttpResponse(
        statusCode: 200,
        body: '''
{"id":"msg-jane",
 "from":{"emailAddress":{"address":"jane.doe@gmail.com","name":"Jane Doe"}},
 "toRecipients":[{"emailAddress":{"address":"$arriving"}}],
 "internetMessageHeaders":[
   {"name":"X-Original-To","value":"$leaving"},
   {"name":"To","value":"$leaving"}
 ],
 "receivedDateTime":"2026-12-20T12:00:00Z"}
''',
      ),
      MailHttpResponse(
        statusCode: 200,
        body: '''
{"id":"msg-shop",
 "from":{"emailAddress":{"address":"shop@store.example","name":"Shop"}},
 "toRecipients":[{"emailAddress":{"address":"$arriving"}}],
 "internetMessageHeaders":[{"name":"To","value":"$arriving"}],
 "receivedDateTime":"2026-12-19T12:00:00Z"}
''',
      ),
    ]);
    final client = GraphClient(http: http, accessToken: 'tok');
    final rows = await client.listRecentCorrespondents(
      originallyTo: leaving,
      deliveredTo: arriving,
    );
    expect(http.urls, hasLength(3));
    expect(http.urls[1].contains('/me/messages/msg-jane'), isTrue);
    expect(http.urls[2].contains('/me/messages/msg-shop'), isTrue);
    expect(rows, hasLength(1));
    expect(rows.single.email, 'jane.doe@gmail.com');
  });

  test('Graph forwarded scan follows the next page of recent mail', () async {
    final http = _ScriptedMailHttp([
      MailHttpResponse(
        statusCode: 200,
        body: '''
{"value":[
  {"id":"msg-shop",
   "from":{"emailAddress":{"address":"shop@store.example","name":"Shop"}},
   "toRecipients":[{"emailAddress":{"address":"$arriving"}}],
   "internetMessageHeaders":[{"name":"To","value":"$arriving"}],
   "receivedDateTime":"2026-12-19T12:00:00Z"}
],
 "@odata.nextLink":"https://graph.microsoft.com/v1.0/me/messages?\$skiptoken=page2"}
''',
      ),
      MailHttpResponse(
        statusCode: 200,
        body: '''
{"id":"msg-shop",
 "from":{"emailAddress":{"address":"shop@store.example","name":"Shop"}},
 "toRecipients":[{"emailAddress":{"address":"$arriving"}}],
 "internetMessageHeaders":[{"name":"To","value":"$arriving"}],
 "receivedDateTime":"2026-12-19T12:00:00Z"}
''',
      ),
      MailHttpResponse(
        statusCode: 200,
        body: '''
{"value":[
  {"id":"msg-jane",
   "from":{"emailAddress":{"address":"jane.doe@gmail.com","name":"Jane Doe"}},
   "toRecipients":[{"emailAddress":{"address":"$arriving"}}],
   "internetMessageHeaders":[
     {"name":"X-Original-To","value":"$leaving"},
     {"name":"To","value":"$leaving"}
   ],
   "receivedDateTime":"2026-12-20T12:00:00Z"}
]}
''',
      ),
    ]);
    final client = GraphClient(http: http, accessToken: 'tok');
    final rows = await client.listRecentCorrespondents(
      originallyTo: leaving,
      deliveredTo: arriving,
    );
    expect(http.urls.any((url) => url.contains('skiptoken=page2')), isTrue);
    expect(rows, hasLength(1));
    expect(rows.single.email, 'jane.doe@gmail.com');
  });

  test('Graph inventory reports live message progress', () async {
    final ticks = <int>[];
    final http = _ScriptedMailHttp([
      const MailHttpResponse(
        statusCode: 200,
        body: '''
{"value":[
  {"from":{"emailAddress":{"address":"jane.doe@gmail.com","name":"Jane Doe"}},
   "receivedDateTime":"2026-12-20T12:00:00Z"},
  {"from":{"emailAddress":{"address":"pat.friend@icloud.com","name":"Pat"}},
   "receivedDateTime":"2026-12-19T12:00:00Z"}
]}
''',
      ),
    ]);
    final client = GraphClient(http: http, accessToken: 'tok');
    await client.listRecentCorrespondents(
      mailbox: 'me@outlook.com',
      onProgress: (tick) => ticks.add(tick.done),
    );
    expect(ticks, [1, 2]);
  });
}

class _ScriptedMailHttp implements MailHttp {
  _ScriptedMailHttp(this._responses);

  final List<MailHttpResponse> _responses;
  final urls = <String>[];
  var _i = 0;

  @override
  Future<MailHttpResponse> send(MailHttpRequest request) async {
    urls.add(request.url);
    if (_i >= _responses.length) {
      return const MailHttpResponse(statusCode: 500, body: '');
    }
    return _responses[_i++];
  }
}
