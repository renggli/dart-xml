import 'package:checks/checks.dart';
import 'package:test/scaffolding.dart';
import 'package:xml/src/xpath/functions/format_number.dart';
import 'package:xml/xml.dart';
import 'package:xml/xpath.dart';

import '../helpers.dart';

final document = XmlDocument.parse('<r><a>1</a><b>2</b></r>');
final context = const XPathConfiguration.raw().context(document);

void checkFormats(List<(Object, String, String)> cases) {
  for (final (value, picture, expected) in cases) {
    check(
      because: 'format-number($value, "$picture")',
      fnFormatNumber(context, [seq(value), seq(picture)]),
    ).isXPathSequence([expected]);
  }
}

void main() {
  group('fn:format-number', () {
    test('formats examples of the specification', () {
      checkFormats([
        (12345.6, '#,###.00', '12,345.60'),
        (12345678.9, '9,999.99', '12,345,678.90'),
        (123.9, '9999', '0124'),
        (0.14, '01%', '14%'),
        (-6, '000', '-006'),
        (1234.5678, '#,##0.00', '1,234.57'),
        (1234.5678, '00.000e0', '12.346e2'),
        (0.234, '0.0e0', '2.3e-1'),
        (0.234, '#.00e0', '0.23e0'),
        (0.234, '.00e0', '.23e0'),
      ]);
    });

    test('formats optional and mandatory digits', () {
      checkFormats([
        (0, '#', '0'),
        (0, '#.#', '.0'),
        (0, '.#', '.0'),
        (0.5, '#.##', '.5'),
        (0.5, '0.##', '0.5'),
        (5, '000.00', '005.00'),
        (5, '0.', '5'),
        (1000000, '#', '1000000'),
      ]);
    });

    test('rounds half to even', () {
      checkFormats([
        (0.5, '0', '0'),
        (1.5, '0', '2'),
        (2.5, '0', '2'),
        (1.005, '0.00', '1.00'),
        (9.99, '0.0', '10.0'),
        (9.99, '0.0e0', '10.0e0'),
      ]);
    });

    test('formats grouping separators', () {
      checkFormats([
        (12345678, '#,##,##0', '123,45,678'),
        (12345678, '#,##0', '12,345,678'),
        (12345678, '#,####,##0', '1,2345,678'),
        (12345678, '#0,00', '12,34,56,78'),
        (12345678, '#000,00', '123456,78'),
        (12, '#,##0', '12'),
        (12, '0,000', '0,012'),
        (0.123456, '0.00,00,00', '0.12,34,56'),
        (0.12, '0.0#,##', '0.12'),
      ]);
    });

    test('formats prefix and suffix', () {
      checkFormats([
        (1234.5, r'$#,##0.00 USD', r'$1,234.50 USD'),
        (-5, '(0)', '-(5)'),
        (1, 'a0b', 'a1b'),
        (1, 'e0e', 'e1e'),
      ]);
    });

    test('formats negative numbers', () {
      checkFormats([
        (-3.14159, '0.00', '-3.14'),
        (-3.14159, '0.00;(0.000)', '(3.142)'),
        (3.14159, '0.00;(0.000)', '3.14'),
        (-0.0, '0', '-0'),
        (-0.001, '0.0', '-0.0'),
      ]);
    });

    test('formats percent and per-mille', () {
      checkFormats([
        (0.125, '0.0%', '12.5%'),
        (0.125, '0\u2030', '125\u2030'),
        (0.07, '%0', '%7'),
        (-1e308, '0%', '-Infinity%'),
      ]);
    });

    test('formats exponents', () {
      checkFormats([
        (0, '0.0e0', '0.0e0'),
        (1234567, '0.00e00', '1.23e06'),
        (-0.00012, '000.0e0', '-120.0e-6'),
        (1234, '#e0', '0.1e4'),
        (1234, '#.#e0', '0.1e4'),
      ]);
    });

    test('formats special values', () {
      checkFormats([
        (double.nan, '(0)', 'NaN'),
        (double.infinity, '(0)', '(Infinity)'),
        (double.negativeInfinity, '0%', '-Infinity%'),
        (double.negativeInfinity, '0;(0)', '(Infinity)'),
      ]);
      check(fnFormatNumber(context, [XPathSequence.empty, seq('0')]))
          .isXPathSequence(['NaN']);
    });

    test('formats decimals without loss of precision', () {
      check(
        fnFormatNumber(context, [
          XPathSequence.single(XPathDecimal.parse('12345678901234567890.125')),
          seq('#,##0.00'),
        ]),
      ).isXPathSequence(['12,345,678,901,234,567,890.12']);
      check(
        fnFormatNumber(context, [
          XPathSequence.single(XPathInteger(-BigInt.from(10).pow(20))),
          seq('0.0e0'),
        ]),
      ).isXPathSequence(['-1.0e20']);
    });

    test('accepts an empty decimal format name', () {
      check(
        fnFormatNumber(context, [seq(1.5), seq('0.00'), XPathSequence.empty]),
      ).isXPathSequence(['1.50']);
    });

    test('throws FODF1280 on unknown decimal format names', () {
      check(() => fnFormatNumber(context, [seq(1), seq('0'), seq('df')]))
          .throws<XPathEvaluationException>()
          .which(
            isXPathEvaluationException(errorCode: XPathErrorCode.FODF1280),
          );
    });

    test('throws FODF1310 on invalid pictures', () {
      const pictures = [
        '',
        'x',
        '%',
        '0;0;0',
        '0;',
        '0.0.0',
        '%0%',
        '%0\u2030',
        '.',
        '0x0',
        '0,,0',
        '0,',
        '0,.0',
        '0.,0',
        '0.0,,0',
        '0#',
        '0.#0',
        '0e0%',
        '0e#',
        '0e0e0',
      ];
      for (final picture in pictures) {
        for (final value in [seq(1), XPathSequence.empty]) {
          check(
            because: picture,
            () => fnFormatNumber(context, [value, seq(picture)]),
          ).throws<XPathEvaluationException>().which(
            isXPathEvaluationException(errorCode: XPathErrorCode.FODF1310),
          );
        }
      }
    });

    test('coerces untypedAtomic arguments', () {
      check(
        fnFormatNumber(context, [
          const XPathSequence.single(XPathUntypedAtomic('456.78')),
          const XPathSequence.single(XPathUntypedAtomic('0.0')),
        ]),
      ).isXPathSequence(['456.8']);
    });

    test('throws FORG0001 on invalid untypedAtomic number', () {
      check(
        () => fnFormatNumber(context, [
          const XPathSequence.single(XPathUntypedAtomic('abc')),
          seq('#'),
        ]),
      ).throws<XPathEvaluationException>().which(
        isXPathEvaluationException(errorCode: XPathErrorCode.FORG0001),
      );
    });

    test('throws XPTY0004 on invalid arguments', () {
      final cases = [
        [seq('abc'), seq('0')],
        [
          seq([1, 2]),
          seq('0'),
        ],
        [seq(1), seq(0)],
        [seq(1), XPathSequence.empty],
        [
          seq(1),
          seq(['0', '1']),
        ],
        [seq(1), seq('0'), seq(1)],
      ];
      for (final arguments in cases) {
        check(
          because: '$arguments',
          () => fnFormatNumber(context, arguments),
        ).throws<XPathEvaluationException>().which(
          isXPathEvaluationException(errorCode: XPathErrorCode.XPTY0004),
        );
      }
    });
  });
}
