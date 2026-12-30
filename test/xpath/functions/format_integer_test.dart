import 'package:checks/checks.dart';
import 'package:test/scaffolding.dart';
import 'package:xml/src/xpath/functions/format_integer.dart';
import 'package:xml/xml.dart';
import 'package:xml/xpath.dart';

import '../helpers.dart';

final document = XmlDocument.parse('<r><a>1</a><b>2</b></r>');
final context = const XPathConfiguration.raw().context(document);

void main() {
  group('fn:format-integer', () {
    test('formats integer', () {
      check(fnFormatInteger(context, [seq(123), seq('#')]))
          .isXPathSequence(['123']);
      check(fnFormatInteger(context, [seq(123), seq('#'), seq('en')]))
          .isXPathSequence(['123']);
    });

    test('returns zero-length string for empty sequence', () {
      check(fnFormatInteger(context, [XPathSequence.empty, seq('1')]))
          .isXPathSequence(['']);
      check(
        fnFormatInteger(context, [XPathSequence.empty, seq('1'), seq('en')]),
      ).isXPathSequence(['']);
    });

    test('formats decimal digit patterns', () {
      final cases = <(int, String, String)>[
        (123, '0000', '0123'),
        (123, '1', '123'),
        (-5, '001', '-005'),
        (0, '01', '00'),
        (1234567, '#,##0', '1,234,567'),
        (15, "0'000", "0'015"),
        (1000000, "0'000", "1'000'000"),
        (15, "#'##0", '15'),
        (1000000, "#'##0", "1'000'000"),
        (12345678, '#,##,##0', '123,45,678'),
        (1234, '#;##0;', '1;234'),
        (1234, '#;##0;o', '1;234th'),
        (1234, '1;0', '1;2;3;4'),
        (1234, '1;000', '1;234'),
        (1, '1;o(st)t', '1st'),
        (5, '1;o(st)t', '5th'),
        (5, '\u{661}', '\u{665}'),
        (123, '\u{660}\u{660}\u{660}', '\u{661}\u{662}\u{663}'),
        (5, '\u{104A0}\u{104A0}', '\u{104A0}\u{104A5}'),
      ];
      for (final (value, picture, expected) in cases) {
        check(
          because: 'format-integer($value, $picture)',
          fnFormatInteger(context, [seq(value), seq(picture)]),
        ).isXPathSequence([expected]);
      }
    });

    test('formats alphabetic and roman numerals', () {
      final cases = <(int, String, String)>[
        (7, 'a', 'g'),
        (26, 'a', 'z'),
        (27, 'a', 'aa'),
        (28, 'a', 'ab'),
        (52, 'A', 'AZ'),
        (53, 'a', 'ba'),
        (0, 'a', '0'),
        (4, 'i', 'iv'),
        (57, 'I', 'LVII'),
        (2024, 'I', 'MMXXIV'),
        (3999, 'I', 'MMMCMXCIX'),
        (4000, 'I', '4000'),
        (0, 'I', '0'),
        (-7, 'a', '-g'),
      ];
      for (final (value, picture, expected) in cases) {
        check(
          because: 'format-integer($value, $picture)',
          fnFormatInteger(context, [seq(value), seq(picture)]),
        ).isXPathSequence([expected]);
      }
    });

    test('formats numbers as words', () {
      final cases = <(int, String, String)>[
        (0, 'w', 'zero'),
        (14, 'w', 'fourteen'),
        (21, 'w', 'twenty-one'),
        (101, 'w', 'one hundred and one'),
        (123, 'w', 'one hundred and twenty-three'),
        (1001, 'w', 'one thousand and one'),
        (1234, 'W', 'ONE THOUSAND, TWO HUNDRED AND THIRTY-FOUR'),
        (14, 'Ww', 'Fourteen'),
        (1000001, 'w', 'one million and one'),
        (-5, 'w', '-five'),
      ];
      for (final (value, picture, expected) in cases) {
        check(
          because: 'format-integer($value, $picture)',
          fnFormatInteger(context, [seq(value), seq(picture)]),
        ).isXPathSequence([expected]);
      }
    });

    test('formats ordinal numbers', () {
      final cases = <(int, String, String)>[
        (1, '1;o', '1st'),
        (2, '1;o', '2nd'),
        (3, '1;o', '3rd'),
        (4, '1;o', '4th'),
        (11, '1;o', '11th'),
        (12, '1;o', '12th'),
        (13, '1;o', '13th'),
        (21, '1;o', '21st'),
        (111, '1;o', '111th'),
        (121, '1;o', '121st'),
        (0, 'w;o', 'zeroth'),
        (1, 'w;o', 'first'),
        (2, 'w;o', 'second'),
        (3, 'w;o', 'third'),
        (5, 'w;o', 'fifth'),
        (8, 'w;o', 'eighth'),
        (9, 'w;o', 'ninth'),
        (12, 'w;o', 'twelfth'),
        (20, 'w;o', 'twentieth'),
        (21, 'Ww;o', 'Twenty-First'),
        (100, 'w;o', 'one hundredth'),
        (101, 'w;o', 'one hundred and first'),
      ];
      for (final (value, picture, expected) in cases) {
        check(
          because: 'format-integer($value, $picture)',
          fnFormatInteger(context, [seq(value), seq(picture), seq('en')]),
        ).isXPathSequence([expected]);
      }
    });

    test('falls back to decimal digits for unsupported tokens', () {
      check(fnFormatInteger(context, [seq(123), seq('x')]))
          .isXPathSequence(['123']);
      check(fnFormatInteger(context, [seq(123), seq('aa')]))
          .isXPathSequence(['123']);
      check(fnFormatInteger(context, [seq(123), seq('x;o')]))
          .isXPathSequence(['123rd']);
      check(fnFormatInteger(context, [seq(123), seq('w'), seq('de')]))
          .isXPathSequence(['one hundred and twenty-three']);
    });

    test('coerces untypedAtomic to integer', () {
      check(
        fnFormatInteger(context, [
          const XPathSequence.single(XPathUntypedAtomic(' 42 ')),
          seq('000'),
        ]),
      ).isXPathSequence(['042']);
      check(
        () => fnFormatInteger(context, [
          const XPathSequence.single(XPathUntypedAtomic('abc')),
          seq('1'),
        ]),
      ).throws<XPathEvaluationException>().which(
        isXPathEvaluationException(errorCode: XPathErrorCode.FORG0001),
      );
    });

    test('falls back to decimal digits for values too large for words', () {
      final huge = XPathInteger(BigInt.from(10).pow(36));
      check(fnFormatInteger(context, [seq(huge), seq('w')]))
          .isXPathSequence(['1${'0' * 36}']);
    });

    test('throws XPTY0004 on non-integer values', () {
      check(() => fnFormatInteger(context, [seq('123'), seq('1')]))
          .throws<XPathEvaluationException>()
          .which(
            isXPathEvaluationException(errorCode: XPathErrorCode.XPTY0004),
          );
    });

    test('throws FODF1310 on invalid pictures', () {
      for (final picture in [
        '',
        ';',
        ';o',
        '1;x',
        'x;y',
        '0#',
        ',0',
        '0,',
        '0,,0',
        '#;#',
        '1a',
        'a1',
        '0\u{660}',
      ]) {
        check(
          because: 'format-integer(5, $picture)',
          () => fnFormatInteger(context, [seq(5), seq(picture)]),
        ).throws<XPathEvaluationException>().which(
          isXPathEvaluationException(errorCode: XPathErrorCode.FODF1310),
        );
      }
    });

    test('validates the picture even for an empty value', () {
      for (final args in [
        [XPathSequence.empty, seq('0#')],
        [XPathSequence.empty, seq('0#'), seq('en')],
        [XPathSequence.empty, seq('')],
      ]) {
        check(() => fnFormatInteger(context, args))
            .throws<XPathEvaluationException>()
            .which(
              isXPathEvaluationException(errorCode: XPathErrorCode.FODF1310),
            );
      }
    });

    test('throws XPTY0004 on invalid argument cardinality and types', () {
      final invalid = <List<XPathSequence>>[
        // Value with more than one item.
        [
          seq([1, 2]),
          seq('1'),
        ],
        // Picture missing, repeated, or not a string.
        [seq(5), XPathSequence.empty],
        [
          seq(5),
          seq(['1', 'a']),
        ],
        [seq(5), seq(1)],
        [seq(5), seq(true)],
        // Language repeated or not a string.
        [
          seq(5),
          seq('1'),
          seq(['en', 'de']),
        ],
        [seq(5), seq('1'), seq(1)],
        [seq(5), seq('1'), seq(true)],
        // Invalid arguments are rejected even for an empty value.
        [XPathSequence.empty, seq(1)],
        [XPathSequence.empty, seq('1'), seq(1)],
      ];
      for (final args in invalid) {
        check(() => fnFormatInteger(context, args))
            .throws<XPathEvaluationException>()
            .which(
              isXPathEvaluationException(errorCode: XPathErrorCode.XPTY0004),
            );
      }
    });

    test('accepts untypedAtomic picture and language', () {
      check(
        fnFormatInteger(context, [
          seq(42),
          const XPathSequence.single(XPathUntypedAtomic('000')),
          const XPathSequence.single(XPathUntypedAtomic('en')),
        ]),
      ).isXPathSequence(['042']);
    });

    test('accepts an empty language sequence', () {
      check(
        fnFormatInteger(context, [seq(42), seq('000'), XPathSequence.empty]),
      ).isXPathSequence(['042']);
      check(
        fnFormatInteger(context, [
          XPathSequence.empty,
          seq('1'),
          XPathSequence.empty,
        ]),
      ).isXPathSequence(['']);
    });

    test('tryFormatIntegerToken formats valid tokens and rejects invalid', () {
      check(tryFormatIntegerToken(BigInt.from(2002), '9;999')).equals('2;002');
      check(tryFormatIntegerToken(BigInt.from(31), '1', ordinal: true))
          .equals('31st');
      check(tryFormatIntegerToken(BigInt.from(-5), '00')).equals('-05');
      check(tryFormatIntegerToken(BigInt.from(5), '0#')).isNull;
      check(tryFormatIntegerToken(BigInt.from(5), '')).isNull;
    });
  });
}
