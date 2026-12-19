import 'package:flutter_contacts/flutter_contacts.dart';

/// Digits only, last 10 kept so "+1 (808) 555-0100" and "808-555-0100" match.
/// Returns '' for numbers too short to compare safely.
String normalizePhone(String raw) {
  final digits = raw.replaceAll(RegExp(r'\D'), '');
  if (digits.length < 7) return '';
  return digits.length > 10 ? digits.substring(digits.length - 10) : digits;
}

String normalizeName(String? raw) =>
    (raw ?? '').toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();

/// Plain data the matching works on (no plugin types, easy to test).
class ContactKey {
  ContactKey({
    required this.id,
    required this.name,
    required this.phones,
    required this.emails,
    this.richness = 0,
  });
  final String id;
  final String name;
  final Set<String> phones;
  final Set<String> emails;

  /// How much info the contact holds. The richest one is kept.
  final int richness;

  bool get hasNoReach => phones.isEmpty && emails.isEmpty;
}

ContactKey keyOf(Contact c) => ContactKey(
  id: c.id ?? '',
  name: normalizeName(c.displayName),
  phones: {for (final p in c.phones) normalizePhone(p.number)}..remove(''),
  emails: {for (final e in c.emails) e.address.toLowerCase().trim()}
    ..remove(''),
  richness:
      c.phones.length +
      c.emails.length +
      c.addresses.length +
      c.organizations.length +
      c.notes.length,
);

/// Groups likely duplicates. Rules (conservative on purpose):
///  - share a phone number or an email -> same person
///  - same exact name AND one of the two has no phone and no email -> same person
/// Two people who just share a name but have different numbers are NOT grouped.
/// Returns groups of ids, keeper (richest) first.
List<List<String>> groupDuplicateContacts(List<ContactKey> contacts) {
  final parent = List<int>.generate(contacts.length, (i) => i);
  int find(int i) {
    while (parent[i] != i) {
      parent[i] = parent[parent[i]];
      i = parent[i];
    }
    return i;
  }

  void union(int a, int b) => parent[find(a)] = find(b);

  final byPhone = <String, int>{};
  final byEmail = <String, int>{};
  final byName = <String, List<int>>{};
  for (var i = 0; i < contacts.length; i++) {
    final c = contacts[i];
    for (final p in c.phones) {
      final j = byPhone[p];
      j == null ? byPhone[p] = i : union(i, j);
    }
    for (final e in c.emails) {
      final j = byEmail[e];
      j == null ? byEmail[e] = i : union(i, j);
    }
    if (c.name.isNotEmpty) byName.putIfAbsent(c.name, () => []).add(i);
  }
  for (final same in byName.values) {
    if (same.length < 2) continue;
    for (var a = 0; a < same.length; a++) {
      for (var b = a + 1; b < same.length; b++) {
        if (contacts[same[a]].hasNoReach || contacts[same[b]].hasNoReach) {
          union(same[a], same[b]);
        }
      }
    }
  }

  final groups = <int, List<int>>{};
  for (var i = 0; i < contacts.length; i++) {
    groups.putIfAbsent(find(i), () => []).add(i);
  }
  final out = <List<String>>[];
  for (final g in groups.values) {
    if (g.length < 2) continue;
    g.sort((a, b) {
      final r = contacts[b].richness.compareTo(contacts[a].richness);
      return r != 0 ? r : a.compareTo(b);
    });
    out.add([for (final i in g) contacts[i].id]);
  }
  out.sort((a, b) => b.length.compareTo(a.length));
  return out;
}

/// Builds the merged keeper: keeper plus any phone/email/address the others had.
Contact mergeInto(Contact keeper, List<Contact> others) {
  final phones = [...keeper.phones];
  final seenPhones = {for (final p in phones) normalizePhone(p.number)};
  final emails = [...keeper.emails];
  final seenEmails = {for (final e in emails) e.address.toLowerCase().trim()};
  final addresses = [...keeper.addresses];
  final seenAddr = {for (final a in addresses) a.toJson().toString()};
  for (final o in others) {
    for (final p in o.phones) {
      final k = normalizePhone(p.number);
      if (k.isNotEmpty && seenPhones.add(k)) phones.add(p);
    }
    for (final e in o.emails) {
      if (seenEmails.add(e.address.toLowerCase().trim())) emails.add(e);
    }
    for (final a in o.addresses) {
      if (seenAddr.add(a.toJson().toString())) addresses.add(a);
    }
  }
  return keeper.copyWith(phones: phones, emails: emails, addresses: addresses);
}

class ContactMergeResult {
  const ContactMergeResult({required this.merged, required this.removed});
  final int merged;
  final int removed;
}

class ContactDedupe {
  static Future<bool> ensurePermission() async {
    final s = await FlutterContacts.permissions.request(
      PermissionType.readWrite,
    );
    return s == PermissionStatus.granted;
  }

  static const _props = {
    ContactProperty.name,
    ContactProperty.phone,
    ContactProperty.email,
    ContactProperty.address,
    ContactProperty.organization,
    ContactProperty.note,
  };

  /// Loads contacts and returns duplicate groups as full contacts, keeper first.
  static Future<List<List<Contact>>> findGroups() async {
    final all = await FlutterContacts.getAll(properties: _props);
    final byId = {for (final c in all) c.id ?? '': c};
    final ids = groupDuplicateContacts([for (final c in all) keyOf(c)]);
    return [
      for (final g in ids) [for (final id in g) byId[id]!],
    ];
  }

  /// Merges one group into its keeper (first), then deletes the others.
  /// The keeper is saved first, so a failure never loses the extra numbers.
  static Future<ContactMergeResult> mergeGroup(List<Contact> group) async {
    final keeper = group.first;
    final others = group.skip(1).toList();
    await FlutterContacts.update(mergeInto(keeper, others));
    await FlutterContacts.deleteAll([for (final o in others) o.id!]);
    return ContactMergeResult(merged: 1, removed: others.length);
  }
}
