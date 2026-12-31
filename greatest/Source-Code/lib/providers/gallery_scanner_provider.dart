import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/gallery_media_item.dart';
import '../services/device_platform_service.dart';
import '../services/large_old_media_detector.dart';
import '../services/screenshot_detector.dart';
import 'device_provider.dart';

class GalleryScannerState {
  const GalleryScannerState({
    this.items = const <GalleryMediaItem>[],
    this.isLoading = false,
    this.hasMore = false,
    this.nextOffset = 0,
    this.hasScannedOnce = false,
  });

  final List<GalleryMediaItem> items;
  final bool isLoading;
  final bool hasMore;
  final int nextOffset;
  final bool hasScannedOnce;

  GalleryScannerState copyWith({
    List<GalleryMediaItem>? items,
    bool? isLoading,
    bool? hasMore,
    int? nextOffset,
    bool? hasScannedOnce,
  }) {
    return GalleryScannerState(
      items: items ?? this.items,
      isLoading: isLoading ?? this.isLoading,
      hasMore: hasMore ?? this.hasMore,
      nextOffset: nextOffset ?? this.nextOffset,
      hasScannedOnce: hasScannedOnce ?? this.hasScannedOnce,
    );
  }
}

final galleryScannerProvider =
    NotifierProvider<GalleryScannerNotifier, GalleryScannerState>(
      GalleryScannerNotifier.new,
    );

/// Paginated MediaStore scanner that adapts page size under low memory/storage.
class GalleryScannerNotifier extends Notifier<GalleryScannerState> {
  late final DevicePlatformService _platform;

  @override
  GalleryScannerState build() {
    _platform = ref.watch(devicePlatformServiceProvider);
    return const GalleryScannerState();
  }

  int get _pageSize {
    final bool limitHeavyMedia = ref
        .read(deviceStatusProvider)
        .adaptation
        .limitHeavyMedia;
    return limitHeavyMedia ? 15 : 30;
  }

  Future<void> scanFirstPage() async {
    if (state.isLoading) return;
    state = state.copyWith(isLoading: true);

    final GalleryScanPage page = await _platform.scanGalleryMedia(
      limit: _pageSize,
      offset: 0,
    );

    state = GalleryScannerState(
      items: page.items,
      isLoading: false,
      hasMore: page.hasMore,
      nextOffset: page.nextOffset,
      hasScannedOnce: true,
    );
  }

  Future<void> loadNextPage() async {
    if (state.isLoading || !state.hasMore) return;
    state = state.copyWith(isLoading: true);

    final GalleryScanPage page = await _platform.scanGalleryMedia(
      limit: _pageSize,
      offset: state.nextOffset,
    );

    final Set<String> seenUris = state.items.map((e) => e.uri).toSet();
    final List<GalleryMediaItem> merged = <GalleryMediaItem>[
      ...state.items,
      for (final GalleryMediaItem item in page.items)
        if (!seenUris.contains(item.uri)) item,
    ];

    state = GalleryScannerState(
      items: merged,
      isLoading: false,
      hasMore: page.hasMore,
      nextOffset: page.nextOffset,
      hasScannedOnce: true,
    );
  }
}

final galleryThumbnailProvider = FutureProvider.family<Uint8List?, GalleryMediaItem>(
  (ref, item) {
    final DevicePlatformService platform = ref.watch(
      devicePlatformServiceProvider,
    );
    final bool limitHeavyMedia = ref.watch(
      deviceStatusProvider.select((s) => s.adaptation.limitHeavyMedia),
    );
    final int thumbSize = limitHeavyMedia ? 128 : 200;
    return platform.loadMediaThumbnail(
      uri: item.uri,
      mediaId: item.mediaId,
      mediaType: item.mediaType,
      width: thumbSize,
      height: thumbSize,
    );
  },
);

final detectedScreenshotsProvider = Provider<List<ScreenshotMatch>>((ref) {
  final List<GalleryMediaItem> items = ref.watch(
    galleryScannerProvider.select((s) => s.items),
  );
  return ScreenshotDetector.detectAll(items);
});

final selectedScreenshotUrisProvider =
    NotifierProvider<SelectedScreenshotUrisNotifier, Set<String>>(
      SelectedScreenshotUrisNotifier.new,
    );

/// User-controlled selection of detected screenshots (never auto-deletes).
class SelectedScreenshotUrisNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() => <String>{};

  void toggle(String uri) {
    final Set<String> next = Set<String>.from(state);
    if (!next.add(uri)) {
      next.remove(uri);
    }
    state = next;
  }

  void selectAll(Iterable<String> uris) {
    state = Set<String>.from(uris);
  }

  void clear() {
    state = <String>{};
  }
}

final largeOldThresholdsProvider =
    NotifierProvider<LargeOldThresholdsNotifier, LargeOldMediaThresholds>(
      LargeOldThresholdsNotifier.new,
    );

/// Configurable size and age thresholds for large/old media detection.
class LargeOldThresholdsNotifier extends Notifier<LargeOldMediaThresholds> {
  @override
  LargeOldMediaThresholds build() => const LargeOldMediaThresholds();

  void update({
    int? largePhotoMb,
    int? largeVideoMb,
    int? olderThanDays,
  }) {
    state = state.copyWith(
      largePhotoBytes: largePhotoMb != null
          ? largePhotoMb * 1024 * 1024
          : null,
      largeVideoBytes: largeVideoMb != null
          ? largeVideoMb * 1024 * 1024
          : null,
      olderThanDays: olderThanDays,
    );
  }
}

final largeOldMediaMatchesProvider = Provider<List<LargeOldMediaMatch>>((ref) {
  final List<GalleryMediaItem> items = ref.watch(
    galleryScannerProvider.select((s) => s.items),
  );
  final LargeOldMediaThresholds thresholds = ref.watch(
    largeOldThresholdsProvider,
  );
  return LargeOldMediaDetector.detectAll(items, thresholds: thresholds);
});

final selectedLargeOldUrisProvider =
    NotifierProvider<SelectedLargeOldUrisNotifier, Set<String>>(
      SelectedLargeOldUrisNotifier.new,
    );

/// User-controlled selection of large/old media (never modifies originals silently).
class SelectedLargeOldUrisNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() => <String>{};

  void toggle(String uri) {
    final Set<String> next = Set<String>.from(state);
    if (!next.add(uri)) {
      next.remove(uri);
    }
    state = next;
  }

  void selectAll(Iterable<String> uris) {
    state = Set<String>.from(uris);
  }

  void clear() {
    state = <String>{};
  }
}

final selectedGalleryPhotoUrisProvider =
    NotifierProvider<SelectedGalleryPhotoUrisNotifier, Set<String>>(
      SelectedGalleryPhotoUrisNotifier.new,
    );

/// User-controlled selection of gallery photos for batch optimization.
class SelectedGalleryPhotoUrisNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() => <String>{};

  void toggle(String uri) {
    final Set<String> next = Set<String>.from(state);
    if (!next.add(uri)) {
      next.remove(uri);
    }
    state = next;
  }

  void selectAll(Iterable<String> uris) {
    state = Set<String>.from(uris);
  }

  void clear() {
    state = <String>{};
  }
}
