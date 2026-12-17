/// Isolates a value so a bidirectional layout does not move its leading sign or
/// its trailing `#` to the other end of the string.
///
/// In an Arabic paragraph, "H4AQ40#" renders as "#H4AQ40" and "+20100000010"
/// renders as "20100000010+", because the neutral characters take the direction
/// of the surrounding text. Wrapping the value in a left-to-right isolate
/// (U+2066 LRI … U+2069 PDI) pins it: the characters stay in the order they were
/// written, and the surrounding sentence keeps its own direction.
String isolateLtr(String value) => '\u2066$value\u2069';

/// First-strong isolation keeps a leading street number with the street name.
String isolateValue(String value) => '\u2068$value\u2069';
