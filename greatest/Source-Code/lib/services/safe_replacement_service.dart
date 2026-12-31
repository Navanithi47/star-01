import 'adaptive_compression_engine.dart';

/// Enforces original-media protection rules:
/// - Never silently overwrites or deletes originals.
/// - Requires verified optimized output and explicit user opt-in before
///   initiating an Android-authorized deletion request.
abstract final class SafeReplacementService {
  static bool canRequestOriginalRemoval({
    required bool replacementExplicitlyEnabled,
    required AdaptiveCompressionResult optimizedResult,
  }) {
    if (!replacementExplicitlyEnabled) return false;
    if (optimizedResult.skipped || !optimizedResult.verified) return false;
    if (optimizedResult.outputPath == null ||
        optimizedResult.outputPath!.trim().isEmpty) {
      return false;
    }
    if (optimizedResult.savedBytes <= 0) return false;
    return true;
  }
}
