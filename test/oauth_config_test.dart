import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/mail/oauth_config.dart';
import 'package:ive_moved/mail/oauth_flow.dart';
import 'package:ive_moved/mail/token_store.dart';

void main() {
  test('desktop redirect is loopback', () {
    const config = OAuthConfig(
      microsoftClientId: 'ms',
      googleClientId: 'google',
      forceAppCallback: false,
    );
    expect(config.redirectUri.scheme, 'http');
    expect(config.redirectUri.host, '127.0.0.1');
    expect(config.redirectUri.port, 47831);
    expect(config.redirectUri.path, '/callback');
  });

  test('tablet redirect is the app URL scheme', () {
    const config = OAuthConfig(
      microsoftClientId: 'ms',
      googleClientId: 'google',
      forceAppCallback: true,
    );
    expect(config.usesAppCallback, isTrue);
    expect(config.redirectUri.toString(), 'com.ivemoved.app://oauth/callback');
  });

  test('Google tablet client id is used when set', () {
    const config = OAuthConfig(
      microsoftClientId: 'ms',
      googleClientId: 'desktop-google',
      googleIosClientId: 'ios-google',
      forceAppCallback: true,
    );
    expect(config.clientIdFor(MailProvider.google), 'ios-google');
    expect(config.clientIdFor(MailProvider.microsoft), 'ms');
  });

  test('completeOauthRedirect accepts a matching code', () async {
    final pending = Completer<String>();
    completeOauthRedirect(
      params: {'state': 'abc', 'code': 'tok'},
      expectedState: 'abc',
      completer: pending,
    );
    expect(await pending.future, 'tok');
  });

  test('completeOauthRedirect rejects a state mismatch', () async {
    final pending = Completer<String>();
    completeOauthRedirect(
      params: {'state': 'nope', 'code': 'tok'},
      expectedState: 'abc',
      completer: pending,
    );
    expect(pending.future, throwsA(isA<OAuthException>()));
  });
}
