import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/models.dart';
import '../services/cleaner.dart';
import '../services/skip_list.dart';
import '../services/video_tools.dart';
import 'compress_page.dart';
import 'video_viewer.dart';
import 'widgets.dart';

/// Lists files or media; the user picks what to delete. Pops with the remaining items.
class ResultPage extends StatefulWidget {
  const ResultPage({
    super.key,
    required this.title,
    required this.items,
    required this.emptyText,
    this.offerCompress = false,
  });
  final String title;
  final List<CleanItem> items;
  final String emptyText;

  /// Show a compress button on video items.
  final bool offerCompress;

  @override
  State<ResultPage> createState() => _ResultPageState();
}

class _ResultPageState extends State<ResultPage> {
  late final List<CleanItem> _items = SkipList.instance.hide(widget.items);
  final Set<String> _selected = {};
  bool _busy = false;

  int get _selectedBytes => _items
      .where((i) => _selected.contains(i.id))
      .fold(0, (a, b) => a + b.size);

  Future<void> _delete() async {
    final chosen = _items.where((i) => _selected.contains(i.id)).toList();
    final hasAssets = chosen.any((i) => i.assetId != null);
    final ok = await confirmDelete(
      context,
      count: chosen.length,
      bytes: _selectedBytes,
      note: hasAssets ? kPhotoDeleteNote : null,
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
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          res.failed == 0
              ? 'Freed ${formatBytes(res.freedBytes)}'
              : 'Freed ${formatBytes(res.freedBytes)}. ${res.failed} could not be deleted.',
        ),
      ),
    );
  }

  Future<void> _skip() async {
    final chosen = _items.where((i) => _selected.contains(i.id)).toList();
    await SkipList.instance.add(chosen);
    if (!mounted) return;
    setState(() {
      _items.removeWhere((i) => _selected.contains(i.id));
      _selected.clear();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${chosen.length} kept. They will not show up again. Undo any time in Settings, Skip list.',
        ),
      ),
    );
  }

  bool _isVideo(CleanItem it) =>
      widget.offerCompress &&
      (it.assetId != null ||
          (it.path != null && isCompressibleVideoPath(it.path!)));

  Future<void> _preview(CleanItem it) async {
    final file = await VideoTools.fileFor(assetId: it.assetId, path: it.path);
    if (!mounted) return;
    if (file == null || !await file.exists()) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open this video.')),
      );
      return;
    }
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            VideoViewerPage(file: file, title: it.title, sizeBytes: it.size),
      ),
    );
  }

  Future<void> _compress(CleanItem it) async {
    final deleted = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => CompressPage(item: it)),
    );
    if (deleted == true && mounted) {
      setState(() {
        _items.removeWhere((i) => i.id == it.id);
        _selected.remove(it.id);
      });
    }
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
            ? MessageView(
                icon: Icons.check_circle_outline,
                title: widget.emptyText,
              )
            : ListView.builder(
                itemCount: _items.length,
                itemBuilder: (context, i) {
                  final it = _items[i];
                  return CheckboxListTile(
                    value: _selected.contains(it.id),
                    onChanged: _busy
                        ? null
                        : (v) => setState(
                            () => v == true
                                ? _selected.add(it.id)
                                : _selected.remove(it.id),
                          ),
                    secondary: _isVideo(it)
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Watch',
                                icon: const Icon(Icons.play_circle_outline),
                                onPressed: _busy ? null : () => _preview(it),
                              ),
                              IconButton(
                                tooltip: 'Compress instead of deleting',
                                icon: const Icon(Icons.compress),
                                onPressed: _busy ? null : () => _compress(it),
                              ),
                            ],
                          )
                        : (it.assetId != null
                              ? AssetThumb(assetId: it.assetId!, size: 48)
                              : const Icon(Icons.insert_drive_file_outlined)),
                    title: Text(
                      it.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      '${formatBytes(it.size)} · ${it.subtitle}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                },
              ),
        bottomNavigationBar: _selected.isEmpty
            ? null
            : SafeArea(
                minimum: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _skip,
                      icon: const Icon(Icons.visibility_off_outlined),
                      label: const Text('Skip'),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _busy ? null : _delete,
                        icon: _busy
                            ? const SizedBox.square(
                                dimension: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.delete_outline),
                        label: Text(
                          'Delete ${_selected.length} · ${formatBytes(_selectedBytes)}',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
