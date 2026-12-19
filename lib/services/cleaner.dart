import 'dart:io';

import 'package:photo_manager/photo_manager.dart';

import '../core/models.dart';

class CleanResult {
  const CleanResult({
    required this.freedBytes,
    required this.deleted,
    required this.failed,
    required this.deletedIds,
  });
  final int freedBytes;
  final int deleted;
  final int failed;
  final Set<String> deletedIds;
}

/// Deletes the items the user explicitly selected. Nothing is ever deleted automatically.
class Cleaner {
  static Future<CleanResult> delete(List<CleanItem> items) async {
    var freed = 0;
    var deleted = 0;
    var failed = 0;
    final ids = <String>{};

    final assetItems = items.where((i) => i.assetId != null).toList();
    if (assetItems.isNotEmpty) {
      // The OS shows its own confirmation here, and may move items to "recently deleted".
      final ok = await PhotoManager.editor.deleteWithIds([
        for (final i in assetItems) i.assetId!,
      ]);
      final okSet = ok.toSet();
      for (final i in assetItems) {
        if (okSet.contains(i.assetId)) {
          freed += i.size;
          deleted++;
          ids.add(i.id);
        } else {
          failed++;
        }
      }
    }

    for (final i in items.where((i) => i.path != null)) {
      try {
        final f = File(i.path!);
        if (await f.exists()) await f.delete();
        freed += i.size;
        deleted++;
        ids.add(i.id);
      } catch (_) {
        failed++;
      }
    }
    return CleanResult(
      freedBytes: freed,
      deleted: deleted,
      failed: failed,
      deletedIds: ids,
    );
  }
}
