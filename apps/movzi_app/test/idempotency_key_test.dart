import 'package:flutter_test/flutter_test.dart';
import 'package:movzi_app/data/api/idempotency_key.dart';

/// The key used to make every mutating request idempotent. `nextInt(1 << 32)`
/// throws on the web compiler, where `1 << 32` is 0, and that took every write
/// down on web - so these tests are as much about the shape as the call.
void main() {
  group('idempotency keys', () {
    test('are movzi-<micros>-<32 hex> and never throw', () {
      final RegExp shape = RegExp(r'^movzi-\d+-[0-9a-f]{32}$');
      for (int i = 0; i < 5000; i++) {
        final String key = IdempotencyKey.next();
        expect(shape.hasMatch(key), isTrue, reason: 'bad key: $key');
      }
    });

    test('differ between calls, even in the same microsecond', () {
      final Set<String> seen = <String>{};
      for (int i = 0; i < 1000; i++) {
        seen.add(IdempotencyKey.next());
      }
      expect(seen, hasLength(1000));

      final DateTime fixed = DateTime.utc(2026, 1, 1);
      final String a = IdempotencyKey.next(now: fixed);
      final String b = IdempotencyKey.next(now: fixed);
      expect(a == b, isFalse);
    });

    test('carry 128 bits of noise, from draws that are valid on the web compiler', () {
      final String key = IdempotencyKey.next(now: DateTime.utc(2026, 1, 1));
      final List<String> parts = key.split('-');
      expect(parts, hasLength(3));
      expect(parts[1], '1767225600000000');
      expect(parts[2].length, 32);
    });
  });
}
