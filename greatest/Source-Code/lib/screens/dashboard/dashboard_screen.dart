import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/constants/clutter_categories.dart';
import '../../providers/clutter_providers.dart';
import '../../utils/category_icons.dart';
import '../../widgets/clutter_item_card.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/section_header.dart';
import '../../widgets/stat_card.dart';

/// First screen shown when the app opens.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(clutterItemsProvider);
    final activeItems = ref.watch(activeItemsProvider);
    final resolvedItems = ref.watch(resolvedItemsProvider);
    final categoryCounts = ref.watch(categoryCountsProvider);
    final focusItems = activeItems.take(3).toList(growable: false);

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppConstants.appName),
        actions: <Widget>[
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.go('/settings'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey<String>('dashboard_add_fab'),
        heroTag: 'dashboard-add-fab',
        tooltip: 'Add a new clutter item',
        onPressed: () => context.push('/add-item'),
        icon: const Icon(Icons.add),
        label: const Text('Add item'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 112),
        children: <Widget>[
          _WelcomeCard(onAdd: () => context.push('/add-item')),
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              Expanded(
                child: StatCard(
                  label: 'Total',
                  value: '${items.length}',
                  icon: Icons.inventory_2_outlined,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: StatCard(
                  label: 'Active',
                  value: '${activeItems.length}',
                  icon: Icons.pending_actions_outlined,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: StatCard(
                  label: 'Sorted',
                  value: '${resolvedItems.length}',
                  icon: Icons.check_circle_outline,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          SectionHeader(
            title: 'Focus list',
            actionLabel: 'View all',
            onAction: () => context.go('/items'),
          ),
          const SizedBox(height: 8),
          if (focusItems.isEmpty)
            EmptyState(
              icon: Icons.celebration_outlined,
              title: 'No active clutter',
              message: 'Add a new item or review your sorted list.',
              action: FilledButton.icon(
                onPressed: () => context.push('/add-item'),
                icon: const Icon(Icons.add),
                label: const Text('Add item'),
              ),
            )
          else
            for (final item in focusItems) ...<Widget>[
              ClutterItemCard(item: item),
              const SizedBox(height: 8),
            ],
          const SizedBox(height: 16),
          SectionHeader(
            title: 'Categories',
            actionLabel: 'Browse',
            onAction: () => context.go('/categories'),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: ClutterCategories.values
                .map((String category) {
                  final int count = categoryCounts[category] ?? 0;
                  return ActionChip(
                    avatar: Icon(clutterCategoryIcon(category), size: 18),
                    label: Text('$category · $count'),
                    onPressed: () {
                      ref
                          .read(categoryFilterProvider.notifier)
                          .setCategory(category);
                      context.go('/items');
                    },
                  );
                })
                .toList(growable: false),
          ),
          const SizedBox(height: 20),
          Card(
            child: ListTile(
              leading: const Icon(Icons.lightbulb_outline),
              title: const Text('Decluttering tip'),
              subtitle: const Text(
                'Sort one drawer, shelf, or corner at a time. Decide quickly, '
                'label the destination, and update each item in ClutterX.',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WelcomeCard extends StatelessWidget {
  const _WelcomeCard({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Card(
      color: colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Make room for what matters',
              style: textTheme.headlineSmall?.copyWith(
                color: colorScheme.onPrimaryContainer,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Track every item as keep, donate, sell, recycle, store, or trash.',
              style: textTheme.bodyMedium?.copyWith(
                color: colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add),
              label: const Text('Add clutter item'),
            ),
          ],
        ),
      ),
    );
  }
}
