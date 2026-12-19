import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:tidy_phone/services/contact_dedupe.dart';
import 'package:tidy_phone/services/video_tools.dart';

ContactKey k(
  String id,
  String name, {
  Set<String> phones = const {},
  Set<String> emails = const {},
  int rich = 0,
}) => ContactKey(
  id: id,
  name: name,
  phones: phones,
  emails: emails,
  richness: rich,
);

void main() {
  test('normalizePhone matches formats and rejects short numbers', () {
    expect(normalizePhone('+1 (808) 555-0100'), normalizePhone('808-555-0100'));
    expect(normalizePhone('12345'), '');
    expect(normalizePhone(''), '');
  });

  test('groups by shared phone or email, richest contact first', () {
    final g = groupDuplicateContacts([
      k('a', 'mom', phones: {'8085550100'}, rich: 1),
      k('b', 'mother', phones: {'8085550100'}, emails: {'m@x.com'}, rich: 2),
      k('c', 'someone else', emails: {'m@x.com'}, rich: 1),
      k('d', 'dave', phones: {'9995550000'}),
    ]);
    expect(g.length, 1);
    expect(g.first, ['b', 'a', 'c']);
  });

  test('same name with different numbers is NOT grouped', () {
    final g = groupDuplicateContacts([
      k('a', 'john smith', phones: {'8085550100'}),
      k('b', 'john smith', phones: {'8085550199'}),
    ]);
    expect(g, isEmpty);
  });

  test('same name where one has no phone or email IS grouped', () {
    final g = groupDuplicateContacts([
      k('a', 'john smith', phones: {'8085550100'}, rich: 1),
      k('b', 'john smith'),
    ]);
    expect(g, [
      ['a', 'b'],
    ]);
  });

  test('mergeInto adds missing phone and email, skips repeats', () {
    final keeper = Contact(
      id: '1',
      displayName: 'Mom',
      phones: const [Phone(number: '808-555-0100')],
      emails: const [Email(address: 'm@x.com')],
    );
    final other = Contact(
      id: '2',
      displayName: 'Mother',
      phones: const [
        Phone(number: '+1 808 555 0100'),
        Phone(number: '808-555-0222'),
      ],
      emails: const [
        Email(address: 'M@X.com'),
        Email(address: 'mom@y.com'),
      ],
    );
    final m = mergeInto(keeper, [other]);
    expect(m.phones.map((p) => p.number), ['808-555-0100', '808-555-0222']);
    expect(m.emails.map((e) => e.address), ['m@x.com', 'mom@y.com']);
    expect(m.id, '1');
  });

  test('savedFraction never negative, zero-safe', () {
    expect(savedFraction(100, 40), closeTo(0.6, 1e-9));
    expect(savedFraction(100, 120), 0);
    expect(savedFraction(0, 0), 0);
  });

  test('video path check', () {
    expect(isCompressibleVideoPath('/a/b/clip.MP4'), isTrue);
    expect(isCompressibleVideoPath('/a/b/clip.mkv'), isFalse);
    expect(isCompressibleVideoPath('/a/b/noext'), isFalse);
  });
}
