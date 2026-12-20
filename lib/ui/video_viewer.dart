import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../core/format.dart';

/// Plays a video so you can see what is in it before deciding.
/// Pinch to zoom, double-tap to reset, drag the bar to skim through.
class VideoViewerPage extends StatelessWidget {
  const VideoViewerPage({
    super.key,
    required this.file,
    required this.title,
    this.sizeBytes = 0,
  });
  final File file;
  final String title;
  final int sizeBytes;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      body: VideoPane(file: Future.value(file), sizeBytes: sizeBytes),
    );
  }
}

/// The player itself, so it can sit inside a swipeable page as well.
class VideoPane extends StatefulWidget {
  const VideoPane({
    super.key,
    required this.file,
    this.sizeBytes = 0,
    this.onZoomChanged,
  });
  final Future<File?> file;
  final int sizeBytes;
  final void Function(bool zoomed)? onZoomChanged;

  @override
  State<VideoPane> createState() => _VideoPaneState();
}

class _VideoPaneState extends State<VideoPane> {
  VideoPlayerController? _c;
  final _zoom = TransformationController();
  Object? _error;
  bool _ready = false;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    _zoom.addListener(
      () => widget.onZoomChanged?.call(_zoom.value.getMaxScaleOnAxis() > 1.02),
    );
    _start();
  }

  Future<void> _start() async {
    try {
      final f = await widget.file;
      if (f == null || !await f.exists()) throw 'missing';
      final c = VideoPlayerController.file(f);
      if (_disposed) {
        await c.dispose();
        return;
      }
      _c = c;
      c.addListener(() {
        if (mounted) setState(() {});
      });
      await c.initialize();
      if (!mounted) return;
      setState(() => _ready = true);
      await c.setLooping(true);
      await c.play();
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _c?.dispose();
    _zoom.dispose();
    super.dispose();
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return d.inHours > 0 ? '${d.inHours}:$m:$s' : '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    if (_error != null) {
      return const Center(
        child: Text(
          'This video cannot be played here.',
          style: TextStyle(color: Colors.white70),
        ),
      );
    }
    if (!_ready || c == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final v = c.value;
    return Column(
      children: [
        Expanded(
          child: GestureDetector(
            onDoubleTap: () => _zoom.value = Matrix4.identity(),
            child: InteractiveViewer(
              transformationController: _zoom,
              minScale: 1,
              maxScale: 6,
              child: Center(
                child: AspectRatio(
                  aspectRatio: v.aspectRatio,
                  child: VideoPlayer(c),
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              VideoProgressIndicator(
                c,
                allowScrubbing: true,
                padding: const EdgeInsets.symmetric(vertical: 8),
              ),
              Row(
                children: [
                  IconButton(
                    color: Colors.white,
                    icon: Icon(v.isPlaying ? Icons.pause : Icons.play_arrow),
                    onPressed: () => v.isPlaying ? c.pause() : c.play(),
                  ),
                  Text(
                    '${_fmt(v.position)} / ${_fmt(v.duration)}',
                    style: const TextStyle(color: Colors.white70),
                  ),
                  const Spacer(),
                  if (widget.sizeBytes > 0)
                    Text(
                      formatBytes(widget.sizeBytes),
                      style: const TextStyle(color: Colors.white70),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
