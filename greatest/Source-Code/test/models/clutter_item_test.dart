import 'package:clutterx/models/clutter_item.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ClutterItem', () {
    test('serializes and restores all fields', () {
      final ClutterItem item = ClutterItem(
        id: 'item-1',
        title: 'Old books',
        category: 'Donate',
        location: 'Living room',
        note: 'Pack in a box',
        createdAt: DateTime.utc(2026, 12, 31),
        isResolved: true,
      );

      final ClutterItem restored = ClutterItem.fromJson(item.toJson());

      expect(restored.id, item.id);
      expect(restored.title, item.title);
      expect(restored.category, item.category);
      expect(restored.location, item.location);
      expect(restored.note, item.note);
      expect(restored.createdAt, item.createdAt);
      expect(restored.isResolved, item.isResolved);
    });

    test('applies safe defaults for missing JSON fields', () {
      final ClutterItem item = ClutterItem.fromJson(<String, dynamic>{
        'id': 'item-2',
        'title': 'Mystery object',
        'category': 'Store',
        'location': 'Garage',
      });

      expect(item.note, isNull);
      expect(item.isResolved, isFalse);
      expect(item.createdAt, isA<DateTime>());
    });

    test('copyWith updates only requested fields', () {
      final ClutterItem item = ClutterItem(
        id: 'item-3',
        title: 'Cables',
        category: 'Recycle',
        location: 'Drawer',
        createdAt: DateTime.utc(2026, 12, 20),
      );

      final ClutterItem updated = item.copyWith(
        title: 'USB cables',
        isResolved: true,
      );

      expect(updated.id, item.id);
      expect(updated.title, 'USB cables');
      expect(updated.category, item.category);
      expect(updated.location, item.location);
      expect(updated.createdAt, item.createdAt);
      expect(updated.isResolved, isTrue);
    });
  });
}
