import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:ive_moved/ai/key_store.dart';
import 'package:ive_moved/app.dart';
import 'package:ive_moved/app_config.dart';
import 'package:ive_moved/mail/oauth_callback.dart';
import 'package:ive_moved/store.dart';

/// Store screenshot / QA override. Examples: `es`, `zh_Hans`, `pt_BR`.
/// Pair with `IM_STORE_DIR` pointing at `packaging/store_fixture` so shots
/// never load the real profile.
Locale? localeFromEnvironment() {
  final raw = Platform.environment['IM_FORCE_LOCALE']?.trim();
  if (raw == null || raw.isEmpty) return null;
  final normalized = raw.replaceAll('-', '_');
  final parts = normalized.split('_');
  if (parts.length >= 2 &&
      (parts[1] == 'Hans' || parts[1] == 'Hant')) {
    return Locale.fromSubtags(
      languageCode: parts[0],
      scriptCode: parts[1],
    );
  }
  if (parts.length >= 2) {
    return Locale(parts[0], parts[1]);
  }
  return Locale(parts[0]);
}

String? screenshotStageFromEnvironment() {
  final raw = Platform.environment['IM_SCREENSHOT_STAGE']?.trim();
  if (raw == null || raw.isEmpty) return null;
  return raw;
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await prepareIveMovedDataDir();
  OAuthCallback.ensureInitialized();
  final stage = screenshotStageFromEnvironment();
  runApp(
    IveMovedApp(
      store: FileRunStore(),
      aiKeyStore: FileAiKeyStore(),
      config: AppConfig.fromEnvironment(),
      locale: localeFromEnvironment(),
      screenshotStage: stage,
      guidedStepsOpen: stage == 'purchase'
          ? false
          : (stage == null ? null : true),
      showDevelopmentNote: stage == null ? null : false,
      showStartupAnimation: Platform.environment['IM_FORCE_LOCALE'] == null &&
          stage == null,
    ),
  );
}
