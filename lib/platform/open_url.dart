import 'dart:io';

import 'package:ive_moved/mail/oauth_callback.dart';

Future<void> openExternalUrl(Uri url) async {
  if (Platform.isIOS || Platform.isAndroid) {
    await OAuthCallback.openUrl(url);
    return;
  }
  if (Platform.isWindows) {
    // Do not use `cmd /c start` here:
    // - unquoted URLs are cut at `&` (OAuth loses scope → AADSTS900144)
    // - quoted URLs are treated as file paths ("Windows cannot find …")
    await Process.start(
      'rundll32',
      ['url.dll,FileProtocolHandler', url.toString()],
      mode: ProcessStartMode.detached,
    );
    return;
  }
  if (Platform.isMacOS) {
    await Process.start('open', [url.toString()],
        mode: ProcessStartMode.detached);
    return;
  }
  await Process.start('xdg-open', [url.toString()],
      mode: ProcessStartMode.detached);
}
