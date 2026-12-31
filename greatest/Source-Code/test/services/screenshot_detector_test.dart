import 'package:clutterx/models/gallery_media_item.dart';
import 'package:clutterx/services/screenshot_detector.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ScreenshotDetector', () {
    test('identifies screenshots from bucket, filename, and screen dimensions', () {
      final GalleryMediaItem folderScreenshot = GalleryMediaItem(
        mediaId: 1,
        uri: 'content://media/1',
        displayName: 'Screenshot_20261231.png',
        mediaType: 'image',
        mimeType: 'image/png',
        sizeBytes: 850000,
        width: 1080,
        height: 2400,
        bucketName: 'Screenshots',
        relativePath: 'Pictures/Screenshots/',
        capturedAt: DateTime.utc(2026, 12, 31),
      );

      final GalleryMediaItem pngScreenOnly = GalleryMediaItem(
        mediaId: 2,
        uri: 'content://media/2',
        displayName: 'IMG_991.png',
        mediaType: 'image',
        mimeType: 'image/png',
        sizeBytes: 600000,
        width: 1080,
        height: 2340,
        capturedAt: DateTime.utc(2026, 12, 31),
      );

      final GalleryMediaItem cameraPhoto = GalleryMediaItem(
        mediaId: 3,
        uri: 'content://media/3',
        displayName: 'IMG_20261231_140000.jpg',
        mediaType: 'image',
        mimeType: 'image/jpeg',
        sizeBytes: 4200000,
        width: 4000,
        height: 3000,
        bucketName: 'Camera',
        relativePath: 'DCIM/Camera/',
        capturedAt: DateTime.utc(2026, 12, 31),
      );

      final List<ScreenshotMatch> detected = ScreenshotDetector.detectAll(
        <GalleryMediaItem>[folderScreenshot, pngScreenOnly, cameraPhoto],
      );

      expect(detected, hasLength(2));
      expect(detected.first.item.mediaId, 1);
      expect(detected.first.confidence, 100);
      expect(detected.last.item.mediaId, 2);
    });
  });
}
