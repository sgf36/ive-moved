import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:ive_moved/platform/open_url.dart';
import 'package:ive_moved/purchase/store_identity.dart';
import 'package:windows_store_review/windows_store_review.dart';

/// Official store review surfaces. Never draws a custom rating dialog.
abstract class StoreReviewClient {
  Future<bool> isAvailable();

  /// System in-app review card. Quota-limited. Do not call from a button.
  Future<void> requestReview();

  /// User-initiated listing page. Safe for a Settings button.
  Future<void> openStoreListing();
}

class PlatformStoreReview implements StoreReviewClient {
  PlatformStoreReview({
    InAppReview? inAppReview,
    WindowsStoreReview? windowsReview,
  }) : _inAppReview = inAppReview ?? InAppReview.instance,
       _windowsReview = windowsReview ?? WindowsStoreReview();

  final InAppReview _inAppReview;
  final WindowsStoreReview _windowsReview;

  bool get _windows => !kIsWeb && Platform.isWindows;

  @override
  Future<bool> isAvailable() async {
    if (kIsWeb) return false;
    try {
      if (_windows) return _windowsReview.isAvailable();
      return _inAppReview.isAvailable();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> requestReview() async {
    if (kIsWeb) return;
    try {
      if (_windows) {
        await _windowsReview.requestReview();
        return;
      }
      if (await _inAppReview.isAvailable()) {
        await _inAppReview.requestReview();
      }
    } catch (_) {
      // A missing store dialog must never interrupt the move.
    }
  }

  @override
  Future<void> openStoreListing() async {
    if (kIsWeb) return;
    try {
      if (_windows) {
        try {
          await openExternalUrl(
            Uri.parse(
              'ms-windows-store://review/?ProductId=$microsoftAppStoreId',
            ),
          );
        } catch (_) {
          await openExternalUrl(Uri.parse(microsoftStoreListingUrl));
        }
        return;
      }
      await _inAppReview.openStoreListing(
        appStoreId: appleAppStoreId,
        microsoftStoreId: microsoftAppStoreId,
      );
    } catch (_) {
      // Settings stays usable if the store app is missing.
    }
  }
}

class RecordingStoreReview implements StoreReviewClient {
  var available = true;
  var requestCount = 0;
  var listingCount = 0;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<void> requestReview() async {
    requestCount += 1;
  }

  @override
  Future<void> openStoreListing() async {
    listingCount += 1;
  }
}
