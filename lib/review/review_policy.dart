// Store-policy timing for the official in-app review APIs.
//
// Apple, Google Play, and Microsoft all forbid a custom star dialog, a
// "do you like the app?" gate, incentives, and blocking the product until
// someone rates it. The system prompt is requested only after a successful
// moment, never on launch, and never from a button.

const reviewPromptCooldown = Duration(days: 90);
const reviewPromptDelay = Duration(seconds: 2);

/// Marketing version used to ask at most once per release.
const iveMovedVersionName = '2.1.1';

class ReviewPromptRecord {
  const ReviewPromptRecord({
    this.lastPromptedVersion,
    this.lastPromptedAt,
    this.successfulMoments = 0,
  });

  final String? lastPromptedVersion;
  final DateTime? lastPromptedAt;
  final int successfulMoments;

  ReviewPromptRecord copyWith({
    String? lastPromptedVersion,
    DateTime? lastPromptedAt,
    int? successfulMoments,
  }) {
    return ReviewPromptRecord(
      lastPromptedVersion: lastPromptedVersion ?? this.lastPromptedVersion,
      lastPromptedAt: lastPromptedAt ?? this.lastPromptedAt,
      successfulMoments: successfulMoments ?? this.successfulMoments,
    );
  }

  Map<String, Object?> toJson() => {
    'lastPromptedVersion': lastPromptedVersion,
    'lastPromptedAt': lastPromptedAt?.toUtc().toIso8601String(),
    'successfulMoments': successfulMoments,
  };

  factory ReviewPromptRecord.fromJson(Map<String, Object?> json) {
    final at = json['lastPromptedAt'];
    return ReviewPromptRecord(
      lastPromptedVersion: json['lastPromptedVersion'] as String?,
      lastPromptedAt: at is String ? DateTime.tryParse(at) : null,
      successfulMoments: (json['successfulMoments'] as num?)?.toInt() ?? 0,
    );
  }
}

bool shouldRequestStoreReview({
  required ReviewPromptRecord record,
  required String appVersion,
  required DateTime now,
  required bool blocked,
}) {
  if (blocked) return false;
  if (record.successfulMoments < 1) return false;
  if (record.lastPromptedVersion == appVersion) return false;
  final last = record.lastPromptedAt;
  if (last != null && now.difference(last) < reviewPromptCooldown) {
    return false;
  }
  return true;
}
