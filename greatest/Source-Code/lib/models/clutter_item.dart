/// A single household item that the user is sorting or decluttering.
class ClutterItem {
  const ClutterItem({
    required this.id,
    required this.title,
    required this.category,
    required this.location,
    required this.createdAt,
    this.note,
    this.isResolved = false,
  });

  final String id;
  final String title;
  final String category;
  final String location;
  final String? note;
  final DateTime createdAt;
  final bool isResolved;

  ClutterItem copyWith({
    String? title,
    String? category,
    String? location,
    String? note,
    DateTime? createdAt,
    bool? isResolved,
  }) {
    return ClutterItem(
      id: id,
      title: title ?? this.title,
      category: category ?? this.category,
      location: location ?? this.location,
      note: note ?? this.note,
      createdAt: createdAt ?? this.createdAt,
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
      'isResolved': isResolved,
    };
  }

  factory ClutterItem.fromJson(Map<String, dynamic> json) {
    final String? createdAtRaw = json['createdAt'] as String?;

    return ClutterItem(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? 'Untitled item',
      category: json['category'] as String? ?? 'Keep',
      location: json['location'] as String? ?? 'Unspecified location',
      note: json['note'] as String?,
      createdAt: createdAtRaw == null
          ? DateTime.now()
          : DateTime.tryParse(createdAtRaw) ?? DateTime.now(),
      isResolved: json['isResolved'] as bool? ?? false,
    );
  }
}
