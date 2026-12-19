import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../core/format.dart';

/// Plays a video so you can see what is in it before deciding.
/// Pinch to zoom, double-tap to reset, drag the bar to skim through.
class VideoViewerPage extends StatefulWidget {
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
  State<VideoViewerPage> createState() => _VideoViewerPageState();
}

class _VideoViewerPageState extends State<VideoViewerPage> {
  late final VideoPlayerController _c = VideoPlayerController.file(widget.file);
  final _zoom = TransformationController();
  Object? _error;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _c
        .initialize()
        .then((_) {
          if (!mounted) return;
          setState(() => _ready = true);
          _c.setLooping(true);
          _c.play();
        })
        .catchError((Object e) {
          if (mounted) setState(() => _error = e);
        });
    _c.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _c.dispose();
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
    final v = _c.value;
    Widget body;
    if (_error != null) {
      body = const Center(
        child: Text(
          'This video cannot be played here.',
          style: TextStyle(color: Colors.white70),
        ),
      );
    } else if (!_ready) {
      body = const Center(child: CircularProgressIndicator());
    } else {
      body = GestureDetector(
        onDoubleTap: () => _zoom.value = Matrix4.identity(),
        child: InteractiveViewer(
          transformationController: _zoom,
          minScale: 1,
          maxScale: 6,
          child: Center(
            child: AspectRatio(
              aspectRatio: v.aspectRatio,
              child: VideoPlayer(_c),
            ),
          ),
        ),
      );
    }
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      body: body,
      bottomNavigationBar: !_ready
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    VideoProgressIndicator(
                      _c,
                      allowScrubbing: true,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                    Row(
                      children: [
                        IconButton(
                          color: Colors.white,
                          icon: Icon(
                            v.isPlaying ? Icons.pause : Icons.play_arrow,
                          ),
                          onPressed: () => v.isPlaying ? _c.pause() : _c.play(),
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
            ),
    );
  }
}
