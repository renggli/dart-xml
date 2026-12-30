import 'package:petitparser/petitparser.dart';

/// The sorted code point of the digit zero for every Unicode decimal digit
/// family (`\p{Nd}`).
const _digitFamilyZeroes = <int>[
  0x0030,
  0x0660,
  0x06F0,
  0x07C0,
  0x0966,
  0x09E6,
  0x0A66,
  0x0AE6,
  0x0B66,
  0x0BE6,
  0x0C66,
  0x0CE6,
  0x0D66,
  0x0DE6,
  0x0E50,
  0x0ED0,
  0x0F20,
  0x1040,
  0x1090,
  0x17E0,
  0x1810,
  0x1946,
  0x19D0,
  0x1A80,
  0x1A90,
  0x1B50,
  0x1BB0,
  0x1C40,
  0x1C50,
  0xA620,
  0xA8D0,
  0xA900,
  0xA9D0,
  0xA9F0,
  0xAA50,
  0xABF0,
  0xFF10,
  0x104A0,
  0x10D30,
  0x11066,
  0x110F0,
  0x11136,
  0x111D0,
  0x112F0,
  0x11450,
  0x114D0,
  0x11650,
  0x116C0,
  0x11730,
  0x118E0,
  0x11950,
  0x11C50,
  0x11D50,
  0x11DA0,
  0x11F50,
  0x16A60,
  0x16AC0,
  0x16B50,
  0x1D7CE,
  0x1D7D8,
  0x1D7E2,
  0x1D7EC,
  0x1D7F6,
  0x1E140,
  0x1E2F0,
  0x1E4F0,
  0x1E950,
  0x1FBF0,
];

/// Returns the code point of the zero digit for the Unicode decimal digit
/// family containing [rune], or `null` if [rune] is not a decimal digit.
int? digitFamilyZero(int rune) {
  var low = 0;
  var high = _digitFamilyZeroes.length - 1;
  while (low <= high) {
    final mid = (low + high) >>> 1;
    final zero = _digitFamilyZeroes[mid];
    if (rune < zero) {
      high = mid - 1;
    } else if (rune >= zero + 10) {
      low = mid + 1;
    } else {
      return zero;
    }
  }
  return null;
}

/// Returns whether [rune] is a Unicode decimal digit (`\p{Nd}`).
bool isDecimalDigit(int rune) => digitFamilyZero(rune) != null;

/// Replaces ASCII digits in [asciiDigits] with the corresponding digits from
/// the Unicode decimal digit family starting at [zeroCodePoint].
///
/// Non-digit characters are preserved as-is.
String localizeDigits(String asciiDigits, int zeroCodePoint) {
  if (zeroCodePoint == 0x30) return asciiDigits;
  final units = asciiDigits.codeUnits;
  return String.fromCharCodes([
    for (final unit in units)
      if (unit >= 0x30 && unit <= 0x39) zeroCodePoint + unit - 0x30 else unit,
  ]);
}

/// Returns a function yielding the grouping separator to insert at a position
/// counted from the right, extrapolating regular separators as defined by
/// XPath 3.1.
String? Function(int position) groupingSeparatorAt(
  List<(int, String)> separators,
  int digitSignCount,
) {
  if (separators.isEmpty) return (_) => null;
  final character = separators.first.$2;
  if (separators.every((separator) => separator.$2 == character)) {
    var groupSize = separators.first.$1;
    for (final separator in separators.skip(1)) {
      groupSize = groupSize.gcd(separator.$1);
    }
    final positions = separators.map((separator) => separator.$1).toSet();
    var regular = groupSize > 0;
    for (
      var position = groupSize;
      regular && position < digitSignCount;
      position += groupSize
    ) {
      regular = positions.contains(position);
    }
    if (regular) {
      return (position) => position % groupSize == 0 ? character : null;
    }
  }
  final template = {
    for (final separator in separators) separator.$1: separator.$2,
  };
  return (position) => template[position];
}

final class _DecimalDigitPredicate extends CharacterPredicate {
  const new();

  @override
  bool test(int charCode) => isDecimalDigit(charCode);

  @override
  bool isEqualTo(CharacterPredicate other) => other is _DecimalDigitPredicate;
}

/// Parser matching a single Unicode decimal digit (`\p{Nd}`), including astral
/// code points.
final Parser<String> decimalDigitParser = CharacterParser(
  const _DecimalDigitPredicate(),
  'decimal digit expected',
  unicode: true,
);

/// Parser matching a single Unicode character that is neither a letter
/// (`\p{L}`) nor a number (`\p{N}`).
final Parser<String> nonAlphanumericParser = PatternParser(
  RegExp(r'[^\p{L}\p{N}]', unicode: true),
  'non-alphanumeric character expected',
).flatten(message: 'non-alphanumeric character expected');

/// Parser matching a single Unicode grouping separator character (neither a
/// letter `\p{L}`, a number `\p{N}`, nor `#`).
final Parser<String> groupingSeparatorCharParser = PatternParser(
  RegExp(r'[^\p{L}\p{N}#]', unicode: true),
  'grouping separator expected',
).flatten(message: 'grouping separator expected');
