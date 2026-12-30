import 'package:petitparser/petitparser.dart';

import '../../xml/utils/cache.dart';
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

sealed class _IntegerToken {
  const new();

  String format(BigInt value, {required bool ordinal});
}

final class _AlphabeticToken extends _IntegerToken {
  const new({required this.upperCase});

  final bool upperCase;

  @override
  String format(BigInt value, {required bool ordinal}) =>
      _formatAlphabetic(value, upperCase: upperCase) ??
      _defaultDecimalToken.format(value, ordinal: ordinal);
}

final class _RomanToken extends _IntegerToken {
  const new({required this.upperCase});

  final bool upperCase;

  @override
  String format(BigInt value, {required bool ordinal}) =>
      _formatRoman(value, upperCase: upperCase) ??
      _defaultDecimalToken.format(value, ordinal: ordinal);
}

enum _WordCase { lower, upper, title }

final class _WordsToken extends _IntegerToken {
  const new(this.wordCase);

  final _WordCase wordCase;

  @override
  String format(BigInt value, {required bool ordinal}) {
    final words = _formatWords(value, ordinal: ordinal);
    if (words == null) {
      return _defaultDecimalToken.format(value, ordinal: ordinal);
    }
    return switch (wordCase) {
      _WordCase.lower => words,
      _WordCase.upper => words.toUpperCase(),
      _WordCase.title => words.replaceAllMapped(
        _wordPattern,
        (match) => '${match[0]![0].toUpperCase()}${match[0]!.substring(1)}',
      ),
    };
  }
}

final class _DecimalToken extends _IntegerToken {
  const new({
    required this.familyZero,
    required this.mandatoryCount,
    required this.separatorAt,
  });

  final int familyZero;
  final int mandatoryCount;
  final String? Function(int position) separatorAt;

  @override
  String format(BigInt value, {required bool ordinal}) {
    final digits = localizeDigits(
      value.toString().padLeft(mandatoryCount, '0'),
      familyZero,
    ).runes.map(String.fromCharCode).toList();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      final separator = separatorAt(digits.length - i);
      if (separator != null && i > 0) buffer.write(separator);
      buffer.write(digits[i]);
    }
    if (ordinal) buffer.write(_ordinalSuffix(value));
    return buffer.toString();
  }
}

String? _noSeparator(int position) => null;

const _defaultDecimalToken = _DecimalToken(
  familyZero: 0x30,
  mandatoryCount: 1,
  separatorAt: _noSeparator,
);

final class _IntegerPicture {
  const new(this.token, {required this.ordinal});

  final _IntegerToken token;
  final bool ordinal;

  String format(BigInt value) {
    final negative = value < BigInt.zero;
    final result = token.format(negative ? -value : value, ordinal: ordinal);
    return negative ? '-$result' : result;
  }
}

final _wordPattern = RegExp(r'[a-z]+');
final _trailingWordPattern = RegExp(r'[a-z]+$');

final _ordinalOrCardinalParser = seq2(
  anyOf('co'),
  seq3(
    char('('),
    noneOf(')', unicode: true).plusString(),
    char(')'),
  ).optional(),
).map2((kind, _) => kind == 'o');

final _formatModifierParser = seq2(
  _ordinalOrCardinalParser.optionalWith(false),
  anyOf('at').optional(),
).map2((ordinal, _) => ordinal);

final _decimalDigitPatternParser =
    seq2(
          seq2(char('#'), groupingSeparatorCharParser.optional()).star(),
          decimalDigitParser.plusSeparated(
            groupingSeparatorCharParser.optional(),
          ),
        )
        .where((parts) {
          final elements = parts.$2.elements;
          final familyZero = digitFamilyZero(elements.first.runes.single);
          if (familyZero == null) return false;
          for (var i = 1; i < elements.length; i++) {
            if (digitFamilyZero(elements[i].runes.single) != familyZero) {
              return false;
            }
          }
          return true;
        }, message: 'mandatory digit signs must share a digit family')
        .map2((optionalPart, mandatoryPart) {
          final elements = mandatoryPart.elements;
          final familyZero = digitFamilyZero(elements.first.runes.single)!;
          final mandatoryCount = elements.length;
          final digitSignCount = optionalPart.length + mandatoryCount;
          final separators = <(int, String)>[
            for (var i = 0; i < optionalPart.length; i++)
              if (optionalPart[i].$2 case final sep?)
                ((optionalPart.length - 1 - i) + mandatoryCount, sep),
            for (var i = 0; i < mandatoryPart.separators.length; i++)
              if (mandatoryPart.separators[i] case final sep?)
                (mandatoryCount - 1 - i, sep),
          ];
          return _DecimalToken(
            familyZero: familyZero,
            mandatoryCount: mandatoryCount,
            separatorAt: groupingSeparatorAt(separators, digitSignCount),
          );
        });

final _tokenEndParser = [char(';'), endOfInput()].toChoiceParser().and();

final _namedTokenParser = [string('Ww'), anyOf('aAiIwW')]
    .toChoiceParser()
    .skip(after: _tokenEndParser)
    .map<_IntegerToken>(
      (token) => switch (token) {
        'a' => const _AlphabeticToken(upperCase: false),
        'A' => const _AlphabeticToken(upperCase: true),
        'i' => const _RomanToken(upperCase: false),
        'I' => const _RomanToken(upperCase: true),
        'w' => const _WordsToken(_WordCase.lower),
        'W' => const _WordsToken(_WordCase.upper),
        _ => const _WordsToken(_WordCase.title),
      },
    );

final _fallbackTokenParser = any(unicode: true)
    .skip(before: [decimalDigitParser, char(';')].toChoiceParser().not())
    .plusString()
    .map<_IntegerToken>((_) => _defaultDecimalToken);

final _primaryTokenParser = [
  _namedTokenParser,
  _decimalDigitPatternParser,
  _fallbackTokenParser,
].toChoiceParser();

final _integerPictureParser = seq2(
  _primaryTokenParser,
  seq2(
    char(';'),
    _formatModifierParser,
  ).map2((_, ordinal) => ordinal).optionalWith(false),
).end().map2((token, ordinal) => _IntegerPicture(token, ordinal: ordinal));

final _integerTokenParser = _primaryTokenParser.end();

final _integerPictureCache = XmlCache<String, _IntegerPicture>((picture) {
  final result = _integerPictureParser.parse(picture);
  if (result is Failure) {
    throw XPathEvaluationException(
      XPathErrorCode.FODF1310,
      'Invalid format picture: $picture',
    );
  }
  return result.value;
}, 64);

final _integerTokenCache = XmlCache<String, _IntegerToken?>((token) {
  final result = _integerTokenParser.parse(token);
  return result is Failure ? null : result.value;
}, 64);

/// Formats [value] as described by an `fn:format-integer` [picture].
String formatIntegerPicture(BigInt value, String picture) =>
    _integerPictureCache[picture].format(value);

/// Formats [value] using a pre-split primary integer [token] and [ordinal]
/// flag, or returns `null` if [token] is invalid.
String? tryFormatIntegerToken(
  BigInt value,
  String token, {
  bool ordinal = false,
}) {
  final parsed = _integerTokenCache[token];
  if (parsed == null) return null;
  final negative = value < BigInt.zero;
  final result = parsed.format(negative ? -value : value, ordinal: ordinal);
  return negative ? '-$result' : result;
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
  final match = _trailingWordPattern.firstMatch(cardinal)!;
  final last = match[0]!;
  final ordinal =
      irregular[last] ??
      (last.endsWith('y')
          ? '${last.substring(0, last.length - 1)}ieth'
          : '${last}th');
  return cardinal.substring(0, match.start) + ordinal;
}
