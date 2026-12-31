import '../models/clutter_item.dart';

/// Sample content shown on the first launch before the user adds data.
abstract final class ClutterSeedData {
  static final List<ClutterItem> items = <ClutterItem>[
    ClutterItem(
      id: 'seed-cables',
      title: 'Old charging cables',
      category: 'Recycle',
      location: 'Desk drawer',
      note: 'Separate USB-C, Micro-USB, and proprietary cables.',
      createdAt: DateTime(2026, 12, 20),
    ),
    ClutterItem(
      id: 'seed-books',
      title: 'Unread paperback books',
      category: 'Donate',
      location: 'Living room shelf',
      note: 'Keep the two reference books; donate the rest.',
      createdAt: DateTime(2026, 12, 22),
    ),
    ClutterItem(
      id: 'seed-mugs',
      title: 'Extra coffee mugs',
      category: 'Sell',
      location: 'Kitchen cabinet',
      note: 'List the unused set as a bundle.',
      createdAt: DateTime(2026, 12, 24),
    ),
    ClutterItem(
      id: 'seed-boxes',
      title: 'Cardboard storage boxes',
      category: 'Store',
      location: 'Garage',
      note: 'Flatten and label the boxes that are kept.',
      createdAt: DateTime(2026, 12, 27),
      isResolved: true,
    ),
  ];
}
