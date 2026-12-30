import '../../xml/exceptions/parser_exception.dart';
import '../../xml/utils/name.dart';
import '../evaluation/context.dart';
import '../evaluation/decimal_format.dart';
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
      (context, value, picture) =>
          _evalFormatNumber(context, value, picture, null),
    ),
    3: XPathFunctionItem.fn3(XmlName('fn:format-number'), _evalFormatNumber),
  },
);

XPathSequence _evalFormatNumber(
  XPathContext context,
  XPathSequence value,
  XPathSequence picture,
  XPathSequence? decimalFormatName,
) {
  final number = _numericArgument(value);
  final pictureString = _stringArgument(picture, 'picture');
  final format = _resolveDecimalFormat(context, decimalFormatName);
  final pictures = pictureString.split(format.patternSeparator);
  if (pictures.length > 2) {
    throw _invalidPicture(pictureString, 'more than one pattern separator');
  }
  final subPictures = [
    for (final part in pictures) _SubPicture.parse(part, format),
  ];
  return XPathSequence.single(
    XPathString(_formatNumber(number, subPictures, format)),
  );
}

XPathDecimalFormat _resolveDecimalFormat(
  XPathContext context,
  XPathSequence? decimalFormatName,
) {
  if (decimalFormatName == null || decimalFormatName.atomize().isEmpty) {
    return context.configuration.decimalFormat;
  }
  final trimmed = _stringArgument(
    decimalFormatName,
    'decimal-format-name',
  ).trim();
  if (trimmed.isEmpty) {
    throw XPathEvaluationException(
      XPathErrorCode.FODF1280,
      'Unknown decimal format: ',
    );
  }
  final XmlName parsed;
  try {
    parsed = XmlName.parse(
      trimmed,
      namespaceUris: context.configuration.namespaceUris,
    );
  } on XmlParserException {
    throw XPathEvaluationException(
      XPathErrorCode.FODF1280,
      'Unknown decimal format: $trimmed',
    );
  }
  if (parsed.prefix != null && parsed.namespaceUri == null) {
    throw XPathEvaluationException(
      XPathErrorCode.FODF1280,
      'Unknown decimal format: $trimmed',
    );
  }
  final format = context.configuration.decimalFormats[parsed];
  if (format == null) {
    throw XPathEvaluationException(
      XPathErrorCode.FODF1280,
      'Unknown decimal format: $trimmed',
    );
  }
  return format;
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

String _stringArgument(XPathSequence arg, String name) {
  final items = arg.atomize().toList();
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

final _ten = BigInt.from(10);

int _countRune(List<int> runes, int target) {
  var count = 0;
  for (final rune in runes) {
    if (rune == target) count++;
  }
  return count;
}

List<int> _indicesOf(List<int> runes, int target) => [
  for (var i = 0; i < runes.length; i++)
    if (runes[i] == target) i,
];

List<List<int>> _splitRunes(List<int> runes, int separator) {
  final parts = <List<int>>[];
  var start = 0;
  for (var i = 0; i < runes.length; i++) {
    if (runes[i] == separator) {
      parts.add(runes.sublist(start, i));
      start = i + 1;
    }
  }
  parts.add(runes.sublist(start));
  return parts;
}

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

  factory parse(String picture, XPathDecimalFormat format) {
    Never fail(String reason) => throw _invalidPicture(picture, reason);

    final zero = format.zeroDigit.runes.single;
    final digit = format.digit.runes.single;
    final decimalSep = format.decimalSeparator.runes.single;
    final groupingSep = format.groupingSeparator.runes.single;
    final exponentSep = format.exponentSeparator.runes.single;
    final percent = format.percent.runes.single;
    final perMille = format.perMille.runes.single;

    bool isDigit(int cp) => cp >= zero && cp <= zero + 9;
    bool isDigitSign(int cp) => isDigit(cp) || cp == digit;
    bool isActive(int cp) =>
        isDigitSign(cp) || cp == decimalSep || cp == groupingSep;

    final runes = picture.runes.toList();
    final start = runes.indexWhere(isActive);
    if (start < 0) fail('No digit');
    final end = runes.lastIndexWhere(isActive) + 1;
    final active = runes.sublist(start, end);

    // Splits the part between the prefix and the suffix.
    final exponents = [
      for (var i = 1; i < active.length - 1; i++)
        if (active[i] == exponentSep) i,
    ];
    if (exponents.length > 1) fail('More than one exponent separator');
    final mantissa = exponents.isEmpty
        ? active
        : active.sublist(0, exponents.first);
    final exponent = exponents.isEmpty
        ? const <int>[]
        : active.sublist(exponents.first + 1);
    final decimalIndices = _indicesOf(mantissa, decimalSep);
    if (decimalIndices.length > 1) fail('More than one decimal separator');
    final integer = decimalIndices.isEmpty
        ? mantissa
        : mantissa.sublist(0, decimalIndices.first);
    final fraction = decimalIndices.isEmpty
        ? const <int>[]
        : mantissa.sublist(decimalIndices.first + 1);

    // Validates the picture.
    final percents = _countRune(runes, percent);
    final perMilles = _countRune(runes, perMille);
    if (percents + perMilles > 1) fail('More than one percent or per-mille');
    if (!mantissa.any(isDigitSign)) fail('No digit');
    if (exponents.isNotEmpty) {
      if (percents + perMilles > 0) fail('Exponent with percent or per-mille');
      if (!exponent.every(isDigit)) fail('Invalid exponent');
    }
    if (!integer.every(isActive) || !fraction.every(isActive)) {
      fail('Invalid character between digits');
    }
    if (_hasInvalidGrouping(integer, groupingSep, isInteger: true) ||
        _hasInvalidGrouping(fraction, groupingSep, isInteger: false)) {
      fail('Invalid grouping separator');
    }
    if (_hasInvalidOptionalDigit(integer, digit, isDigit, isInteger: true) ||
        _hasInvalidOptionalDigit(fraction, digit, isDigit, isInteger: false)) {
      fail('Invalid optional digit');
    }

    // Derives the sizes.
    final scalingFactor = integer.where(isDigit).length;
    var minIntegerSize = scalingFactor;
    var minFractionSize = fraction.where(isDigit).length;
    var maxFractionSize = fraction.where(isDigitSign).length;
    if (minIntegerSize == 0 && maxFractionSize == 0) {
      if (exponents.isNotEmpty) {
        minFractionSize = maxFractionSize = 1;
      } else {
        minIntegerSize = 1;
      }
    }
    if (exponents.isNotEmpty &&
        minIntegerSize == 0 &&
        integer.contains(digit)) {
      minIntegerSize = 1;
    }
    if (minIntegerSize == 0 && minFractionSize == 0) minFractionSize = 1;

    return _SubPicture(
      prefix: String.fromCharCodes(runes.sublist(0, start)),
      suffix: String.fromCharCodes(runes.sublist(end)),
      factor: percents > 0 ? 100 : (perMilles > 0 ? 1000 : 1),
      integerGrouping: _integerGrouping(integer, groupingSep),
      fractionGrouping: _fractionGrouping(fraction, groupingSep),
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

bool _hasInvalidGrouping(
  List<int> runes,
  int groupingSep, {
  required bool isInteger,
}) {
  if (runes.isEmpty) return false;
  if (isInteger ? runes.last == groupingSep : runes.first == groupingSep) {
    return true;
  }
  for (var i = 1; i < runes.length; i++) {
    if (runes[i] == groupingSep && runes[i - 1] == groupingSep) return true;
  }
  return false;
}

bool _hasInvalidOptionalDigit(
  List<int> runes,
  int optionalDigit,
  bool Function(int) isDigit, {
  required bool isInteger,
}) {
  var seen = false;
  for (final rune in runes) {
    if (isInteger ? isDigit(rune) : rune == optionalDigit) {
      seen = true;
    } else if (seen && (isInteger ? rune == optionalDigit : isDigit(rune))) {
      return true;
    }
  }
  return false;
}

bool Function(int) _integerGrouping(List<int> integer, int groupingSep) {
  final groups = _splitRunes(integer, groupingSep);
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

Set<int> _fractionGrouping(List<int> fraction, int groupingSep) {
  final positions = <int>{};
  var position = 0;
  for (final group in _splitRunes(fraction, groupingSep)) {
    position += group.length;
    positions.add(position);
  }
  return positions;
}

/// https://www.w3.org/TR/xpath-functions-31/#formatting-the-number
String _formatNumber(
  XPathNumeric number,
  List<_SubPicture> pictures,
  XPathDecimalFormat format,
) {
  if (number is XPathDouble && number.value.isNaN) return format.nan;
  final negative = switch (number) {
    XPathInteger(:final value) => value.isNegative,
    XPathDecimal(:final unscaledValue) => unscaledValue.isNegative,
    XPathDouble(:final value) => value.isNegative,
  };
  final picture = negative ? pictures.last : pictures.first;
  final prefix = negative && pictures.length == 1
      ? '${format.minusSign}${picture.prefix}'
      : picture.prefix;
  final adjusted = picture.factor == 1
      ? number
      : number * XPathInteger.fromInt(picture.factor);
  if (adjusted is XPathDouble && adjusted.value.isInfinite) {
    return '$prefix${format.infinity}${picture.suffix}';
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

  final zero = format.zeroDigit.runes.single;
  String localizeDigit(String ascii) => zero == 0x30
      ? ascii
      : String.fromCharCode(zero + (ascii.codeUnitAt(0) - 0x30));

  final buffer = StringBuffer(prefix);
  for (var i = 0; i < integer.length; i++) {
    if (i > 0 && picture.integerGrouping(integer.length - i)) {
      buffer.write(format.groupingSeparator);
    }
    buffer.write(localizeDigit(integer[i]));
  }
  if (fraction.isNotEmpty) buffer.write(format.decimalSeparator);
  for (var i = 0; i < fraction.length; i++) {
    if (picture.fractionGrouping.contains(i) && i > 0) {
      buffer.write(format.groupingSeparator);
    }
    buffer.write(localizeDigit(fraction[i]));
  }
  if (picture.minExponentSize > 0) {
    buffer.write(format.exponentSeparator);
    if (exponent < 0) buffer.write(format.minusSign);
    final expDigits = '${exponent.abs()}'.padLeft(picture.minExponentSize, '0');
    for (var i = 0; i < expDigits.length; i++) {
      buffer.write(localizeDigit(expDigits[i]));
    }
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
