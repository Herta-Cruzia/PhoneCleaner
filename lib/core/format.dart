String formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  const units = ['KB', 'MB', 'GB', 'TB'];
  double v = bytes / 1024;
  int i = 0;
  while (v >= 1024 && i < units.length - 1) {
    v /= 1024;
    i++;
  }
  return '${v >= 100 ? v.toStringAsFixed(0) : v.toStringAsFixed(1)} ${units[i]}';
}

String formatAge(DateTime? when, {DateTime? now}) {
  if (when == null) return 'never';
  final days = (now ?? DateTime.now()).difference(when).inDays;
  if (days < 1) return 'today';
  if (days < 30) return '$days days ago';
  if (days < 365) return '${days ~/ 30} months ago';
  return '${days ~/ 365} years ago';
}
