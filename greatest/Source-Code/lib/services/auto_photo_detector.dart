import '../models/app_settings.dart';
import '../models/gallery_media_item.dart';
import 'adaptive_compression_engine.dart';

/// Filters newly detected MediaStore photos for automatic background queuing,
/// ignoring ClutterX outputs and preventing repeated processing loops.
abstract final class AutoPhotoDetector {
  static bool isClutterXGenerated(GalleryMediaItem item) {
    final String name = item.displayName.toLowerCase();
    final String relPath = (item.relativePath ?? '').toLowerCase();
    final String bucket = (item.bucketName ?? '').toLowerCase();
    final String uri = item.uri.toLowerCase();

    if (name.startsWith('opt_') || name.startsWith('clutterx_')) {
      return true;
    }
    if (relPath.contains('clutterx') ||
        relPath.contains('/optimized') ||
        bucket.contains('clutterx') ||
        uri.contains('/optimized/')) {
      return true;
    }
    return false;
  }

  static bool isEligibleForAutoQueue({
    required GalleryMediaItem item,
    required Set<String> seenOrOptimizedUris,
    AppSettings settings = const AppSettings(),
  }) {
    if (!settings.autoNewPhotoOptimization) return false;
    if (item.isVideo || item.uri.trim().isEmpty) return false;
    if (seenOrOptimizedUris.contains(item.uri)) return false;
    if (isClutterXGenerated(item)) return false;
    if (settings.isFolderExcluded(
      bucketName: item.bucketName,
      relativePath: item.relativePath,
    )) {
      return false;
    }
    if (item.sizeBytes > 0 &&
        item.sizeBytes < AdaptiveCompressionEngine.minCompressibleBytes) {
      return false;
    }
    return true;
  }
}
