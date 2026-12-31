import 'package:clutterx/models/gallery_media_item.dart';
import 'package:clutterx/services/adaptive_compression_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AdaptiveCompressionEngine', () {
    test('skips already compact photos under 150 KB', () {
      final GalleryMediaItem small = GalleryMediaItem(
        mediaId: 1,
        uri: 'content://media/1',
        displayName: 'small.jpg',
        mediaType: 'image',
        mimeType: 'image/jpeg',
        sizeBytes: 95 * 1024,
        width: 1200,
        height: 900,
        capturedAt: DateTime.utc(2026, 12, 31),
      );

      final CompressionPlan plan = AdaptiveCompressionEngine.plan(item: small);
      expect(plan.shouldSkip, isTrue);
      expect(plan.preserveResolution, isTrue);
    });

    test('uses lossless compression and preserves transparency for PNG/alpha', () {
      final GalleryMediaItem png = GalleryMediaItem(
        mediaId: 2,
        uri: 'content://media/2',
        displayName: 'logo.png',
        mediaType: 'image',
        mimeType: 'image/png',
        sizeBytes: 3 * 1024 * 1024,
        width: 2048,
        height: 2048,
        capturedAt: DateTime.utc(2026, 12, 31),
      );

      final CompressionPlan plan = AdaptiveCompressionEngine.plan(
        item: png,
        hasAlpha: true,
      );
      expect(plan.strategy, CompressionStrategy.losslessPreserveAlpha);
      expect(plan.preserveTransparency, isTrue);
      expect(plan.preserveResolution, isTrue);
      expect(plan.quality, 100);
    });

    test('preserves resolution for normal photos and caps only under low-memory extreme resolution', () {
      final GalleryMediaItem normalPhoto = GalleryMediaItem(
        mediaId: 3,
        uri: 'content://media/3',
        displayName: 'portrait.jpg',
        mediaType: 'image',
        mimeType: 'image/jpeg',
        sizeBytes: 4 * 1024 * 1024,
        width: 4000,
        height: 3000,
        capturedAt: DateTime.utc(2026, 12, 31),
      );

      final CompressionPlan normalPlan = AdaptiveCompressionEngine.plan(
        item: normalPhoto,
        limitHeavyMedia: false,
      );
      expect(normalPlan.strategy, CompressionStrategy.visuallyConservativeJpeg);
      expect(normalPlan.preserveResolution, isTrue);
      expect(normalPlan.maxDimension, isNull);
      expect(normalPlan.quality, greaterThanOrEqualTo(86));

      final GalleryMediaItem hugePhoto = GalleryMediaItem(
        mediaId: 4,
        uri: 'content://media/4',
        displayName: 'panorama.jpg',
        mediaType: 'image',
        mimeType: 'image/jpeg',
        sizeBytes: 18 * 1024 * 1024,
        width: 8000,
        height: 6000,
        capturedAt: DateTime.utc(2026, 12, 31),
      );

      final CompressionPlan constrainedPlan = AdaptiveCompressionEngine.plan(
        item: hugePhoto,
        limitHeavyMedia: true,
      );
      expect(constrainedPlan.preserveResolution, isFalse);
      expect(constrainedPlan.maxDimension, 4096);
    });
  });
}
