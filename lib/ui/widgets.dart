import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:video_compress/video_compress.dart';

import '../core/format.dart';
import '../core/models.dart';
import '../services/video_tools.dart';

class AssetThumb extends StatefulWidget {
  const AssetThumb({
    super.key,
    required this.assetId,
    this.size = 64,
    this.px = 200,
    this.fit = BoxFit.cover,
  });
  final String assetId;
  final double size;
  final int px;
  final BoxFit fit;

  @override
  State<AssetThumb> createState() => _AssetThumbState();
}

class _AssetThumbState extends State<AssetThumb> {
  late final Future<Uint8List?> _future = _load();

  Future<Uint8List?> _load() async {
    final a = await AssetEntity.fromId(widget.assetId);
    return a?.thumbnailDataWithSize(ThumbnailSize(widget.px, widget.px));
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: FutureBuilder<Uint8List?>(
          future: _future,
          builder: (context, snap) {
            final data = snap.data;
            if (data == null) {
              return ColoredBox(color: cs.surfaceContainerHighest);
            }
            return Image.memory(data, fit: widget.fit, gaplessPlayback: true);
          },
        ),
      ),
    );
  }
}

/// Shown whenever photos are deleted. Deleting here does not reach backups or the trash.
const kPhotoDeleteNote =
    'Your phone will ask you to confirm. On iPhone, deleted photos stay in Recently Deleted for 30 days: '
    'empty it to remove them for good. Copies backed up to iCloud or Google Photos are separate.';

Future<bool> confirmDelete(
  BuildContext context, {
  required int count,
  required int bytes,
  String? note,
}) async {
  final res = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Delete $count ${count == 1 ? 'item' : 'items'}?'),
      content: Text(
        '${formatBytes(bytes)} will be freed. This cannot be undone.'
        '${note == null ? '' : '\n\n$note'}',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  return res ?? false;
}

class MessageView extends StatelessWidget {
  const MessageView({
    super.key,
    required this.icon,
    required this.title,
    this.body,
    this.action,
  });
  final IconData icon;
  final String title;
  final String? body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: t.colorScheme.primary),
            const SizedBox(height: 16),
            Text(
              title,
              style: t.textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            if (body != null) ...[
              const SizedBox(height: 8),
              Text(
                body!,
                style: t.textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
            ],
            if (action != null) ...[const SizedBox(height: 20), action!],
          ],
        ),
      ),
    );
  }
}

/// A small preview for any item: photo, video frame, image file, or an icon.
/// Videos get a play badge.
class ItemThumb extends StatefulWidget {
  const ItemThumb({
    super.key,
    required this.item,
    required this.isVideo,
    this.size = 56,
  });
  final CleanItem item;
  final bool isVideo;
  final double size;

  @override
  State<ItemThumb> createState() => _ItemThumbState();
}

class _ItemThumbState extends State<ItemThumb> {
  Future<Uint8List?>? _frame;

  @override
  void initState() {
    super.initState();
    final it = widget.item;
    if (widget.isVideo && it.assetId == null && it.path != null) {
      _frame = VideoCompress.getByteThumbnail(it.path!, quality: 40);
    }
  }

  @override
  Widget build(BuildContext context) {
    final it = widget.item;
    final cs = Theme.of(context).colorScheme;
    final px = (widget.size * 3).round();
    Widget child;
    if (it.assetId != null) {
      child = AssetThumb(assetId: it.assetId!, size: widget.size, px: px);
    } else if (_frame != null) {
      child = FutureBuilder<Uint8List?>(
        future: _frame,
        builder: (context, snap) => snap.data == null
            ? ColoredBox(color: cs.surfaceContainerHighest)
            : Image.memory(
                snap.data!,
                fit: BoxFit.cover,
                gaplessPlayback: true,
              ),
      );
    } else if (it.path != null && isImagePath(it.path!)) {
      child = Image.file(
        File(it.path!),
        fit: BoxFit.cover,
        cacheWidth: px,
        errorBuilder: (_, _, _) =>
            ColoredBox(color: cs.surfaceContainerHighest),
      );
    } else {
      child = ColoredBox(
        color: cs.surfaceContainerHighest,
        child: Icon(
          widget.isVideo
              ? Icons.movie_outlined
              : Icons.insert_drive_file_outlined,
        ),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: Stack(
          fit: StackFit.expand,
          children: [
            child,
            if (widget.isVideo)
              const Center(
                child: Icon(
                  Icons.play_circle_fill,
                  color: Colors.white70,
                  size: 24,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
