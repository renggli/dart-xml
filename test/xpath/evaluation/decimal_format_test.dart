import 'package:checks/checks.dart';
import 'package:test/scaffolding.dart';
import 'package:xml/xpath.dart';

void main() {
  group('equality and hashCode', () {
    test('equal instances match', () {
      const first = XPathDecimalFormat(
        decimalSeparator: ',',
        groupingSeparator: '.',
        exponentSeparator: 'E',
        infinity: 'INF',
        minusSign: '_',
        nan: 'NAN',
        percent: 'p',
        perMille: 'm',
        zeroDigit: '\u{104A0}',
        digit: '!',
        patternSeparator: r'\',
      );
      const second = XPathDecimalFormat(
        decimalSeparator: ',',
        groupingSeparator: '.',
        exponentSeparator: 'E',
        infinity: 'INF',
        minusSign: '_',
        nan: 'NAN',
        percent: 'p',
        perMille: 'm',
        zeroDigit: '\u{104A0}',
        digit: '!',
        patternSeparator: r'\',
      );
      check(first).equals(second);
      check(first.hashCode).equals(second.hashCode);
      check(const XPathDecimalFormat()).equals(XPathDecimalFormat.standard);
    });

    test('different instances are not equal', () {
      check(const XPathDecimalFormat(decimalSeparator: ','))
          .not(Condition.it()..equals(XPathDecimalFormat.standard));
      check(const XPathDecimalFormat(groupingSeparator: ' '))
          .not(Condition.it()..equals(XPathDecimalFormat.standard));
      check(const XPathDecimalFormat(exponentSeparator: 'E'))
          .not(Condition.it()..equals(XPathDecimalFormat.standard));
      check(const XPathDecimalFormat(infinity: 'INF'))
          .not(Condition.it()..equals(XPathDecimalFormat.standard));
      check(const XPathDecimalFormat(minusSign: '_'))
          .not(Condition.it()..equals(XPathDecimalFormat.standard));
      check(const XPathDecimalFormat(nan: 'NAN'))
          .not(Condition.it()..equals(XPathDecimalFormat.standard));
      check(const XPathDecimalFormat(percent: 'p'))
          .not(Condition.it()..equals(XPathDecimalFormat.standard));
      check(const XPathDecimalFormat(perMille: 'm'))
          .not(Condition.it()..equals(XPathDecimalFormat.standard));
      check(const XPathDecimalFormat(zeroDigit: '\u0660'))
          .not(Condition.it()..equals(XPathDecimalFormat.standard));
      check(const XPathDecimalFormat(digit: '!'))
          .not(Condition.it()..equals(XPathDecimalFormat.standard));
      check(const XPathDecimalFormat(patternSeparator: '|'))
          .not(Condition.it()..equals(XPathDecimalFormat.standard));
    });
  });

  group('validate', () {
    test('accepts standard and astral single-character properties', () {
      XPathDecimalFormat.standard.validate();
      const XPathDecimalFormat(
        decimalSeparator: '\u{1ADB0}',
        groupingSeparator: '\u{1ADB1}',
        zeroDigit: '\u{104A0}',
        infinity: 'unbounded',
        nan: 'not-a-number',
      ).validate();
    });

    test('rejects empty or multi-character single-char properties', () {
      const invalid = [
        XPathDecimalFormat(decimalSeparator: ''),
        XPathDecimalFormat(decimalSeparator: '..'),
        XPathDecimalFormat(groupingSeparator: ''),
        XPathDecimalFormat(exponentSeparator: 'ee'),
        XPathDecimalFormat(minusSign: '--'),
        XPathDecimalFormat(percent: '%%'),
        XPathDecimalFormat(perMille: ''),
        XPathDecimalFormat(zeroDigit: '00'),
        XPathDecimalFormat(digit: '##'),
        XPathDecimalFormat(patternSeparator: ';;'),
      ];
      for (final format in invalid) {
        check(format.validate).throws<ArgumentError>();
      }
    });
  });
}
