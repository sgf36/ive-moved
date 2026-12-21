import 'package:flutter/services.dart';

/// Microsoft Store rate-and-review dialog for a packaged Windows app.
///
/// Uses `StoreContext.RequestRateAndReviewAppAsync`. Unpackaged debug builds
/// report unavailable and do not show a custom rating UI.
class WindowsStoreReview {
  static const _channel = MethodChannel('windows_store_review');

  Future<bool> isAvailable() async {
    final available = await _channel.invokeMethod<bool>('isAvailable');
    return available ?? false;
  }

  /// Shows the Store dialog when the OS allows it. Returns a status string:
  /// `succeeded`, `canceled`, `network`, `error`, or `unavailable`.
  Future<String> requestReview() async {
    final status = await _channel.invokeMethod<String>('requestReview');
    return status ?? 'unavailable';
  }
}
