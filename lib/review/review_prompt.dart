import 'package:ive_moved/review/review_policy.dart';
import 'package:ive_moved/review/review_store.dart';
import 'package:ive_moved/review/store_review.dart';

/// Asks the store for a review after a successful moment, within policy.
class ReviewPromptController {
  ReviewPromptController({
    required this.client,
    required this.store,
    this.appVersion = iveMovedVersionName,
    DateTime Function()? clock,
    this.delay = reviewPromptDelay,
    this.blocked = false,
  }) : clock = clock ?? DateTime.now;

  final StoreReviewClient client;
  final ReviewPromptStore store;
  final String appVersion;
  final DateTime Function() clock;
  final Duration delay;
  final bool blocked;

  var _disposed = false;
  var _asking = false;

  void dispose() {
    _disposed = true;
  }

  Future<void> recordSuccessfulMoment() async {
    if (blocked || _disposed) return;
    final current = await store.load();
    final next = current.copyWith(
      successfulMoments: current.successfulMoments + 1,
    );
    await store.save(next);
    if (_asking) return;
    if (!shouldRequestStoreReview(
      record: next,
      appVersion: appVersion,
      now: clock(),
      blocked: blocked,
    )) {
      return;
    }
    _asking = true;
    try {
      if (delay > Duration.zero) {
        await Future<void>.delayed(delay);
      }
      if (blocked || _disposed) return;
      if (!await client.isAvailable()) return;
      await client.requestReview();
      if (_disposed) return;
      await store.save(
        next.copyWith(
          lastPromptedVersion: appVersion,
          lastPromptedAt: clock().toUtc(),
        ),
      );
    } finally {
      _asking = false;
    }
  }

  Future<void> openListingFromSettings() => client.openStoreListing();
}
