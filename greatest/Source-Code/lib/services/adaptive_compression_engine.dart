import '../models/gallery_media_item.dart';

/// Strategy selected by [AdaptiveCompressionEngine] for a single photo.
enum CompressionStrategy {
  skipAlreadyOptimal,
  losslessPreserveAlpha,
  visuallyConservativeJpeg,
  visuallyConservativeWebp,
}

/// Concrete compression parameters computed for a photo.
class CompressionPlan {
  const CompressionPlan({
    required this.strategy,
    required this.targetFormat,
    required this.quality,
    required this.preserveResolution,
    required this.preserveTransparency,
    required this.reason,
    this.maxDimension,
  });

  final CompressionStrategy strategy;
  final String targetFormat;
  final int quality;
  final bool preserveResolution;
  final bool preserveTransparency;
  final String reason;
  final int? maxDimension;

  bool get shouldSkip => strategy == CompressionStrategy.skipAlreadyOptimal;
}

/// Result returned after executing an adaptive compression job.
class AdaptiveCompressionResult {
  const AdaptiveCompressionResult({
    required this.originalBytes,
    required this.compressedBytes,
    required this.outputFormat,
    required this.width,
    required this.height,
    required this.preservedResolution,
    required this.preservedTransparency,
    required this.skipped,
    this.verified = false,
    this.orientationPreserved = true,
    this.appliedQuality = 100,
    this.outputPath,
    this.reason,
  });

  factory AdaptiveCompressionResult.fromMap(Map<dynamic, dynamic> map) {
    return AdaptiveCompressionResult(
      originalBytes: (map['originalBytes'] as num?)?.toInt() ?? 0,
      compressedBytes: (map['compressedBytes'] as num?)?.toInt() ?? 0,
      outputFormat: map['outputFormat'] as String? ?? 'original',
      width: (map['width'] as num?)?.toInt() ?? 0,
      height: (map['height'] as num?)?.toInt() ?? 0,
      preservedResolution: map['preservedResolution'] as bool? ?? true,
      preservedTransparency: map['preservedTransparency'] as bool? ?? true,
      skipped: map['skipped'] as bool? ?? true,
      verified: map['verified'] as bool? ?? false,
      orientationPreserved: map['orientationPreserved'] as bool? ?? true,
      appliedQuality: (map['appliedQuality'] as num?)?.toInt() ?? 100,
      outputPath: map['outputPath'] as String?,
      reason: map['reason'] as String?,
    );
  }

  final int originalBytes;
  final int compressedBytes;
  final String outputFormat;
  final int width;
  final int height;
  final bool preservedResolution;
  final bool preservedTransparency;
  final bool skipped;
  final bool verified;
  final bool orientationPreserved;
  final int appliedQuality;
  final String? outputPath;
  final String? reason;

  int get savedBytes =>
      (!skipped && verified && originalBytes > compressedBytes)
          ? originalBytes - compressedBytes
          : 0;
}

/// Analyzes photo size, dimensions, format, and transparency to select
/// lossless or visually conservative compression without unnecessary resizing.
abstract final class AdaptiveCompressionEngine {
  static const int minCompressibleBytes = 150 * 1024; // 150 KB
  static const int ultraHighResEdge = 4096;

  static CompressionPlan plan({
    required GalleryMediaItem item,
    bool hasAlpha = false,
    bool limitHeavyMedia = false,
    bool smartSpaceSaver = true,
    int? qualityOverride,
  }) {
    final String format = item.formatLabel.toLowerCase();
    final int w = item.width ?? 0;
    final int h = item.height ?? 0;
    final int pixels = w * h;
    final int maxEdge = w > h ? w : h;

    // 1. Skip already compact photos so we never degrade quality for negligible gain.
    if (item.sizeBytes > 0 && item.sizeBytes < minCompressibleBytes) {
      return CompressionPlan(
        strategy: CompressionStrategy.skipAlreadyOptimal,
        targetFormat: format,
        quality: 100,
        preserveResolution: true,
        preserveTransparency: true,
        reason: 'Already compact (< 150 KB); keeping original untouched.',
      );
    }

    // 2. Preserve transparency with lossless PNG/WebP — never flatten to JPEG.
    if (hasAlpha || format == 'png' || format == 'gif') {
      final bool isVeryLargePng = item.sizeBytes > 2 * 1024 * 1024;
      return CompressionPlan(
        strategy: CompressionStrategy.losslessPreserveAlpha,
        targetFormat: isVeryLargePng ? 'webp_lossless' : 'png',
        quality: 100,
        preserveResolution: true,
        preserveTransparency: true,
        reason:
            'Preserving transparency and sharp edges with lossless '
            '${isVeryLargePng ? 'WebP' : 'PNG'} compression at original resolution.',
      );
    }

    // 3. Only downscale extreme resolutions when device memory/storage is constrained.
    final bool shouldCapResolution =
        limitHeavyMedia && maxEdge > ultraHighResEdge;
    final int? targetMaxDim = shouldCapResolution ? ultraHighResEdge : null;

    // 4. Choose visually conservative quality based on bytes-per-pixel density
    //    or user-configured quality preference.
    final double bytesPerPixel = pixels > 0 ? item.sizeBytes / pixels : 0.5;
    final int adaptiveQuality = bytesPerPixel > 1.2
        ? 86
        : (bytesPerPixel > 0.45 ? 88 : 92);
    final int quality = qualityOverride != null
        ? qualityOverride.clamp(65, 95)
        : (smartSpaceSaver ? adaptiveQuality : 92);

    if (format == 'webp') {
      return CompressionPlan(
        strategy: CompressionStrategy.visuallyConservativeWebp,
        targetFormat: 'webp_lossy',
        quality: quality,
        preserveResolution: !shouldCapResolution,
        preserveTransparency: true,
        maxDimension: targetMaxDim,
        reason:
            'Visually conservative WebP (Q$quality) '
            '${shouldCapResolution ? 'capped to ${ultraHighResEdge}px for low-memory safety' : 'preserving original resolution'}.',
      );
    }

    return CompressionPlan(
      strategy: CompressionStrategy.visuallyConservativeJpeg,
      targetFormat: 'jpeg',
      quality: quality,
      preserveResolution: !shouldCapResolution,
      preserveTransparency: false,
      maxDimension: targetMaxDim,
      reason:
          'Visually conservative JPEG (Q$quality) '
          '${shouldCapResolution ? 'capped to ${ultraHighResEdge}px for low-memory safety' : 'preserving original resolution'}.',
    );
  }
}
