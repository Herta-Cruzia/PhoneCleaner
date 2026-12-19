import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/models.dart';
import '../services/device.dart';
import 'widgets.dart';

class UnusedAppsPage extends StatefulWidget {
  const UnusedAppsPage({super.key, required this.days});
  final int days;

  @override
  State<UnusedAppsPage> createState() => _UnusedAppsPageState();
}

class _UnusedAppsPageState extends State<UnusedAppsPage>
    with WidgetsBindingObserver {
  bool? _access;
  List<UnusedApp>? _apps;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Back from system settings or from the uninstall prompt.
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    final access = await Device.hasUsageAccess();
    if (!mounted) return;
    setState(() => _access = access);
    if (!access) return;
    try {
      final all = await Device.listApps(days: widget.days);
      if (!mounted) return;
      setState(() {
        _apps = filterUnused(all, widget.days);
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not read installed apps.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget body;
    if (_access == null) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_access == false) {
      body = MessageView(
        icon: Icons.lock_outline,
        title: 'Allow usage access',
        body:
            'To see when apps were last opened, turn on usage access for Tidy Phone. '
            'This stays on your device.',
        action: FilledButton(
          onPressed: Device.openUsageSettings,
          child: const Text('Open settings'),
        ),
      );
    } else if (_error != null) {
      body = MessageView(icon: Icons.error_outline, title: _error!);
    } else if (_apps == null) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_apps!.isEmpty) {
      body = MessageView(
        icon: Icons.check_circle_outline,
        title: 'No apps unused for ${widget.days}+ days',
      );
    } else {
      body = ListView.separated(
        itemCount: _apps!.length,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (context, i) {
          final a = _apps![i];
          return ListTile(
            leading: CircleAvatar(
              backgroundColor: theme.colorScheme.primaryContainer,
              child: Text(a.label.isEmpty ? '?' : a.label[0].toUpperCase()),
            ),
            title: Text(a.label),
            subtitle: Text(
              '${a.size > 0 ? '${formatBytes(a.size)} · ' : ''}'
              '${a.lastUsed == null ? 'No use recorded' : 'Last used ${formatAge(a.lastUsed)}'}',
            ),
            trailing: IconButton(
              tooltip: 'Uninstall',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => Device.uninstall(a.package),
            ),
          );
        },
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Unused apps')),
      body: body,
    );
  }
}
