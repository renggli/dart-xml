import '../../xml/utils/name.dart';
import '../exceptions/error_code.dart';
import '../exceptions/evaluation_exception.dart';
import '../xdm/atomic/numeric.dart';
import '../xdm/atomic/string.dart';
import '../xdm/function_item.dart';
import '../xdm/sequence.dart';

/// https://www.w3.org/TR/xpath-functions-31/#func-format-number
final fnFormatNumber = XPathFunctionItem.overloaded(
  XmlName('fn:format-number'),
  {
    2: XPathFunctionItem.fn2(
      XmlName('fn:format-number'),
      (context, value, picture) => _evalFormatNumber(value, picture, null),
    ),
    3: XPathFunctionItem.fn3(
      XmlName('fn:format-number'),
      (context, value, picture, decimalFormatName) =>
          _evalFormatNumber(value, picture, decimalFormatName),
    ),
  },
);

XPathSequence _evalFormatNumber(
  XPathSequence value,
  XPathSequence picture,
  XPathSequence? decimalFormatName,
) {
  final number = _numericArgument(value);
  final pictureString = _stringArgument(picture, 'picture')!;
  final formatName = decimalFormatName == null
      ? null
      : _stringArgument(decimalFormatName, 'decimal-format-name', true);
  if (formatName != null) {
    // The static context has no named decimal formats, only the default one.
    throw XPathEvaluationException(
      XPathErrorCode.FODF1280,
      'Unknown decimal format: $formatName',
    );
  }
  final pictures = pictureString.split(_patternSeparator);
  if (pictures.length > 2) {
    throw _invalidPicture(pictureString, 'more than one pattern separator');
  }
  final subPictures = pictures.map(_SubPicture.parse).toList();
  return XPathSequence.single(XPathString(_formatNumber(number, subPictures)));
}

XPathNumeric _numericArgument(XPathSequence arg) {
  final items = arg.atomize().toList();
  if (items.isEmpty) return XPathDouble.nan;
  final item = items.first;
  if (items.length == 1) {
    if (item is XPathNumeric) return item;
    if (item is XPathUntypedAtomic) {
      final number = XPathDouble.tryParse(item.stringValue);
      if (number != null) return number;
      throw XPathEvaluationException(
        XPathErrorCode.FORG0001,
        'Cannot convert untypedAtomic "${item.stringValue}" to xs:double',
      );
    }
  }
  throw XPathEvaluationException(
    XPathErrorCode.XPTY0004,
    'Expected at most one numeric value argument for fn:format-number, '
    'got $arg',
  );
}

String? _stringArgument(
  XPathSequence arg,
  String name, [
  bool optional = false,
]) {
  final items = arg.atomize().toList();
  if (optional && items.isEmpty) return null;
  if (items.length == 1) {
    final item = items.first;
    if (item is XPathString || item is XPathUntypedAtomic) {
      return item.stringValue;
    }
  }
  throw XPathEvaluationException(
    XPathErrorCode.XPTY0004,
    'Expected a single xs:string $name argument for fn:format-number, '
    'got $arg',
  );
}

XPathEvaluationException _invalidPicture(String picture, String reason) =>
    XPathEvaluationException(XPathErrorCode.FODF1310, '$reason: $picture');

// The properties of the default decimal format.
const _decimalSeparator = '.';
const _groupingSeparator = ',';
const _exponentSeparator = 'e';
const _infinity = 'Infinity';
const _minusSign = '-';
const _notANumber = 'NaN';
const _percent = '%';
const _perMille = '\u2030';
const _optionalDigit = '#';
const _patternSeparator = ';';

final _activePattern = RegExp('[0-9#.,]');
final _digitSignPattern = RegExp('[0-9#]');
final _digitPattern = RegExp('[0-9]');
final _exponentPattern = RegExp(r'(?<=[0-9#.,][^0-9#.,]*)e(?=.*[0-9#.,])');
final _ten = BigInt.from(10);

int _count(Pattern pattern, String input) => pattern.allMatches(input).length;

/// The variables derived from the analysis of a sub-picture, see
/// https://www.w3.org/TR/xpath-functions-31/#analyzing-picture-string
final class _SubPicture {
  new({
    required this.prefix,
    required this.suffix,
    required this.factor,
    required this.integerGrouping,
    required this.fractionGrouping,
    required this.scalingFactor,
    required this.minIntegerSize,
    required this.minFractionSize,
    required this.maxFractionSize,
    required this.minExponentSize,
  });

  factory parse(String picture) {
    Never fail(String reason) => throw _invalidPicture(picture, reason);

    final start = picture.indexOf(_activePattern);
    if (start < 0) fail('No digit');
    final end = picture.lastIndexOf(_activePattern) + 1;
    final active = picture.substring(start, end);

    // Splits the part between the prefix and the suffix.
    final exponents = _exponentPattern.allMatches(active).toList();
    if (exponents.length > 1) fail('More than one exponent separator');
    final mantissa = exponents.isEmpty
        ? active
        : active.substring(0, exponents.first.start);
    final exponent = exponents.isEmpty
        ? ''
        : active.substring(exponents.first.end);
    final parts = mantissa.split(_decimalSeparator);
    if (parts.length > 2) fail('More than one decimal separator');
    final integer = parts.first;
    final fraction = parts.length > 1 ? parts.last : '';

    // Validates the picture.
    final percents = _count(_percent, picture);
    final perMilles = _count(_perMille, picture);
    if (percents + perMilles > 1) fail('More than one percent or per-mille');
    if (!mantissa.contains(_digitSignPattern)) fail('No digit');
    if (exponents.isNotEmpty) {
      if (percents + perMilles > 0) fail('Exponent with percent or per-mille');
      if (_count(_digitPattern, exponent) != exponent.length) {
        fail('Invalid exponent');
      }
    }
    if (_count(_activePattern, integer + fraction) !=
        integer.length + fraction.length) {
      fail('Invalid character between digits');
    }
    if (integer.contains(RegExp(',,|,\$')) ||
        fraction.contains(RegExp('^,|,,'))) {
      fail('Invalid grouping separator');
    }
    if (integer.contains(RegExp('[0-9].*#')) ||
        fraction.contains(RegExp('#.*[0-9]'))) {
      fail('Invalid optional digit');
    }

    // Derives the sizes.
    final scalingFactor = _count(_digitPattern, integer);
    var minIntegerSize = scalingFactor;
    var minFractionSize = _count(_digitPattern, fraction);
    var maxFractionSize = _count(_digitSignPattern, fraction);
    if (minIntegerSize == 0 && maxFractionSize == 0) {
      if (exponents.isNotEmpty) {
        minFractionSize = maxFractionSize = 1;
      } else {
        minIntegerSize = 1;
      }
    }
    if (exponents.isNotEmpty &&
        minIntegerSize == 0 &&
        integer.contains(_optionalDigit)) {
      minIntegerSize = 1;
    }
    if (minIntegerSize == 0 && minFractionSize == 0) minFractionSize = 1;

    return _SubPicture(
      prefix: picture.substring(0, start),
      suffix: picture.substring(end),
      factor: percents > 0 ? 100 : (perMilles > 0 ? 1000 : 1),
      integerGrouping: _integerGrouping(integer),
      fractionGrouping: _fractionGrouping(fraction),
      scalingFactor: scalingFactor,
      minIntegerSize: minIntegerSize,
      minFractionSize: minFractionSize,
      maxFractionSize: maxFractionSize,
      minExponentSize: exponent.length,
    );
  }

  /// The literal text before and after the number.
  final String prefix, suffix;

  /// The multiplier of a percent or per-mille sign, or 1 without one.
  final int factor;

  /// Whether a separator precedes the given number of integer digits.
  final bool Function(int) integerGrouping;

  /// The number of fraction digits before each separator.
  final Set<int> fractionGrouping;

  /// The number of integer digits of a mantissa.
  final int scalingFactor;

  final int minIntegerSize, minFractionSize, maxFractionSize;

  /// The minimal number of exponent digits, or 0 without an exponent.
  final int minExponentSize;
}

bool Function(int) _integerGrouping(String integer) {
  final groups = integer.split(_groupingSeparator);
  final positions = <int>{};
  var position = 0;
  for (final group in groups.skip(1).toList().reversed) {
    position += group.length;
    positions.add(position);
  }
  // Regular grouping separators repeat to the left of the picture.
  if (positions.isNotEmpty) {
    final size = positions.first;
    if (groups.first.length <= size &&
        positions.every((position) => position % size == 0) &&
        positions.length == positions.last ~/ size) {
      return (position) => position % size == 0;
    }
  }
  return positions.contains;
}

Set<int> _fractionGrouping(String fraction) {
  final positions = <int>{};
  var position = 0;
  for (final group in fraction.split(_groupingSeparator)) {
    position += group.length;
    positions.add(position);
  }
  return positions;
}

/// https://www.w3.org/TR/xpath-functions-31/#formatting-the-number
String _formatNumber(XPathNumeric number, List<_SubPicture> pictures) {
  if (number is XPathDouble && number.value.isNaN) return _notANumber;
  final negative = switch (number) {
    XPathInteger(:final value) => value.isNegative,
    XPathDecimal(:final unscaledValue) => unscaledValue.isNegative,
    XPathDouble(:final value) => value.isNegative,
  };
  final picture = negative ? pictures.last : pictures.first;
  final prefix = negative && pictures.length == 1
      ? '$_minusSign${picture.prefix}'
      : picture.prefix;
  final adjusted = picture.factor == 1
      ? number
      : number * XPathInteger.fromInt(picture.factor);
  if (adjusted is XPathDouble && adjusted.value.isInfinite) {
    return '$prefix$_infinity${picture.suffix}';
  }

  final decimal = XPathDecimal.parse(adjusted.stringValue);
  final digits = decimal.unscaledValue.abs();
  var scale = decimal.scale;
  var exponent = 0;
  if (picture.minExponentSize > 0 && digits > BigInt.zero) {
    final mantissaScale = digits.toString().length - picture.scalingFactor;
    exponent = mantissaScale - scale;
    scale = mantissaScale;
  }

  final rounded = _roundHalfToEven(
    digits,
    scale,
    picture.maxFractionSize,
  ).toString().padLeft(picture.maxFractionSize + 1, '0');
  final point = rounded.length - picture.maxFractionSize;
  final integer = rounded
      .substring(0, point)
      .replaceFirst(RegExp('^0+'), '')
      .padLeft(picture.minIntegerSize, '0');
  final fraction = rounded
      .substring(point)
      .replaceFirst(RegExp(r'0+$'), '')
      .padRight(picture.minFractionSize, '0');

  final buffer = StringBuffer(prefix);
  for (var i = 0; i < integer.length; i++) {
    if (i > 0 && picture.integerGrouping(integer.length - i)) {
      buffer.write(_groupingSeparator);
    }
    buffer.write(integer[i]);
  }
  if (fraction.isNotEmpty) buffer.write(_decimalSeparator);
  for (var i = 0; i < fraction.length; i++) {
    if (picture.fractionGrouping.contains(i) && i > 0) {
      buffer.write(_groupingSeparator);
    }
    buffer.write(fraction[i]);
  }
  if (picture.minExponentSize > 0) {
    buffer.write(_exponentSeparator);
    if (exponent < 0) buffer.write(_minusSign);
    buffer.write('${exponent.abs()}'.padLeft(picture.minExponentSize, '0'));
  }
  buffer.write(picture.suffix);
  return buffer.toString();
}

/// Rounds `digits * 10^-scale` to an integer multiple of `10^-precision`.
BigInt _roundHalfToEven(BigInt digits, int scale, int precision) {
  if (scale <= precision) return digits * _ten.pow(precision - scale);
  final divisor = _ten.pow(scale - precision);
  final quotient = digits ~/ divisor;
  final comparison = (digits.remainder(divisor) * BigInt.two).compareTo(
    divisor,
  );
  final roundUp = comparison > 0 || (comparison == 0 && quotient.isOdd);
  return roundUp ? quotient + BigInt.one : quotient;
}
