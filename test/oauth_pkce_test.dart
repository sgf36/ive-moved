import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/mail/oauth_pkce.dart';

void main() {
  test('PKCE verifier and challenge are URL-safe', () {
    final pair = PkcePair.generate();
    expect(pair.verifier.contains('='), isFalse);
    expect(pair.challenge.contains('='), isFalse);
    expect(pair.verifier.length, greaterThan(20));
    expect(pair.challenge.length, greaterThan(20));
  });

  test('state is random and URL-safe', () {
    final a = randomState();
    final b = randomState();
    expect(a, isNot(equals(b)));
    expect(a.contains('='), isFalse);
  });
}
