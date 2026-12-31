import '../models/gallery_media_item.dart';

/// Configurable thresholds for identifying genuinely large or older media.
class LargeOldMediaThresholds {
  const LargeOldMediaThresholds({
    this.largePhotoBytes = 5 * 1024 * 1024, // 5 MB
    this.largeVideoBytes = 50 * 1024 * 1024, // 50 MB
    this.olderThanDays = 180,
  });

  final int largePhotoBytes;
  final int largeVideoBytes;
  final int olderThanDays;

  LargeOldMediaThresholds copyWith({
    int? largePhotoBytes,
    int? largeVideoBytes,
    int? olderThanDays,
  }) {
    return LargeOldMediaThresholds(
      largePhotoBytes: largePhotoBytes ?? this.largePhotoBytes,
      largeVideoBytes: largeVideoBytes ?? this.largeVideoBytes,
      olderThanDays: olderThanDays ?? this.olderThanDays,
    );
  }
}

/// A real photo or video flagged as large, old, or both for user review.
class LargeOldMediaMatch {
  const LargeOldMediaMatch({
    required this.item,
    required this.isLarge,
    required this.isOld,
    required this.ageDays,
    required this.reasons,
  });

  final GalleryMediaItem item;
  final bool isLarge;
  final bool isOld;
  final int ageDays;
  final List<String> reasons;
}

/// Evaluates accessible media against configurable size and age thresholds
/// without ever modifying or deleting originals automatically.
abstract final class LargeOldMediaDetector {
  static LargeOldMediaMatch? evaluate(
    GalleryMediaItem item, {
    LargeOldMediaThresholds thresholds = const LargeOldMediaThresholds(),
    DateTime? now,
  }) {
    final DateTime referenceNow = now ?? DateTime.now();
    final int sizeLimit = item.isVideo
        ? thresholds.largeVideoBytes
        : thresholds.largePhotoBytes;

    final bool isLarge = item.sizeBytes >= sizeLimit;
    final int ageDays = referenceNow.difference(item.capturedAt).inDays;
    final bool isOld = ageDays >= thresholds.olderThanDays;

    if (!isLarge && !isOld) return null;

    final List<String> reasons = <String>[
      if (isLarge)
        item.isVideo ? 'Large video' : 'Large photo',
      if (isOld) '$ageDays days old',
    ];

    return LargeOldMediaMatch(
      item: item,
      isLarge: isLarge,
      isOld: isOld,
      ageDays: ageDays < 0 ? 0 : ageDays,
      reasons: reasons,
    );
  }

  static List<LargeOldMediaMatch> detectAll(
    List<GalleryMediaItem> items, {
    LargeOldMediaThresholds thresholds = const LargeOldMediaThresholds(),
    DateTime? now,
  }) {
    final DateTime referenceNow = now ?? DateTime.now();
    final List<LargeOldMediaMatch> matches = <LargeOldMediaMatch>[];
    for (final GalleryMediaItem item in items) {
      final LargeOldMediaMatch? match = evaluate(
        item,
        thresholds: thresholds,
        now: referenceNow,
      );
      if (match != null) {
        matches.add(match);
      }
    }
    matches.sort((a, b) => b.item.sizeBytes.compareTo(a.item.sizeBytes));
    return matches;
  }
}
