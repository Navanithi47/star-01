import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../core/constants/clutter_categories.dart';
import '../core/seed_data.dart';
import '../models/clutter_item.dart';
import '../services/clutter_repository.dart';
import '../services/preferences_service.dart';

/// Filter options for item resolution status.
enum ItemStatusFilter { all, active, resolved }

final clutterItemsProvider =
    NotifierProvider<ClutterItemsNotifier, List<ClutterItem>>(
      ClutterItemsNotifier.new,
    );

class ClutterItemsNotifier extends Notifier<List<ClutterItem>> {
  late final ClutterRepository _repository;

  @override
  List<ClutterItem> build() {
    _repository = ref.watch(clutterRepositoryProvider);
    return _repository.loadItems();
  }

  Future<void> addItem({
    required String title,
    required String category,
    required String location,
    String? note,
  }) async {
    final DateTime now = DateTime.now();
    final ClutterItem item = ClutterItem(
      id: const Uuid().v4(),
      title: title.trim(),
      category: category,
      location: location.trim(),
      note: _normalizeNote(note),
      createdAt: now,
      updatedAt: now,
    );

    state = <ClutterItem>[item, ...state];
    await _persist();
  }

  Future<void> updateItem({
    required String itemId,
    required String title,
    required String category,
    required String location,
    String? note,
  }) async {
    final String? normalizedNote = _normalizeNote(note);
    final DateTime now = DateTime.now();

    state = <ClutterItem>[
      for (final ClutterItem item in state)
        if (item.id == itemId)
          item.copyWith(
            title: title.trim(),
            category: category,
            location: location.trim(),
            note: normalizedNote,
            clearNote: normalizedNote == null,
            updatedAt: now,
          )
        else
          item,
    ];
    await _persist();
  }

  Future<void> toggleResolved(String itemId) async {
    final DateTime now = DateTime.now();
    state = <ClutterItem>[
      for (final ClutterItem item in state)
        if (item.id == itemId)
          item.copyWith(isResolved: !item.isResolved, updatedAt: now)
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

  String? _normalizeNote(String? note) {
    final String? trimmed = note?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }

  Future<void> _persist() => _repository.saveItems(state);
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

final itemSearchQueryProvider =
    NotifierProvider<ItemSearchQueryNotifier, String>(
      ItemSearchQueryNotifier.new,
    );

class ItemSearchQueryNotifier extends Notifier<String> {
  @override
  String build() => '';

  void setQuery(String query) {
    state = query;
  }

  void clear() {
    state = '';
  }
}

final itemStatusFilterProvider =
    NotifierProvider<ItemStatusFilterNotifier, ItemStatusFilter>(
      ItemStatusFilterNotifier.new,
    );

class ItemStatusFilterNotifier extends Notifier<ItemStatusFilter> {
  @override
  ItemStatusFilter build() => ItemStatusFilter.all;

  void setStatus(ItemStatusFilter status) {
    state = status;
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

final filteredClutterItemsProvider = Provider<List<ClutterItem>>((ref) {
  final List<ClutterItem> items = ref.watch(clutterItemsProvider);
  final String? categoryFilter = ref.watch(categoryFilterProvider);
  final ItemStatusFilter statusFilter = ref.watch(itemStatusFilterProvider);
  final String query = ref.watch(itemSearchQueryProvider).trim().toLowerCase();

  return items
      .where((ClutterItem item) {
        if (categoryFilter != null && item.category != categoryFilter) {
          return false;
        }
        final bool matchesStatus = switch (statusFilter) {
          ItemStatusFilter.all => true,
          ItemStatusFilter.active => !item.isResolved,
          ItemStatusFilter.resolved => item.isResolved,
        };
        if (!matchesStatus) return false;
        if (query.isEmpty) return true;

        return item.title.toLowerCase().contains(query) ||
            item.category.toLowerCase().contains(query) ||
            item.location.toLowerCase().contains(query) ||
            (item.note?.toLowerCase().contains(query) ?? false);
      })
      .toList(growable: false);
});

final clutterItemByIdProvider = Provider.family<ClutterItem?, String>((
  ref,
  itemId,
) {
  final List<ClutterItem> items = ref.watch(clutterItemsProvider);
  for (final ClutterItem item in items) {
    if (item.id == itemId) return item;
  }
  return null;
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
