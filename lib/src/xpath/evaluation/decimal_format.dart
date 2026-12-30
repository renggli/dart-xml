import 'package:meta/meta.dart';

/// Decimal format properties used by `fn:format-number`.
///
/// See https://www.w3.org/TR/xpath-functions-31/#defining-decimal-format.
@immutable
final class XPathDecimalFormat {
  /// Creates a decimal format configuration with optional property overrides.
  const new({
    this.decimalSeparator = '.',
    this.groupingSeparator = ',',
    this.exponentSeparator = 'e',
    this.infinity = 'Infinity',
    this.minusSign = '-',
    this.nan = 'NaN',
    this.percent = '%',
    this.perMille = '\u2030',
    this.zeroDigit = '0',
    this.digit = '#',
    this.patternSeparator = ';',
  });

  /// The default XPath 3.1 decimal format.
  static const standard = XPathDecimalFormat();

  /// The decimal-separator sign (default `.`).
  final String decimalSeparator;

  /// The grouping-separator sign (default `,`).
  final String groupingSeparator;

  /// The exponent-separator sign (default `e`).
  final String exponentSeparator;

  /// The string representing positive or negative infinity (default `Infinity`).
  final String infinity;

  /// The minus sign (default `-`).
  final String minusSign;

  /// The string representing NaN (default `NaN`).
  final String nan;

  /// The percent sign (default `%`).
  final String percent;

  /// The per-mille sign (default `‰`).
  final String perMille;

  /// The digit character representing zero (default `0`).
  final String zeroDigit;

  /// The optional-digit sign (default `#`).
  final String digit;

  /// The pattern-separator sign separating positive and negative sub-pictures (default `;`).
  final String patternSeparator;
}
