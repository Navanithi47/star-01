import 'package:clutterx/models/processing_record.dart';
import 'package:clutterx/services/storage_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('StorageCalculator', () {
    test(
      'distinguishes accessible media, potential savings, optimized copies, and actual recovered bytes without double counting',
      () {
        const MediaStorageSummary summary = MediaStorageSummary(
          photoCount: 10,
          photoBytes: 10000000,
          videoCount: 2,
          videoBytes: 10000000,
        );

        final DateTime now = DateTime.utc(2026, 12, 31);
        final List<ProcessingRecord> records = <ProcessingRecord>[
          // Finalized compression: original removed -> 3 MB actually recovered, 1 MB optimized copy.
          ProcessingRecord(
            id: 'r1',
            title: 'IMG_1.jpg',
            operationType: 'compression',
            originalBytes: 4000000,
            processedBytes: 1000000,
            isRecoverable: false,
            isRecovered: false,
            createdAt: now,
          ),
          // Duplicate ID should be ignored (no double counting).
          ProcessingRecord(
            id: 'r1',
            title: 'IMG_1.jpg',
            operationType: 'compression',
            originalBytes: 4000000,
            processedBytes: 1000000,
            isRecoverable: false,
            isRecovered: false,
            createdAt: now,
          ),
          // Staged in Recovery: 6 MB original still on disk -> 0 actual recovered yet, 2 MB optimized copy.
          ProcessingRecord(
            id: 'r2',
            title: 'VID_1.mp4',
            operationType: 'compression',
            originalBytes: 6000000,
            processedBytes: 2000000,
            isRecoverable: true,
            isRecovered: false,
            createdAt: now,
          ),
          // Restored item: excluded from recovered and optimized copies.
          ProcessingRecord(
            id: 'r3',
            title: 'IMG_2.jpg',
            operationType: 'compression',
            originalBytes: 2000000,
            processedBytes: 500000,
            isRecoverable: false,
            isRecovered: true,
            createdAt: now,
          ),
        ];

        final StorageBreakdown breakdown = StorageCalculator.calculate(
          mediaSummary: summary,
          records: records,
          imageSavingsRatio: 0.4,
          videoSavingsRatio: 0.4,
        );

        expect(breakdown.photoBytes, 10000000);
        expect(breakdown.videoBytes, 10000000);
        expect(breakdown.accessibleMediaBytes, 20000000);
        expect(breakdown.optimizedCopyBytes, 3000000);
        expect(breakdown.stagedRecoverableBytes, 6000000);
        expect(breakdown.actualRecoveredBytes, 3000000);
        // Remaining unprocessed = 20,000,000 - (4,000,000 + 6,000,000) = 10,000,000; 40% = 4,000,000.
        expect(breakdown.potentialSavingsBytes, 4000000);
      },
    );
  });
}
