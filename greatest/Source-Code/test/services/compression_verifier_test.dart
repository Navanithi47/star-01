import 'package:clutterx/models/gallery_media_item.dart';
import 'package:clutterx/services/adaptive_compression_engine.dart';
import 'package:clutterx/services/compression_verifier.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final GalleryMediaItem source = GalleryMediaItem(
    mediaId: 10,
    uri: 'content://media/10',
    displayName: 'photo.jpg',
    mediaType: 'image',
    mimeType: 'image/jpeg',
    sizeBytes: 4000000,
    width: 4000,
    height: 3000,
    capturedAt: DateTime.utc(2026, 12, 31),
  );

  final CompressionPlan plan = AdaptiveCompressionEngine.plan(item: source);

  group('CompressionVerifier', () {
    test('accepts verified smaller output with matching dimensions and orientation', () {
      const AdaptiveCompressionResult result = AdaptiveCompressionResult(
        originalBytes: 4000000,
        compressedBytes: 1500000,
        outputFormat: 'jpeg',
        width: 4000,
        height: 3000,
        preservedResolution: true,
        preservedTransparency: false,
        orientationPreserved: true,
        appliedQuality: 88,
        verified: true,
        skipped: false,
        outputPath: '/data/user/0/com.clutterx.app/files/optimized/opt_10.jpg',
      );

      final CompressionVerificationReport report = CompressionVerifier.verify(
        source: source,
        plan: plan,
        result: result,
      );
      expect(report.passed, isTrue);
      expect(result.savedBytes, 2500000);
    });

    test('rejects larger, unverified, corrupted, or quality-below-threshold outputs', () {
      const AdaptiveCompressionResult larger = AdaptiveCompressionResult(
        originalBytes: 4000000,
        compressedBytes: 4200000,
        outputFormat: 'jpeg',
        width: 4000,
        height: 3000,
        preservedResolution: true,
        preservedTransparency: false,
        appliedQuality: 88,
        verified: true,
        skipped: false,
        outputPath: '/tmp/larger.jpg',
      );
      expect(
        CompressionVerifier.verify(source: source, plan: plan, result: larger)
            .passed,
        isFalse,
      );

      const AdaptiveCompressionResult unverified = AdaptiveCompressionResult(
        originalBytes: 4000000,
        compressedBytes: 1200000,
        outputFormat: 'jpeg',
        width: 4000,
        height: 3000,
        preservedResolution: true,
        preservedTransparency: false,
        appliedQuality: 88,
        verified: false,
        skipped: false,
        outputPath: '/tmp/corrupt.jpg',
      );
      expect(
        CompressionVerifier.verify(
          source: source,
          plan: plan,
          result: unverified,
        ).passed,
        isFalse,
      );

      const AdaptiveCompressionResult badOrientation = AdaptiveCompressionResult(
        originalBytes: 4000000,
        compressedBytes: 1200000,
        outputFormat: 'jpeg',
        width: 4000,
        height: 3000,
        preservedResolution: true,
        preservedTransparency: false,
        orientationPreserved: false,
        appliedQuality: 88,
        verified: true,
        skipped: false,
        outputPath: '/tmp/rotated.jpg',
      );
      expect(
        CompressionVerifier.verify(
          source: source,
          plan: plan,
          result: badOrientation,
        ).passed,
        isFalse,
      );

      const AdaptiveCompressionResult lowQuality = AdaptiveCompressionResult(
        originalBytes: 4000000,
        compressedBytes: 500000,
        outputFormat: 'jpeg',
        width: 4000,
        height: 3000,
        preservedResolution: true,
        preservedTransparency: false,
        appliedQuality: 40,
        verified: true,
        skipped: false,
        outputPath: '/tmp/lowq.jpg',
      );
      expect(
        CompressionVerifier.verify(
          source: source,
          plan: plan,
          result: lowQuality,
        ).passed,
        isFalse,
      );
    });
  });
}
