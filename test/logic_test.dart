import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:tidy_phone/core/format.dart';
import 'package:tidy_phone/core/models.dart';
import 'package:tidy_phone/services/device.dart';
import 'package:tidy_phone/services/duplicate_finder.dart';
import 'package:tidy_phone/services/junk_rules.dart';

img.Image gradient(int w, int h, {bool invert = false, int noise = 0}) {
  final im = img.Image(width: w, height: h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      var v = (x * 255 ~/ (w - 1));
      if (invert) v = 255 - v;
      v = (v + ((x * 7 + y * 3) % (noise + 1))).clamp(0, 255);
      im.setPixelRgb(x, y, v, v, v);
    }
  }
  return im;
}

void main() {
  test('formatBytes', () {
    expect(formatBytes(500), '500 B');
    expect(formatBytes(1536), '1.5 KB');
    expect(formatBytes(5 * 1024 * 1024 * 1024), '5.0 GB');
  });

  test('formatAge', () {
    final now = DateTime(2026, 12, 18);
    expect(formatAge(null, now: now), 'never');
    expect(formatAge(DateTime(2026, 12, 10), now: now), '8 days ago');
    expect(formatAge(DateTime(2026, 6, 1), now: now), '6 months ago');
  });

  test('junk rules', () {
    expect(JunkRules.isJunk('/storage/emulated/0/Download/a.tmp'), isTrue);
    expect(JunkRules.isJunk('/storage/emulated/0/Download/setup.apk'), isTrue);
    expect(
      JunkRules.isJunk('/storage/emulated/0/DCIM/.thumbnails/1.jpg'),
      isTrue,
    );
    expect(
      JunkRules.isJunk('/storage/emulated/0/DCIM/Camera/IMG_1.jpg'),
      isFalse,
    );
    expect(
      JunkRules.isJunk('/storage/emulated/0/Documents/report.pdf'),
      isFalse,
    );
    expect(
      JunkRules.isJunk('/storage/emulated/0/Pictures/cache-art.jpg'),
      isFalse,
    );
  });

  test('dHash groups identical and near-identical, separates different', () {
    final a = dHash(gradient(64, 64));
    final b = dHash(gradient(128, 128)); // same picture, bigger
    final c = dHash(gradient(64, 64, invert: true));
    expect(hamming(a, b), lessThanOrEqualTo(3));
    expect(hamming(a, c), greaterThan(20));

    final groups = groupByHash([
      HashedPhoto(0, a, 1),
      HashedPhoto(1, c, 1),
      HashedPhoto(2, b, 1),
    ]);
    expect(groups.length, 1);
    expect(groups.first.toSet(), {0, 2});
  });

  test('duplicate group reclaimable skips keeper', () {
    CleanItem item(String id, int size) =>
        CleanItem(id: id, title: id, subtitle: '', size: size, assetId: id);
    final g = DuplicateGroup([item('a', 100), item('b', 40), item('c', 60)]);
    expect(g.reclaimable, 100);
  });

  test(
    'filterUnused uses last use, falls back to install date, sorts by size',
    () {
      final now = DateTime(2026, 12, 18);
      UnusedApp app(String n, DateTime? used, DateTime? inst, int size) =>
          UnusedApp(
            package: n,
            label: n,
            lastUsed: used,
            installed: inst,
            size: size,
          );
      final out = filterUnused(
        [
          app('recent', DateTime(2026, 12, 1), DateTime(2020), 900),
          app('old-small', DateTime(2026, 1, 1), DateTime(2020), 10),
          app('old-big', DateTime(2025, 1, 1), DateTime(2020), 500),
          app('never-new', null, DateTime(2026, 12, 10), 700),
          app('never-old', null, DateTime(2025, 5, 1), 20),
        ],
        90,
        now: now,
      );
      expect(out.map((a) => a.package), ['old-big', 'never-old', 'old-small']);
    },
  );
}
