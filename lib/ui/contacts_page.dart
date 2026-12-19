import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:material_ui/material_ui.dart';

import '../services/contact_dedupe.dart';
import 'widgets.dart';

class ContactsPage extends StatefulWidget {
  const ContactsPage({super.key});

  @override
  State<ContactsPage> createState() => _ContactsPageState();
}

class _ContactsPageState extends State<ContactsPage> {
  List<List<Contact>>? _groups;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _groups = null;
      _error = null;
    });
    try {
      if (!await ContactDedupe.ensurePermission()) {
        if (mounted) {
          setState(() => _error = 'Contacts access was not granted.');
        }
        return;
      }
      final g = await ContactDedupe.findGroups();
      if (mounted) setState(() => _groups = g);
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not read contacts.');
    }
  }

  Future<void> _merge(List<List<Contact>> groups) async {
    final removing = groups.fold<int>(0, (a, g) => a + g.length - 1);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Merge ${groups.length} ${groups.length == 1 ? 'group' : 'groups'}?',
        ),
        content: Text(
          'Phone numbers, emails and addresses from the extra copies are added to the kept contact. '
          '$removing extra ${removing == 1 ? 'contact is' : 'contacts are'} then deleted. '
          'Photos and other details on deleted copies are not kept. This cannot be undone here.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Merge'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    var removed = 0;
    var failed = 0;
    final done = <List<Contact>>[];
    for (final g in groups) {
      try {
        final r = await ContactDedupe.mergeGroup(g);
        removed += r.removed;
        done.add(g);
      } catch (_) {
        failed++;
      }
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _groups = _groups!.where((g) => !done.contains(g)).toList();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          failed == 0
              ? 'Removed $removed extra contacts'
              : 'Removed $removed. $failed groups failed.',
        ),
      ),
    );
  }

  String _line(Contact c) {
    final bits = [
      ...c.phones.map((p) => p.number),
      ...c.emails.map((e) => e.address),
    ];
    return bits.isEmpty ? 'No phone or email' : bits.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final groups = _groups;
    Widget body;
    if (_error != null) {
      body = MessageView(
        icon: Icons.contacts_outlined,
        title: _error!,
        action: FilledButton(onPressed: _load, child: const Text('Try again')),
      );
    } else if (groups == null) {
      body = const Center(child: CircularProgressIndicator());
    } else if (groups.isEmpty) {
      body = const MessageView(
        icon: Icons.check_circle_outline,
        title: 'No duplicate contacts found',
      );
    } else {
      body = ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: groups.length,
        itemBuilder: (context, gi) {
          final g = groups[gi];
          return Card(
            color: theme.colorScheme.surfaceContainerLow,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < g.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            i == 0 ? Icons.star : Icons.person_outline,
                            size: 20,
                            color: i == 0 ? theme.colorScheme.primary : null,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  g[i].displayName ?? '(no name)',
                                  style: theme.textTheme.titleSmall,
                                ),
                                Text(
                                  _line(g[i]),
                                  style: theme.textTheme.bodySmall,
                                ),
                                if (i == 0)
                                  Text(
                                    'Kept',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: theme.colorScheme.primary,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _busy ? null : () => _merge([g]),
                      child: const Text('Merge'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Duplicate contacts')),
      body: body,
      bottomNavigationBar: (groups == null || groups.isEmpty)
          ? null
          : SafeArea(
              minimum: const EdgeInsets.all(16),
              child: FilledButton.icon(
                onPressed: _busy ? null : () => _merge(List.of(groups)),
                icon: const Icon(Icons.merge_type),
                label: Text('Merge all ${groups.length}'),
              ),
            ),
    );
  }
}
