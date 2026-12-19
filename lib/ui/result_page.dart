import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/models.dart';
import '../services/cleaner.dart';
import 'widgets.dart';

/// Lists files or media; the user picks what to delete. Pops with the remaining items.
class ResultPage extends StatefulWidget {
  const ResultPage({super.key, required this.title, required this.items, required this.emptyText});
  final String title;
  final List<CleanItem> items;
  final String emptyText;

  @override
  State<ResultPage> createState() => _ResultPageState();
}

class _ResultPageState extends State<ResultPage> {
  late final List<CleanItem> _items = List.of(widget.items);
  final Set<String> _selected = {};
  bool _busy = false;

  int get _selectedBytes => _items.where((i) => _selected.contains(i.id)).fold(0, (a, b) => a + b.size);

  Future<void> _delete() async {
    final chosen = _items.where((i) => _selected.contains(i.id)).toList();
    final hasAssets = chosen.any((i) => i.assetId != null);
    final ok = await confirmDelete(
      context,
      count: chosen.length,
      bytes: _selectedBytes,
      note: hasAssets ? 'Your phone will ask you to confirm before removing photos or videos.' : null,
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    final res = await Cleaner.delete(chosen);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _items.removeWhere((i) => res.deletedIds.contains(i.id));
      _selected.removeAll(res.deletedIds);
    });
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(res.failed == 0
          ? 'Freed ${formatBytes(res.freedBytes)}'
          : 'Freed ${formatBytes(res.freedBytes)}. ${res.failed} could not be deleted.'),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final allSelected = _items.isNotEmpty && _selected.length == _items.length;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _items);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.title),
          actions: [
            if (_items.isNotEmpty)
              TextButton(
                onPressed: () => setState(() {
                  if (allSelected) {
                    _selected.clear();
                  } else {
                    _selected.addAll(_items.map((e) => e.id));
                  }
                }),
                child: Text(allSelected ? 'Select none' : 'Select all'),
              ),
          ],
        ),
        body: _items.isEmpty
            ? MessageView(icon: Icons.check_circle_outline, title: widget.emptyText)
            : ListView.builder(
                itemCount: _items.length,
                itemBuilder: (context, i) {
                  final it = _items[i];
                  return CheckboxListTile(
                    value: _selected.contains(it.id),
                    onChanged: _busy
                        ? null
                        : (v) => setState(() => v == true ? _selected.add(it.id) : _selected.remove(it.id)),
                    secondary: it.assetId != null ? AssetThumb(assetId: it.assetId!, size: 48) : const Icon(Icons.insert_drive_file_outlined),
                    title: Text(it.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text('${formatBytes(it.size)} · ${it.subtitle}', maxLines: 1, overflow: TextOverflow.ellipsis),
                  );
                },
              ),
        bottomNavigationBar: _selected.isEmpty
            ? null
            : SafeArea(
                minimum: const EdgeInsets.all(16),
                child: FilledButton.icon(
                  onPressed: _busy ? null : _delete,
                  icon: _busy
                      ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.delete_outline),
                  label: Text('Delete ${_selected.length} · ${formatBytes(_selectedBytes)}'),
                ),
              ),
      ),
    );
  }
}
