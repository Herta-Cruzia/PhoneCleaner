import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:photo_manager/photo_manager.dart';

import '../core/format.dart';
import '../core/models.dart';

/// Full-screen viewer. Pinch or double-tap to zoom, swipe to move between
/// versions, and mark or unmark the current one for deletion.
class PhotoViewerPage extends StatefulWidget {
  const PhotoViewerPage({
    super.key,
    required this.items,
    required this.initialIndex,
    this.isMarked,
    this.onToggle,
    this.labels = const {},
  });

  final List<CleanItem> items;
  final int initialIndex;

  /// Leave both null for a zoom-only viewer.
  final bool Function(String id)? isMarked;
  final void Function(String id)? onToggle;
  final Map<String, String> labels;

  @override
  State<PhotoViewerPage> createState() => _PhotoViewerPageState();
}

class _PhotoViewerPageState extends State<PhotoViewerPage> {
  late final PageController _pages = PageController(
    initialPage: widget.initialIndex,
  );
  late int _index = widget.initialIndex;
  bool _zoomed = false;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final it = widget.items[_index];
    final canMark = widget.isMarked != null && widget.onToggle != null;
    final marked = canMark && widget.isMarked!(it.id);
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text('${_index + 1} of ${widget.items.length}'),
      ),
      body: PageView.builder(
        controller: _pages,
        itemCount: widget.items.length,
        // Pinching must not fight with page swiping.
        physics: _zoomed
            ? const NeverScrollableScrollPhysics()
            : const PageScrollPhysics(),
        onPageChanged: (i) => setState(() {
          _index = i;
          _zoomed = false;
        }),
        itemBuilder: (context, i) => _ZoomablePhoto(
          key: ValueKey(widget.items[i].id),
          assetId: widget.items[i].assetId!,
          onZoomChanged: (z) {
            if (z != _zoomed && i == _index) setState(() => _zoomed = z);
          },
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                [
                  if (widget.labels[it.id] != null) widget.labels[it.id]!,
                  if (it.size > 0) formatBytes(it.size),
                  it.subtitle,
                ].join(' · '),
                style: const TextStyle(color: Colors.white70),
                textAlign: TextAlign.center,
              ),
              if (canMark) const SizedBox(height: 8),
              if (canMark)
                FilledButton.icon(
                  style: marked
                      ? FilledButton.styleFrom(
                          backgroundColor: cs.error,
                          foregroundColor: cs.onError,
                        )
                      : null,
                  onPressed: () {
                    widget.onToggle!(it.id);
                    setState(() {});
                  },
                  icon: Icon(marked ? Icons.delete : Icons.delete_outline),
                  label: Text(
                    marked
                        ? 'Marked for deletion (tap to undo)'
                        : 'Mark for deletion',
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ZoomablePhoto extends StatefulWidget {
  const _ZoomablePhoto({
    super.key,
    required this.assetId,
    required this.onZoomChanged,
  });
  final String assetId;
  final void Function(bool zoomed) onZoomChanged;

  @override
  State<_ZoomablePhoto> createState() => _ZoomablePhotoState();
}

class _ZoomablePhotoState extends State<_ZoomablePhoto>
    with SingleTickerProviderStateMixin {
  final _controller = TransformationController();
  late final Future<Uint8List?> _data = _load();
  TapDownDetails? _tap;

  Future<Uint8List?> _load() async {
    final a = await AssetEntity.fromId(widget.assetId);
    return a?.thumbnailDataWithSize(const ThumbnailSize(2400, 2400));
  }

  @override
  void initState() {
    super.initState();
    _controller.addListener(
      () => widget.onZoomChanged(_controller.value.getMaxScaleOnAxis() > 1.02),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _doubleTap() {
    if (_controller.value.getMaxScaleOnAxis() > 1.02) {
      _controller.value = Matrix4.identity();
    } else if (_tap != null) {
      final p = _tap!.localPosition;
      const s = 3.0;
      _controller.value = Matrix4.identity()
        ..translateByDouble(-p.dx * (s - 1), -p.dy * (s - 1), 0, 1)
        ..scaleByDouble(s, s, 1, 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List?>(
      future: _data,
      builder: (context, snap) {
        final data = snap.data;
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (data == null) {
          return const Center(
            child: Icon(
              Icons.broken_image_outlined,
              color: Colors.white54,
              size: 48,
            ),
          );
        }
        return GestureDetector(
          onDoubleTapDown: (d) => _tap = d,
          onDoubleTap: _doubleTap,
          child: InteractiveViewer(
            transformationController: _controller,
            minScale: 1,
            maxScale: 8,
            child: Center(
              child: Image.memory(
                data,
                fit: BoxFit.contain,
                gaplessPlayback: true,
              ),
            ),
          ),
        );
      },
    );
  }
}
