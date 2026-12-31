/// Represents a real media optimization or compression operation.
class ProcessingRecord {
  const ProcessingRecord({
    required this.id,
    required this.title,
    required this.operationType,
    required this.originalBytes,
    required this.processedBytes,
    required this.createdAt,
    this.isRecoverable = false,
    this.isRecovered = false,
  });

  final String id;
  final String title;
  final String operationType;
  final int originalBytes;
  final int processedBytes;
  final DateTime createdAt;
  final bool isRecoverable;
  final bool isRecovered;

  int get savedBytes =>
      originalBytes > processedBytes ? originalBytes - processedBytes : 0;

  ProcessingRecord copyWith({
    bool? isRecoverable,
    bool? isRecovered,
  }) {
    return ProcessingRecord(
      id: id,
      title: title,
      operationType: operationType,
      originalBytes: originalBytes,
      processedBytes: processedBytes,
      createdAt: createdAt,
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
      'isRecoverable': isRecoverable,
      'isRecovered': isRecovered,
    };
  }

  factory ProcessingRecord.fromJson(Map<String, dynamic> json) {
    final String? createdRaw = json['createdAt'] as String?;
    return ProcessingRecord(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? 'Processed file',
      operationType: json['operationType'] as String? ?? 'Compression',
      originalBytes: (json['originalBytes'] as num?)?.toInt() ?? 0,
      processedBytes: (json['processedBytes'] as num?)?.toInt() ?? 0,
      createdAt: createdRaw == null
          ? DateTime.now()
          : DateTime.tryParse(createdRaw) ?? DateTime.now(),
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
