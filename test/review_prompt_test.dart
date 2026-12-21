import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/review/review_policy.dart';
import 'package:ive_moved/review/review_prompt.dart';
import 'package:ive_moved/review/review_store.dart';
import 'package:ive_moved/review/store_review.dart';

void main() {
  final now = DateTime.utc(2026, 12, 21, 20);

  test('does not ask before a successful moment', () {
    expect(
      shouldRequestStoreReview(
        record: const ReviewPromptRecord(),
        appVersion: '1.0.0',
        now: now,
        blocked: false,
      ),
      isFalse,
    );
  });

  test('asks after a successful moment when the version has not been prompted', () {
    expect(
      shouldRequestStoreReview(
        record: const ReviewPromptRecord(successfulMoments: 1),
        appVersion: '1.0.0',
        now: now,
        blocked: false,
      ),
      isTrue,
    );
  });

  test('does not ask twice for the same version', () {
    expect(
      shouldRequestStoreReview(
        record: ReviewPromptRecord(
          successfulMoments: 3,
          lastPromptedVersion: '1.0.0',
          lastPromptedAt: now.subtract(const Duration(days: 120)),
        ),
        appVersion: '1.0.0',
        now: now,
        blocked: false,
      ),
      isFalse,
    );
  });

  test('honours the 90-day cooldown across versions', () {
    expect(
      shouldRequestStoreReview(
        record: ReviewPromptRecord(
          successfulMoments: 2,
          lastPromptedVersion: '0.9.0',
          lastPromptedAt: now.subtract(const Duration(days: 10)),
        ),
        appVersion: '1.0.0',
        now: now,
        blocked: false,
      ),
      isFalse,
    );
  });

  test('never asks when blocked for screenshots or tests', () {
    expect(
      shouldRequestStoreReview(
        record: const ReviewPromptRecord(successfulMoments: 4),
        appVersion: '1.0.0',
        now: now,
        blocked: true,
      ),
      isFalse,
    );
  });

  test('controller requests the official review API after success', () async {
    final client = RecordingStoreReview();
    final store = MemoryReviewPromptStore();
    final controller = ReviewPromptController(
      client: client,
      store: store,
      clock: () => now,
      delay: Duration.zero,
    );

    await controller.recordSuccessfulMoment();

    expect(client.requestCount, 1);
    expect(client.listingCount, 0);
    expect(store.record.lastPromptedVersion, iveMovedVersionName);
  });

  test('controller skips the system card when the store API is unavailable', () async {
    final client = RecordingStoreReview()..available = false;
    final store = MemoryReviewPromptStore();
    final controller = ReviewPromptController(
      client: client,
      store: store,
      clock: () => now,
      delay: Duration.zero,
    );

    await controller.recordSuccessfulMoment();

    expect(client.requestCount, 0);
    expect(store.record.lastPromptedVersion, isNull);
    expect(store.record.successfulMoments, 1);
  });

  test('settings listing open does not call requestReview', () async {
    final client = RecordingStoreReview();
    final controller = ReviewPromptController(
      client: client,
      store: MemoryReviewPromptStore(),
      delay: Duration.zero,
    );

    await controller.openListingFromSettings();

    expect(client.listingCount, 1);
    expect(client.requestCount, 0);
  });
}
