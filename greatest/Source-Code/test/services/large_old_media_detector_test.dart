import 'package:clutterx/models/gallery_media_item.dart';
import 'package:clutterx/services/large_old_media_detector.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LargeOldMediaDetector', () {
    final DateTime now = DateTime.utc(2026, 12, 31);

    test('flags genuinely large and old photos/videos with configurable thresholds', () {
      final GalleryMediaItem largePhoto = GalleryMediaItem(
        mediaId: 1,
        uri: 'content://media/1',
        displayName: 'raw_photo.jpg',
        mediaType: 'image',
        sizeBytes: 8 * 1024 * 1024,
        capturedAt: DateTime.utc(2026, 12, 20),
      );

      final GalleryMediaItem oldVideo = GalleryMediaItem(
        mediaId: 2,
        uri: 'content://media/2',
        displayName: 'archive_clip.mp4',
        mediaType: 'video',
        sizeBytes: 20 * 1024 * 1024,
        capturedAt: DateTime.utc(2025, 12, 1),
      );

      final GalleryMediaItem recentSmall = GalleryMediaItem(
        mediaId: 3,
        uri: 'content://media/3',
        displayName: 'recent.jpg',
        mediaType: 'image',
        sizeBytes: 900 * 1024,
        capturedAt: DateTime.utc(2026, 12, 29),
      );

      final List<LargeOldMediaMatch> matches = LargeOldMediaDetector.detectAll(
        <GalleryMediaItem>[largePhoto, oldVideo, recentSmall],
        thresholds: const LargeOldMediaThresholds(
          largePhotoBytes: 5 * 1024 * 1024,
          largeVideoBytes: 50 * 1024 * 1024,
          olderThanDays: 180,
        ),
        now: now,
      );

      expect(matches, hasLength(2));
      expect(matches.first.item.mediaId, 2); // sorted largest first (20 MB > 8 MB)
      expect(matches.first.isOld, isTrue);
      expect(matches.first.isLarge, isFalse);
      expect(matches.last.item.mediaId, 1);
      expect(matches.last.isLarge, isTrue);
      expect(matches.last.isOld, isFalse);
    });
  });
}
