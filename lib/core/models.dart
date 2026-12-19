/// Something the user may choose to delete.
class CleanItem {
  CleanItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.size,
    this.path,
    this.assetId,
    this.date,
  });

  /// Unique key (file path or photo asset id).
  final String id;
  final String title;
  final String subtitle;
  final int size;

  /// Set for plain files on disk.
  final String? path;

  /// Set for photo-library assets (deleted via the system, which asks the user).
  final String? assetId;

  /// When the photo or video was taken, if known.
  final DateTime? date;
}

class StorageScanResult {
  const StorageScanResult({this.junk = const [], this.large = const []});
  final List<CleanItem> junk;
  final List<CleanItem> large;

  int get junkBytes => junk.fold(0, (a, b) => a + b.size);
  int get largeBytes => large.fold(0, (a, b) => a + b.size);
}

class DuplicateGroup {
  DuplicateGroup(this.items);

  /// First item is the suggested keeper.
  final List<CleanItem> items;

  int get reclaimable => items.skip(1).fold(0, (a, b) => a + b.size);
}

class UnusedApp {
  UnusedApp({
    required this.package,
    required this.label,
    required this.lastUsed,
    required this.installed,
    required this.size,
  });

  final String package;
  final String label;
  final DateTime? lastUsed;
  final DateTime? installed;
  final int size;
}
