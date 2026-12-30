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

  /// Validates that all single-character properties contain exactly one
  /// Unicode code point.
  void validate() {
    _requireSingleChar(decimalSeparator, 'decimalSeparator');
    _requireSingleChar(groupingSeparator, 'groupingSeparator');
    _requireSingleChar(exponentSeparator, 'exponentSeparator');
    _requireSingleChar(minusSign, 'minusSign');
    _requireSingleChar(percent, 'percent');
    _requireSingleChar(perMille, 'perMille');
    _requireSingleChar(zeroDigit, 'zeroDigit');
    _requireSingleChar(digit, 'digit');
    _requireSingleChar(patternSeparator, 'patternSeparator');
  }

  static void _requireSingleChar(String value, String name) {
    if (value.runes.length != 1) {
      throw ArgumentError.value(
        value,
        name,
        'Must be a single Unicode character',
      );
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is XPathDecimalFormat &&
          decimalSeparator == other.decimalSeparator &&
          groupingSeparator == other.groupingSeparator &&
          exponentSeparator == other.exponentSeparator &&
          infinity == other.infinity &&
          minusSign == other.minusSign &&
          nan == other.nan &&
          percent == other.percent &&
          perMille == other.perMille &&
          zeroDigit == other.zeroDigit &&
          digit == other.digit &&
          patternSeparator == other.patternSeparator;

  @override
  int get hashCode => Object.hash(
    decimalSeparator,
    groupingSeparator,
    exponentSeparator,
    infinity,
    minusSign,
    nan,
    percent,
    perMille,
    zeroDigit,
    digit,
    patternSeparator,
  );
}
