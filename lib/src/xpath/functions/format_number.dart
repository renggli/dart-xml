import 'package:petitparser/petitparser.dart';

import '../../xml/exceptions/parser_exception.dart';
import '../../xml/utils/cache.dart';
import '../../xml/utils/name.dart';
import '../evaluation/context.dart';
import '../evaluation/decimal_format.dart';
import '../exceptions/error_code.dart';
import '../exceptions/evaluation_exception.dart';
import '../xdm/atomic/numeric.dart';
import '../xdm/atomic/string.dart';
import '../xdm/function_item.dart';
import '../xdm/sequence.dart';
import 'arguments.dart';
import 'format_utils.dart';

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
  final pictureString = requireStringArg(
    picture,
    'fn:format-number',
    'picture',
  );
  final format = _resolveDecimalFormat(context, decimalFormatName)..validate();
  final subPictures =
      _parsedNumberPictureCache[(format: format, picture: pictureString)];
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
  final trimmed = requireStringArg(
    decimalFormatName,
    'fn:format-number',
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

XPathEvaluationException _invalidPicture(String picture, String reason) =>
    XPathEvaluationException(XPathErrorCode.FODF1310, '$reason: $picture');

final _ten = BigInt.from(10);
final _leadingZerosPattern = RegExp('^0+');
final _trailingZerosPattern = RegExp(r'0+$');

class _CodePointRangePredicate extends CharacterPredicate {
  const new(this.min, this.max);

  final int min;
  final int max;

  @override
  bool test(int value) => value >= min && value <= max;

  @override
  bool isEqualTo(CharacterPredicate other) =>
      other is _CodePointRangePredicate && min == other.min && max == other.max;

  @override
  int get equalHash => Object.hash(super.equalHash, min, max);
}

class _PassiveCharPredicate extends CharacterPredicate {
  const new(
    this.zero,
    this.digit,
    this.decimalSep,
    this.groupingSep,
    this.patternSep,
  );

  final int zero;
  final int digit;
  final int decimalSep;
  final int groupingSep;
  final int patternSep;

  @override
  bool test(int value) =>
      !(value >= zero && value <= zero + 9) &&
      value != digit &&
      value != decimalSep &&
      value != groupingSep &&
      value != patternSep;

  @override
  bool isEqualTo(CharacterPredicate other) =>
      other is _PassiveCharPredicate &&
      zero == other.zero &&
      digit == other.digit &&
      decimalSep == other.decimalSep &&
      groupingSep == other.groupingSep &&
      patternSep == other.patternSep;

  @override
  int get equalHash => Object.hash(
    super.equalHash,
    zero,
    digit,
    decimalSep,
    groupingSep,
    patternSep,
  );
}

int _countRune(String text, int target) {
  var count = 0;
  for (final rune in text.runes) {
    if (rune == target) count++;
  }
  return count;
}

typedef _DigitRun = SeparatedList<String, String?>;

final class _IntegerPattern {
  const new({
    required this.leadingSeparator,
    required this.optionalRun,
    required this.middleSeparator,
    required this.mandatoryRun,
  });

  final String? leadingSeparator;
  final _DigitRun? optionalRun;
  final String? middleSeparator;
  final _DigitRun? mandatoryRun;

  int get optionalCount => optionalRun?.elements.length ?? 0;
  int get mandatoryCount => mandatoryRun?.elements.length ?? 0;
  int get digitCount => optionalCount + mandatoryCount;

  String? Function(int) grouping(String groupingSeparator) {
    final mandCount = mandatoryCount;
    final optCount = optionalCount;
    final total = optCount + mandCount;
    final separators = <(int, String)>[
      if (leadingSeparator != null) (total, groupingSeparator),
      if (optionalRun case final opt?)
        for (var i = 0; i < opt.separators.length; i++)
          if (opt.separators[i] != null)
            ((optCount - 1 - i) + mandCount, groupingSeparator),
      if (middleSeparator != null) (mandCount, groupingSeparator),
      if (mandatoryRun case final mand?)
        for (var i = 0; i < mand.separators.length; i++)
          if (mand.separators[i] != null)
            (mandCount - 1 - i, groupingSeparator),
    ];
    return groupingSeparatorAt(separators, total);
  }
}

final class _FractionPattern {
  const new({
    required this.mandatoryRun,
    required this.middleSeparator,
    required this.optionalRun,
  });

  final _DigitRun? mandatoryRun;
  final String? middleSeparator;
  final _DigitRun? optionalRun;

  int get mandatoryCount => mandatoryRun?.elements.length ?? 0;
  int get optionalCount => optionalRun?.elements.length ?? 0;
  int get digitCount => mandatoryCount + optionalCount;

  Set<int> grouping() {
    final positions = <int>{};
    var position = 0;
    if (mandatoryRun case final mand?) {
      for (var i = 0; i < mand.elements.length; i++) {
        position++;
        if (i < mand.separators.length && mand.separators[i] != null) {
          positions.add(position);
        }
      }
    }
    if (middleSeparator != null) positions.add(position);
    if (optionalRun case final opt?) {
      for (var i = 0; i < opt.elements.length; i++) {
        position++;
        if (i < opt.separators.length && opt.separators[i] != null) {
          positions.add(position);
        }
      }
    }
    return positions;
  }
}

final _numberPictureParserCache =
    XmlCache<XPathDecimalFormat, Parser<List<_SubPicture>>>(
      _buildNumberPictureParser,
      16,
    );

final _parsedNumberPictureCache =
    XmlCache<({XPathDecimalFormat format, String picture}), List<_SubPicture>>(
      (key) => _parseNumberPicture(key.picture, key.format),
      64,
    );

Parser<List<_SubPicture>> _buildNumberPictureParser(XPathDecimalFormat format) {
  format.validate();
  final zero = format.zeroDigit.runes.single;
  final digit = format.digit.runes.single;
  final decimalSep = format.decimalSeparator.runes.single;
  final groupingSep = format.groupingSeparator.runes.single;
  final percent = format.percent.runes.single;
  final perMille = format.perMille.runes.single;
  final patternSep = format.patternSeparator.runes.single;

  final mandatoryDigit = CharacterParser(
    _CodePointRangePredicate(zero, zero + 9),
    'digit expected',
    unicode: true,
  );
  final optionalDigit = char(format.digit, unicode: true);
  final decimalSepParser = char(format.decimalSeparator, unicode: true);
  final groupingSepParser = char(format.groupingSeparator, unicode: true);
  final exponentSepParser = char(format.exponentSeparator, unicode: true);
  final patternSepParser = char(format.patternSeparator, unicode: true);
  final passiveChar = CharacterParser(
    _PassiveCharPredicate(zero, digit, decimalSep, groupingSep, patternSep),
    'passive character expected',
    unicode: true,
  );

  final optRun = optionalDigit.plusSeparated(groupingSepParser.optional());
  final mandRun = mandatoryDigit.plusSeparated(groupingSepParser.optional());

  final integerPart =
      seq2(
        groupingSepParser.optional(),
        [
          seq3(
            optRun,
            groupingSepParser.optional(),
            mandRun,
          ).map3((opt, sep, mand) => (opt: opt, sep: sep, mand: mand)),
          optRun.map((opt) => (opt: opt, sep: null, mand: null)),
          mandRun.map((mand) => (opt: null, sep: null, mand: mand)),
        ].toChoiceParser(),
      ).map2(
        (leading, body) => _IntegerPattern(
          leadingSeparator: leading,
          optionalRun: body.opt,
          middleSeparator: body.sep,
          mandatoryRun: body.mand,
        ),
      );

  final fractionPart =
      seq2(
        [
          seq3(
            mandRun,
            groupingSepParser.optional(),
            optRun,
          ).map3((mand, sep, opt) => (mand: mand, sep: sep, opt: opt)),
          mandRun.map((mand) => (mand: mand, sep: null, opt: null)),
          optRun.map((opt) => (mand: null, sep: null, opt: opt)),
        ].toChoiceParser(),
        groupingSepParser.optional(),
      ).map2(
        (body, _) => _FractionPattern(
          mandatoryRun: body.mand,
          middleSeparator: body.sep,
          optionalRun: body.opt,
        ),
      );

  final exponentPart = seq2(
    exponentSepParser,
    mandatoryDigit.plusString(),
  ).map2((_, digits) => digits.runes.length).optionalWith(0);

  final subPicture =
      seq5(
            passiveChar.starString(),
            integerPart.optional(),
            seq2(
              decimalSepParser,
              fractionPart.optional(),
            ).map2((_, fraction) => fraction).optional(),
            exponentPart,
            passiveChar.starString(),
          )
          .where((parts) {
            final (prefix, integer, fraction, minExponentSize, suffix) = parts;
            final hasDigitSign =
                (integer?.digitCount ?? 0) + (fraction?.digitCount ?? 0) > 0;
            if (!hasDigitSign) return false;
            final affixCount =
                _countRune(prefix, percent) +
                _countRune(suffix, percent) +
                _countRune(prefix, perMille) +
                _countRune(suffix, perMille);
            if (affixCount > 1) return false;
            if (minExponentSize > 0 && affixCount > 0) return false;
            return true;
          }, message: 'invalid sub-picture')
          .map5((prefix, integer, fraction, minExponentSize, suffix) {
            final percents =
                _countRune(prefix, percent) + _countRune(suffix, percent);
            final perMilles =
                _countRune(prefix, perMille) + _countRune(suffix, perMille);
            final scalingFactor = integer?.mandatoryCount ?? 0;
            var minIntegerSize = scalingFactor;
            var minFractionSize = fraction?.mandatoryCount ?? 0;
            var maxFractionSize = fraction?.digitCount ?? 0;
            if (minIntegerSize == 0 && maxFractionSize == 0) {
              if (minExponentSize > 0) {
                minFractionSize = maxFractionSize = 1;
              } else {
                minIntegerSize = 1;
              }
            }
            if (minExponentSize > 0 &&
                minIntegerSize == 0 &&
                (integer?.optionalCount ?? 0) > 0) {
              minIntegerSize = 1;
            }
            if (minIntegerSize == 0 && minFractionSize == 0) {
              minFractionSize = 1;
            }

            return _SubPicture(
              prefix: prefix,
              suffix: suffix,
              factor: percents > 0 ? 100 : (perMilles > 0 ? 1000 : 1),
              integerGrouping: integer != null
                  ? integer.grouping(format.groupingSeparator)
                  : (_) => null,
              fractionGrouping: fraction != null
                  ? fraction.grouping()
                  : const {},
              scalingFactor: scalingFactor,
              minIntegerSize: minIntegerSize,
              minFractionSize: minFractionSize,
              maxFractionSize: maxFractionSize,
              minExponentSize: minExponentSize,
            );
          });

  return subPicture
      .repeatSeparated(patternSepParser, 1, 2)
      .map((list) => list.elements)
      .end();
}

List<_SubPicture> _parseNumberPicture(
  String picture,
  XPathDecimalFormat format,
) {
  final result = _numberPictureParserCache[format].parse(picture);
  if (result is Failure) {
    throw _invalidPicture(picture, result.message);
  }
  return result.value;
}

/// The variables derived from the analysis of a sub-picture, see
/// https://www.w3.org/TR/xpath-functions-31/#analyzing-picture-string
final class _SubPicture {
  const new({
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

  /// The literal text before and after the number.
  final String prefix, suffix;

  /// The multiplier of a percent or per-mille sign, or 1 without one.
  final int factor;

  /// Returns the grouping separator preceding the given number of integer digits.
  final String? Function(int) integerGrouping;

  /// The number of fraction digits before each separator.
  final Set<int> fractionGrouping;

  /// The number of integer digits of a mantissa.
  final int scalingFactor;

  final int minIntegerSize, minFractionSize, maxFractionSize;

  /// The minimal number of exponent digits, or 0 without an exponent.
  final int minExponentSize;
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

  final decimal = switch (adjusted) {
    XPathInteger() || XPathDecimal() => adjusted.toDecimal(),
    XPathDouble() => XPathDecimal.parse(adjusted.stringValue),
  };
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
      .replaceFirst(_leadingZerosPattern, '')
      .padLeft(picture.minIntegerSize, '0');
  final fraction = rounded
      .substring(point)
      .replaceFirst(_trailingZerosPattern, '')
      .padRight(picture.minFractionSize, '0');

  final zero = format.zeroDigit.runes.single;
  final buffer = StringBuffer(prefix);
  void writeDigits(String ascii, String? Function(int index) separatorBefore) {
    final localized = localizeDigits(ascii, zero);
    var i = 0;
    for (final rune in localized.runes) {
      if (i > 0) {
        final separator = separatorBefore(i);
        if (separator != null) buffer.write(separator);
      }
      buffer.writeCharCode(rune);
      i++;
    }
  }

  writeDigits(
    integer,
    (index) => picture.integerGrouping(integer.length - index),
  );
  if (fraction.isNotEmpty) {
    buffer.write(format.decimalSeparator);
    writeDigits(
      fraction,
      (index) => picture.fractionGrouping.contains(index)
          ? format.groupingSeparator
          : null,
    );
  }
  if (picture.minExponentSize > 0) {
    buffer.write(format.exponentSeparator);
    if (exponent < 0) buffer.write(format.minusSign);
    final expDigits = '${exponent.abs()}'.padLeft(picture.minExponentSize, '0');
    buffer.write(localizeDigits(expDigits, zero));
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
