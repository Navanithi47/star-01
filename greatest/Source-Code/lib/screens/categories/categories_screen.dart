import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/clutter_categories.dart';
import '../../models/clutter_item.dart';
import '../../providers/clutter_providers.dart';
import '../../utils/category_icons.dart';
import '../../utils/formatters.dart';

/// Grid of clutter categories and their current item counts.
class CategoriesScreen extends ConsumerWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Map<String, int> counts = ref.watch(categoryCountsProvider);
    final List<ClutterItem> items = ref.watch(clutterItemsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Categories')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: <Widget>[
          Text(
            'Choose where each item belongs',
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(
            'Tap a category to inspect its items on the Items screen.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 20),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.35,
            children: ClutterCategories.values
                .map((String category) {
                  final int total = counts[category] ?? 0;
                  final int sorted = items
                      .where(
                        (ClutterItem item) =>
                            item.category == category && item.isResolved,
                      )
                      .length;

                  return _CategoryCard(
                    category: category,
                    total: total,
                    sorted: sorted,
                    icon: clutterCategoryIcon(category),
                    onTap: () {
                      ref
                          .read(categoryFilterProvider.notifier)
                          .setCategory(category);
                      context.go('/items');
                    },
                  );
                })
                .toList(growable: false),
          ),
        ],
      ),
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({
    required this.category,
    required this.total,
    required this.sorted,
    required this.icon,
    required this.onTap,
  });

  final String category;
  final int total;
  final int sorted;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              CircleAvatar(
                backgroundColor: colorScheme.secondaryContainer,
                foregroundColor: colorScheme.onSecondaryContainer,
                child: Icon(icon),
              ),
              const SizedBox(height: 12),
              Text(
                category,
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                '${AppFormatters.itemCount(total)} · $sorted sorted',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
