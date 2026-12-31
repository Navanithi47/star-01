import 'package:clutterx/models/gallery_media_item.dart';
import 'package:clutterx/providers/auto_photo_provider.dart';
import 'package:clutterx/services/auto_photo_detector.dart';
import 'package:clutterx/services/preferences_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AutoPhotoDetector', () {
    test('ignores ClutterX-generated outputs and already-seen URIs', () {
      final GalleryMediaItem generatedByName = GalleryMediaItem(
        mediaId: 1,
        uri: 'content://media/1',
        displayName: 'opt_12345.jpg',
        mediaType: 'image',
        sizeBytes: 900000,
        capturedAt: DateTime.utc(2026, 12, 31),
      );
      final GalleryMediaItem generatedByPath = GalleryMediaItem(
        mediaId: 2,
        uri: 'content://media/2',
        displayName: 'photo.jpg',
        mediaType: 'image',
        sizeBytes: 900000,
        relativePath: 'Pictures/ClutterX/optimized/',
        capturedAt: DateTime.utc(2026, 12, 31),
      );
      final GalleryMediaItem eligibleNew = GalleryMediaItem(
        mediaId: 3,
        uri: 'content://media/3',
        displayName: 'IMG_20261231_154000.jpg',
        mediaType: 'image',
        sizeBytes: 3500000,
        relativePath: 'DCIM/Camera/',
        capturedAt: DateTime.utc(2026, 12, 31),
      );

      expect(AutoPhotoDetector.isClutterXGenerated(generatedByName), isTrue);
      expect(AutoPhotoDetector.isClutterXGenerated(generatedByPath), isTrue);
      expect(
        AutoPhotoDetector.isEligibleForAutoQueue(
          item: eligibleNew,
          seenOrOptimizedUris: const <String>{},
        ),
        isTrue,
      );
      expect(
        AutoPhotoDetector.isEligibleForAutoQueue(
          item: eligibleNew,
          seenOrOptimizedUris: <String>{eligibleNew.uri},
        ),
        isFalse,
      );
    });
  });

  test('AutoPhotoMonitorNotifier queues eligible new photo once and avoids loops',
      () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final SharedPreferences preferences = await SharedPreferences.getInstance();

    final ProviderContainer container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(preferences)],
    );
    addTearDown(container.dispose);

    final GalleryMediaItem newPhoto = GalleryMediaItem(
      mediaId: 50,
      uri: 'content://media/50',
      displayName: 'IMG_NEW.jpg',
      mediaType: 'image',
      sizeBytes: 2500000,
      relativePath: 'DCIM/Camera/',
      capturedAt: DateTime.utc(2026, 12, 31),
    );

    final notifier = container.read(autoPhotoMonitorProvider.notifier);
    final bool firstQueue = await notifier.handleDetectedPhoto(newPhoto);
    final bool secondQueue = await notifier.handleDetectedPhoto(newPhoto);

    expect(firstQueue, isTrue);
    expect(secondQueue, isFalse);
    expect(
      container.read(autoPhotoMonitorProvider).queuedUris,
      contains(newPhoto.uri),
    );
  });
}
