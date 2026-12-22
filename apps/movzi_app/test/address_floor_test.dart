import 'package:flutter_test/flutter_test.dart';
import 'package:movzi_app/core/formatting/address_floor.dart';

/// The addresses step states one floor per door. A floor written into the
/// address is read out of it and given to the selector, so the two can never
/// disagree (Hassan, section 12).
void main() {
  test('reads the floor a customer wrote and leaves the street behind', () {
    const String written = '٧ شارع ٢٧، المعادي، الدور الثالث';
    expect(AddressFloor.read(written), 3);
    expect(AddressFloor.strip(written), '٧ شارع ٢٧، المعادي');
  });

  test('understands the spellings that reach a field', () {
    expect(AddressFloor.read('١٢ ش ٧٧، الدور التالت'), 3);
    expect(AddressFloor.read('١٢ ش ٧٧، الطابق الرابع'), 4);
    expect(AddressFloor.read('فيلا ٢٤، الدور 2'), 2);
    expect(AddressFloor.read('فيلا ٢٤، الدور ٢'), 2);
    expect(AddressFloor.read('عمارة ٥، الحادي عشر'), isNull);
    expect(AddressFloor.read('عمارة ٥، الدور الحادي عشر'), 11);
  });

  test('ground floor is a floor, not an absence', () {
    expect(AddressFloor.read('٧ ش مصطفى النحاس، الدور الأرضي'), 0);
    expect(AddressFloor.strip('٧ ش مصطفى النحاس، الدور الأرضي'), '٧ ش مصطفى النحاس');
  });

  test('an address with no floor is returned untouched', () {
    const String plain = '١٢ شارع عباس العقاد، مدينة نصر، برج النور';
    expect(AddressFloor.read(plain), isNull);
    expect(AddressFloor.strip(plain), plain);
  });

  test('a building name that only looks like a floor is left alone', () {
    const String tower = 'برج النور، الدور الأرضي، مدخل تاني';
    expect(AddressFloor.read(tower), 0);
    expect(AddressFloor.strip(tower), 'برج النور، مدخل تاني');
  });

  test('a floor written in the middle keeps the rest of the address', () {
    expect(AddressFloor.strip('٧ شارع ٢٧، الدور الثالث، المعادي'), '٧ شارع ٢٧، المعادي');
  });
}
