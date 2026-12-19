import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/models.dart';
import '../services/cleaner.dart';
import '../services/duplicate_finder.dart';
import 'widgets.dart';

class DuplicatesPage extends StatefulWidget {
  const DuplicatesPage({super.key, this.initial});
  final List<DuplicateGroup>? initial;

  @override
  State<DuplicatesPage> createState() => _DuplicatesPageState();
}

class _DuplicatesPageState extends State<DuplicatesPage> {
  final _finder = DuplicateFinder();
  List<DuplicateGroup>? _groups;
  final Set<String> _selected = {};
  String? _error;
  int _done = 0;
  int _total = 0;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (widget.initial != null) {
      _groups = List.of(widget.initial!);
      _preselect();
    } else {
      _scan();
    }
  }

  @override
  void dispose() {
    _finder.cancel();
    super.dispose();
  }

  void _preselect() {
    _selected.clear();
    for (final g in _groups!) {
      for (final i in g.items.skip(1)) {
        _selected.add(i.id);
      }
    }
  }

  Future<void> _scan() async {
    setState(() {
      _groups = null;
      _error = null;
      _done = 0;
    });
    try {
      final res = await _finder.scan(onProgress: (d, t) {
        if (!mounted) return;
        setState(() {
          _done = d;
          _total = t;
        });
      });
      if (!mounted) return;
      setState(() {
        _groups = res;
        _preselect();
      });
    } on DuplicateScanException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  List<CleanItem> get _chosen => [
        for (final g in _groups ?? const <DuplicateGroup>[])
          for (final i in g.items)
            if (_selected.contains(i.id)) i,
      ];

  Future<void> _delete() async {
    final chosen = _chosen;
    final bytes = chosen.fold<int>(0, (a, b) => a + b.size);
    final ok = await confirmDelete(
      context,
      count: chosen.length,
      bytes: bytes,
      note: 'Your phone will ask you to confirm before removing photos. We never select the best copy of a group.',
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    final res = await Cleaner.delete(chosen);
    if (!mounted) return;
    setState(() {
      _busy = false;
      for (final g in _groups!) {
        g.items.removeWhere((i) => res.deletedIds.contains(i.id));
      }
      _groups!.removeWhere((g) => g.items.length < 2);
      _selected.removeAll(res.deletedIds);
    });
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Freed ${formatBytes(res.freedBytes)}')));
  }

  @override
  Widget build(BuildContext context) {
    final groups = _groups;
    final theme = Theme.of(context);
    final chosen = _chosen;
    final chosenBytes = chosen.fold<int>(0, (a, b) => a + b.size);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _groups);
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Duplicate photos')),
        body: _error != null
            ? MessageView(
                icon: Icons.photo_library_outlined,
                title: _error!,
                action: FilledButton(onPressed: _scan, child: const Text('Try again')),
              )
            : groups == null
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(value: _total == 0 ? null : _done / _total),
                        const SizedBox(height: 16),
                        Text(_total == 0 ? 'Starting…' : 'Looked at $_done of $_total photos'),
                      ],
                    ),
                  )
                : groups.isEmpty
                    ? const MessageView(icon: Icons.check_circle_outline, title: 'No duplicates found')
                    : ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: groups.length,
                        itemBuilder: (context, gi) {
                          final g = groups[gi];
                          return Card(
                            color: theme.colorScheme.surfaceContainerLow,
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('${g.items.length} similar · ${formatBytes(g.reclaimable)} to free',
                                      style: theme.textTheme.titleSmall),
                                  const SizedBox(height: 8),
                                  SizedBox(
                                    height: 132,
                                    child: ListView.separated(
                                      scrollDirection: Axis.horizontal,
                                      itemCount: g.items.length,
                                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                                      itemBuilder: (context, ii) {
                                        final it = g.items[ii];
                                        final on = _selected.contains(it.id);
                                        return GestureDetector(
                                          onTap: _busy
                                              ? null
                                              : () => setState(() => on ? _selected.remove(it.id) : _selected.add(it.id)),
                                          child: Column(
                                            children: [
                                              Stack(
                                                children: [
                                                  AssetThumb(assetId: it.assetId!, size: 96),
                                                  Positioned(
                                                    right: 4,
                                                    top: 4,
                                                    child: Icon(
                                                      on ? Icons.delete : Icons.check_circle,
                                                      size: 22,
                                                      color: on ? theme.colorScheme.error : theme.colorScheme.primary,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 4),
                                              Text(ii == 0 ? 'Suggested keep' : formatBytes(it.size),
                                                  style: theme.textTheme.labelSmall),
                                            ],
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
        bottomNavigationBar: chosen.isEmpty
            ? null
            : SafeArea(
                minimum: const EdgeInsets.all(16),
                child: FilledButton.icon(
                  onPressed: _busy ? null : _delete,
                  icon: const Icon(Icons.delete_outline),
                  label: Text('Delete ${chosen.length} · ${formatBytes(chosenBytes)}'),
                ),
              ),
      ),
    );
  }
}
