import '../../xml/utils/name.dart';
import '../exceptions/error_code.dart';
import '../exceptions/evaluation_exception.dart';
import '../xdm/atomic/numeric.dart';
import '../xdm/atomic/string.dart';
import '../xdm/function_item.dart';
import '../xdm/sequence.dart';
import 'arguments.dart';
import 'format_utils.dart';

/// https://www.w3.org/TR/xpath-functions-31/#func-format-integer
final fnFormatInteger = XPathFunctionItem.overloaded(
  XmlName('fn:format-integer'),
  {
    2: XPathFunctionItem.fn2(
      XmlName('fn:format-integer'),
      (context, value, picture) => _evalFormatInteger(value, picture, null),
    ),
    // Only English numbering is supported, which is also the fallback for
    // unsupported languages, so the language argument is validated, but
    // does not change the result.
    3: XPathFunctionItem.fn3(
      XmlName('fn:format-integer'),
      (context, value, picture, language) =>
          _evalFormatInteger(value, picture, language),
    ),
  },
);

XPathSequence _evalFormatInteger(
  XPathSequence value,
  XPathSequence picture,
  XPathSequence? language,
) {
  final pictureString = requireStringArg(
    picture,
    'fn:format-integer',
    'picture',
  );
  optionalStringArg(language, 'fn:format-integer', 'language');
  final items = value.atomize().toList();
  if (items.length > 1) {
    throw XPathEvaluationException(
      XPathErrorCode.XPTY0004,
      'Expected at most one item for the value argument of '
      'fn:format-integer, got ${items.length}',
    );
  }
  final item = items.firstOrNull;
  if (item == null) {
    // The picture is validated even for an empty value, so an invalid
    // picture raises FODF1310 instead of returning a zero-length string.
    formatIntegerPicture(BigInt.zero, pictureString);
    // An empty value formats as a zero-length string, not an empty sequence.
    return const XPathSequence.single(XPathString(''));
  }
  final BigInt integer;
  if (item is XPathInteger) {
    integer = item.value;
  } else if (item is XPathUntypedAtomic) {
    final parsed = BigInt.tryParse(item.stringValue.trim());
    if (parsed == null) {
      throw XPathEvaluationException(
        XPathErrorCode.FORG0001,
        'Cannot convert untypedAtomic "${item.stringValue}" to xs:integer',
      );
    }
    integer = parsed;
  } else {
    throw XPathEvaluationException(
      XPathErrorCode.XPTY0004,
      'Expected xs:integer value, got ${item.type}',
    );
  }
  return XPathSequence.single(
    XPathString(formatIntegerPicture(integer, pictureString)),
  );
}

final _formatModifierPattern = RegExp(r'^([co](\([\s\S]+\))?)?[at]?$');
final _letterOrNumberPattern = RegExp(r'^[\p{L}\p{N}]$', unicode: true);

/// Formats [value] as described by an `fn:format-integer` [picture].
String formatIntegerPicture(BigInt value, String picture) {
  final separatorIndex = picture.lastIndexOf(';');
  final token = separatorIndex < 0
      ? picture
      : picture.substring(0, separatorIndex);
  final modifier = separatorIndex < 0
      ? ''
      : picture.substring(separatorIndex + 1);
  if (token.isEmpty || !_formatModifierPattern.hasMatch(modifier)) {
    throw XPathEvaluationException(
      XPathErrorCode.FODF1310,
      'Invalid format picture: $picture',
    );
  }
  final ordinal = modifier.startsWith('o');
  final negative = value < BigInt.zero;
  final absolute = negative ? -value : value;
  final String result;
  switch (token) {
    case 'a':
      result =
          _formatAlphabetic(absolute, upperCase: false) ??
          _formatDecimalPattern(absolute, '1', ordinal: ordinal);
    case 'A':
      result =
          _formatAlphabetic(absolute, upperCase: true) ??
          _formatDecimalPattern(absolute, '1', ordinal: ordinal);
    case 'i':
      result =
          _formatRoman(absolute, upperCase: false) ??
          _formatDecimalPattern(absolute, '1', ordinal: ordinal);
    case 'I':
      result =
          _formatRoman(absolute, upperCase: true) ??
          _formatDecimalPattern(absolute, '1', ordinal: ordinal);
    case 'w':
    case 'W':
    case 'Ww':
      final words = _formatWords(absolute, ordinal: ordinal);
      if (words == null) {
        result = _formatDecimalPattern(absolute, '1', ordinal: ordinal);
      } else if (token == 'W') {
        result = words.toUpperCase();
      } else if (token == 'Ww') {
        result = words.replaceAllMapped(
          RegExp(r'[a-z]+'),
          (match) => '${match[0]![0].toUpperCase()}${match[0]!.substring(1)}',
        );
      } else {
        result = words;
      }
    default:
      // A token containing a decimal digit is a decimal-digit-pattern;
      // any other unsupported numbering sequence falls back to `1`.
      result = _formatDecimalPattern(
        absolute,
        token.runes.any(isDecimalDigit) ? token : '1',
        ordinal: ordinal,
      );
  }
  return negative ? '-$result' : result;
}

String _formatDecimalPattern(
  BigInt value,
  String token, {
  required bool ordinal,
}) {
  final runes = token.runes.toList();
  var mandatoryCount = 0;
  var digitSignCount = 0;
  int? familyZero;
  final separators = <(int, String)>[];
  for (var i = 0; i < runes.length; i++) {
    final rune = runes[i];
    final character = String.fromCharCode(rune);
    if (character == '#') {
      if (mandatoryCount > 0) {
        throw XPathEvaluationException(
          XPathErrorCode.FODF1310,
          'Optional digit sign must precede mandatory digit signs: $token',
        );
      }
      digitSignCount++;
    } else if (isDecimalDigit(rune)) {
      final zero = digitFamilyZero(rune);
      if (zero == null || (familyZero != null && familyZero != zero)) {
        throw XPathEvaluationException(
          XPathErrorCode.FODF1310,
          'Mandatory digit signs must share a digit family: $token',
        );
      }
      familyZero = zero;
      mandatoryCount++;
      digitSignCount++;
    } else if (_letterOrNumberPattern.hasMatch(character)) {
      throw XPathEvaluationException(
        XPathErrorCode.FODF1310,
        'Invalid character in decimal digit pattern: $token',
      );
    } else {
      if (i == 0 || i == runes.length - 1) {
        throw XPathEvaluationException(
          XPathErrorCode.FODF1310,
          'Grouping separator at the start or end of the picture: $token',
        );
      }
      // The position counts the digit signs to the right of the separator.
      final position = runes
          .skip(i + 1)
          .where((rune) => rune == 0x23 || isDecimalDigit(rune))
          .length;
      if (separators.isNotEmpty && separators.last.$1 == position) {
        throw XPathEvaluationException(
          XPathErrorCode.FODF1310,
          'Adjacent grouping separators in the picture: $token',
        );
      }
      separators.add((position, character));
    }
  }
  // The token always contains a mandatory digit sign: callers pass either
  // a token with a decimal digit or the fallback token `1`.
  final zero = familyZero!;
  final digits = localizeDigits(
    value.toString().padLeft(mandatoryCount, '0'),
    zero,
  ).runes.map(String.fromCharCode).toList();
  final separatorAt = groupingSeparatorAt(separators, digitSignCount);
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    final separator = separatorAt(digits.length - i);
    if (separator != null && i > 0) buffer.write(separator);
    buffer.write(digits[i]);
  }
  if (ordinal) buffer.write(_ordinalSuffix(value));
  return buffer.toString();
}

String _ordinalSuffix(BigInt value) {
  final lastTwo = (value % BigInt.from(100)).toInt();
  if (lastTwo >= 11 && lastTwo <= 13) return 'th';
  return switch ((value % BigInt.from(10)).toInt()) {
    1 => 'st',
    2 => 'nd',
    3 => 'rd',
    _ => 'th',
  };
}

String? _formatAlphabetic(BigInt value, {required bool upperCase}) {
  if (value == BigInt.zero) return null;
  final letters = <String>[];
  var remaining = value;
  final alphabetSize = BigInt.from(26);
  while (remaining > BigInt.zero) {
    remaining -= BigInt.one;
    final letter = (remaining % alphabetSize).toInt();
    letters.add(String.fromCharCode((upperCase ? 0x41 : 0x61) + letter));
    remaining ~/= alphabetSize;
  }
  return letters.reversed.join();
}

String? _formatRoman(BigInt value, {required bool upperCase}) {
  if (value == BigInt.zero || value > BigInt.from(3999)) return null;
  var remaining = value.toInt();
  final buffer = StringBuffer();
  const numerals = <(int, String)>[
    (1000, 'M'),
    (900, 'CM'),
    (500, 'D'),
    (400, 'CD'),
    (100, 'C'),
    (90, 'XC'),
    (50, 'L'),
    (40, 'XL'),
    (10, 'X'),
    (9, 'IX'),
    (5, 'V'),
    (4, 'IV'),
    (1, 'I'),
  ];
  for (final (amount, numeral) in numerals) {
    while (remaining >= amount) {
      buffer.write(numeral);
      remaining -= amount;
    }
  }
  final result = buffer.toString();
  return upperCase ? result : result.toLowerCase();
}

const _ones = <String>[
  'zero',
  'one',
  'two',
  'three',
  'four',
  'five',
  'six',
  'seven',
  'eight',
  'nine',
  'ten',
  'eleven',
  'twelve',
  'thirteen',
  'fourteen',
  'fifteen',
  'sixteen',
  'seventeen',
  'eighteen',
  'nineteen',
];

const _tens = <String>[
  '',
  '',
  'twenty',
  'thirty',
  'forty',
  'fifty',
  'sixty',
  'seventy',
  'eighty',
  'ninety',
];

const _scales = <String>[
  '',
  'thousand',
  'million',
  'billion',
  'trillion',
  'quadrillion',
  'quintillion',
  'sextillion',
  'septillion',
  'octillion',
  'nonillion',
  'decillion',
];

String _wordsBelowHundred(int value) {
  if (value < 20) return _ones[value];
  final unit = value % 10;
  return unit == 0
      ? _tens[value ~/ 10]
      : '${_tens[value ~/ 10]}-${_ones[unit]}';
}

String _wordsBelowThousand(int value) {
  final hundred = value ~/ 100;
  final remainder = value % 100;
  if (hundred == 0) return _wordsBelowHundred(remainder);
  final hundreds = '${_ones[hundred]} hundred';
  return remainder == 0
      ? hundreds
      : '$hundreds and ${_wordsBelowHundred(remainder)}';
}

/// Formats [value] as English words, or returns `null` when the value is
/// too large to name, in which case the caller falls back to decimal digits.
String? _formatWords(BigInt value, {required bool ordinal}) {
  final String cardinal;
  if (value == BigInt.zero) {
    cardinal = _ones[0];
  } else {
    final groups = <(int, String)>[];
    var remaining = value;
    final thousand = BigInt.from(1000);
    for (var scale = 0; remaining > BigInt.zero; scale++) {
      if (scale >= _scales.length) return null;
      final group = (remaining % thousand).toInt();
      remaining ~/= thousand;
      if (group != 0) {
        final phrase = _wordsBelowThousand(group);
        groups.add((group, scale == 0 ? phrase : '$phrase ${_scales[scale]}'));
      }
    }
    final phrases = groups.reversed.toList();
    if (phrases.length == 1) {
      cardinal = phrases.single.$2;
    } else if (phrases.last.$1 < 100 && !phrases.last.$2.contains(' ')) {
      // A small final group is joined with "and", as in
      // "one thousand and one"; a hyphenated group contains no space.
      final head = phrases
          .sublist(0, phrases.length - 1)
          .map((phrase) => phrase.$2)
          .join(', ');
      cardinal = '$head and ${phrases.last.$2}';
    } else {
      cardinal = phrases.map((phrase) => phrase.$2).join(', ');
    }
  }
  return ordinal ? _ordinalWords(cardinal) : cardinal;
}

String _ordinalWords(String cardinal) {
  const irregular = <String, String>{
    'one': 'first',
    'two': 'second',
    'three': 'third',
    'five': 'fifth',
    'eight': 'eighth',
    'nine': 'ninth',
    'twelve': 'twelfth',
  };
  // Cardinal words always end with a letter.
  final match = RegExp(r'[a-z]+$').firstMatch(cardinal)!;
  final last = match[0]!;
  final ordinal =
      irregular[last] ??
      (last.endsWith('y')
          ? '${last.substring(0, last.length - 1)}ieth'
          : '${last}th');
  return cardinal.substring(0, match.start) + ordinal;
}
