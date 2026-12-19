import 'dart:async';

import 'package:flutter/services.dart';

/// Custom-scheme OAuth return (`com.ivemoved.app://oauth/callback`) on iOS/Android.
///
/// Desktop still uses the loopback HTTP listener in [OAuthFlow].
class OAuthCallback {
  OAuthCallback._();

  static const channel = MethodChannel('com.ivemoved.app/oauth');
  static final StreamController<Uri> _incoming =
      StreamController<Uri>.broadcast();
  static bool _ready = false;

  static Stream<Uri> get uris {
    ensureInitialized();
    return _incoming.stream;
  }

  static void ensureInitialized() {
    if (_ready) return;
    _ready = true;
    channel.setMethodCallHandler((call) async {
      if (call.method == 'uri' && call.arguments is String) {
        _incoming.add(Uri.parse(call.arguments as String));
      }
    });
    scheduleMicrotask(_drainPending);
  }

  static Future<void> _drainPending() async {
    try {
      final pending = await channel.invokeMethod<String>('drain');
      if (pending != null && pending.isNotEmpty) {
        _incoming.add(Uri.parse(pending));
      }
    } on MissingPluginException {
      // Widget tests and desktop builds have no native handler.
    } on PlatformException {
      // Channel not ready yet; the next authorize() still listens live.
    }
  }

  static Future<void> openUrl(Uri url) async {
    ensureInitialized();
    try {
      await channel.invokeMethod<void>('open', url.toString());
    } on MissingPluginException {
      // Tests / host without the native side.
    }
  }
}
