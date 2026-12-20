import '../services/skip_list.dart';

import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../core/format.dart';
import '../core/models.dart';
import '../services/device.dart';
import '../services/settings.dart';
import '../services/storage_scanner.dart';
import '../services/screenshot_finder.dart';
import 'contacts_page.dart';
import 'duplicates_page.dart';
import 'review_page.dart';
import 'result_page.dart';
import 'settings_page.dart';
import 'unused_apps_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.settings});
  final Settings settings;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  StorageInfo? _info;
  StorageScanResult? _result;
  List<DuplicateGroup>? _dupes;
  bool _scanning = false;
  int? _scannedMb;
  String _progress = '';

  @override
  void initState() {
    super.initState();
    _refreshInfo();
  }

  Future<void> _refreshInfo() async {
    final i = await Device.storageInfo();
    if (mounted) setState(() => _info = i);
  }

  Future<bool> _ensureFileAccess() async {
    if (!Platform.isAndroid) return true;
    if (await Permission.manageExternalStorage.isGranted) return true;
    if (!mounted) return false;
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Allow file access'),
        content: const Text(
          'To find junk and large files, Tidy Phone needs "All files access". '
          'It only reads file names and sizes on your device. Nothing leaves your phone, '
          'and nothing is deleted unless you choose it.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Not now'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    if (go != true) return false;
    return (await Permission.manageExternalStorage.request()).isGranted;
  }

  Future<void> _scan() async {
    if (!await _ensureFileAccess()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'File access is needed to scan. Only this app’s own cache was checked.',
            ),
          ),
        );
      }
    }
    setState(() {
      _scanning = true;
      _progress = 'Starting…';
    });
    final scanner = StorageScanner(
      largeThresholdBytes: widget.settings.largeFileMb * 1024 * 1024,
    );
    final res = await scanner.scan(
      onProgress: (m) {
        if (mounted) setState(() => _progress = m);
      },
    );
    if (!mounted) return;
    setState(() {
      _result = res;
      _scannedMb = widget.settings.largeFileMb;
      _scanning = false;
    });
    _refreshInfo();
  }

  Future<void> _open(
    String title,
    List<CleanItem> items,
    String empty,
    bool junk,
  ) async {
    final remaining = await Navigator.push<List<CleanItem>>(
      context,
      MaterialPageRoute(
        builder: (_) => ResultPage(
          title: title,
          items: items,
          emptyText: empty,
          offerCompress: !junk,
        ),
      ),
    );
    if (remaining == null || !mounted) return;
    setState(() {
      final r = _result!;
      _result = junk
          ? StorageScanResult(junk: remaining, large: r.large)
          : StorageScanResult(junk: r.junk, large: remaining);
    });
    _refreshInfo();
  }

  Future<void> _openDupes() async {
    final res = await Navigator.push<List<DuplicateGroup>>(
      context,
      MaterialPageRoute(builder: (_) => DuplicatesPage(initial: _dupes)),
    );
    if (!mounted) return;
    setState(() => _dupes = res ?? _dupes);
    _refreshInfo();
  }

  bool _loadingShots = false;

  Future<void> _openScreenshots() async {
    setState(() => _loadingShots = true);
    try {
      final items = await ScreenshotFinder().scan();
      if (!mounted) return;
      setState(() => _loadingShots = false);
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ReviewPage(
            title: 'Screenshots',
            items: SkipList.instance.unreviewed(items),
            carried: SkipList.instance.selectedOf(items),
            persist: true,
          ),
        ),
      );
      _refreshInfo();
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingShots = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Photo access was not granted.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final r = _result;
    final dupeBytes = _dupes?.fold<int>(0, (a, g) => a + g.reclaimable);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tidy Phone'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => SettingsPage(settings: widget.settings),
                ),
              );
              if (mounted) setState(() {});
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_info != null) _StorageCard(info: _info!),
          if (r != null && _scannedMb != widget.settings.largeFileMb)
            Card(
              margin: const EdgeInsets.only(top: 12),
              color: theme.colorScheme.tertiaryContainer,
              child: ListTile(
                leading: const Icon(Icons.refresh),
                title: const Text('Size setting changed'),
                subtitle: Text(
                  'Large files now means over ${widget.settings.largeFileMb} MB. '
                  'Scan again for junk and large files to update the list.',
                ),
                trailing: TextButton(
                  onPressed: _scanning ? null : _scan,
                  child: const Text('Scan'),
                ),
              ),
            ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _scanning ? null : _scan,
            icon: _scanning
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.search),
            label: Text(
              _scanning ? _progress : 'Scan for junk and large files',
            ),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
          ),
          const SizedBox(height: 16),
          _Tile(
            icon: Icons.cleaning_services_outlined,
            title: 'Junk files',
            detail: r == null
                ? 'Run a scan'
                : '${formatBytes(r.junkBytes)} · ${r.junk.length} files',
            onTap: r == null
                ? null
                : () => _open('Junk files', r.junk, 'No junk found', true),
          ),
          _Tile(
            icon: Icons.video_file_outlined,
            title: 'Large files',
            detail: r == null
                ? 'Run a scan'
                : '${formatBytes(r.largeBytes)} · ${r.large.length} files',
            onTap: r == null
                ? null
                : () => _open(
                    'Large files',
                    r.large,
                    'No large files found',
                    false,
                  ),
          ),
          _Tile(
            icon: Icons.photo_library_outlined,
            title: 'Duplicate photos',
            detail: _dupes == null
                ? 'Tap to scan your photos'
                : '${formatBytes(dupeBytes ?? 0)} to free · ${_dupes!.length} groups',
            onTap: _openDupes,
          ),
          _Tile(
            icon: Icons.screenshot_outlined,
            title: 'Screenshots',
            detail: _loadingShots
                ? 'Loading…'
                : 'Swipe to keep or delete, oldest first',
            onTap: _loadingShots ? null : _openScreenshots,
          ),
          _Tile(
            icon: Icons.contacts_outlined,
            title: 'Duplicate contacts',
            detail: 'Find and merge repeated contacts',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ContactsPage()),
            ),
          ),
          if (Device.supportsUnusedApps)
            _Tile(
              icon: Icons.apps_outlined,
              title: 'Unused apps',
              detail: 'Not opened in ${widget.settings.unusedDays}+ days',
              onTap: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        UnusedAppsPage(days: widget.settings.unusedDays),
                  ),
                );
                _refreshInfo();
              },
            ),
          const SizedBox(height: 8),
          Text(
            'Nothing is deleted until you select it and confirm.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _StorageCard extends StatelessWidget {
  const _StorageCard({required this.info});
  final StorageInfo info;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      color: theme.colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${(info.usedFraction * 100).round()}% full',
              style: theme.textTheme.headlineMedium,
            ),
            const SizedBox(height: 4),
            Text(
              '${formatBytes(info.used)} used of ${formatBytes(info.total)} · ${formatBytes(info.free)} free',
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: info.usedFraction,
                minHeight: 10,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.icon,
    required this.title,
    required this.detail,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String detail;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      color: theme.colorScheme.surfaceContainerLow,
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        leading: Icon(icon, size: 32, color: theme.colorScheme.primary),
        title: Text(title, style: theme.textTheme.titleMedium),
        subtitle: Text(detail),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}
