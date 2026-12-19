import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/models.dart';
import '../services/cleaner.dart';
import '../services/video_tools.dart';
import 'video_viewer.dart';
import 'widgets.dart';

/// Shrinks one video. Saves a compressed copy first; the original is only
/// deleted if the user asks, and the phone confirms it.
class CompressPage extends StatefulWidget {
  const CompressPage({super.key, required this.item});
  final CleanItem item;

  @override
  State<CompressPage> createState() => _CompressPageState();
}

enum _Stage { choose, working, result, failed, finished }

class _CompressPageState extends State<CompressPage> {
  CompressLevel _level = CompressLevel.balanced;
  _Stage _stage = _Stage.choose;
  double _progress = 0;
  CompressOutcome? _outcome;
  String _message = '';
  bool _savedCopy = false;
  bool _deletedOriginal = false;

  Future<void> _start() async {
    setState(() {
      _stage = _Stage.working;
      _progress = 0;
    });
    try {
      final file = await VideoTools.fileFor(
        assetId: widget.item.assetId,
        path: widget.item.path,
      );
      if (file == null || !await file.exists()) {
        throw StateError('Video file not found');
      }
      final out = await VideoTools.compress(
        file,
        _level,
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
      );
      if (!mounted) return;
      if (out == null) throw StateError('Compression failed');
      setState(() {
        _outcome = out;
        _stage = _Stage.result;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _message = 'Could not compress this video.';
          _stage = _Stage.failed;
        });
      }
    }
  }

  Future<void> _cancel() async {
    await VideoTools.cancel();
    if (mounted) setState(() => _stage = _Stage.choose);
  }

  Future<void> _saveCopy() async {
    try {
      await VideoTools.saveToLibrary(
        _outcome!.file,
        'compressed_${widget.item.title}',
      );
      if (mounted) setState(() => _savedCopy = true);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save the copy.')),
        );
      }
    }
  }

  Future<void> _deleteOriginal() async {
    final ok = await confirmDelete(
      context,
      count: 1,
      bytes: widget.item.size,
      note: 'The compressed copy stays. Make sure it plays fine first.',
    );
    if (!ok || !mounted) return;
    final res = await Cleaner.delete([widget.item]);
    if (!mounted) return;
    setState(() => _deletedOriginal = res.deleted > 0);
  }

  @override
  void dispose() {
    VideoTools.clearCache();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget body;
    switch (_stage) {
      case _Stage.choose:
        body = ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(widget.item.title, style: theme.textTheme.titleMedium),
            Text('${formatBytes(widget.item.size)} now'),
            const SizedBox(height: 16),
            RadioGroup<CompressLevel>(
              groupValue: _level,
              onChanged: (v) => setState(() => _level = v!),
              child: Column(
                children: [
                  for (final l in CompressLevel.values)
                    RadioListTile<CompressLevel>(
                      value: l,
                      title: Text(l.label),
                      subtitle: Text(l.hint),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _start,
              icon: const Icon(Icons.compress),
              label: const Text('Compress'),
            ),
            const SizedBox(height: 8),
            Text(
              'Your original is kept until you choose to delete it.',
              style: theme.textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        );
      case _Stage.working:
        body = Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(
                value: _progress > 0 ? (_progress / 100).clamp(0, 1) : null,
              ),
              const SizedBox(height: 16),
              Text(_progress > 0 ? '${_progress.round()}%' : 'Starting…'),
              const SizedBox(height: 16),
              TextButton(onPressed: _cancel, child: const Text('Cancel')),
            ],
          ),
        );
      case _Stage.failed:
        body = MessageView(
          icon: Icons.error_outline,
          title: _message,
          action: FilledButton(
            onPressed: () => setState(() => _stage = _Stage.choose),
            child: const Text('Back'),
          ),
        );
      case _Stage.result:
      case _Stage.finished:
        final o = _outcome!;
        final pct = (savedFraction(o.before, o.after) * 100).round();
        body = ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              color: theme.colorScheme.primaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Text(
                      o.worthKeeping ? '$pct% smaller' : 'Barely smaller',
                      style: theme.textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 4),
                    Text('${formatBytes(o.before)} → ${formatBytes(o.after)}'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (!o.worthKeeping)
              const Text(
                'This video is already well compressed. Saving a copy would not help, so it is not offered.',
              )
            else ...[
              OutlinedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => VideoViewerPage(
                      file: o.file,
                      title: 'Compressed copy',
                      sizeBytes: o.after,
                    ),
                  ),
                ),
                icon: const Icon(Icons.play_circle_outline),
                label: const Text('Watch compressed copy first'),
              ),
              const SizedBox(height: 8),
              if (!_savedCopy)
                FilledButton.icon(
                  onPressed: _saveCopy,
                  icon: const Icon(Icons.save_alt),
                  label: const Text('Save compressed copy'),
                )
              else
                const ListTile(
                  leading: Icon(Icons.check_circle_outline),
                  title: Text('Copy saved to your library'),
                ),
              const SizedBox(height: 8),
              if (_savedCopy && !_deletedOriginal)
                OutlinedButton.icon(
                  onPressed: _deleteOriginal,
                  icon: const Icon(Icons.delete_outline),
                  label: Text(
                    'Delete original · frees ${formatBytes(widget.item.size)}',
                  ),
                ),
              if (_deletedOriginal)
                const ListTile(
                  leading: Icon(Icons.check_circle_outline),
                  title: Text('Original deleted'),
                ),
            ],
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.pop(context, _deletedOriginal),
              child: const Text('Done'),
            ),
          ],
        );
    }
    return PopScope(
      canPop: _stage != _Stage.working,
      child: Scaffold(
        appBar: AppBar(title: const Text('Compress video')),
        body: body,
      ),
    );
  }
}
