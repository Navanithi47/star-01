import '../models/processing_record.dart';

/// Real photo and video counts/bytes from accessible MediaStore items.
class MediaStorageSummary {
  const MediaStorageSummary({
    required this.photoCount,
    required this.photoBytes,
    required this.videoCount,
    required this.videoBytes,
  });

  factory MediaStorageSummary.empty() {
    return const MediaStorageSummary(
      photoCount: 0,
      photoBytes: 0,
      videoCount: 0,
      videoBytes: 0,
    );
  }

  factory MediaStorageSummary.fromMap(Map<dynamic, dynamic> map) {
    return MediaStorageSummary(
      photoCount: (map['photoCount'] as num?)?.toInt() ?? 0,
      photoBytes: (map['photoBytes'] as num?)?.toInt() ?? 0,
      videoCount: (map['videoCount'] as num?)?.toInt() ?? 0,
      videoBytes: (map['videoBytes'] as num?)?.toInt() ?? 0,
    );
  }

  final int photoCount;
  final int photoBytes;
  final int videoCount;
  final int videoBytes;

  int get totalAccessibleBytes => photoBytes + videoBytes;
}

/// Disjoint storage breakdown avoiding any double counting between
/// accessible media, optimized copies, potential savings, and recovered space.
class StorageBreakdown {
  const StorageBreakdown({
    required this.photoBytes,
    required this.videoBytes,
    required this.accessibleMediaBytes,
    required this.potentialSavingsBytes,
    required this.optimizedCopyBytes,
    required this.actualRecoveredBytes,
    required this.stagedRecoverableBytes,
  });

  final int photoBytes;
  final int videoBytes;
  final int accessibleMediaBytes;
  final int potentialSavingsBytes;
  final int optimizedCopyBytes;
  final int actualRecoveredBytes;
  final int stagedRecoverableBytes;
}

/// Computes storage metrics from real MediaStore data and processing history
/// without double-counting already-optimized or staged-recovery items.
abstract final class StorageCalculator {
  static StorageBreakdown calculate({
    required MediaStorageSummary mediaSummary,
    required List<ProcessingRecord> records,
    double imageSavingsRatio = 0.35,
    double videoSavingsRatio = 0.45,
  }) {
    int optimizedCopyBytes = 0;
    int actualRecoveredBytes = 0;
    int stagedRecoverableBytes = 0;
    int alreadyOptimizedOriginalBytes = 0;

    // Deduplicate by record ID so repeated entries cannot inflate totals.
    final Map<String, ProcessingRecord> uniqueRecords =
        <String, ProcessingRecord>{
          for (final ProcessingRecord r in records) r.id: r,
        };

    for (final ProcessingRecord record in uniqueRecords.values) {
      if (record.isRecovered) {
        // Restored items no longer represent recovered space or active optimized copies.
        continue;
      }

      optimizedCopyBytes += record.processedBytes;
      alreadyOptimizedOriginalBytes += record.originalBytes;

      if (record.isRecoverable) {
        // Original is still staged in Recovery, so space is not yet freed.
        stagedRecoverableBytes += record.originalBytes;
      } else {
        // Original was replaced/removed; actual freed space is original - optimized.
        actualRecoveredBytes += record.savedBytes;
      }
    }

    // Subtract already-optimized original bytes from accessible media before
    // estimating potential savings so we never double-count processed items.
    final int totalAccessible = mediaSummary.totalAccessibleBytes;
    final int remainingUnprocessed = totalAccessible > alreadyOptimizedOriginalBytes
        ? totalAccessible - alreadyOptimizedOriginalBytes
        : 0;

    int potentialSavingsBytes = 0;
    if (totalAccessible > 0 && remainingUnprocessed > 0) {
      final double photoShare = mediaSummary.photoBytes / totalAccessible;
      final double videoShare = mediaSummary.videoBytes / totalAccessible;
      final double blendedRatio =
          (photoShare * imageSavingsRatio) + (videoShare * videoSavingsRatio);
      potentialSavingsBytes = (remainingUnprocessed * blendedRatio).round();
    }

    return StorageBreakdown(
      photoBytes: mediaSummary.photoBytes,
      videoBytes: mediaSummary.videoBytes,
      accessibleMediaBytes: totalAccessible,
      potentialSavingsBytes: potentialSavingsBytes,
      optimizedCopyBytes: optimizedCopyBytes,
      actualRecoveredBytes: actualRecoveredBytes,
      stagedRecoverableBytes: stagedRecoverableBytes,
    );
  }
}
