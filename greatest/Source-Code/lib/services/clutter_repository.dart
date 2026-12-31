import '../models/clutter_item.dart';

/// Contract for local or remote persistence of [ClutterItem] records.
///
/// Implementing this interface allows swapping [PreferencesService] for
/// SQLite or a synced backend repository without changing providers or UI.
abstract class ClutterRepository {
  List<ClutterItem> loadItems();

  Future<void> saveItems(List<ClutterItem> items);
}
