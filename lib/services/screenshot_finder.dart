import 'package:photo_manager/photo_manager.dart';

import '../core/format.dart';
import '../core/models.dart';
import 'duplicate_finder.dart' show DuplicateScanException;

/// Finds screenshots through the "Screenshots" album the phone itself keeps.
class ScreenshotFinder {
  Future<List<CleanItem>> scan({
    int max = 1000,
    void Function(int done)? onProgress,
  }) async {
    final perm = await PhotoManager.requestPermissionExtend();
    if (!perm.hasAccess) {
      throw const DuplicateScanException('Photo access was not granted.');
    }
    final albums = await PhotoManager.getAssetPathList(type: RequestType.image);
    final shots = albums
        .where((a) => !a.isAll && a.name.toLowerCase().contains('screenshot'))
        .toList();
    final seen = <String>{};
    final out = <CleanItem>[];
    for (final album in shots) {
      var page = 0;
      while (out.length < max) {
        final assets = await album.getAssetListPaged(page: page, size: 100);
        if (assets.isEmpty) break;
        for (final a in assets) {
          if (!seen.add(a.id)) continue;
          final f = await a.originFile;
          out.add(
            CleanItem(
              id: a.id,
              title: a.title ?? 'Screenshot',
              subtitle: formatAge(a.createDateTime),
              size: f == null ? 0 : await f.length(),
              assetId: a.id,
              date: a.createDateTime,
            ),
          );
          if (out.length >= max) break;
        }
        onProgress?.call(out.length);
        page++;
      }
    }
    // Oldest first: old screenshots are the most likely to be disposable.
    out.sort(
      (a, b) => (a.date ?? DateTime(0)).compareTo(b.date ?? DateTime(0)),
    );
    return out;
  }
}
