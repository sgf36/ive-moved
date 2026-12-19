import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/mail/oauth_flow.dart';

void main() {
  test('classifyOauthDenial detects admin consent', () {
    expect(
      classifyOauthDenial(
        error: 'access_denied',
        description: 'AADSTS65001: The user or administrator has not consented',
      ),
      'admin_consent',
    );
    expect(
      classifyOauthDenial(
        error: 'access_denied',
        description: 'Approval required',
      ),
      'admin_consent',
    );
    expect(
      classifyOauthDenial(error: 'consent_required'),
      'admin_consent',
    );
  });

  test('classifyOauthDenial keeps casual cancel as denied', () {
    expect(
      classifyOauthDenial(
        error: 'access_denied',
        subcode: 'cancel',
      ),
      'denied',
    );
  });
}
