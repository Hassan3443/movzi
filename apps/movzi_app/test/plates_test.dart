import 'package:flutter_test/flutter_test.dart';
import 'package:movzi_app/core/plates.dart';

void main() {
  group('plate normalisation', () {
    test('Arabic-Indic digits become Latin', () {
      expect(normalisePlate('س ر ق ٤٨٢١'), 'س ر ق 4821');
      expect(normalisePlate('س ط ع ۱۲۳'), 'س ط ع 123');
    });

    test('Latin letters are upper-cased and joined to their digits', () {
      expect(normalisePlate('qrs 4821'), 'QRS 4821');
      expect(normalisePlate('abc1234'), 'ABC 1234');
    });

    test('the spacing the driver wrote is kept', () {
      expect(normalisePlate('  س   ر  ق   ٤٨٢١ '), 'س ر ق 4821');
    });
  });

  group('plate validation', () {
    test('accepts Arabic letters with Arabic-Indic digits', () {
      expect(isValidPlate('س ر ق ٤٨٢١'), isTrue);
      expect(isValidPlate('س ط ع ۱۲۳'), isTrue);
    });

    test('accepts Latin letters', () {
      expect(isValidPlate('QRS 4821'), isTrue);
      expect(isValidPlate('abc1234'), isTrue);
    });

    test('rejects a plate with no digits, or digits only', () {
      expect(isValidPlate('س ر ق'), isFalse);
      expect(isValidPlate('12345'), isFalse);
      expect(isValidPlate(''), isFalse);
    });
  });
}
