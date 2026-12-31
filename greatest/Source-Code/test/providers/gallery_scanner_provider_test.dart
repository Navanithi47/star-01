import 'dart:typed_data';

import 'package:clutterx/models/gallery_media_item.dart';
import 'package:clutterx/providers/device_provider.dart';
import 'package:clutterx/providers/gallery_scanner_provider.dart';
import 'package:clutterx/services/device_platform_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeMediaPlatformService extends DevicePlatformService {
  @override
  Future<GalleryScanPage> scanGalleryMedia({
    int limit = 30,
    int offset = 0,
  }) async {
    if (offset == 0) {
      return GalleryScanPage(
        items: <GalleryMediaItem>[
          GalleryMediaItem(
            mediaId: 101,
            uri: 'content://media/external/images/media/101',
            displayName: 'vacation.jpg',
            mediaType: 'image',
            mimeType: 'image/jpeg',
            sizeBytes: 3200000,
            width: 4000,
            height: 3000,
            capturedAt: DateTime.utc(2026, 12, 30),
          ),
        ],
        hasMore: true,
        nextOffset: 1,
      );
    }

    return GalleryScanPage(
      items: <GalleryMediaItem>[
        GalleryMediaItem(
          mediaId: 102,
          uri: 'content://media/external/video/media/102',
          displayName: 'clip.mp4',
          mediaType: 'video',
          mimeType: 'video/mp4',
          sizeBytes: 18500000,
          width: 1920,
          height: 1080,
          durationMs: 12000,
          capturedAt: DateTime.utc(2026, 12, 29),
        ),
      ],
      hasMore: false,
      nextOffset: 2,
    );
  }

  @override
  Future<Uint8List?> loadMediaThumbnail({
    required String uri,
    required int mediaId,
    required String mediaType,
    int width = 200,
    int height = 200,
  }) async {
    return Uint8List.fromList(<int>[1, 2, 3]);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('scans gallery media pages with real metadata fields', () async {
    final ProviderContainer container = ProviderContainer(
      overrides: [
        devicePlatformServiceProvider.overrideWithValue(
          _FakeMediaPlatformService(),
        ),
      ],
    );
    addTearDown(container.dispose);

    await container.read(galleryScannerProvider.notifier).scanFirstPage();
    GalleryScannerState state = container.read(galleryScannerProvider);

    expect(state.items, hasLength(1));
    expect(state.hasMore, isTrue);
    expect(state.items.first.formatLabel, 'JPEG');
    expect(state.items.first.resolutionLabel, '4000x3000');

    await container.read(galleryScannerProvider.notifier).loadNextPage();
    state = container.read(galleryScannerProvider);

    expect(state.items, hasLength(2));
    expect(state.hasMore, isFalse);
    expect(state.items.last.isVideo, isTrue);
    expect(state.items.last.formatLabel, 'MP4');
    expect(state.items.last.resolutionLabel, '1920x1080');
  });
}
