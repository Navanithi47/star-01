import fs from 'node:fs';
import path from 'node:path';
import { DatabaseSync } from 'node:sqlite';

export class ClutterServerStore {
  constructor(sqlitePath = ':memory:') {
    if (sqlitePath !== ':memory:') {
      fs.mkdirSync(path.dirname(sqlitePath), { recursive: true });
    }
    this.db = new DatabaseSync(sqlitePath);
    this.db.exec('PRAGMA foreign_keys = ON;');
    this.#initSchema();
  }

  #initSchema() {
    this.db.exec(`
      CREATE TABLE IF NOT EXISTS compression_presets (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL UNIQUE,
        image_quality INTEGER NOT NULL,
        max_width INTEGER,
        max_height INTEGER,
        video_bitrate_kbps INTEGER,
        updated_at TEXT NOT NULL
      );

      CREATE TABLE IF NOT EXISTS device_metadata (
        device_id TEXT NOT NULL,
        media_id TEXT NOT NULL,
        display_name TEXT NOT NULL,
        media_type TEXT NOT NULL,
        size_bytes INTEGER NOT NULL,
        checksum TEXT,
        captured_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        PRIMARY KEY (device_id, media_id)
      );

      CREATE INDEX IF NOT EXISTS idx_device_metadata_updated
        ON device_metadata(device_id, updated_at DESC);

      CREATE TABLE IF NOT EXISTS sync_records (
        device_id TEXT NOT NULL,
        record_id TEXT NOT NULL,
        title TEXT NOT NULL,
        operation_type TEXT NOT NULL,
        original_bytes INTEGER NOT NULL,
        processed_bytes INTEGER NOT NULL,
        is_recoverable INTEGER NOT NULL DEFAULT 0,
        is_recovered INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        synced_at TEXT NOT NULL,
        PRIMARY KEY (device_id, record_id)
      );

      CREATE INDEX IF NOT EXISTS idx_sync_records_synced
        ON sync_records(device_id, synced_at DESC);
    `);

    const now = new Date().toISOString();
    const insertPreset = this.db.prepare(`
      INSERT OR IGNORE INTO compression_presets
        (id, name, image_quality, max_width, max_height, video_bitrate_kbps, updated_at)
      VALUES (?, ?, ?, ?, ?, ?, ?)
    `);

    insertPreset.run('balanced', 'Balanced', 80, 1920, 1920, 2500, now);
    insertPreset.run('high_quality', 'High Quality', 92, 3840, 3840, 5000, now);
    insertPreset.run('space_saver', 'Space Saver', 65, 1280, 1280, 1200, now);
  }

  getPresets() {
    return this.db
      .prepare('SELECT * FROM compression_presets ORDER BY image_quality DESC')
      .all();
  }

  upsertMetadata(deviceId, items) {
    const now = new Date().toISOString();
    const stmt = this.db.prepare(`
      INSERT INTO device_metadata
        (device_id, media_id, display_name, media_type, size_bytes, checksum, captured_at, updated_at)
      VALUES (?, ?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT(device_id, media_id) DO UPDATE SET
        display_name = excluded.display_name,
        media_type = excluded.media_type,
        size_bytes = excluded.size_bytes,
        checksum = excluded.checksum,
        captured_at = excluded.captured_at,
        updated_at = excluded.updated_at
    `);

    this.db.exec('BEGIN');
    try {
      for (const item of items) {
        stmt.run(
          deviceId,
          item.mediaId,
          item.displayName,
          item.mediaType,
          item.sizeBytes,
          item.checksum ?? null,
          item.capturedAt,
          now
        );
      }
      this.db.exec('COMMIT');
    } catch (err) {
      this.db.exec('ROLLBACK');
      throw err;
    }

    return { upserted: items.length, updatedAt: now };
  }

  listMetadata(deviceId, limit = 100) {
    return this.db
      .prepare(
        'SELECT * FROM device_metadata WHERE device_id = ? ORDER BY updated_at DESC LIMIT ?'
      )
      .all(deviceId, limit);
  }

  pushSyncRecords(deviceId, records) {
    const now = new Date().toISOString();
    const stmt = this.db.prepare(`
      INSERT INTO sync_records
        (device_id, record_id, title, operation_type, original_bytes, processed_bytes, is_recoverable, is_recovered, created_at, updated_at, synced_at)
      VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT(device_id, record_id) DO UPDATE SET
        title = excluded.title,
        operation_type = excluded.operation_type,
        original_bytes = excluded.original_bytes,
        processed_bytes = excluded.processed_bytes,
        is_recovered = MAX(sync_records.is_recovered, excluded.is_recovered),
        is_recoverable = CASE
          WHEN MAX(sync_records.is_recovered, excluded.is_recovered) = 1 THEN 0
          ELSE excluded.is_recoverable
        END,
        updated_at = excluded.updated_at,
        synced_at = excluded.synced_at
      WHERE excluded.updated_at >= sync_records.updated_at
    `);

    this.db.exec('BEGIN');
    try {
      for (const rec of records) {
        stmt.run(
          deviceId,
          rec.id,
          rec.title,
          rec.operationType,
          rec.originalBytes,
          rec.processedBytes,
          rec.isRecoverable ? 1 : 0,
          rec.isRecovered ? 1 : 0,
          rec.createdAt,
          rec.updatedAt ?? rec.createdAt,
          now
        );
      }
      this.db.exec('COMMIT');
    } catch (err) {
      this.db.exec('ROLLBACK');
      throw err;
    }

    return { synced: records.length, syncedAt: now };
  }

  pullSyncRecords(deviceId, since = null) {
    if (since) {
      return this.db
        .prepare(
          'SELECT * FROM sync_records WHERE device_id = ? AND synced_at > ? ORDER BY synced_at ASC'
        )
        .all(deviceId, since);
    }
    return this.db
      .prepare(
        'SELECT * FROM sync_records WHERE device_id = ? ORDER BY synced_at DESC'
      )
      .all(deviceId);
  }

  close() {
    this.db.close();
  }
}
