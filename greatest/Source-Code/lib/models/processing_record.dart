/// Represents a real media optimization or compression operation.
class ProcessingRecord {
  const ProcessingRecord({
    required this.id,
    required this.title,
    required this.operationType,
    required this.originalBytes,
    required this.processedBytes,
    required this.createdAt,
    this.updatedAt,
    this.isRecoverable = false,
    this.isRecovered = false,
  });

  final String id;
  final String title;
  final String operationType;
  final int originalBytes;
  final int processedBytes;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final bool isRecoverable;
  final bool isRecovered;

  DateTime get effectiveUpdatedAt => updatedAt ?? createdAt;

  int get savedBytes =>
      originalBytes > processedBytes ? originalBytes - processedBytes : 0;

  ProcessingRecord copyWith({
    bool? isRecoverable,
    bool? isRecovered,
    DateTime? updatedAt,
  }) {
    return ProcessingRecord(
      id: id,
      title: title,
      operationType: operationType,
      originalBytes: originalBytes,
      processedBytes: processedBytes,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isRecoverable: isRecoverable ?? this.isRecoverable,
      isRecovered: isRecovered ?? this.isRecovered,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'title': title,
      'operationType': operationType,
      'originalBytes': originalBytes,
      'processedBytes': processedBytes,
      'createdAt': createdAt.toIso8601String(),
      if (updatedAt != null) 'updatedAt': updatedAt!.toIso8601String(),
      'isRecoverable': isRecoverable,
      'isRecovered': isRecovered,
    };
  }

  factory ProcessingRecord.fromJson(Map<String, dynamic> json) {
    final String? createdRaw = json['createdAt'] as String?;
    final String? updatedRaw = json['updatedAt'] as String?;
    return ProcessingRecord(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? 'Processed file',
      operationType: json['operationType'] as String? ?? 'Compression',
      originalBytes: (json['originalBytes'] as num?)?.toInt() ?? 0,
      processedBytes: (json['processedBytes'] as num?)?.toInt() ?? 0,
      createdAt: createdRaw == null
          ? DateTime.now()
          : DateTime.tryParse(createdRaw) ?? DateTime.now(),
      updatedAt: updatedRaw == null ? null : DateTime.tryParse(updatedRaw),
      isRecoverable: json['isRecoverable'] as bool? ?? false,
      isRecovered: json['isRecovered'] as bool? ?? false,
    );
  }
}

/// Aggregated statistics derived from actual [ProcessingRecord] entries.
class ProcessingStats {
  const ProcessingStats({
    required this.totalProcessed,
    required this.totalSavedBytes,
    required this.recoverableCount,
  });

  final int totalProcessed;
  final int totalSavedBytes;
  final int recoverableCount;
}
