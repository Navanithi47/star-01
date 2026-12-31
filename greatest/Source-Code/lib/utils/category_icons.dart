import 'package:material_ui/material_ui.dart';

import '../core/constants/clutter_categories.dart';

/// Returns a stable Material icon for a clutter category.
IconData clutterCategoryIcon(String category) {
  switch (category) {
    case ClutterCategories.donate:
      return Icons.favorite_border;
    case ClutterCategories.sell:
      return Icons.attach_money;
    case ClutterCategories.recycle:
      return Icons.autorenew;
    case ClutterCategories.store:
      return Icons.inventory_2_outlined;
    case ClutterCategories.trash:
      return Icons.delete_outline;
    case ClutterCategories.keep:
    default:
      return Icons.check_circle_outline;
  }
}
