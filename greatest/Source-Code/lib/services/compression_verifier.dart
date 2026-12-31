import '../models/gallery_media_item.dart';
import 'adaptive_compression_engine.dart';

/// Verification outcome for a single compressed output.
class CompressionVerificationReport {
  const CompressionVerificationReport({
    required this.passed,
    this.failureReason,
  });

  final bool passed;
  final String? failureReason;
}

/// Validates every optimized output for readability, decode integrity,
/// orientation, dimensions, size reduction, and quality thresholds.
abstract final class CompressionVerifier {
  static CompressionVerificationReport verify({
    required GalleryMediaItem source,
    required CompressionPlan plan,
    required AdaptiveCompressionResult result,
    int minQualityThreshold = 60,
  }) {
    if (result.skipped) {
      return CompressionVerificationReport(
        passed: false,
        failureReason: result.reason ?? 'Compression skipped; original preserved.',
      );
    }

    if (!result.verified) {
      return const CompressionVerificationReport(
        passed: false,
        failureReason: 'Output failed native decode/readability verification.',
      );
    }

    if (result.outputPath == null || result.outputPath!.trim().isEmpty) {
      return const CompressionVerificationReport(
        passed: false,
        failureReason: 'Missing readable output path; original preserved.',
      );
    }

    if (result.compressedBytes <= 0 ||
        (result.originalBytes > 0 &&
            result.compressedBytes >= result.originalBytes)) {
      return const CompressionVerificationReport(
        passed: false,
        failureReason:
            'Optimized output was not smaller than original; rejected.',
      );
    }

    if (result.width <= 0 || result.height <= 0) {
      return const CompressionVerificationReport(
        passed: false,
        failureReason: 'Invalid output dimensions; rejected.',
      );
    }

    if (plan.preserveResolution &&
        source.width != null &&
        source.height != null &&
        source.width! > 0 &&
        source.height! > 0 &&
        (result.width != source.width || result.height != source.height)) {
      return const CompressionVerificationReport(
        passed: false,
        failureReason:
            'Output dimensions changed unexpectedly; original preserved.',
      );
    }

    if (!result.orientationPreserved) {
      return const CompressionVerificationReport(
        passed: false,
        failureReason: 'EXIF orientation was not preserved; rejected.',
      );
    }

    if (plan.preserveTransparency &&
        result.outputFormat.toLowerCase() == 'jpeg') {
      return const CompressionVerificationReport(
        passed: false,
        failureReason: 'Transparency would be lost in JPEG; rejected.',
      );
    }

    if (result.appliedQuality < minQualityThreshold) {
      return CompressionVerificationReport(
        passed: false,
        failureReason:
            'Applied quality (${result.appliedQuality}) below threshold '
            '($minQualityThreshold); rejected.',
      );
    }

    return const CompressionVerificationReport(passed: true);
  }
}
