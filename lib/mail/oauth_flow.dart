import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ive_moved/mail/http_client.dart';
import 'package:ive_moved/mail/oauth_callback.dart';
import 'package:ive_moved/mail/oauth_config.dart';
import 'package:ive_moved/mail/oauth_pkce.dart';
import 'package:ive_moved/mail/token_store.dart';
import 'package:ive_moved/platform/open_url.dart';

class OAuthException implements Exception {
  const OAuthException(this.code, [this.detail = '']);

  final String code;
  final String detail;

  @override
  String toString() => detail.isEmpty ? code : '$code: $detail';
}

Never _imapOnly() => throw const OAuthException('imap_only');

/// Classifies an OAuth denial from the loopback redirect query.
/// Work/school tenants often return access_denied when mail scopes need
/// admin approval — that is not a casual cancel.
String classifyOauthDenial({
  required String error,
  String? description,
  String? subcode,
}) {
  final blob =
      '$error ${description ?? ''} ${subcode ?? ''}'.toLowerCase();
  if (blob.contains('admin_consent') ||
      blob.contains('consent_required') ||
      blob.contains('aadsts65001') ||
      blob.contains('aadsts90094') ||
      blob.contains('aadsts50020') ||
      blob.contains('approval_required') ||
      blob.contains('approval required') ||
      blob.contains('needadmin') ||
      blob.contains('need admin')) {
    return 'admin_consent';
  }
  return 'denied';
}

/// Completes an authorization-code wait from either loopback or a custom scheme.
void completeOauthRedirect({
  required Map<String, String> params,
  required String expectedState,
  required Completer<String> completer,
}) {
  if (completer.isCompleted) return;
  if (params['state'] != expectedState) {
    completer.completeError(const OAuthException('state_mismatch'));
    return;
  }
  final error = params['error'];
  if (error != null) {
    final description = params['error_description'] ?? '';
    final subcode = params['error_subcode'] ?? '';
    final code = classifyOauthDenial(
      error: error,
      description: description,
      subcode: subcode,
    );
    completer.completeError(
      OAuthException(code, description.isEmpty ? error : description),
    );
    return;
  }
  final code = params['code'];
  if (code == null || code.isEmpty) {
    completer.completeError(const OAuthException('missing_code'));
    return;
  }
  completer.complete(code);
}

/// PKCE authorization-code flow. Desktop uses loopback HTTP; iOS/Android use
/// `com.ivemoved.app://oauth/callback`.
class OAuthFlow {
  OAuthFlow({
    required this.config,
    required this.http,
    this.openUrl = openExternalUrl,
  });

  final OAuthConfig config;
  final MailHttp http;
  final Future<void> Function(Uri url) openUrl;

  Future<MailTokens> authorize(MailProvider provider) async {
    if (!provider.usesOAuth) _imapOnly();
    if (!config.configuredFor(provider)) {
      throw const OAuthException('not_configured');
    }
    final pkce = PkcePair.generate();
    final state = randomState();
    final authUrl = _authorizeUrl(provider, pkce.challenge, state);
    // Bind / listen before opening the browser, and keep the listener alive
    // through consent (publisher-verification / MFA can take a while).
    final pending = Completer<String>();
    HttpServer? server;
    StreamSubscription<Uri>? appSub;
    try {
      if (config.usesAppCallback) {
        OAuthCallback.ensureInitialized();
        appSub = OAuthCallback.uris.listen((uri) {
          completeOauthRedirect(
            params: uri.queryParameters,
            expectedState: state,
            completer: pending,
          );
        });
      } else {
        server = await _listenForCode(state, pending);
      }
      await openUrl(authUrl);
      final received = await pending.future.timeout(
        const Duration(minutes: 15),
        onTimeout: () => throw const OAuthException('timeout'),
      );
      return await _exchange(provider, received, pkce.verifier);
    } finally {
      await appSub?.cancel();
      await server?.close(force: true);
    }
  }

  Future<MailTokens> refresh(MailTokens tokens) async {
    if (!tokens.provider.usesOAuth) return tokens;
    if (!config.configuredFor(tokens.provider)) {
      throw const OAuthException('not_configured');
    }
    final tokenUrl = switch (tokens.provider) {
      MailProvider.microsoft =>
        'https://login.microsoftonline.com/common/oauth2/v2.0/token',
      MailProvider.google => 'https://oauth2.googleapis.com/token',
      _ => _imapOnly(),
    };
    final clientId = config.clientIdFor(tokens.provider);
    if (clientId.isEmpty) _imapOnly();
    final response = await http.send(
      MailHttpRequest(
        method: 'POST',
        url: tokenUrl,
        headers: const {
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: _form({
          'client_id': clientId,
          'grant_type': 'refresh_token',
          'refresh_token': tokens.refreshToken,
          if (tokens.provider == MailProvider.microsoft)
            'scope': microsoftScopes.join(' '),
          if (tokens.provider == MailProvider.google)
            'scope': googleScopes.join(' '),
        }),
      ),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw OAuthException('refresh_failed', '${response.statusCode}');
    }
    final json = jsonDecode(response.body) as Map<String, Object?>;
    final access = json['access_token'] as String? ?? '';
    final refresh = json['refresh_token'] as String? ?? tokens.refreshToken;
    final expiresIn = (json['expires_in'] as num?)?.toInt() ?? 3600;
    return tokens.copyWith(
      accessToken: access,
      refreshToken: refresh,
      expiresAt: DateTime.now().add(Duration(seconds: expiresIn)),
    );
  }

  Uri _authorizeUrl(MailProvider provider, String challenge, String state) {
    return switch (provider) {
      MailProvider.microsoft => Uri.https(
          'login.microsoftonline.com',
          '/common/oauth2/v2.0/authorize',
          {
            'client_id': config.clientIdFor(MailProvider.microsoft),
            'response_type': 'code',
            'redirect_uri': config.redirectUri.toString(),
            'response_mode': 'query',
            'scope': microsoftScopes.join(' '),
            'state': state,
            'code_challenge': challenge,
            'code_challenge_method': 'S256',
            // Always allow picking another work/school or personal inbox.
            'prompt': 'select_account',
          },
        ),
      MailProvider.google => Uri.https(
          'accounts.google.com',
          '/o/oauth2/v2/auth',
          {
            'client_id': config.clientIdFor(MailProvider.google),
            'response_type': 'code',
            'redirect_uri': config.redirectUri.toString(),
            'scope': googleScopes.join(' '),
            'state': state,
            'code_challenge': challenge,
            'code_challenge_method': 'S256',
            'access_type': 'offline',
            // consent + account picker so a second Gmail can be linked.
            'prompt': 'consent select_account',
          },
        ),
      _ => _imapOnly(),
    };
  }

  Future<HttpServer> _listenForCode(
    String expectedState,
    Completer<String> completer,
  ) async {
    final server = await HttpServer.bind(
      InternetAddress.loopbackIPv4,
      config.redirectPort,
    );
    server.listen((request) async {
      try {
        final params = request.uri.queryParameters;
        final error = params['error'];
        final html = error != null &&
                classifyOauthDenial(
                      error: error,
                      description: params['error_description'],
                      subcode: params['error_subcode'],
                    ) ==
                    'admin_consent'
            ? '<!doctype html><html><body><p>Your school or work IT must approve this app. Close this tab and return to I\'ve Moved for what to do next.</p></body></html>'
            : error != null
                ? '<!doctype html><html><body><p>Authorization was denied. Close this tab and return to I\'ve Moved.</p></body></html>'
                : params['state'] != expectedState
                    ? '<!doctype html><html><body><p>Sign-in state did not match. Close this tab and try Connect again in I\'ve Moved.</p></body></html>'
                    : (params['code'] == null || params['code']!.isEmpty)
                        ? '<!doctype html><html><body><p>Missing authorization code. Close this tab and try Connect again in I\'ve Moved.</p></body></html>'
                        : '<!doctype html><html><body><p>Signed in. You can close this tab and return to I\'ve Moved.</p></body></html>';
        final failed = error != null ||
            params['state'] != expectedState ||
            params['code'] == null ||
            params['code']!.isEmpty;
        request.response
          ..statusCode = failed ? 400 : 200
          ..headers.contentType = ContentType.html
          ..write(html)
          ..close();
        completeOauthRedirect(
          params: params,
          expectedState: expectedState,
          completer: completer,
        );
      } catch (error, stack) {
        if (!completer.isCompleted) {
          completer.completeError(error, stack);
        }
      }
    });
    return server;
  }

  Future<MailTokens> _exchange(
    MailProvider provider,
    String code,
    String verifier,
  ) async {
    final tokenUrl = switch (provider) {
      MailProvider.microsoft =>
        'https://login.microsoftonline.com/common/oauth2/v2.0/token',
      MailProvider.google => 'https://oauth2.googleapis.com/token',
      _ => _imapOnly(),
    };
    final clientId = config.clientIdFor(provider);
    if (clientId.isEmpty) _imapOnly();
    final response = await http.send(
      MailHttpRequest(
        method: 'POST',
        url: tokenUrl,
        headers: const {
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: _form({
          'client_id': clientId,
          'grant_type': 'authorization_code',
          'code': code,
          'redirect_uri': config.redirectUri.toString(),
          'code_verifier': verifier,
          if (provider == MailProvider.microsoft)
            'scope': microsoftScopes.join(' '),
          if (provider == MailProvider.google) 'scope': googleScopes.join(' '),
        }),
      ),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw OAuthException('exchange_failed', '${response.statusCode}');
    }
    final json = jsonDecode(response.body) as Map<String, Object?>;
    final access = json['access_token'] as String? ?? '';
    final refresh = json['refresh_token'] as String? ?? '';
    final expiresIn = (json['expires_in'] as num?)?.toInt() ?? 3600;
    final email = await _resolveEmail(provider, access);
    return MailTokens(
      provider: provider,
      accessToken: access,
      refreshToken: refresh,
      expiresAt: DateTime.now().add(Duration(seconds: expiresIn)),
      accountEmail: email,
      scopes: switch (provider) {
        MailProvider.microsoft => microsoftScopes,
        MailProvider.google => googleScopes,
        _ => const [],
      },
    );
  }

  Future<String> _resolveEmail(MailProvider provider, String access) async {
    final url = switch (provider) {
      MailProvider.microsoft => 'https://graph.microsoft.com/v1.0/me',
      MailProvider.google => 'https://www.googleapis.com/oauth2/v2/userinfo',
      _ => _imapOnly(),
    };
    final response = await http.send(
      MailHttpRequest(
        method: 'GET',
        url: url,
        headers: {'Authorization': 'Bearer $access'},
      ),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) return '';
    final json = jsonDecode(response.body) as Map<String, Object?>;
    return (json['mail'] ?? json['userPrincipalName'] ?? json['email'])
            ?.toString() ??
        '';
  }

  static String _form(Map<String, String> fields) {
    return fields.entries
        .map(
          (e) =>
              '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}',
        )
        .join('&');
  }
}
