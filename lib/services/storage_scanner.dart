import 'dart:async';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:photo_manager/photo_manager.dart';

import '../core/format.dart';
import '../core/models.dart';
import 'junk_rules.dart';

typedef ScanProgress = void Function(String message);

/// One pass over storage that finds junk files and large files.
///
/// Android: walks shared storage (needs "All files access").
/// iOS: apps cannot see other files, so junk = this app's own cache and
/// large files = big videos in the photo library.
class StorageScanner {
  StorageScanner({
    this.largeThresholdBytes = 100 * 1024 * 1024,
    this.maxLarge = 200,
  });

  final int largeThresholdBytes;
  final int maxLarge;
  bool _cancelled = false;

  void cancel() => _cancelled = true;

  Future<StorageScanResult> scan({ScanProgress? onProgress}) async {
    _cancelled = false;
    final junk = <CleanItem>[];
    final large = <CleanItem>[];

    await _scanOwnCaches(junk);

    if (Platform.isAndroid) {
      final root = Directory('/storage/emulated/0');
      if (await root.exists()) {
        await _walk(root, junk, large, onProgress);
      }
    } else if (Platform.isIOS) {
      await _scanLargeVideos(large, onProgress);
    }

    large.sort((a, b) => b.size.compareTo(a.size));
    junk.sort((a, b) => b.size.compareTo(a.size));
    return StorageScanResult(junk: junk, large: large.take(maxLarge).toList());
  }

  Future<void> _scanOwnCaches(List<CleanItem> junk) async {
    final dirs = <Directory>{};
    try {
      dirs.add(await getTemporaryDirectory());
    } catch (_) {}
    try {
      dirs.add(await getApplicationCacheDirectory());
    } catch (_) {}
    for (final dir in dirs) {
      if (!await dir.exists()) continue;
      try {
        await for (final e in dir.list(recursive: true, followLinks: false)) {
          if (e is! File) continue;
          final size = await _safeLength(e);
          if (size == 0) continue;
          junk.add(
            CleanItem(
              id: e.path,
              title: e.path.split('/').last,
              subtitle: 'Tidy Phone cache',
              size: size,
              path: e.path,
            ),
          );
        }
      } catch (_) {}
    }
  }

  Future<void> _walk(
    Directory root,
    List<CleanItem> junk,
    List<CleanItem> large,
    ScanProgress? onProgress,
  ) async {
    var seen = 0;
    final rootPath = root.path;
    final queue = <Directory>[root];
    while (queue.isNotEmpty && !_cancelled) {
      final dir = queue.removeLast();
      final rel = dir.path.length > rootPath.length
          ? dir.path.substring(rootPath.length + 1)
          : '';
      final top = rel.split('/').first;
      if (JunkRules.skippedTopLevel.contains(top)) continue;
      try {
        await for (final e in dir.list(followLinks: false)) {
          if (_cancelled) break;
          if (e is Directory) {
            queue.add(e);
          } else if (e is File) {
            seen++;
            if (seen % 500 == 0) {
              onProgress?.call('Checked $seen files…');
              await Future<void>.delayed(Duration.zero);
            }
            final size = await _safeLength(e);
            if (size == 0) continue;
            final path = e.path;
            final isJunk = JunkRules.isJunk(path);
            final item = CleanItem(
              id: path,
              title: path.split('/').last,
              subtitle: _shortPath(path, rootPath),
              size: size,
              path: path,
            );
            if (isJunk) {
              junk.add(item);
            } else if (size >= largeThresholdBytes) {
              large.add(item);
            }
          }
        }
      } catch (_) {
        // Unreadable folder: skip it.
      }
    }
  }

  Future<void> _scanLargeVideos(
    List<CleanItem> large,
    ScanProgress? onProgress,
  ) async {
    final perm = await PhotoManager.requestPermissionExtend();
    if (!perm.hasAccess) return;
    final albums = await PhotoManager.getAssetPathList(
      type: RequestType.video,
      onlyAll: true,
    );
    if (albums.isEmpty) return;
    var page = 0;
    while (!_cancelled) {
      final assets = await albums.first.getAssetListPaged(
        page: page,
        size: 100,
      );
      if (assets.isEmpty) break;
      for (final a in assets) {
        final f = await a.originFile;
        if (f == null) continue;
        final size = await _safeLength(f);
        if (size >= largeThresholdBytes) {
          large.add(
            CleanItem(
              id: a.id,
              title: a.title ?? 'Video',
              subtitle:
                  '${formatAge(a.createDateTime)} · ${a.videoDuration.inSeconds}s video',
              size: size,
              assetId: a.id,
            ),
          );
        }
      }
      onProgress?.call('Checked ${(page + 1) * 100} videos…');
      page++;
    }
  }

  Future<int> _safeLength(File f) async {
    try {
      return await f.length();
    } catch (_) {
      return 0;
    }
  }

  String _shortPath(String path, String root) {
    final rel = path.startsWith(root) ? path.substring(root.length) : path;
    final i = rel.lastIndexOf('/');
    return i > 0 ? rel.substring(0, i) : '/';
  }
}
