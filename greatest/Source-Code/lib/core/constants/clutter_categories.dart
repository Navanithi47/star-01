/// Categories used when deciding what should happen to a clutter item.
abstract final class ClutterCategories {
  static const String keep = 'Keep';
  static const String donate = 'Donate';
  static const String sell = 'Sell';
  static const String recycle = 'Recycle';
  static const String store = 'Store';
  static const String trash = 'Trash';

  static const List<String> values = <String>[
    keep,
    donate,
    sell,
    recycle,
    store,
    trash,
  ];
}
