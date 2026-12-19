import 'dart:io';

/// iPad and Android. Not Windows 2-in-1 (that is desktop). iOS is iPad-only.
bool get isMobileHost => Platform.isIOS || Platform.isAndroid;
