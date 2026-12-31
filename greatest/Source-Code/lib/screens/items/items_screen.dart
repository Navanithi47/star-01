import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/clutter_categories.dart';
import '../../models/clutter_item.dart';
import '../../providers/clutter_providers.dart';
import '../../widgets/clutter_item_card.dart';
import '../../widgets/empty_state.dart';

enum ItemStatusFilter { all, active, resolved }

/// Searchable list of all clutter items.
class ItemsScreen extends ConsumerStatefulWidget {
  const ItemsScreen({super.key});

  @override
  ConsumerState<ItemsScreen> createState() => _ItemsScreenState();
}

class _ItemsScreenState extends ConsumerState<ItemsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  ItemStatusFilter _statusFilter = ItemStatusFilter.all;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _matchesQuery(ClutterItem item, String query) {
    if (query.isEmpty) return true;

    return item.title.toLowerCase().contains(query) ||
        item.category.toLowerCase().contains(query) ||
        item.location.toLowerCase().contains(query) ||
        (item.note?.toLowerCase().contains(query) ?? false);
  }

  bool _matchesStatus(ClutterItem item) {
    return switch (_statusFilter) {
      ItemStatusFilter.all => true,
      ItemStatusFilter.active => !item.isResolved,
      ItemStatusFilter.resolved => item.isResolved,
    };
  }

  @override
  Widget build(BuildContext context) {
    final List<ClutterItem> allItems = ref.watch(clutterItemsProvider);
    final String? categoryFilter = ref.watch(categoryFilterProvider);
    final String query = _query.trim().toLowerCase();

    final List<ClutterItem> filteredItems = allItems
        .where((ClutterItem item) {
          final bool matchesCategory =
              categoryFilter == null || item.category == categoryFilter;
          return matchesCategory &&
              _matchesStatus(item) &&
              _matchesQuery(item, query);
        })
        .toList(growable: false);

    return Scaffold(
      appBar: AppBar(title: const Text('Clutter items')),
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey<String>('items_add_fab'),
        heroTag: 'items-add-fab',
        tooltip: 'Add item',
        onPressed: () => context.push('/add-item'),
        icon: const Icon(Icons.add),
        label: const Text('Add item'),
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: TextField(
              key: const ValueKey<String>('items_search_field'),
              controller: _searchController,
              onChanged: (String value) => setState(() => _query = value),
              decoration: InputDecoration(
                hintText: 'Search title, category, location, or note',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                      ),
                border: const OutlineInputBorder(),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<ItemStatusFilter>(
                segments: const <ButtonSegment<ItemStatusFilter>>[
                  ButtonSegment<ItemStatusFilter>(
                    value: ItemStatusFilter.all,
                    label: Text('All'),
                  ),
                  ButtonSegment<ItemStatusFilter>(
                    value: ItemStatusFilter.active,
                    label: Text('Active'),
                  ),
                  ButtonSegment<ItemStatusFilter>(
                    value: ItemStatusFilter.resolved,
                    label: Text('Sorted'),
                  ),
                ],
                selected: <ItemStatusFilter>{_statusFilter},
                showSelectedIcon: false,
                onSelectionChanged: (Set<ItemStatusFilter> selection) {
                  setState(() => _statusFilter = selection.first);
                },
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: const Text('All categories'),
                    selected: categoryFilter == null,
                    onSelected: (_) {
                      ref
                          .read(categoryFilterProvider.notifier)
                          .setCategory(null);
                    },
                  ),
                ),
                for (final String category in ClutterCategories.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(category),
                      selected: categoryFilter == category,
                      onSelected: (_) {
                        ref
                            .read(categoryFilterProvider.notifier)
                            .setCategory(category);
                      },
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: filteredItems.isEmpty
                ? ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 112),
                    children: <Widget>[
                      EmptyState(
                        icon: Icons.search_off,
                        title: 'No matching items',
                        message: categoryFilter == null
                            ? 'Try a different search or status filter.'
                            : 'No items match the selected filters.',
                        action: FilledButton.icon(
                          onPressed: () => context.push('/add-item'),
                          icon: const Icon(Icons.add),
                          label: const Text('Add item'),
                        ),
                      ),
                    ],
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 112),
                    itemCount: filteredItems.length,
                    separatorBuilder: (BuildContext context, int index) =>
                        const SizedBox(height: 8),
                    itemBuilder: (BuildContext context, int index) {
                      return ClutterItemCard(item: filteredItems[index]);
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
