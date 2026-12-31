/// Metadata for a photo or video tracked by ClutterX.
class MediaMetadata {
  const MediaMetadata({
    required this.id,
    required this.uri,
    required this.displayName,
    required this.mediaType,
    this.mimeType,
    required this.sizeBytes,
    this.width,
    this.height,
    this.durationMs,
    this.checksum,
    required this.capturedAt,
    required this.updatedAt,
  });

  final String id;
  final String uri;
  final String displayName;
  final String mediaType;
  final String? mimeType;
  final int sizeBytes;
  final int? width;
  final int? height;
  final int? durationMs;
  final String? checksum;
  final DateTime capturedAt;
  final DateTime updatedAt;

  Map<String, Object?> toRow() {
    return <String, Object?>{
      'id': id,
      'uri': uri,
      'display_name': displayName,
      'media_type': mediaType,
      'mime_type': mimeType,
      'size_bytes': sizeBytes,
      'width': width,
      'height': height,
      'duration_ms': durationMs,
      'checksum': checksum,
      'captured_at': capturedAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory MediaMetadata.fromRow(Map<String, Object?> row) {
    return MediaMetadata(
      id: row['id'] as String,
      uri: row['uri'] as String,
      displayName: row['display_name'] as String,
      mediaType: row['media_type'] as String,
      mimeType: row['mime_type'] as String?,
      sizeBytes: (row['size_bytes'] as num).toInt(),
      width: (row['width'] as num?)?.toInt(),
      height: (row['height'] as num?)?.toInt(),
      durationMs: (row['duration_ms'] as num?)?.toInt(),
      checksum: row['checksum'] as String?,
      capturedAt: DateTime.parse(row['captured_at'] as String),
      updatedAt: DateTime.parse(row['updated_at'] as String),
    );
  }
}

/// Reference to an original, optimized, or recovery-backup file on disk.
class FileReference {
  const FileReference({
    required this.id,
    required this.mediaId,
    required this.role,
    required this.filePath,
    required this.fileSizeBytes,
    this.isActive = true,
    required this.createdAt,
  });

  final String id;
  final String mediaId;
  final String role;
  final String filePath;
  final int fileSizeBytes;
  final bool isActive;
  final DateTime createdAt;

  Map<String, Object?> toRow() {
    return <String, Object?>{
      'id': id,
      'media_id': mediaId,
      'role': role,
      'file_path': filePath,
      'file_size_bytes': fileSizeBytes,
      'is_active': isActive ? 1 : 0,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory FileReference.fromRow(Map<String, Object?> row) {
    return FileReference(
      id: row['id'] as String,
      mediaId: row['media_id'] as String,
      role: row['role'] as String,
      filePath: row['file_path'] as String,
      fileSizeBytes: (row['file_size_bytes'] as num).toInt(),
      isActive: (row['is_active'] as num).toInt() == 1,
      createdAt: DateTime.parse(row['created_at'] as String),
    );
  }
}

/// Saved compression preset or user-configured compression profile.
class CompressionSetting {
  const CompressionSetting({
    required this.id,
    required this.name,
    required this.imageQuality,
    this.maxWidth,
    this.maxHeight,
    this.videoBitrateKbps,
    this.preserveExif = true,
    this.keepOriginalForRecovery = true,
    this.isActive = false,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final int imageQuality;
  final int? maxWidth;
  final int? maxHeight;
  final int? videoBitrateKbps;
  final bool preserveExif;
  final bool keepOriginalForRecovery;
  final bool isActive;
  final DateTime updatedAt;

  Map<String, Object?> toRow() {
    return <String, Object?>{
      'id': id,
      'name': name,
      'image_quality': imageQuality,
      'max_width': maxWidth,
      'max_height': maxHeight,
      'video_bitrate_kbps': videoBitrateKbps,
      'preserve_exif': preserveExif ? 1 : 0,
      'keep_original_for_recovery': keepOriginalForRecovery ? 1 : 0,
      'is_active': isActive ? 1 : 0,
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory CompressionSetting.fromRow(Map<String, Object?> row) {
    return CompressionSetting(
      id: row['id'] as String,
      name: row['name'] as String,
      imageQuality: (row['image_quality'] as num).toInt(),
      maxWidth: (row['max_width'] as num?)?.toInt(),
      maxHeight: (row['max_height'] as num?)?.toInt(),
      videoBitrateKbps: (row['video_bitrate_kbps'] as num?)?.toInt(),
      preserveExif: (row['preserve_exif'] as num).toInt() == 1,
      keepOriginalForRecovery:
          (row['keep_original_for_recovery'] as num).toInt() == 1,
      isActive: (row['is_active'] as num).toInt() == 1,
      updatedAt: DateTime.parse(row['updated_at'] as String),
    );
  }
}

/// Queued or active background optimization job.
class QueueJob {
  const QueueJob({
    required this.id,
    required this.mediaId,
    this.settingId,
    required this.operationType,
    required this.status,
    this.priority = 0,
    this.attempts = 0,
    this.errorMessage,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String mediaId;
  final String? settingId;
  final String operationType;
  final String status;
  final int priority;
  final int attempts;
  final String? errorMessage;
  final DateTime createdAt;
  final DateTime updatedAt;

  Map<String, Object?> toRow() {
    return <String, Object?>{
      'id': id,
      'media_id': mediaId,
      'setting_id': settingId,
      'operation_type': operationType,
      'status': status,
      'priority': priority,
      'attempts': attempts,
      'error_message': errorMessage,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory QueueJob.fromRow(Map<String, Object?> row) {
    return QueueJob(
      id: row['id'] as String,
      mediaId: row['media_id'] as String,
      settingId: row['setting_id'] as String?,
      operationType: row['operation_type'] as String,
      status: row['status'] as String,
      priority: (row['priority'] as num).toInt(),
      attempts: (row['attempts'] as num).toInt(),
      errorMessage: row['error_message'] as String?,
      createdAt: DateTime.parse(row['created_at'] as String),
      updatedAt: DateTime.parse(row['updated_at'] as String),
    );
  }
}
