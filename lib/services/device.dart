import 'dart:io';

import 'package:flutter/services.dart';

import '../core/models.dart';

class StorageInfo {
  const StorageInfo(this.total, this.free);
  final int total;
  final int free;
  int get used => total - free;
  double get usedFraction => total == 0 ? 0 : used / total;
}

/// Thin wrapper over the Android-only platform channel.
class Device {
  static const _ch = MethodChannel('tidy/device');

  static bool get supportsUnusedApps => Platform.isAndroid;

  static Future<StorageInfo?> storageInfo() async {
    if (!Platform.isAndroid) return null;
    try {
      final m = await _ch.invokeMapMethod<String, dynamic>('storageInfo');
      if (m == null) return null;
      return StorageInfo(
        (m['total'] as num).toInt(),
        (m['free'] as num).toInt(),
      );
    } on PlatformException {
      return null;
    }
  }

  static Future<bool> hasUsageAccess() async {
    if (!Platform.isAndroid) return false;
    return await _ch.invokeMethod<bool>('hasUsageAccess') ?? false;
  }

  static Future<void> openUsageSettings() =>
      _ch.invokeMethod('openUsageSettings');

  static Future<List<UnusedApp>> listApps({int days = 90}) async {
    final raw =
        await _ch.invokeListMethod<Map>('listApps', {'days': days}) ?? [];
    DateTime? ts(Object? v) {
      final ms = (v as num?)?.toInt() ?? 0;
      return ms <= 0 ? null : DateTime.fromMillisecondsSinceEpoch(ms);
    }

    return [
      for (final m in raw)
        UnusedApp(
          package: m['package'] as String,
          label: m['label'] as String,
          lastUsed: ts(m['lastUsed']),
          installed: ts(m['installed']),
          size: (m['size'] as num?)?.toInt() ?? 0,
        ),
    ];
  }

  static Future<void> uninstall(String package) =>
      _ch.invokeMethod('uninstall', {'package': package});
}

/// Apps not opened for [days] days. Never-used apps count from their install date.
List<UnusedApp> filterUnused(List<UnusedApp> apps, int days, {DateTime? now}) {
  final cutoff = (now ?? DateTime.now()).subtract(Duration(days: days));
  final out = apps.where((a) {
    final ref = a.lastUsed ?? a.installed;
    return ref != null && ref.isBefore(cutoff);
  }).toList();
  out.sort((a, b) => b.size.compareTo(a.size));
  return out;
}
