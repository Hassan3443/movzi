import 'package:flutter_test/flutter_test.dart';
import 'package:movzi_app/data/local/address_book.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Audit page 6: addresses may be offered as shortcuts, but nothing is kept
/// without the customer saying yes. These tests pin the storage half: an empty
/// book until a save is asked for, the most recent six, no duplicates, and a
/// forgotten address that stays forgotten.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  const SavedAddress home = SavedAddress(
      text: '21 Nasr City St.', zoneId: 'zone_nasr', zoneName: 'مدينة نصر');
  const SavedAddress office = SavedAddress(
      text: '5 Baghdad St.', zoneId: 'zone_heliopolis', zoneName: 'مصر الجديدة');

  test('a new customer has no saved addresses', () async {
    expect(await AddressBook().list(), isEmpty);
  });

  test('saving keeps the address and its zone', () async {
    final AddressBook book = AddressBook();
    await book.save(home);
    final List<SavedAddress> saved = await book.list();
    expect(saved, hasLength(1));
    expect(saved.single.text, home.text);
    expect(saved.single.zoneId, home.zoneId);
    expect(saved.single.zoneName, home.zoneName);
  });

  test('saving the same place twice keeps one chip, at the front', () async {
    final AddressBook book = AddressBook();
    await book.save(home);
    await book.save(office);
    await book.save(const SavedAddress(
        text: '21 Nasr City St. ', zoneId: 'zone_nasr', zoneName: 'مدينة نصر'));
    final List<SavedAddress> saved = await book.list();
    expect(saved, hasLength(2));
    expect(saved.first.zoneId, 'zone_nasr');
  });

  test('the list stops at six, newest first', () async {
    final AddressBook book = AddressBook();
    for (int i = 0; i < 8; i++) {
      await book.save(SavedAddress(
          text: 'Street $i', zoneId: 'zone_$i', zoneName: 'Zone $i'));
    }
    final List<SavedAddress> saved = await book.list();
    expect(saved, hasLength(AddressBook.limit));
    expect(saved.first.text, 'Street 7');
  });

  test('forgetting removes it and leaves the rest', () async {
    final AddressBook book = AddressBook();
    await book.save(home);
    await book.save(office);
    final List<SavedAddress> left = await book.forget(home);
    expect(left, hasLength(1));
    expect(left.single.text, office.text);
  });

  test('a half-written list does not break the booking flow', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'movzi.addresses.saved': '[{"text": "21 Nasr',
    });
    expect(await AddressBook().list(), isEmpty);
  });
}
