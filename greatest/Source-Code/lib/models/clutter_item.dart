/// A single household item that the user is sorting or decluttering.
class ClutterItem {
  const ClutterItem({
    required this.id,
    required this.title,
    required this.category,
    required this.location,
    required this.createdAt,
    this.updatedAt,
    this.note,
    this.isResolved = false,
  });

  final String id;
  final String title;
  final String category;
  final String location;
  final String? note;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final bool isResolved;

  DateTime get effectiveUpdatedAt => updatedAt ?? createdAt;

  ClutterItem copyWith({
    String? title,
    String? category,
    String? location,
    String? note,
    bool clearNote = false,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? isResolved,
  }) {
    return ClutterItem(
      id: id,
      title: title ?? this.title,
      category: category ?? this.category,
      location: location ?? this.location,
      note: clearNote ? null : (note ?? this.note),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isResolved: isResolved ?? this.isResolved,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'title': title,
      'category': category,
      'location': location,
      'note': note,
      'createdAt': createdAt.toIso8601String(),
      if (updatedAt != null) 'updatedAt': updatedAt!.toIso8601String(),
      'isResolved': isResolved,
    };
  }

  factory ClutterItem.fromJson(Map<String, dynamic> json) {
    final String? createdAtRaw = json['createdAt'] as String?;
    final String? updatedAtRaw = json['updatedAt'] as String?;
    final DateTime createdAt = createdAtRaw == null
        ? DateTime.now()
        : DateTime.tryParse(createdAtRaw) ?? DateTime.now();

    return ClutterItem(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? 'Untitled item',
      category: json['category'] as String? ?? 'Keep',
      location: json['location'] as String? ?? 'Unspecified location',
      note: json['note'] as String?,
      createdAt: createdAt,
      updatedAt: updatedAtRaw == null ? null : DateTime.tryParse(updatedAtRaw),
      isResolved: json['isResolved'] as bool? ?? false,
    );
  }
}
