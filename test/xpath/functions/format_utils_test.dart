import 'package:checks/checks.dart';
import 'package:petitparser/petitparser.dart';
import 'package:test/scaffolding.dart';
import 'package:xml/src/xpath/functions/format_utils.dart';

void main() {
  group('digitFamilyZero', () {
    test('returns zero code point for ASCII and non-ASCII decimal digits', () {
      for (final (rune, expected) in const [
        (0x0030, 0x0030), // ASCII 0
        (0x0039, 0x0030), // ASCII 9
        (0x0660, 0x0660), // Arabic-Indic 0
        (0x0665, 0x0660), // Arabic-Indic 5
        (0x0E50, 0x0E50), // Thai 0
        (0x0E59, 0x0E50), // Thai 9
        (0x104A0, 0x104A0), // Osmanya 0 (astral)
        (0x104A9, 0x104A0), // Osmanya 9 (astral)
        (0x1FBF0, 0x1FBF0), // Segmented 0 (last family)
        (0x1FBF9, 0x1FBF0), // Segmented 9 (last family)
      ]) {
        check(
          because: 'U+${rune.toRadixString(16)}',
          digitFamilyZero(rune),
        ).equals(expected);
        check(
          because: 'U+${rune.toRadixString(16)}',
          isDecimalDigit(rune),
        ).isTrue;
      }
    });

    test('returns null at family boundaries and for non-digits', () {
      for (final rune in const [
        0x002F, // '/'
        0x003A, // ':'
        0x065F,
        0x066A,
        0x0E4F,
        0x0E5A,
        0x1049F,
        0x104AA,
        0x1FBEF,
        0x1FBFA,
        0x0041, // 'A'
        0x0023, // '#'
      ]) {
        check(
          because: 'U+${rune.toRadixString(16)}',
          digitFamilyZero(rune),
        ).isNull;
        check(
          because: 'U+${rune.toRadixString(16)}',
          isDecimalDigit(rune),
        ).isFalse;
      }
    });
  });

  group('localizeDigits', () {
    test('returns ASCII digits unchanged', () {
      check(localizeDigits('0123456789', 0x0030)).equals('0123456789');
      check(localizeDigits('05:30', 0x0030)).equals('05:30');
    });

    test('converts ASCII digits to target family and preserves separators', () {
      check(localizeDigits('05:30', 0x0E50)).equals('๐๕:๓๐');
      check(localizeDigits('12345', 0x104A0))
          .equals('\u{104A1}\u{104A2}\u{104A3}\u{104A4}\u{104A5}');
    });
  });

  group('groupingSeparatorAt', () {
    test('handles empty separator list', () {
      final at = groupingSeparatorAt(const [], 3);
      check(at(1)).isNull;
      check(at(3)).isNull;
    });

    test('extrapolates regular grouping separators', () {
      final at = groupingSeparatorAt(const [(3, ',')], 4);
      check(at(3)).equals(',');
      check(at(6)).equals(',');
      check(at(9)).equals(',');
      check(at(2)).isNull;
      check(at(4)).isNull;
    });

    test('handles irregular and multi-character grouping separators', () {
      final indian = groupingSeparatorAt(const [(5, ','), (3, ',')], 6);
      check(indian(3)).equals(',');
      check(indian(5)).equals(',');
      check(indian(7)).isNull;

      final mixed = groupingSeparatorAt(const [(6, ' '), (3, ',')], 7);
      check(mixed(3)).equals(',');
      check(mixed(6)).equals(' ');
      check(mixed(9)).isNull;
    });

    test(
      'does not extrapolate when leading group is wider than group size',
      () {
        final at = groupingSeparatorAt(const [(2, ',')], 6);
        check(at(2)).equals(',');
        check(at(4)).isNull;
      },
    );
  });

  group('character parsers', () {
    test('decimalDigitParser matches BMP and astral digits', () {
      final parser = decimalDigitParser.end();
      check(parser.parse('0'))
          .isA<Success<String>>()
          .has('value', (s) => s.value)
          .equals('0');
      check(parser.parse('๕'))
          .isA<Success<String>>()
          .has('value', (s) => s.value)
          .equals('๕');
      check(parser.parse('\u{104A5}'))
          .isA<Success<String>>()
          .has('value', (s) => s.value)
          .equals('\u{104A5}');
      check(parser.parse('a')).isA<Failure>();
      check(parser.parse('#')).isA<Failure>();
      check(parser.parse('\u{1ADB0}')).isA<Failure>();
    });

    test('nonAlphanumericParser excludes letters and numbers', () {
      final parser = nonAlphanumericParser.end();
      check(parser.parse(','))
          .isA<Success<String>>()
          .has('value', (s) => s.value)
          .equals(',');
      check(parser.parse('#'))
          .isA<Success<String>>()
          .has('value', (s) => s.value)
          .equals('#');
      check(parser.parse('\u00A0'))
          .isA<Success<String>>()
          .has('value', (s) => s.value)
          .equals('\u00A0');
      check(parser.parse('\u{1ADB1}'))
          .isA<Success<String>>()
          .has('value', (s) => s.value)
          .equals('\u{1ADB1}');
      check(parser.parse('a')).isA<Failure>();
      check(parser.parse('0')).isA<Failure>();
      check(parser.parse('\u{104A0}')).isA<Failure>();
    });

    test('groupingSeparatorCharParser excludes letters, numbers, and #', () {
      final parser = groupingSeparatorCharParser.end();
      check(parser.parse(','))
          .isA<Success<String>>()
          .has('value', (s) => s.value)
          .equals(',');
      check(parser.parse(';'))
          .isA<Success<String>>()
          .has('value', (s) => s.value)
          .equals(';');
      check(parser.parse('\u{1ADB1}'))
          .isA<Success<String>>()
          .has('value', (s) => s.value)
          .equals('\u{1ADB1}');
      check(parser.parse('#')).isA<Failure>();
      check(parser.parse('a')).isA<Failure>();
      check(parser.parse('5')).isA<Failure>();
      check(parser.parse('\u{104A0}')).isA<Failure>();
    });
  });
}
