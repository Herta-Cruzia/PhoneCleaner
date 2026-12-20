import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/models.dart';
import '../services/video_tools.dart';
import 'photo_viewer.dart';
import 'video_viewer.dart';

enum ViewerAction { essential, safe, select, delete }

/// Swipe left and right through files, photos and videos, and decide on each:
/// Essential (never touched), Safe (fine as is), Select (pick for deletion)
/// or Delete now. The parent does the work and says if it worked.
class ItemViewerPage extends StatefulWidget {
  const ItemViewerPage({
    super.key,
    required this.items,
    required this.initialIndex,
    required this.isVideo,
    required this.onAction,
    required this.isSelected,
  });

  final List<CleanItem> items;
  final int initialIndex;
  final bool Function(CleanItem) isVideo;
  final Future<bool> Function(CleanItem item, ViewerAction action) onAction;
  final bool Function(String id) isSelected;

  @override
  State<ItemViewerPage> createState() => _ItemViewerPageState();
}

class _ItemViewerPageState extends State<ItemViewerPage> {
  late final List<CleanItem> _items = List.of(widget.items);
  late final PageController _pages = PageController(
    initialPage: widget.initialIndex,
  );
  late int _index = widget.initialIndex;
  bool _zoomed = false;
  bool _busy = false;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _act(ViewerAction a) async {
    final it = _items[_index];
    setState(() => _busy = true);
    final ok = await widget.onAction(it, a);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok || a == ViewerAction.select) {
      setState(() {});
      return;
    }
    // The item is gone from the list: show the next one, or leave.
    if (_items.length == 1) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      _items.removeAt(_index);
      if (_index >= _items.length) _index = _items.length - 1;
      _zoomed = false;
    });
    _pages.jumpToPage(_index);
  }

  Widget _page(CleanItem it, int i) {
    void zoom(bool z) {
      if (z != _zoomed && i == _index) setState(() => _zoomed = z);
    }

    if (widget.isVideo(it)) {
      return VideoPane(
        key: ValueKey('v-${it.id}'),
        file: VideoTools.fileFor(assetId: it.assetId, path: it.path),
        sizeBytes: it.size,
        onZoomChanged: zoom,
      );
    }
    if (it.assetId != null) {
      return ZoomablePhoto(
        key: ValueKey('p-${it.id}'),
        assetId: it.assetId!,
        onZoomChanged: zoom,
      );
    }
    if (it.path != null && isImagePath(it.path!)) {
      return InteractiveViewer(
        key: ValueKey('f-${it.id}'),
        minScale: 1,
        maxScale: 8,
        child: Center(child: Image.file(File(it.path!), fit: BoxFit.contain)),
      );
    }
    return const Center(
      child: Icon(
        Icons.insert_drive_file_outlined,
        color: Colors.white54,
        size: 64,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final it = _items[_index];
    final selected = widget.isSelected(it.id);
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text('${_index + 1} of ${_items.length}'),
      ),
      body: PageView.builder(
        controller: _pages,
        itemCount: _items.length,
        physics: _zoomed
            ? const NeverScrollableScrollPhysics()
            : const PageScrollPhysics(),
        onPageChanged: (i) => setState(() {
          _index = i;
          _zoomed = false;
        }),
        itemBuilder: (context, i) => _page(_items[i], i),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${it.title} · ${formatBytes(it.size)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  _Btn(
                    icon: Icons.shield_outlined,
                    label: 'Essential',
                    onTap: _busy ? null : () => _act(ViewerAction.essential),
                  ),
                  _Btn(
                    icon: Icons.check_circle_outline,
                    label: 'Safe',
                    onTap: _busy ? null : () => _act(ViewerAction.safe),
                  ),
                  _Btn(
                    icon: selected
                        ? Icons.check_box
                        : Icons.check_box_outline_blank,
                    label: selected ? 'Selected' : 'Select',
                    color: selected ? cs.primary : null,
                    onTap: _busy ? null : () => _act(ViewerAction.select),
                  ),
                  _Btn(
                    icon: Icons.delete_outline,
                    label: 'Delete',
                    color: cs.error,
                    onTap: _busy ? null : () => _act(ViewerAction.delete),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Btn extends StatelessWidget {
  const _Btn({required this.icon, required this.label, this.onTap, this.color});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = onTap == null ? Colors.white24 : (color ?? Colors.white);
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: c),
              const SizedBox(height: 2),
              Text(label, style: TextStyle(color: c, fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }
}
