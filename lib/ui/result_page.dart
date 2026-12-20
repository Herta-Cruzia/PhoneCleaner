import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/models.dart';
import '../services/cleaner.dart';
import '../services/skip_list.dart';
import '../services/video_tools.dart';
import 'compress_page.dart';
import 'item_viewer.dart';
import 'widgets.dart';

/// Lists files or media. For each one you can mark it Essential (never touched
/// by scans), Safe (fine as is), Select it, or Delete it. Selections and
/// decisions are saved, so you can carry on in another session.
/// Pops with the remaining items.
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

  /// Show video tools (compress) on video items.
  final bool offerCompress;

  @override
  State<ResultPage> createState() => _ResultPageState();
}

class _ResultPageState extends State<ResultPage> {
  late final List<CleanItem> _items = SkipList.instance.hide(widget.items);
  late final Set<String> _selected = {
    for (final i in _items)
      if (SkipList.instance.statusOf(i.id) == Mark.selected) i.id,
  };
  bool _busy = false;

  int get _selectedBytes => _items
      .where((i) => _selected.contains(i.id))
      .fold(0, (a, b) => a + b.size);

  bool _isVideo(CleanItem it) =>
      widget.offerCompress &&
      (it.assetId != null ||
          (it.path != null && isCompressibleVideoPath(it.path!)));

  void _toggle(CleanItem it, bool on) {
    setState(() => on ? _selected.add(it.id) : _selected.remove(it.id));
    if (on) {
      SkipList.instance.set([it], Mark.selected);
    } else {
      SkipList.instance.unmark([it.id]);
    }
  }

  Future<void> _mark(List<CleanItem> chosen, Mark mark) async {
    await SkipList.instance.set(chosen, mark);
    if (!mounted) return;
    final ids = chosen.map((e) => e.id).toSet();
    setState(() {
      _items.removeWhere((i) => ids.contains(i.id));
      _selected.removeAll(ids);
    });
  }

  Future<void> _markSelected(Mark mark) async {
    final chosen = _items.where((i) => _selected.contains(i.id)).toList();
    await _mark(chosen, mark);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          mark == Mark.essential
              ? '${chosen.length} marked essential. Scans will never show them. Undo in Settings.'
              : '${chosen.length} marked safe. Hidden from this list. Undo in Settings.',
        ),
      ),
    );
  }

  Future<CleanResult?> _deleteItems(List<CleanItem> chosen) async {
    final hasAssets = chosen.any((i) => i.assetId != null);
    final ok = await confirmDelete(
      context,
      count: chosen.length,
      bytes: chosen.fold(0, (a, b) => a + b.size),
      note: hasAssets ? kPhotoDeleteNote : null,
    );
    if (!ok || !mounted) return null;
    setState(() => _busy = true);
    final res = await Cleaner.delete(chosen);
    if (!mounted) return null;
    await SkipList.instance.unmark(res.deletedIds);
    if (!mounted) return null;
    setState(() {
      _busy = false;
      _items.removeWhere((i) => res.deletedIds.contains(i.id));
      _selected.removeAll(res.deletedIds);
    });
    return res;
  }

  Future<void> _delete() async {
    final chosen = _items.where((i) => _selected.contains(i.id)).toList();
    final res = await _deleteItems(chosen);
    if (res == null || !mounted) return;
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

  Future<bool> _onViewerAction(CleanItem it, ViewerAction a) async {
    switch (a) {
      case ViewerAction.essential:
        await _mark([it], Mark.essential);
        return true;
      case ViewerAction.safe:
        await _mark([it], Mark.safe);
        return true;
      case ViewerAction.select:
        _toggle(it, !_selected.contains(it.id));
        return true;
      case ViewerAction.delete:
        final res = await _deleteItems([it]);
        return res != null && res.deletedIds.contains(it.id);
    }
  }

  void _openViewer(int index) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ItemViewerPage(
          items: List.of(_items),
          initialIndex: index,
          isVideo: _isVideo,
          onAction: _onViewerAction,
          isSelected: _selected.contains,
        ),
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
                onPressed: () {
                  setState(() {
                    if (allSelected) {
                      _selected.clear();
                    } else {
                      _selected.addAll(_items.map((e) => e.id));
                    }
                  });
                  final on = _items.where((i) => _selected.contains(i.id));
                  if (allSelected) {
                    SkipList.instance.unmark(_items.map((e) => e.id));
                  } else {
                    SkipList.instance.set(on, Mark.selected);
                  }
                },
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
                  final video = _isVideo(it);
                  return ListTile(
                    onTap: _busy ? null : () => _openViewer(i),
                    leading: ItemThumb(item: it, isVideo: video),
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
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Checkbox(
                          value: _selected.contains(it.id),
                          onChanged: _busy
                              ? null
                              : (v) => _toggle(it, v == true),
                        ),
                        PopupMenuButton<String>(
                          tooltip: 'More',
                          enabled: !_busy,
                          onSelected: (v) {
                            if (v == 'essential') _mark([it], Mark.essential);
                            if (v == 'safe') _mark([it], Mark.safe);
                            if (v == 'compress') _compress(it);
                          },
                          itemBuilder: (_) => [
                            const PopupMenuItem(
                              value: 'essential',
                              child: Text('Essential, never touch'),
                            ),
                            const PopupMenuItem(
                              value: 'safe',
                              child: Text('Safe, no change'),
                            ),
                            if (video)
                              const PopupMenuItem(
                                value: 'compress',
                                child: Text('Compress instead of deleting'),
                              ),
                          ],
                        ),
                      ],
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
                    PopupMenuButton<Mark>(
                      tooltip: 'Mark selected as',
                      enabled: !_busy,
                      onSelected: _markSelected,
                      icon: const Icon(Icons.label_outline),
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: Mark.essential,
                          child: Text('Essential, never touch'),
                        ),
                        PopupMenuItem(
                          value: Mark.safe,
                          child: Text('Safe, no change'),
                        ),
                      ],
                    ),
                    const SizedBox(width: 8),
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
