/// Real photo or video item returned from Android MediaStore.
class GalleryMediaItem {
  const GalleryMediaItem({
    required this.mediaId,
    required this.uri,
    required this.displayName,
    required this.mediaType,
    this.mimeType,
    required this.sizeBytes,
    this.width,
    this.height,
    this.durationMs,
    this.bucketName,
    this.relativePath,
    required this.capturedAt,
  });

  factory GalleryMediaItem.fromMap(Map<dynamic, dynamic> map) {
    final String? capturedRaw = map['capturedAt'] as String?;
    return GalleryMediaItem(
      mediaId: (map['mediaId'] as num?)?.toInt() ?? 0,
      uri: map['uri'] as String? ?? '',
      displayName: map['displayName'] as String? ?? 'Unknown media',
      mediaType: map['mediaType'] as String? ?? 'image',
      mimeType: map['mimeType'] as String?,
      sizeBytes: (map['sizeBytes'] as num?)?.toInt() ?? 0,
      width: (map['width'] as num?)?.toInt(),
      height: (map['height'] as num?)?.toInt(),
      durationMs: (map['durationMs'] as num?)?.toInt(),
      bucketName: map['bucketName'] as String?,
      relativePath: map['relativePath'] as String?,
      capturedAt: capturedRaw == null
          ? DateTime.now()
          : DateTime.tryParse(capturedRaw) ?? DateTime.now(),
    );
  }

  final int mediaId;
  final String uri;
  final String displayName;
  final String mediaType;
  final String? mimeType;
  final int sizeBytes;
  final int? width;
  final int? height;
  final int? durationMs;
  final String? bucketName;
  final String? relativePath;
  final DateTime capturedAt;

  bool get isVideo => mediaType == 'video';

  String get formatLabel {
    if (mimeType != null && mimeType!.contains('/')) {
      return mimeType!.split('/').last.toUpperCase();
    }
    final int dot = displayName.lastIndexOf('.');
    if (dot != -1 && dot < displayName.length - 1) {
      return displayName.substring(dot + 1).toUpperCase();
    }
    return isVideo ? 'VIDEO' : 'IMAGE';
  }

  String get resolutionLabel {
    if (width != null && height != null && width! > 0 && height! > 0) {
      return '${width}x$height';
    }
    return 'Unknown dimensions';
  }
}

/// Paginated response from MediaStore scanning.
class GalleryScanPage {
  const GalleryScanPage({
    required this.items,
    required this.hasMore,
    required this.nextOffset,
  });

  factory GalleryScanPage.empty() {
    return const GalleryScanPage(
      items: <GalleryMediaItem>[],
      hasMore: false,
      nextOffset: 0,
    );
  }

  factory GalleryScanPage.fromMap(Map<dynamic, dynamic> map) {
    final List<dynamic> rawItems =
        map['items'] as List<dynamic>? ?? <dynamic>[];
    return GalleryScanPage(
      items: rawItems
          .map(
            (dynamic item) =>
                GalleryMediaItem.fromMap(item as Map<dynamic, dynamic>),
          )
          .toList(growable: false),
      hasMore: map['hasMore'] as bool? ?? false,
      nextOffset: (map['nextOffset'] as num?)?.toInt() ?? 0,
    );
  }

  final List<GalleryMediaItem> items;
  final bool hasMore;
  final int nextOffset;
}
