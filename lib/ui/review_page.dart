import '../services/skip_list.dart';

import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/models.dart';
import '../services/cleaner.dart';
import 'photo_viewer.dart';
import 'widgets.dart';

/// One photo at a time. Swipe right to keep, left to mark for deletion.
/// Nothing is deleted until the summary screen is confirmed.
class ReviewPage extends StatefulWidget {
  const ReviewPage({
    super.key,
    required this.title,
    required this.items,
    this.hints = const {},
    this.groupOf = const {},
    this.rememberKept = false,
  });
  final String title;
  final List<CleanItem> items;

  /// Optional per-item note, e.g. "Suggested keep".
  final Map<String, String> hints;

  /// Optional: item id to group number. Items of one group must be next to each other.
  final Map<String, int> groupOf;

  /// Photos you swipe to keep go on the skip list so they are not shown again.
  final bool rememberKept;

  @override
  State<ReviewPage> createState() => _ReviewPageState();
}

class _ReviewPageState extends State<ReviewPage> {
  int _index = 0;
  final List<bool> _decisions = []; // true = delete
  bool _busy = false;
  CleanResult? _result;

  bool get _done => _index >= widget.items.length;
  List<CleanItem> get _marked => [
    for (var i = 0; i < _decisions.length; i++)
      if (_decisions[i]) widget.items[i],
  ];

  void _decide(bool delete) => setState(() {
    _decisions.add(delete);
    _index++;
  });

  void _undo() {
    if (_index == 0) return;
    setState(() {
      _index--;
      _decisions.removeLast();
    });
  }

  /// Items next to the current one that belong to the same group, as [start, end).
  (int, int)? _groupRange() {
    final g = widget.groupOf[widget.items[_index].id];
    if (g == null) return null;
    var start = _index;
    while (start > 0 && widget.groupOf[widget.items[start - 1].id] == g) {
      start--;
    }
    var end = _index + 1;
    while (end < widget.items.length &&
        widget.groupOf[widget.items[end].id] == g) {
      end++;
    }
    return end - start > 1 ? (start, end) : null;
  }

  /// Marks every version of this photo for deletion, including ones already
  /// kept a moment ago, and moves on to the next photo.
  void _deleteAllVersions() {
    final r = _groupRange();
    if (r == null) return;
    setState(() {
      for (var i = r.$1; i < r.$2; i++) {
        if (i < _decisions.length) {
          _decisions[i] = true;
        } else {
          _decisions.add(true);
        }
      }
      _index = r.$2;
    });
  }

  void _openZoom() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PhotoViewerPage(
          items: widget.items,
          initialIndex: _index,
          labels: widget.hints,
        ),
      ),
    );
  }

  Future<void> _finish() async {
    final marked = _marked;
    if (widget.rememberKept) {
      await SkipList.instance.add([
        for (var i = 0; i < _decisions.length; i++)
          if (!_decisions[i]) widget.items[i],
      ]);
      if (!mounted) return;
    }
    final bytes = marked.fold<int>(0, (a, b) => a + b.size);
    final ok = await confirmDelete(
      context,
      count: marked.length,
      bytes: bytes,
      note: kPhotoDeleteNote,
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    final res = await Cleaner.delete(marked);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _result = res;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    Widget body;
    if (widget.items.isEmpty) {
      body = const MessageView(
        icon: Icons.check_circle_outline,
        title: 'Nothing to review',
      );
    } else if (_result != null) {
      body = MessageView(
        icon: Icons.check_circle_outline,
        title: 'Freed ${formatBytes(_result!.freedBytes)}',
        body:
            '${_result!.deleted} deleted${_result!.failed > 0 ? ', ${_result!.failed} could not be deleted' : ''}.',
        action: FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Done'),
        ),
      );
    } else if (_done) {
      final marked = _marked;
      final bytes = marked.fold<int>(0, (a, b) => a + b.size);
      body = MessageView(
        icon: Icons.fact_check_outlined,
        title: marked.isEmpty
            ? 'Nothing marked'
            : '${marked.length} marked for deletion',
        body: marked.isEmpty
            ? 'You kept everything.'
            : '${formatBytes(bytes)} to free. Nothing is deleted yet.',
        action: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (marked.isNotEmpty)
              FilledButton.icon(
                onPressed: _busy ? null : _finish,
                icon: const Icon(Icons.delete_outline),
                label: const Text('Review and delete'),
              ),
            TextButton(
              onPressed: _busy ? null : _undo,
              child: const Text('Go back one'),
            ),
          ],
        ),
      );
    } else {
      final it = widget.items[_index];
      body = Column(
        children: [
          LinearProgressIndicator(value: _index / widget.items.length),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Dismissible(
                key: ValueKey('${it.id}-$_index'),
                onDismissed: (dir) =>
                    _decide(dir == DismissDirection.endToStart),
                background: _swipeBg(
                  cs.primaryContainer,
                  Icons.check,
                  'Keep',
                  Alignment.centerLeft,
                ),
                secondaryBackground: _swipeBg(
                  cs.errorContainer,
                  Icons.delete_outline,
                  'Delete',
                  Alignment.centerRight,
                ),
                child: Card(
                  clipBehavior: Clip.antiAlias,
                  color: cs.surfaceContainerLow,
                  child: Column(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: _openZoom,
                          child: SizedBox.expand(
                            child: AssetThumb(
                              assetId: it.assetId!,
                              size: 400,
                              px: 900,
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(
                          [
                            if (widget.hints[it.id] != null)
                              widget.hints[it.id]!,
                            if (it.size > 0) formatBytes(it.size),
                            it.subtitle,
                          ].join(' · '),
                          style: theme.textTheme.bodyMedium,
                          textAlign: TextAlign.center,
                        ),
                      ),
                      Text(
                        'Tap photo to zoom',
                        style: theme.textTheme.labelSmall,
                      ),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (_groupRange() != null)
            TextButton.icon(
              onPressed: _deleteAllVersions,
              icon: const Icon(Icons.delete_sweep_outlined),
              label: const Text('Delete every version of this photo'),
            ),
          SafeArea(
            minimum: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Row(
              children: [
                IconButton.outlined(
                  onPressed: _index == 0 ? null : _undo,
                  icon: const Icon(Icons.undo),
                  tooltip: 'Undo',
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: () => _decide(true),
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Delete'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => _decide(false),
                    icon: const Icon(Icons.check),
                    label: const Text('Keep'),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.items.isEmpty || _done || _result != null
              ? widget.title
              : '${widget.title} · ${_index + 1}/${widget.items.length}',
        ),
      ),
      body: body,
    );
  }

  Widget _swipeBg(Color color, IconData icon, String label, Alignment align) =>
      Container(
        margin: const EdgeInsets.symmetric(vertical: 2),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(20),
        ),
        alignment: align,
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [Icon(icon, size: 36), Text(label)],
        ),
      );
}
