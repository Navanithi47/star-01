import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/clutter_categories.dart';
import '../../models/clutter_item.dart';
import '../../providers/clutter_providers.dart';

/// Form screen for creating a new clutter item or editing an existing one.
class AddItemScreen extends ConsumerStatefulWidget {
  const AddItemScreen({super.key, this.itemId});

  final String? itemId;

  @override
  ConsumerState<AddItemScreen> createState() => _AddItemScreenState();
}

class _AddItemScreenState extends ConsumerState<AddItemScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _locationController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();

  String _category = ClutterCategories.keep;
  bool _isSaving = false;
  bool _initialized = false;

  bool get _isEditing => widget.itemId != null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;

    if (widget.itemId != null) {
      final ClutterItem? existing = ref.read(
        clutterItemByIdProvider(widget.itemId!),
      );
      if (existing != null) {
        _titleController.text = existing.title;
        _locationController.text = existing.location;
        _noteController.text = existing.note ?? '';
        _category = ClutterCategories.values.contains(existing.category)
            ? existing.category
            : ClutterCategories.keep;
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _locationController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _saveItem() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    final ClutterItemsNotifier notifier = ref.read(
      clutterItemsProvider.notifier,
    );
    if (_isEditing) {
      await notifier.updateItem(
        itemId: widget.itemId!,
        title: _titleController.text,
        category: _category,
        location: _locationController.text,
        note: _noteController.text,
      );
    } else {
      await notifier.addItem(
        title: _titleController.text,
        category: _category,
        location: _locationController.text,
        note: _noteController.text,
      );
    }

    if (!mounted) return;
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isEditing ? 'Edit clutter' : 'Add clutter')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            TextFormField(
              key: const ValueKey<String>('add_item_title_field'),
              controller: _titleController,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Item name *',
                hintText: 'e.g. Old magazines',
                border: OutlineInputBorder(),
              ),
              validator: (String? value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Please enter an item name.';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              key: const ValueKey<String>('add_item_category_field'),
              initialValue: _category,
              decoration: const InputDecoration(
                labelText: 'Category',
                border: OutlineInputBorder(),
              ),
              items: ClutterCategories.values
                  .map(
                    (String category) => DropdownMenuItem<String>(
                      value: category,
                      child: Text(category),
                    ),
                  )
                  .toList(growable: false),
              onChanged: (String? value) {
                if (value != null) {
                  setState(() => _category = value);
                }
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              key: const ValueKey<String>('add_item_location_field'),
              controller: _locationController,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Storage location *',
                hintText: 'e.g. Garage shelf',
                border: OutlineInputBorder(),
              ),
              validator: (String? value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Please enter where the item is stored.';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              key: const ValueKey<String>('add_item_note_field'),
              controller: _noteController,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Note (optional)',
                hintText: 'Condition, destination, deadline, or context.',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              key: const ValueKey<String>('add_item_save_button'),
              onPressed: _isSaving ? null : _saveItem,
              icon: _isSaving
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check),
              label: Text(_isSaving ? 'Saving...' : 'Save item'),
            ),
          ],
        ),
      ),
    );
  }
}
