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
      (1, '0e', '1e'),
      (1234, ',000', '1,234'),
    ]);
  });

  test('formats negative numbers', () {
    checkFormats([
      (-3.14159, '0.00', '-3.14'),
      (-3.14159, '0.00;(0.000)', '(3.142)'),
      (3.14159, '0.00;(0.000)', '3.14'),
      (const XPathDouble(-0.0), '0', '-0'),
      (-0.001, '0.0', '-0.0'),
    ]);
  });

  test('formats percent and per-mille', () {
    checkFormats([
      (0.125, '0.0%', '12.5%'),
      (0.125, '0\u2030', '125\u2030'),
      (0.07, '%0', '%7'),
      (const XPathDouble(-1e308), '0%', '-Infinity%'),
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
    check(fnFormatNumber(context, [seq(1.5), seq('0.00'), XPathSequence.empty]))
        .isXPathSequence(['1.50']);
  });

  test('throws FODF1280 on unknown decimal format names', () {
    for (final name in ['', '   ', 'df', 'unbound:df', 'Q{invalid']) {
      check(
        because: name,
        () => fnFormatNumber(context, [seq(1), seq('0'), seq(name)]),
      ).throws<XPathEvaluationException>().which(
        isXPathEvaluationException(errorCode: XPathErrorCode.FODF1280),
      );
    }
  });

  test('formats with custom default and named decimal formats', () {
    final customContext = XPathConfiguration.raw(
      namespaceUris: const {'a': 'http://a.ns/'},
      decimalFormat: const XPathDecimalFormat(
        decimalSeparator: ',',
        groupingSeparator: '.',
        exponentSeparator: 'E',
        infinity: 'INF',
        minusSign: '_',
        nan: 'not-a-number',
        percent: 'c',
        perMille: 'm',
        zeroDigit: '\u0660',
        digit: '!',
        patternSeparator: r'\',
      ),
      decimalFormats: {
        XmlName('euro'): const XPathDecimalFormat(
          decimalSeparator: ',',
          groupingSeparator: ' ',
        ),
        XmlName.parse(
          'a:test',
          namespaceUris: const {'a': 'http://a.ns/'},
        ): const XPathDecimalFormat(
          decimalSeparator: '\u{1ADB0}',
          groupingSeparator: '\u{1ADB1}',
          zeroDigit: '\u{104A0}',
        ),
      },
    ).context(document);

    check(
      fnFormatNumber(customContext, [
        seq(1234.5),
        seq('!.!!\u0660,\u0660\u0660'),
      ]),
    ).isXPathSequence(['\u0661.\u0662\u0663\u0664,\u0665\u0660']);
    check(fnFormatNumber(customContext, [seq(-5), seq('\u0660')]))
        .isXPathSequence(['_\u0665']);
    check(fnFormatNumber(customContext, [seq(double.nan), seq('\u0660')]))
        .isXPathSequence(['not-a-number']);
    check(fnFormatNumber(customContext, [seq(double.infinity), seq('\u0660')]))
        .isXPathSequence(['INF']);
    check(fnFormatNumber(customContext, [seq(0.4857), seq('!!!,!!!c')]))
        .isXPathSequence(['\u0664\u0668,\u0665\u0667c']);
    check(fnFormatNumber(customContext, [seq(0.4857), seq('!!!,!!!m')]))
        .isXPathSequence(['\u0664\u0668\u0665,\u0667m']);
    check(fnFormatNumber(customContext, [seq(12.34), seq('\u0660E\u0660')]))
        .isXPathSequence(['\u0661E\u0661']);
    check(fnFormatNumber(customContext, [seq(-12), seq('\u0660\\(\u0660)')]))
        .isXPathSequence(['(\u0661\u0662)']);
    check(
      fnFormatNumber(customContext, [
        seq(1234.5),
        seq('# ##0,00'),
        seq(' euro '),
      ]),
    ).isXPathSequence(['1 234,50']);
    check(
      fnFormatNumber(customContext, [
        seq(1234.5),
        seq('\u{104A0}\u{1ADB1}\u{104A0}\u{104A0}\u{104A0}\u{1ADB0}\u{104A0}'),
        seq('Q{http://a.ns/}test'),
      ]),
    ).isXPathSequence([
      '\u{104A1}\u{1ADB1}\u{104A2}\u{104A3}\u{104A4}\u{1ADB0}\u{104A5}',
    ]);
    check(
      fnFormatNumber(customContext, [
        seq(1234.5),
        seq('\u{104A0}\u{1ADB0}\u{104A0}'),
        seq('a:test'),
      ]),
    ).isXPathSequence([
      '\u{104A1}\u{104A2}\u{104A3}\u{104A4}\u{1ADB0}\u{104A5}',
    ]);
    check(
      fnFormatNumber(customContext, [
        seq(1234.5),
        seq(
          '\u{1F4B0}\u{104A0}\u{1ADB1}\u{104A0}\u{104A0}\u{104A0}'
          '\u{1ADB0}\u{104A0}\u{1F30D}',
        ),
        seq('a:test'),
      ]),
    ).isXPathSequence([
      '\u{1F4B0}\u{104A1}\u{1ADB1}\u{104A2}\u{104A3}\u{104A4}'
          '\u{1ADB0}\u{104A5}\u{1F30D}',
    ]);
    check(() => fnFormatNumber(customContext, [seq(1), seq('0.0')]))
        .throws<XPathEvaluationException>()
        .which(isXPathEvaluationException(errorCode: XPathErrorCode.FODF1310));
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
      '#,',
      '#,.0',
      ',.0',
      '0,.0',
      '0.,0',
      '0.0,,0',
      '0.00,,',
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
        )
        .throws<XPathEvaluationException>()
        .which(isXPathEvaluationException(errorCode: XPathErrorCode.FORG0001));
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
}
