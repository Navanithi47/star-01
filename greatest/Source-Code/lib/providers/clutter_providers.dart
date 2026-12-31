import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../core/constants/clutter_categories.dart';
import '../core/seed_data.dart';
import '../models/clutter_item.dart';
import '../services/preferences_service.dart';

final clutterItemsProvider =
    NotifierProvider<ClutterItemsNotifier, List<ClutterItem>>(
      ClutterItemsNotifier.new,
    );

class ClutterItemsNotifier extends Notifier<List<ClutterItem>> {
  late final PreferencesService _preferences;

  @override
  List<ClutterItem> build() {
    _preferences = ref.watch(preferencesServiceProvider);
    return _preferences.loadItems();
  }

  Future<void> addItem({
    required String title,
    required String category,
    required String location,
    String? note,
  }) async {
    final ClutterItem item = ClutterItem(
      id: const Uuid().v4(),
      title: title.trim(),
      category: category,
      location: location.trim(),
      note: note?.trim().isEmpty ?? true ? null : note!.trim(),
      createdAt: DateTime.now(),
    );

    state = <ClutterItem>[item, ...state];
    await _persist();
  }

  Future<void> toggleResolved(String itemId) async {
    state = <ClutterItem>[
      for (final ClutterItem item in state)
        if (item.id == itemId)
          item.copyWith(isResolved: !item.isResolved)
        else
          item,
    ];
    await _persist();
  }

  Future<void> removeItem(String itemId) async {
    state = state
        .where((ClutterItem item) => item.id != itemId)
        .toList(growable: true);
    await _persist();
  }

  Future<void> replaceAll(List<ClutterItem> items) async {
    state = List<ClutterItem>.from(items);
    await _persist();
  }

  Future<void> resetToSamples() async {
    await replaceAll(List<ClutterItem>.from(ClutterSeedData.items));
  }

  Future<void> clearAll() async {
    await replaceAll(const <ClutterItem>[]);
  }

  Future<void> _persist() => _preferences.saveItems(state);
}

final categoryFilterProvider =
    NotifierProvider<CategoryFilterNotifier, String?>(
      CategoryFilterNotifier.new,
    );

class CategoryFilterNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void setCategory(String? category) {
    state = category;
  }
}

final activeItemsProvider = Provider<List<ClutterItem>>((ref) {
  return ref
      .watch(clutterItemsProvider)
      .where((ClutterItem item) => !item.isResolved)
      .toList(growable: false);
});

final resolvedItemsProvider = Provider<List<ClutterItem>>((ref) {
  return ref
      .watch(clutterItemsProvider)
      .where((ClutterItem item) => item.isResolved)
      .toList(growable: false);
});

final categoryCountsProvider = Provider<Map<String, int>>((ref) {
  final List<ClutterItem> items = ref.watch(clutterItemsProvider);

  return <String, int>{
    for (final String category in ClutterCategories.values)
      category: items
          .where((ClutterItem item) => item.category == category)
          .length,
  };
});
