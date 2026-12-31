import '../models/gallery_media_item.dart';

/// Represents a detected screenshot with confidence score and reasons.
class ScreenshotMatch {
  const ScreenshotMatch({
    required this.item,
    required this.confidence,
    required this.reasons,
  });

  final GalleryMediaItem item;
  final int confidence;
  final List<String> reasons;
}

/// Identifies screenshots from real MediaStore metadata and image
/// characteristics without ever deleting or modifying files automatically.
abstract final class ScreenshotDetector {
  static const int minConfidenceThreshold = 50;

  static const Set<int> _commonScreenWidths = <int>{
    720,
    750,
    828,
    1080,
    1125,
    1170,
    1200,
    1242,
    1284,
    1440,
  };

  static ScreenshotMatch? evaluate(GalleryMediaItem item) {
    if (item.isVideo) return null;

    int score = 0;
    final List<String> reasons = <String>[];

    final String bucket = (item.bucketName ?? '').toLowerCase();
    final String relPath = (item.relativePath ?? '').toLowerCase();
    final String name = item.displayName.toLowerCase();
    final String format = item.formatLabel.toLowerCase();

    if (bucket.contains('screenshot') || relPath.contains('screenshot')) {
      score += 60;
      reasons.add('Screenshots folder');
    }

    if (name.startsWith('screenshot') ||
        name.contains('screenshot_') ||
        name.contains('screen_shot') ||
        name.startsWith('scr_')) {
      score += 50;
      reasons.add('Screenshot filename');
    }

    final int w = item.width ?? 0;
    final int h = item.height ?? 0;
    if (w > 0 && h > 0) {
      final int shortEdge = w < h ? w : h;
      final int longEdge = w > h ? w : h;
      final double aspect = longEdge / shortEdge;
      final bool isScreenWidth = _commonScreenWidths.contains(shortEdge);
      final bool isTallAspect = aspect >= 1.65 && aspect <= 2.4;

      if (format == 'png' && isScreenWidth && isTallAspect) {
        score += 50;
        reasons.add('PNG screen resolution (${w}x$h)');
      } else if (isScreenWidth && isTallAspect) {
        score += 25;
        reasons.add('Mobile screen aspect (${w}x$h)');
      }
    }

    if (score < minConfidenceThreshold) {
      return null;
    }

    return ScreenshotMatch(
      item: item,
      confidence: score.clamp(0, 100),
      reasons: reasons,
    );
  }

  static List<ScreenshotMatch> detectAll(List<GalleryMediaItem> items) {
    final List<ScreenshotMatch> matches = <ScreenshotMatch>[];
    for (final GalleryMediaItem item in items) {
      final ScreenshotMatch? match = evaluate(item);
      if (match != null) {
        matches.add(match);
      }
    }
    return matches;
  }
}
