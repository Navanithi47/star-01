import 'package:clutterx/models/processing_record.dart';
import 'package:clutterx/models/sqlite_models.dart';
import 'package:clutterx/services/clutter_database_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late ClutterDatabaseService db;

  setUp(() async {
    db = await ClutterDatabaseService.open(
      factory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
  });

  tearDown(() async {
    await db.close();
  });

  test('seeds compression settings and switches active preset transactionally',
      () async {
    final List<CompressionSetting> settings =
        await db.getCompressionSettings();
    expect(settings, hasLength(3));
    expect(settings.first.id, 'balanced');
    expect(settings.first.isActive, isTrue);

    await db.setActiveCompressionSetting('space_saver');
    final List<CompressionSetting> updated = await db.getCompressionSettings();
    final CompressionSetting active = updated.firstWhere((s) => s.isActive);
    expect(active.id, 'space_saver');
    expect(updated.where((s) => s.isActive), hasLength(1));
  });

  test('enforces active queue uniqueness and records history transactionally',
      () async {
    final DateTime now = DateTime.utc(2026, 12, 31);
    final MediaMetadata media = MediaMetadata(
      id: 'media-1',
      uri: 'content://media/1',
      displayName: 'IMG_001.jpg',
      mediaType: 'image',
      sizeBytes: 5000000,
      capturedAt: now,
      updatedAt: now,
    );
    final FileReference originalRef = FileReference(
      id: 'ref-orig-1',
      mediaId: 'media-1',
      role: 'original',
      filePath: '/storage/emulated/0/DCIM/IMG_001.jpg',
      fileSizeBytes: 5000000,
      createdAt: now,
    );

    await db.upsertMediaWithOriginalRef(media: media, originalRef: originalRef);

    final QueueJob job = QueueJob(
      id: 'job-1',
      mediaId: 'media-1',
      settingId: 'balanced',
      operationType: 'compression',
      status: 'queued',
      priority: 1,
      createdAt: now,
      updatedAt: now,
    );
    await db.enqueueJob(job);

    // Duplicate queued job for the same media & operation must fail.
    await expectLater(
      db.enqueueJob(
        QueueJob(
          id: 'job-duplicate',
          mediaId: 'media-1',
          settingId: 'balanced',
          operationType: 'compression',
          status: 'queued',
          createdAt: now,
          updatedAt: now,
        ),
      ),
      throwsA(isA<DatabaseException>()),
    );

    final FileReference optimizedRef = FileReference(
      id: 'ref-opt-1',
      mediaId: 'media-1',
      role: 'optimized',
      filePath: '/data/user/0/com.clutterx.app/files/IMG_001_opt.jpg',
      fileSizeBytes: 1200000,
      createdAt: now,
    );
    final ProcessingRecord record = ProcessingRecord(
      id: 'hist-1',
      title: 'IMG_001.jpg',
      operationType: 'compression',
      originalBytes: 5000000,
      processedBytes: 1200000,
      isRecoverable: true,
      createdAt: now,
    );

    await db.completeQueueJobAndRecordHistory(
      jobId: 'job-1',
      optimizedRef: optimizedRef,
      historyRecord: record,
    );

    expect(await db.getPendingQueueJobs(), isEmpty);
    expect(await db.getFileReferences('media-1'), hasLength(2));
    final List<ProcessingRecord> history = await db.getHistoryRecords();
    expect(history, hasLength(1));
    expect(history.first.savedBytes, 3800000);

    await db.markHistoryRecovered('hist-1');
    final List<ProcessingRecord> afterRecovery = await db.getHistoryRecords();
    expect(afterRecovery.first.isRecovered, isTrue);
    expect(afterRecovery.first.isRecoverable, isFalse);
  });

  test('persists user preferences', () async {
    await db.setPreference('last_preset', 'balanced');
    expect(await db.getPreference('last_preset'), 'balanced');
  });

  test('prevents duplicate sync records and resolves conflicts safely',
      () async {
    final DateTime t1 = DateTime.utc(2026, 12, 31, 10, 0);
    final DateTime t2 = DateTime.utc(2026, 12, 31, 11, 0);

    await db.insertHistoryRecord(
      ProcessingRecord(
        id: 'sync-1',
        title: 'Local pending edit',
        operationType: 'compression',
        originalBytes: 3000,
        processedBytes: 1000,
        isRecoverable: false,
        isRecovered: true,
        createdAt: t1,
        updatedAt: t2,
      ),
    );

    expect(await db.getPendingSyncHistory(), hasLength(1));

    // Remote older record must not overwrite newer local pending edit,
    // and remote new record is inserted without duplicating sync-1.
    await db.mergeRemoteSyncRecords(<ProcessingRecord>[
      ProcessingRecord(
        id: 'sync-1',
        title: 'Stale remote title',
        operationType: 'compression',
        originalBytes: 3000,
        processedBytes: 1500,
        isRecoverable: true,
        isRecovered: false,
        createdAt: t1,
        updatedAt: t1,
      ),
      ProcessingRecord(
        id: 'sync-2',
        title: 'Remote synced item',
        operationType: 'gallery_optimize',
        originalBytes: 5000,
        processedBytes: 2000,
        createdAt: t1,
        updatedAt: t2,
      ),
    ]);

    final List<ProcessingRecord> all = await db.getHistoryRecords();
    expect(all, hasLength(2));
    final ProcessingRecord localWin = all.firstWhere((r) => r.id == 'sync-1');
    expect(localWin.title, 'Local pending edit');
    expect(localWin.isRecovered, isTrue);

    await db.markHistorySynced(<String>['sync-1']);
    expect(await db.getPendingSyncHistory(), isEmpty);
  });
}
