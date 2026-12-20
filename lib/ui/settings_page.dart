import 'package:material_ui/material_ui.dart';

import '../services/reminder.dart';
import '../core/format.dart';
import '../services/settings.dart';
import '../services/skip_list.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.settings});
  final Settings settings;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: const Text('Settings')),
        body: ListView(
          children: [
            const _Header('Appearance'),
            for (final entry in const {
              ThemeMode.system: 'Follow system',
              ThemeMode.light: 'Light',
              ThemeMode.dark: 'Dark',
            }.entries)
              ListTile(
                title: Text(entry.value),
                leading: Icon(
                  settings.themeMode == entry.key
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                ),
                onTap: () => settings.setThemeMode(entry.key),
              ),
            const _Header('Scanning'),
            ListTile(
              title: const Text('Large file size'),
              subtitle: Text(
                'Files over ${settings.largeFileMb} MB. Scan again after changing this.',
              ),
            ),
            Slider(
              min: 20,
              max: 500,
              divisions: 24,
              value: settings.largeFileMb.toDouble().clamp(20, 500),
              label: '${settings.largeFileMb} MB',
              onChanged: (v) => settings.setLargeFileMb((v / 20).round() * 20),
            ),
            ListTile(
              title: const Text('Unused app after'),
              subtitle: Text('${settings.unusedDays} days without opening'),
            ),
            Slider(
              min: 30,
              max: 365,
              divisions: 11,
              value: settings.unusedDays.toDouble().clamp(30, 365),
              label: '${settings.unusedDays} days',
              onChanged: (v) => settings.setUnusedDays(
                ((v / 30).round() * 30).clamp(30, 360),
              ),
            ),
            const _Header('Your decisions'),
            ListenableBuilder(
              listenable: SkipList.instance,
              builder: (context, _) => Column(
                children: [
                  _MarkTile(
                    icon: Icons.shield_outlined,
                    title: 'Essential',
                    subtitle: 'Never touched by any scan.',
                    mark: Mark.essential,
                  ),
                  _MarkTile(
                    icon: Icons.check_circle_outline,
                    title: 'Safe',
                    subtitle: 'Looked at, fine as it is. Hidden from lists.',
                    mark: Mark.safe,
                  ),
                  _MarkTile(
                    icon: Icons.check_box_outlined,
                    title: 'Selected for deletion',
                    subtitle:
                        'Picked but not deleted. Carried over to next time.',
                    mark: Mark.selected,
                  ),
                ],
              ),
            ),
            const _Header('Reminders'),
            SwitchListTile(
              title: const Text('Weekly scan reminder'),
              subtitle: const Text(
                'A notification once a week. Nothing is deleted without you.',
              ),
              value: settings.weeklyReminder,
              onChanged: (on) async {
                if (on) {
                  final ok = await Reminder.enable();
                  if (!context.mounted) return;
                  if (!ok) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Notifications are blocked. Allow them in system settings.',
                        ),
                      ),
                    );
                    return;
                  }
                } else {
                  await Reminder.disable();
                }
                await settings.setWeeklyReminder(on);
              },
            ),
            const _Header('About'),
            const ListTile(
              leading: Icon(Icons.lock_outline),
              title: Text('Privacy'),
              subtitle: Text(
                'Everything runs on your device. No ads, no tracking, no accounts.',
              ),
            ),
            const ListTile(
              leading: Icon(Icons.info_outline),
              title: Text('Version'),
              trailing: Text('0.1.0'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
    child: Text(
      text,
      style: Theme.of(context).textTheme.labelLarge
          ?.copyWith(color: Theme.of(context).colorScheme.primary),
    ),
  );
}

class _MarkTile extends StatelessWidget {
  const _MarkTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.mark,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final Mark mark;

  @override
  Widget build(BuildContext context) {
    final list = SkipList.instance;
    final n = list.countOf(mark);
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: Text('$n items · ${formatBytes(list.bytesOf(mark))}'),
      onTap: n == 0
          ? null
          : () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: Text('Clear $title?'),
                  content: const Text(
                    'Those items can show up in scans again. Nothing is deleted.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Clear'),
                    ),
                  ],
                ),
              );
              if (ok == true) await list.clearMark(mark);
            },
    );
  }
}
