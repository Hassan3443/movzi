import 'dart:math';

/// Idempotency keys for mutating requests.
///
/// The key is a timestamp plus 64 bits of noise, and the noise comes from eight
/// 16-bit draws on purpose. `Random.nextInt(1 << 32)` throws a RangeError on the
/// web compiler, where integers are doubles and `1 << 32` evaluates to 0, which
/// made every mutating request fail on web - quoting, booking, every write.
/// `1 << 16` is 65536 on both compilers, and eight of those are the same 64 bits.
abstract final class IdempotencyKey {
  static final Random _random = Random.secure();

  /// How many 16-bit draws make one key. Eight is 64 bits of noise.
  static const int _draws = 8;

  /// The largest bound that is a valid `nextInt` argument on every compiler.
  static const int _drawBound = 1 << 16;

  /// A fresh key: `movzi-<microseconds>-<16 hex characters>`.
  static String next({DateTime? now}) {
    final int stamp = (now ?? DateTime.now()).microsecondsSinceEpoch;
    final StringBuffer noise = StringBuffer();
    for (int i = 0; i < _draws; i++) {
      noise.write(_random.nextInt(_drawBound).toRadixString(16).padLeft(4, '0'));
    }
    return 'movzi-$stamp-$noise';
  }
}
