import 'package:clutterx/services/adaptive_compression_engine.dart';
import 'package:clutterx/services/safe_replacement_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SafeReplacementService', () {
    const AdaptiveCompressionResult verifiedResult = AdaptiveCompressionResult(
      originalBytes: 4000000,
      compressedBytes: 1200000,
      outputFormat: 'jpeg',
      width: 4000,
      height: 3000,
      preservedResolution: true,
      preservedTransparency: false,
      orientationPreserved: true,
      appliedQuality: 88,
      verified: true,
      skipped: false,
      outputPath: '/data/user/0/com.clutterx.app/files/opt_1.jpg',
    );

    const AdaptiveCompressionResult unverifiedResult =
        AdaptiveCompressionResult(
          originalBytes: 4000000,
          compressedBytes: 1200000,
          outputFormat: 'jpeg',
          width: 4000,
          height: 3000,
          preservedResolution: true,
          preservedTransparency: false,
          verified: false,
          skipped: false,
          outputPath: '/data/user/0/com.clutterx.app/files/opt_1.jpg',
        );

    test('blocks replacement when opt-in is disabled or output is unverified', () {
      expect(
        SafeReplacementService.canRequestOriginalRemoval(
          replacementExplicitlyEnabled: false,
          optimizedResult: verifiedResult,
        ),
        isFalse,
      );
      expect(
        SafeReplacementService.canRequestOriginalRemoval(
          replacementExplicitlyEnabled: true,
          optimizedResult: unverifiedResult,
        ),
        isFalse,
      );
      expect(
        SafeReplacementService.canRequestOriginalRemoval(
          replacementExplicitlyEnabled: true,
          optimizedResult: verifiedResult,
        ),
        isTrue,
      );
    });
  });
}
