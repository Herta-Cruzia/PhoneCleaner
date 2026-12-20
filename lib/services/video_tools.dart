import 'dart:io';

import 'package:photo_manager/photo_manager.dart';
import 'package:video_compress/video_compress.dart';

enum CompressLevel {
  light(
    'Light',
    'Keeps most detail, up to 1080p',
    VideoQuality.Res1920x1080Quality,
  ),
  balanced(
    'Balanced',
    'Good for phone screens, up to 720p',
    VideoQuality.Res1280x720Quality,
  ),
  strong('Strong', 'Smallest file, up to 480p', VideoQuality.Res640x480Quality);

  const CompressLevel(this.label, this.hint, this.quality);
  final String label;
  final String hint;
  final VideoQuality quality;
}

const videoExtensions = {'.mp4', '.mov', '.m4v', '.3gp'};

bool isCompressibleVideoPath(String path) {
  final i = path.lastIndexOf('.');
  return i > 0 && videoExtensions.contains(path.substring(i).toLowerCase());
}

bool isImagePath(String p) {
  final l = p.toLowerCase();
  return const [
    '.jpg',
    '.jpeg',
    '.png',
    '.webp',
    '.gif',
    '.bmp',
    '.heic',
  ].any(l.endsWith);
}

/// Space saved as a share between 0 and 1. Never negative.
double savedFraction(int before, int after) {
  if (before <= 0 || after >= before) return 0;
  return (before - after) / before;
}

class CompressOutcome {
  const CompressOutcome({
    required this.before,
    required this.after,
    required this.file,
  });
  final int before;
  final int after;
  final File file;
  bool get worthKeeping => savedFraction(before, after) >= 0.1;
}

class VideoTools {
  /// Resolves a real file for an item (photo-library video or plain file).
  static Future<File?> fileFor({String? assetId, String? path}) async {
    if (path != null) return File(path);
    if (assetId == null) return null;
    final asset = await AssetEntity.fromId(assetId);
    return asset?.originFile;
  }

  static Future<CompressOutcome?> compress(
    File source,
    CompressLevel level, {
    void Function(double percent)? onProgress,
  }) async {
    final sub = VideoCompress.compressProgress$.subscribe(
      (p) => onProgress?.call(p),
    );
    try {
      final info = await VideoCompress.compressVideo(
        source.path,
        quality: level.quality,
        deleteOrigin: false,
        includeAudio: true,
      );
      final out = info?.file;
      if (info == null || out == null) return null;
      return CompressOutcome(
        before: await source.length(),
        after: await out.length(),
        file: out,
      );
    } finally {
      sub.unsubscribe();
    }
  }

  static Future<void> cancel() => VideoCompress.cancelCompression();

  /// Saves the compressed copy into the photo library.
  static Future<AssetEntity> saveToLibrary(File compressed, String title) =>
      PhotoManager.editor.saveVideo(compressed, title: title);

  static Future<void> clearCache() =>
      VideoCompress.deleteAllCache().then((_) {});
}
