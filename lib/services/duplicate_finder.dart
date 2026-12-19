import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:photo_manager/photo_manager.dart';

import '../core/format.dart';
import '../core/models.dart';

/// 64-bit difference hash of a small grayscale version of the image.
int dHash(img.Image source) {
  final small = img.copyResize(
    source,
    width: 9,
    height: 8,
    interpolation: img.Interpolation.average,
  );
  final gray = img.grayscale(small);
  var hash = 0;
  for (var y = 0; y < 8; y++) {
    for (var x = 0; x < 8; x++) {
      final left = gray.getPixel(x, y).luminance;
      final right = gray.getPixel(x + 1, y).luminance;
      hash = (hash << 1) | (left > right ? 1 : 0);
    }
  }
  return hash;
}

int hamming(int a, int b) {
  var x = a ^ b;
  var count = 0;
  while (x != 0) {
    x &= x - 1;
    count++;
  }
  return count;
}

class HashedPhoto {
  HashedPhoto(this.index, this.hash, this.pixels);
  final int index;
  final int hash;
  final int pixels;
}

/// Groups indices whose hashes are within [maxDistance] bits. Pure, testable.
List<List<int>> groupByHash(
  List<HashedPhoto> photos, {
  int maxDistance = 3,
  int window = 0,
}) {
  final parent = List<int>.generate(photos.length, (i) => i);
  int find(int i) {
    while (parent[i] != i) {
      parent[i] = parent[parent[i]];
      i = parent[i];
    }
    return i;
  }

  for (var i = 0; i < photos.length; i++) {
    final end = window > 0
        ? (i + 1 + window).clamp(0, photos.length)
        : photos.length;
    for (var j = i + 1; j < end; j++) {
      if (hamming(photos[i].hash, photos[j].hash) <= maxDistance) {
        parent[find(j)] = find(i);
      }
    }
  }
  final groups = <int, List<int>>{};
  for (var i = 0; i < photos.length; i++) {
    groups.putIfAbsent(find(i), () => []).add(photos[i].index);
  }
  return groups.values.where((g) => g.length > 1).toList();
}

List<List<int>> _groupInIsolate(Map<String, dynamic> args) {
  final hashes = args['hashes'] as List<int>;
  final pixels = args['pixels'] as List<int>;
  final photos = [
    for (var i = 0; i < hashes.length; i++)
      HashedPhoto(i, hashes[i], pixels[i]),
  ];
  return groupByHash(photos, window: hashes.length > 20000 ? 300 : 0);
}

int? _hashBytes(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  return decoded == null ? null : dHash(decoded);
}

class DuplicateFinder {
  bool _cancelled = false;
  void cancel() => _cancelled = true;

  /// Scans photos. Returns groups of look-alike photos; the first item in each
  /// group is the suggested one to keep (highest resolution, then oldest).
  Future<List<DuplicateGroup>> scan({
    void Function(int done, int total)? onProgress,
  }) async {
    _cancelled = false;
    final perm = await PhotoManager.requestPermissionExtend();
    if (!perm.hasAccess) {
      throw const DuplicateScanException('Photo access was not granted.');
    }
    final albums = await PhotoManager.getAssetPathList(
      type: RequestType.image,
      onlyAll: true,
    );
    if (albums.isEmpty) return [];
    final all = albums.first;
    final total = await all.assetCountAsync;

    final assets = <AssetEntity>[];
    final hashes = <int>[];
    var page = 0;
    while (!_cancelled) {
      final batch = await all.getAssetListPaged(page: page, size: 100);
      if (batch.isEmpty) break;
      // Fetch thumbnails a few at a time to keep memory low.
      for (var i = 0; i < batch.length && !_cancelled; i += 8) {
        final slice = batch.skip(i).take(8).toList();
        final thumbs = await Future.wait(
          slice.map(
            (a) => a.thumbnailDataWithSize(const ThumbnailSize(32, 32)),
          ),
        );
        for (var k = 0; k < slice.length; k++) {
          final bytes = thumbs[k];
          if (bytes == null) continue;
          final h = _hashBytes(bytes);
          if (h == null) continue;
          assets.add(slice[k]);
          hashes.add(h);
        }
      }
      onProgress?.call(assets.length, total);
      page++;
    }
    if (_cancelled) return [];

    final pixels = [for (final a in assets) a.width * a.height];
    final idxGroups = await compute(_groupInIsolate, {
      'hashes': hashes,
      'pixels': pixels,
    });

    final groups = <DuplicateGroup>[];
    for (final g in idxGroups) {
      final members = [for (final i in g) assets[i]];
      members.sort((a, b) {
        final byPixels = (b.width * b.height).compareTo(a.width * a.height);
        return byPixels != 0
            ? byPixels
            : a.createDateTime.compareTo(b.createDateTime);
      });
      final items = <CleanItem>[];
      for (final a in members) {
        final file = await a.originFile;
        final size = file == null ? 0 : await file.length();
        items.add(
          CleanItem(
            id: a.id,
            title: a.title ?? 'Photo',
            subtitle: '${a.width}×${a.height} · ${formatAge(a.createDateTime)}',
            size: size,
            assetId: a.id,
          ),
        );
      }
      groups.add(DuplicateGroup(items));
    }
    groups.sort((a, b) => b.reclaimable.compareTo(a.reclaimable));
    return groups;
  }
}

class DuplicateScanException implements Exception {
  const DuplicateScanException(this.message);
  final String message;
  @override
  String toString() => message;
}
