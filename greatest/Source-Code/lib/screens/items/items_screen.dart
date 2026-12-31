import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/clutter_item.dart';
import '../../providers/clutter_providers.dart';
import '../../widgets/category_filter_bar.dart';
import '../../widgets/clutter_item_card.dart';
import '../../widgets/empty_state.dart';

/// Searchable list of all clutter items.
class ItemsScreen extends ConsumerStatefulWidget {
  const ItemsScreen({super.key});

  @override
  ConsumerState<ItemsScreen> createState() => _ItemsScreenState();
}

class _ItemsScreenState extends ConsumerState<ItemsScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _searchController.text = ref.read(itemSearchQueryProvider);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final String? categoryFilter = ref.watch(categoryFilterProvider);
    final String query = ref.watch(itemSearchQueryProvider);
    final ItemStatusFilter statusFilter = ref.watch(itemStatusFilterProvider);
    final List<ClutterItem> filteredItems = ref.watch(
      filteredClutterItemsProvider,
    );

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
              onChanged: (String value) {
                ref.read(itemSearchQueryProvider.notifier).setQuery(value);
              },
              decoration: InputDecoration(
                hintText: 'Search title, category, location, or note',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          _searchController.clear();
                          ref.read(itemSearchQueryProvider.notifier).clear();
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
                selected: <ItemStatusFilter>{statusFilter},
                showSelectedIcon: false,
                onSelectionChanged: (Set<ItemStatusFilter> selection) {
                  ref
                      .read(itemStatusFilterProvider.notifier)
                      .setStatus(selection.first);
                },
              ),
            ),
          ),
          const SizedBox(height: 12),
          CategoryFilterBar(
            selectedCategory: categoryFilter,
            onSelected: (String? category) {
              ref.read(categoryFilterProvider.notifier).setCategory(category);
            },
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
