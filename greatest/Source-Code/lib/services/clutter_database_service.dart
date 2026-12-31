import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/processing_record.dart';
import '../models/sqlite_models.dart';

/// Optional SQLite database provider; overridden in `main.dart` and tests.
final clutterDatabaseProvider = Provider<ClutterDatabaseService?>((ref) => null);

/// Transaction-safe SQLite persistence for media metadata, file references,
/// compression settings, processing queues, history, and user preferences.
class ClutterDatabaseService {
  ClutterDatabaseService(this._db);

  static const int schemaVersion = 1;
  static const String databaseFileName = 'clutterx.db';

  final Database _db;

  /// Opens the SQLite database at [databasePath] (or the default app DB path).
  static Future<ClutterDatabaseService> open({
    DatabaseFactory? factory,
    String? databasePath,
  }) async {
    final DatabaseFactory effectiveFactory = factory ?? databaseFactory;
    final String path =
        databasePath ??
        p.join(await effectiveFactory.getDatabasesPath(), databaseFileName);

    final Database db = await effectiveFactory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: schemaVersion,
        onConfigure: (Database db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (Database db, int version) async {
          await _createSchema(db);
          await _seedDefaultCompressionSettings(db);
        },
      ),
    );

    return ClutterDatabaseService(db);
  }

  static Future<void> _createSchema(Database db) async {
    await db.execute('''
      CREATE TABLE media_items (
        id TEXT PRIMARY KEY,
        uri TEXT NOT NULL UNIQUE,
        display_name TEXT NOT NULL,
        media_type TEXT NOT NULL,
        mime_type TEXT,
        size_bytes INTEGER NOT NULL DEFAULT 0,
        width INTEGER,
        height INTEGER,
        duration_ms INTEGER,
        checksum TEXT,
        captured_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_media_type_captured '
      'ON media_items(media_type, captured_at DESC)',
    );
    await db.execute(
      'CREATE INDEX idx_media_checksum ON media_items(checksum)',
    );

    await db.execute('''
      CREATE TABLE file_references (
        id TEXT PRIMARY KEY,
        media_id TEXT NOT NULL REFERENCES media_items(id) ON DELETE CASCADE,
        role TEXT NOT NULL,
        file_path TEXT NOT NULL,
        file_size_bytes INTEGER NOT NULL DEFAULT 0,
        is_active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL,
        UNIQUE(media_id, role, file_path)
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_file_refs_media_role '
      'ON file_references(media_id, role)',
    );

    await db.execute('''
      CREATE TABLE compression_settings (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL UNIQUE,
        image_quality INTEGER NOT NULL,
        max_width INTEGER,
        max_height INTEGER,
        video_bitrate_kbps INTEGER,
        preserve_exif INTEGER NOT NULL DEFAULT 1,
        keep_original_for_recovery INTEGER NOT NULL DEFAULT 1,
        is_active INTEGER NOT NULL DEFAULT 0,
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_compression_active '
      'ON compression_settings(is_active)',
    );

    await db.execute('''
      CREATE TABLE processing_queue (
        id TEXT PRIMARY KEY,
        media_id TEXT NOT NULL REFERENCES media_items(id) ON DELETE CASCADE,
        setting_id TEXT REFERENCES compression_settings(id) ON DELETE SET NULL,
        operation_type TEXT NOT NULL,
        status TEXT NOT NULL,
        priority INTEGER NOT NULL DEFAULT 0,
        attempts INTEGER NOT NULL DEFAULT 0,
        error_message TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_queue_status_priority '
      'ON processing_queue(status, priority DESC, created_at ASC)',
    );
    await db.execute(
      'CREATE UNIQUE INDEX idx_queue_active_unique '
      'ON processing_queue(media_id, operation_type) '
      "WHERE status IN ('queued', 'processing')",
    );

    await db.execute('''
      CREATE TABLE processing_history (
        id TEXT PRIMARY KEY,
        media_id TEXT REFERENCES media_items(id) ON DELETE SET NULL,
        title TEXT NOT NULL,
        operation_type TEXT NOT NULL,
        original_bytes INTEGER NOT NULL,
        processed_bytes INTEGER NOT NULL,
        is_recoverable INTEGER NOT NULL DEFAULT 0,
        is_recovered INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_history_created '
      'ON processing_history(created_at DESC)',
    );
    await db.execute(
      'CREATE INDEX idx_history_recoverable '
      'ON processing_history(is_recoverable, is_recovered)',
    );

    await db.execute('''
      CREATE TABLE user_preferences (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
  }

  static Future<void> _seedDefaultCompressionSettings(Database db) async {
    final String now = DateTime.now().toIso8601String();
    final List<CompressionSetting> defaults = <CompressionSetting>[
      CompressionSetting(
        id: 'balanced',
        name: 'Balanced',
        imageQuality: 80,
        maxWidth: 1920,
        maxHeight: 1920,
        videoBitrateKbps: 2500,
        isActive: true,
        updatedAt: DateTime.parse(now),
      ),
      CompressionSetting(
        id: 'high_quality',
        name: 'High Quality',
        imageQuality: 92,
        maxWidth: 3840,
        maxHeight: 3840,
        videoBitrateKbps: 5000,
        isActive: false,
        updatedAt: DateTime.parse(now),
      ),
      CompressionSetting(
        id: 'space_saver',
        name: 'Space Saver',
        imageQuality: 65,
        maxWidth: 1280,
        maxHeight: 1280,
        videoBitrateKbps: 1200,
        isActive: false,
        updatedAt: DateTime.parse(now),
      ),
    ];

    for (final CompressionSetting setting in defaults) {
      await db.insert(
        'compression_settings',
        setting.toRow(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
  }

  Future<void> upsertMediaWithOriginalRef({
    required MediaMetadata media,
    required FileReference originalRef,
  }) async {
    await _db.transaction((Transaction txn) async {
      await txn.insert(
        'media_items',
        media.toRow(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await txn.insert(
        'file_references',
        originalRef.toRow(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  Future<List<FileReference>> getFileReferences(String mediaId) async {
    final List<Map<String, Object?>> rows = await _db.query(
      'file_references',
      where: 'media_id = ?',
      whereArgs: <Object?>[mediaId],
      orderBy: 'created_at ASC',
    );
    return rows.map(FileReference.fromRow).toList(growable: false);
  }

  Future<List<CompressionSetting>> getCompressionSettings() async {
    final List<Map<String, Object?>> rows = await _db.query(
      'compression_settings',
      orderBy: 'is_active DESC, name ASC',
    );
    return rows.map(CompressionSetting.fromRow).toList(growable: false);
  }

  Future<void> setActiveCompressionSetting(String settingId) async {
    final String now = DateTime.now().toIso8601String();
    await _db.transaction((Transaction txn) async {
      await txn.update('compression_settings', <String, Object?>{
        'is_active': 0,
        'updated_at': now,
      });
      await txn.update(
        'compression_settings',
        <String, Object?>{'is_active': 1, 'updated_at': now},
        where: 'id = ?',
        whereArgs: <Object?>[settingId],
      );
    });
  }

  Future<void> enqueueJob(QueueJob job) async {
    await _db.transaction((Transaction txn) async {
      await txn.insert(
        'processing_queue',
        job.toRow(),
        conflictAlgorithm: ConflictAlgorithm.abort,
      );
    });
  }

  Future<List<QueueJob>> getPendingQueueJobs() async {
    final List<Map<String, Object?>> rows = await _db.query(
      'processing_queue',
      where: "status IN ('queued', 'processing')",
      orderBy: 'priority DESC, created_at ASC',
    );
    return rows.map(QueueJob.fromRow).toList(growable: false);
  }

  Future<void> completeQueueJobAndRecordHistory({
    required String jobId,
    required FileReference optimizedRef,
    required ProcessingRecord historyRecord,
  }) async {
    final String now = DateTime.now().toIso8601String();
    await _db.transaction((Transaction txn) async {
      await txn.update(
        'processing_queue',
        <String, Object?>{'status': 'completed', 'updated_at': now},
        where: 'id = ?',
        whereArgs: <Object?>[jobId],
      );
      await txn.insert(
        'file_references',
        optimizedRef.toRow(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await txn.insert(
        'processing_history',
        <String, Object?>{
          'id': historyRecord.id,
          'media_id': optimizedRef.mediaId,
          'title': historyRecord.title,
          'operation_type': historyRecord.operationType,
          'original_bytes': historyRecord.originalBytes,
          'processed_bytes': historyRecord.processedBytes,
          'is_recoverable': historyRecord.isRecoverable ? 1 : 0,
          'is_recovered': historyRecord.isRecovered ? 1 : 0,
          'created_at': historyRecord.createdAt.toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  Future<List<ProcessingRecord>> getHistoryRecords() async {
    final List<Map<String, Object?>> rows = await _db.query(
      'processing_history',
      orderBy: 'created_at DESC',
    );
    return rows
        .map(
          (Map<String, Object?> row) => ProcessingRecord(
            id: row['id'] as String,
            title: row['title'] as String,
            operationType: row['operation_type'] as String,
            originalBytes: (row['original_bytes'] as num).toInt(),
            processedBytes: (row['processed_bytes'] as num).toInt(),
            isRecoverable: (row['is_recoverable'] as num).toInt() == 1,
            isRecovered: (row['is_recovered'] as num).toInt() == 1,
            createdAt: DateTime.parse(row['created_at'] as String),
          ),
        )
        .toList(growable: false);
  }

  Future<void> insertHistoryRecord(ProcessingRecord record) async {
    await _db.transaction((Transaction txn) async {
      await txn.insert(
        'processing_history',
        <String, Object?>{
          'id': record.id,
          'media_id': null,
          'title': record.title,
          'operation_type': record.operationType,
          'original_bytes': record.originalBytes,
          'processed_bytes': record.processedBytes,
          'is_recoverable': record.isRecoverable ? 1 : 0,
          'is_recovered': record.isRecovered ? 1 : 0,
          'created_at': record.createdAt.toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  Future<void> markHistoryRecovered(String id) async {
    await _db.transaction((Transaction txn) async {
      await txn.update(
        'processing_history',
        <String, Object?>{'is_recovered': 1, 'is_recoverable': 0},
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
    });
  }

  Future<void> clearHistory() async {
    await _db.transaction((Transaction txn) async {
      await txn.delete('processing_history');
    });
  }

  Future<void> setPreference(String key, String value) async {
    await _db.transaction((Transaction txn) async {
      await txn.insert(
        'user_preferences',
        <String, Object?>{
          'key': key,
          'value': value,
          'updated_at': DateTime.now().toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  Future<String?> getPreference(String key) async {
    final List<Map<String, Object?>> rows = await _db.query(
      'user_preferences',
      columns: <String>['value'],
      where: 'key = ?',
      whereArgs: <Object?>[key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String;
  }

  Future<void> close() => _db.close();
}
