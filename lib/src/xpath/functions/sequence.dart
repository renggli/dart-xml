import '../../xml/nodes/attribute.dart';
import '../../xml/nodes/cdata.dart';
import '../../xml/nodes/comment.dart';
import '../../xml/nodes/declaration.dart';
import '../../xml/nodes/doctype.dart';
import '../../xml/nodes/document.dart';
import '../../xml/nodes/document_fragment.dart';
import '../../xml/nodes/element.dart';
import '../../xml/nodes/namespace.dart';
import '../../xml/nodes/node.dart';
import '../../xml/nodes/processing.dart';
import '../../xml/nodes/text.dart';
import '../../xml/utils/name.dart';
import '../exceptions/error_code.dart';
import '../exceptions/evaluation_exception.dart';
import '../xdm/atomic.dart';
import '../xdm/atomic/boolean.dart';
import '../xdm/atomic/duration.dart';
import '../xdm/atomic/numeric.dart';
import '../xdm/atomic/string.dart';
import '../xdm/function_item.dart';
import '../xdm/functions/array.dart';
import '../xdm/functions/map.dart';
import '../xdm/item.dart';
import '../xdm/sequence.dart';

/// https://www.w3.org/TR/xpath-functions-31/#func-empty
final fnEmpty = XPathFunctionItem.fn1(
  XmlName('fn:empty'),
  (context, arg) => XPathSequence.single(XPathBoolean(arg.isEmpty)),
);

/// https://www.w3.org/TR/xpath-functions-31/#func-exists
final fnExists = XPathFunctionItem.fn1(
  XmlName('fn:exists'),
  (context, arg) => XPathSequence.single(XPathBoolean(arg.isNotEmpty)),
);

/// https://www.w3.org/TR/xpath-functions-31/#func-head
final fnHead = XPathFunctionItem.fn1(XmlName('fn:head'), (context, arg) {
  if (arg.isEmpty) return XPathSequence.empty;
  return XPathSequence.single(arg.first);
});

/// https://www.w3.org/TR/xpath-functions-31/#func-tail
final fnTail = XPathFunctionItem.fn1(XmlName('fn:tail'), (context, arg) {
  if (arg.isEmpty) return XPathSequence.empty;
  return XPathSequence(arg.skip(1));
});

/// https://www.w3.org/TR/xpath-functions-31/#func-insert-before
final fnInsertBefore = XPathFunctionItem.fn3(XmlName('fn:insert-before'), (
  context,
  target,
  position,
  inserts,
) {
  final posItem = position.atomize().firstOrNull as XPathInteger?;
  final pos = posItem?.asInt ?? 1;
  return XPathSequence(_fnInsertBeforeSync(target, pos, inserts));
});

Iterable<XPathItem> _fnInsertBeforeSync(
  XPathSequence target,
  int position,
  XPathSequence inserts,
) sync* {
  var index = 1;
  if (position <= 0) {
    yield* inserts;
    yield* target;
    return;
  }
  var inserted = false;
  for (final item in target) {
    if (index == position) {
      yield* inserts;
      inserted = true;
    }
    yield item;
    index++;
  }
  if (!inserted) {
    yield* inserts;
  }
}

/// https://www.w3.org/TR/xpath-functions-31/#func-remove
final fnRemove = XPathFunctionItem.fn2(XmlName('fn:remove'), (
  context,
  target,
  position,
) {
  final posItem = position.atomize().firstOrNull as XPathInteger?;
  final pos = posItem?.asInt ?? 1;
  return XPathSequence(_fnRemoveSync(target, pos));
});

Iterable<XPathItem> _fnRemoveSync(XPathSequence target, int position) sync* {
  var index = 1;
  for (final item in target) {
    if (index != position) {
      yield item;
    }
    index++;
  }
}

/// https://www.w3.org/TR/xpath-functions-31/#func-reverse
final fnReverse = XPathFunctionItem.fn1(
  XmlName('fn:reverse'),
  (context, arg) => XPathSequence(arg.toList().reversed),
);

/// https://www.w3.org/TR/xpath-functions-31/#func-format-integer
final fnFormatInteger = XPathFunctionItem.overloaded(
  XmlName('fn:format-integer'),
  {
    2: XPathFunctionItem.fn2(
      XmlName('fn:format-integer'),
      (context, value, picture) => _evalFormatInteger(value, picture),
    ),
    // Only English numbering is supported, which is also the fallback for
    // unsupported languages, so the language argument does not change the
    // result.
    3: XPathFunctionItem.fn3(
      XmlName('fn:format-integer'),
      (context, value, picture, language) => _evalFormatInteger(value, picture),
    ),
  },
);

XPathSequence _evalFormatInteger(XPathSequence value, XPathSequence picture) {
  final item = value.atomize().firstOrNull;
  if (item == null) {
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
  final pictureString = picture.atomize().firstOrNull?.stringValue ?? '';
  return XPathSequence.single(
    XPathString(_formatInteger(integer, pictureString)),
  );
}

final _formatModifierPattern = RegExp(r'^([co](\([\s\S]+\))?)?[at]?$');
final _decimalDigitPattern = RegExp(r'^\p{Nd}$', unicode: true);
final _letterOrNumberPattern = RegExp(r'^[\p{L}\p{N}]$', unicode: true);

String _formatInteger(BigInt value, String picture) {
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
        token.runes.any(_isDecimalDigit) ? token : '1',
        ordinal: ordinal,
      );
  }
  return negative ? '-$result' : result;
}

bool _isDecimalDigit(int rune) =>
    _decimalDigitPattern.hasMatch(String.fromCharCode(rune));

/// The code point of the digit zero for every Unicode decimal digit family.
const _digitFamilyZeroes = <int>[
  0x0030,
  0x0660,
  0x06F0,
  0x07C0,
  0x0966,
  0x09E6,
  0x0A66,
  0x0AE6,
  0x0B66,
  0x0BE6,
  0x0C66,
  0x0CE6,
  0x0D66,
  0x0DE6,
  0x0E50,
  0x0ED0,
  0x0F20,
  0x1040,
  0x1090,
  0x17E0,
  0x1810,
  0x1946,
  0x19D0,
  0x1A80,
  0x1A90,
  0x1B50,
  0x1BB0,
  0x1C40,
  0x1C50,
  0xA620,
  0xA8D0,
  0xA900,
  0xA9D0,
  0xA9F0,
  0xAA50,
  0xABF0,
  0xFF10,
  0x104A0,
  0x10D30,
  0x11066,
  0x110F0,
  0x11136,
  0x111D0,
  0x112F0,
  0x11450,
  0x114D0,
  0x11650,
  0x116C0,
  0x11730,
  0x118E0,
  0x11950,
  0x11C50,
  0x11D50,
  0x11DA0,
  0x11F50,
  0x16A60,
  0x16AC0,
  0x16B50,
  0x1D7CE,
  0x1D7D8,
  0x1D7E2,
  0x1D7EC,
  0x1D7F6,
  0x1E140,
  0x1E2F0,
  0x1E4F0,
  0x1E950,
  0x1FBF0,
];

int? _digitFamilyZero(int rune) {
  for (final zero in _digitFamilyZeroes) {
    if (rune >= zero && rune < zero + 10) return zero;
  }
  return null;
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
    } else if (_isDecimalDigit(rune)) {
      final zero = _digitFamilyZero(rune);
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
          .where((rune) => rune == 0x23 || _isDecimalDigit(rune))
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
  if (mandatoryCount == 0 || familyZero == null) {
    throw XPathEvaluationException(
      XPathErrorCode.FODF1310,
      'Decimal digit pattern without a mandatory digit sign: $token',
    );
  }
  final zero = familyZero;
  final digits = value
      .toString()
      .padLeft(mandatoryCount, '0')
      .split('')
      .map((digit) => String.fromCharCode(zero + int.parse(digit)))
      .toList();
  final separatorAt = _groupingSeparatorAt(separators, digitSignCount);
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    final separator = separatorAt(digits.length - i);
    if (separator != null && i > 0) buffer.write(separator);
    buffer.write(digits[i]);
  }
  if (ordinal) buffer.write(_ordinalSuffix(value));
  return buffer.toString();
}

/// Returns the grouping separator to insert at a position counted from
/// the right, extrapolating regular separators as described by the
/// specification.
String? Function(int position) _groupingSeparatorAt(
  List<(int, String)> separators,
  int digitSignCount,
) {
  if (separators.isEmpty) return (_) => null;
  final character = separators.first.$2;
  if (separators.every((separator) => separator.$2 == character)) {
    var groupSize = separators.first.$1;
    for (final separator in separators.skip(1)) {
      groupSize = groupSize.gcd(separator.$1);
    }
    final positions = separators.map((separator) => separator.$1).toSet();
    var regular = groupSize > 0;
    for (
      var position = groupSize;
      regular && position < digitSignCount;
      position += groupSize
    ) {
      regular = positions.contains(position);
    }
    if (regular) {
      return (position) => position % groupSize == 0 ? character : null;
    }
  }
  final template = {
    for (final separator in separators) separator.$1: separator.$2,
  };
  return (position) => template[position];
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
  final match = RegExp(r'[a-z]+$').firstMatch(cardinal);
  if (match == null) return cardinal;
  final last = match[0]!;
  final ordinal =
      irregular[last] ??
      (last.endsWith('y')
          ? '${last.substring(0, last.length - 1)}ieth'
          : '${last}th');
  return cardinal.substring(0, match.start) + ordinal;
}

XPathNumeric? _coerceNumeric(XPathSequence seq) {
  final item = seq.atomize().firstOrNull;
  if (item == null) return null;
  if (item is XPathNumeric) return item;
  if (item is XPathUntypedAtomic) {
    final d = XPathDouble.tryParse(item.stringValue);
    if (d != null) return d;
    throw XPathEvaluationException(
      XPathErrorCode.FORG0001,
      'Cannot convert untypedAtomic "${item.stringValue}" to xs:double',
    );
  }
  throw XPathEvaluationException(
    XPathErrorCode.XPTY0004,
    'Expected numeric value, got ${item.type}',
  );
}

/// https://www.w3.org/TR/xpath-functions-31/#func-format-number
final fnFormatNumber = XPathFunctionItem.overloaded(
  XmlName('fn:format-number'),
  {
    2: XPathFunctionItem.fn2(XmlName('fn:format-number'), (
      context,
      value,
      picture,
    ) {
      final val = _coerceNumeric(value);
      if (val == null) return XPathSequence.empty;
      return XPathSequence.single(XPathString(val.stringValue));
    }),
    3: XPathFunctionItem.fn3(XmlName('fn:format-number'), (
      context,
      value,
      picture,
      decimalFormatName,
    ) {
      final val = _coerceNumeric(value);
      if (val == null) return XPathSequence.empty;
      return XPathSequence.single(XPathString(val.stringValue));
    }),
  },
);

/// https://www.w3.org/TR/xpath-functions-31/#func-subsequence
final fnSubsequence = XPathFunctionItem.overloaded(XmlName('fn:subsequence'), {
  2: XPathFunctionItem.fn2(
    XmlName('fn:subsequence'),
    (context, sourceSeq, startingLoc) =>
        _evalSubsequence(sourceSeq, _coerceNumeric(startingLoc), null),
  ),
  3: XPathFunctionItem.fn3(
    XmlName('fn:subsequence'),
    (context, sourceSeq, startingLoc, length) => _evalSubsequence(
      sourceSeq,
      _coerceNumeric(startingLoc),
      _coerceNumeric(length),
    ),
  ),
});

XPathSequence _evalSubsequence(
  XPathSequence sourceSeq,
  XPathNumeric? startingLoc,
  XPathNumeric? length,
) {
  if (startingLoc == null) return XPathSequence.empty;
  final sVal = startingLoc.toDouble();
  final lVal = length?.toDouble();
  if (sVal.isNaN || (lVal != null && lVal.isNaN)) {
    return XPathSequence.empty;
  }

  final startRound = sVal.isInfinite ? sVal : sVal.roundToDouble();
  final lengthRound = lVal == null
      ? null
      : (lVal.isInfinite ? lVal : lVal.roundToDouble());
  final endRound = lengthRound != null
      ? startRound + lengthRound
      : double.infinity;

  if (endRound.isNaN ||
      endRound <= 1.0 ||
      (startRound.isInfinite && startRound > 0)) {
    return XPathSequence.empty;
  }

  var skipCount = 0;
  if (startRound > 1.0) {
    if (startRound > 9007199254740992.0) {
      return XPathSequence.empty;
    }
    skipCount = (startRound - 1.0).toInt();
  }

  int? takeCount;
  if (endRound != double.infinity) {
    if (endRound > 9007199254740992.0) {
      takeCount = null;
    } else {
      final take = (endRound - 1.0).toInt() - skipCount;
      if (take <= 0) return XPathSequence.empty;
      takeCount = take;
    }
  }

  Iterable<XPathItem> iter = sourceSeq;
  if (skipCount > 0) {
    iter = iter.skip(skipCount);
  }
  if (takeCount != null) {
    iter = iter.take(takeCount);
  }

  return XPathSequence(iter);
}

/// https://www.w3.org/TR/xpath-functions-31/#func-unordered
final fnUnordered = XPathFunctionItem.fn1(
  XmlName('fn:unordered'),
  (context, sourceSeq) => sourceSeq,
);

/// https://www.w3.org/TR/xpath-functions-31/#func-distinct-values
final fnDistinctValues = XPathFunctionItem.overloaded(
  XmlName('fn:distinct-values'),
  {
    1: XPathFunctionItem.fn1(
      XmlName('fn:distinct-values'),
      (context, arg) => _evalDistinctValues(arg),
    ),
    2: XPathFunctionItem.fn2(
      XmlName('fn:distinct-values'),
      (context, arg, collation) => _evalDistinctValues(arg),
    ),
  },
);

XPathSequence _evalDistinctValues(XPathSequence arg) {
  final set = <XPathAtomic>{};
  final result = <XPathAtomic>[];
  var hasNaN = false;
  for (final atom in arg.atomize()) {
    // NaN is not equal to itself, but counts as one distinct value.
    if (atom is XPathNumeric && atom.toDouble().isNaN) {
      if (!hasNaN) result.add(atom);
      hasNaN = true;
    } else if (set.add(atom)) {
      result.add(atom);
    }
  }
  return XPathSequence(result);
}

/// https://www.w3.org/TR/xpath-functions-31/#func-index-of
final fnIndexOf = XPathFunctionItem.overloaded(XmlName('fn:index-of'), {
  2: XPathFunctionItem.fn2(XmlName('fn:index-of'), (context, seq, searchSeq) {
    final search = searchSeq.atomize().firstOrNull;
    if (search == null) return XPathSequence.empty;
    return _evalIndexOf(seq, search);
  }),
  3: XPathFunctionItem.fn3(XmlName('fn:index-of'), (
    context,
    seq,
    searchSeq,
    collation,
  ) {
    final search = searchSeq.atomize().firstOrNull;
    if (search == null) return XPathSequence.empty;
    return _evalIndexOf(seq, search);
  }),
});

XPathSequence _evalIndexOf(XPathSequence seq, XPathAtomic search) =>
    XPathSequence(_evalIndexOfSync(seq, search));

Iterable<XPathInteger> _evalIndexOfSync(
  XPathSequence seq,
  XPathAtomic search,
) sync* {
  var index = 1;
  for (final item in seq.atomize()) {
    if (item is XPathNumeric && search is XPathNumeric
        ? _numericEqual(item, search)
        : item == search) {
      yield XPathInteger.fromInt(index);
    }
    index++;
  }
}

/// https://www.w3.org/TR/xpath-functions-31/#func-deep-equal
final fnDeepEqual = XPathFunctionItem.overloaded(XmlName('fn:deep-equal'), {
  2: XPathFunctionItem.fn2(
    XmlName('fn:deep-equal'),
    (context, p1, p2) => _evalDeepEqual(p1, p2),
  ),
  3: XPathFunctionItem.fn3(
    XmlName('fn:deep-equal'),
    (context, p1, p2, collation) => _evalDeepEqual(p1, p2),
  ),
});

bool _deepEqual(Object? a, Object? b) {
  if (a is XPathFunctionItem || b is XPathFunctionItem) {
    if (a is XPathMap && b is XPathMap) {
      if (a.length != b.length) return false;
      for (final keyA in a.keys) {
        final valA = a.get(keyA);
        final valB = b.get(keyA);
        if (valB == null || !_deepEqual(valA, valB)) return false;
      }
      return true;
    }
    if (a is XPathArray && b is XPathArray) {
      if (a.length != b.length) return false;
      for (var i = 0; i < a.length; i++) {
        if (!_deepEqual(a[i], b[i])) return false;
      }
      return true;
    }
    throw XPathEvaluationException(
      XPathErrorCode.FOTY0015,
      'Cannot compare function items with deep-equal',
    );
  }
  if (identical(a, b)) return true;
  if (a == null || b == null) return false;

  // Handle sequences
  if (a is XPathSequence && b is XPathSequence) {
    if (a.length != b.length) return false;
    final it1 = a.iterator;
    final it2 = b.iterator;
    while (it1.moveNext() && it2.moveNext()) {
      if (!_deepEqual(it1.current, it2.current)) return false;
    }
    return true;
  }

  // Handle XPathNode
  if (a is XPathNode && b is XPathNode) {
    final na = a.node;
    final nb = b.node;
    if ((na is XmlText || na is XmlCDATA) &&
        (nb is XmlText || nb is XmlCDATA)) {
      return na.value == nb.value;
    }
    if (na.nodeType != nb.nodeType) return false;
    if ((na is XmlDocument && nb is XmlDocument) ||
        (na is XmlDocumentFragment && nb is XmlDocumentFragment)) {
      final childrenA = _deepEqualChildren(na);
      final childrenB = _deepEqualChildren(nb);
      if (childrenA.length != childrenB.length) return false;
      for (var i = 0; i < childrenA.length; i++) {
        if (!_deepEqual(XPathNode(childrenA[i]), XPathNode(childrenB[i]))) {
          return false;
        }
      }
      return true;
    }
    if (na is XmlElement && nb is XmlElement) {
      final uriA = na.name.namespaceUri ?? '';
      final uriB = nb.name.namespaceUri ?? '';
      if (na.name.local != nb.name.local || uriA != uriB) return false;
      final attrsA = na.attributes
          .where((a) => !a.isNamespaceDeclaration)
          .toList();
      final attrsB = nb.attributes
          .where((a) => !a.isNamespaceDeclaration)
          .toList();
      if (attrsA.length != attrsB.length) return false;
      for (final attrA in attrsA) {
        final aUri = attrA.name.namespaceUri ?? '';
        XmlAttribute? attrB;
        for (final cand in attrsB) {
          final candUri = cand.name.namespaceUri ?? '';
          if (cand.name.local == attrA.name.local && candUri == aUri) {
            attrB = cand;
            break;
          }
        }
        if (attrB == null || attrB.value != attrA.value) return false;
      }
      final childrenA = _deepEqualChildren(na);
      final childrenB = _deepEqualChildren(nb);
      if (childrenA.length != childrenB.length) return false;
      for (var i = 0; i < childrenA.length; i++) {
        if (!_deepEqual(XPathNode(childrenA[i]), XPathNode(childrenB[i]))) {
          return false;
        }
      }
      return true;
    }
    if (na is XmlAttribute && nb is XmlAttribute) {
      final uriA = na.name.namespaceUri ?? '';
      final uriB = nb.name.namespaceUri ?? '';
      if (na.name.local != nb.name.local || uriA != uriB) return false;
      return na.value == nb.value;
    }
    if (na is XmlProcessing && nb is XmlProcessing) {
      return na.target == nb.target && na.value == nb.value;
    }
    if (na is XmlNamespace && nb is XmlNamespace) {
      return na.prefix == nb.prefix && na.uri == nb.uri;
    }
    return na.value == nb.value;
  }

  if (a is XPathAtomic && b is XPathAtomic) {
    if (a is XPathNumeric && b is XPathNumeric) {
      return _numericEqual(a, b, nanEqual: true);
    }
    return a == b;
  }

  return false;
}

bool _numericEqual(XPathNumeric a, XPathNumeric b, {bool nanEqual = false}) {
  final aNaN = a is XPathDouble && a.value.isNaN;
  final bNaN = b is XPathDouble && b.value.isNaN;
  if (aNaN || bNaN) return nanEqual && aNaN && bNaN;
  if (a is XPathDouble || b is XPathDouble) {
    return a.toDouble() == b.toDouble();
  }
  return a == b;
}

XPathSequence _evalDeepEqual(
  XPathSequence parameter1,
  XPathSequence parameter2,
) {
  try {
    return _deepEqual(parameter1, parameter2)
        ? XPathSequence.trueSequence
        : XPathSequence.falseSequence;
  } on XPathEvaluationException {
    rethrow;
  } catch (_) {
    return XPathSequence.falseSequence;
  }
}

List<XmlNode> _deepEqualChildren(XmlNode parent) {
  final result = <XmlNode>[];
  var currentText = '';
  for (final child in parent.children) {
    if (child is XmlComment ||
        child is XmlProcessing ||
        child is XmlDeclaration ||
        child is XmlDoctype) {
      continue;
    } else if (child is XmlText || child is XmlCDATA) {
      currentText += child.value ?? '';
    } else {
      if (currentText.isNotEmpty) {
        result.add(XmlText(currentText));
        currentText = '';
      }
      result.add(child);
    }
  }
  if (currentText.isNotEmpty) {
    result.add(XmlText(currentText));
  }
  return result;
}

/// https://www.w3.org/TR/xpath-functions-31/#func-zero-or-one
final fnZeroOrOne = XPathFunctionItem.fn1(XmlName('fn:zero-or-one'), (
  context,
  arg,
) {
  if (arg.length > 1) {
    throw XPathEvaluationException(
      XPathErrorCode.FORG0003,
      'Sequence has more than one item',
    );
  }
  return arg;
});

/// https://www.w3.org/TR/xpath-functions-31/#func-one-or-more
final fnOneOrMore = XPathFunctionItem.fn1(XmlName('fn:one-or-more'), (
  context,
  arg,
) {
  if (arg.isEmpty) {
    throw XPathEvaluationException(
      XPathErrorCode.FORG0004,
      'Sequence is empty',
    );
  }
  return arg;
});

/// https://www.w3.org/TR/xpath-functions-31/#func-exactly-one
final fnExactlyOne = XPathFunctionItem.fn1(XmlName('fn:exactly-one'), (
  context,
  arg,
) {
  if (arg.length != 1) {
    throw XPathEvaluationException(
      XPathErrorCode.FORG0005,
      'Sequence does not have exactly one item',
    );
  }
  return arg;
});

/// https://www.w3.org/TR/xpath-functions-31/#func-count
final fnCount = XPathFunctionItem.fn1(
  XmlName('fn:count'),
  (context, arg) => XPathSequence.single(XPathInteger.fromInt(arg.length)),
);

/// https://www.w3.org/TR/xpath-functions-31/#func-avg
final fnAvg = XPathFunctionItem.fn1(XmlName('fn:avg'), (context, arg) {
  final items = arg.atomize().map((a) {
    if (a is XPathUntypedAtomic) {
      final d = XPathDouble.tryParse(a.value)?.value;
      if (d != null) return XPathDouble(d);
      throw XPathEvaluationException(
        XPathErrorCode.FORG0001,
        'Cannot cast untypedAtomic "${a.value}" to double',
      );
    }
    return a;
  }).toList();
  if (items.isEmpty) return XPathSequence.empty;

  final allNumeric = items.every((e) => e is XPathNumeric);
  final allDuration = items.every((e) => e is XPathDuration);

  if (!allNumeric && !allDuration) {
    throw XPathEvaluationException(
      XPathErrorCode.FORG0006,
      'fn:avg: mixed or unsupported argument types',
    );
  }

  final count = items.length;
  if (allNumeric) {
    var sum = items.first as XPathNumeric;
    for (var i = 1; i < items.length; i++) {
      sum = sum + (items[i] as XPathNumeric);
    }
    return XPathSequence.single(sum / XPathInteger.fromInt(count));
  } else {
    final allYearMonth = items.every(
      (e) => e is XPathDuration && e.isYearMonth,
    );
    final allDayTime = items.every((e) => e is XPathDuration && e.isDayTime);

    if (!allYearMonth && !allDayTime) {
      throw XPathEvaluationException(
        XPathErrorCode.FORG0006,
        'fn:avg: mixed or unsupported duration types',
      );
    }

    int roundHalfToEven(double val) {
      final floor = val.floor();
      final diff = val - floor;
      if (diff == 0.5) return floor.isEven ? floor : floor + 1;
      return val.round();
    }

    if (allYearMonth) {
      var sumMonths = 0;
      for (final item in items) {
        sumMonths += (item as XPathDuration).totalMonths;
      }
      final avgMonths = roundHalfToEven(sumMonths / count);
      return XPathSequence.single(XPathDuration.yearMonth(avgMonths));
    } else {
      var sumMicroseconds = 0;
      for (final item in items) {
        sumMicroseconds += (item as XPathDuration).inMicroseconds;
      }
      final avgMicroseconds = roundHalfToEven(sumMicroseconds / count);
      return XPathSequence.single(XPathDuration.dayTime(avgMicroseconds));
    }
  }
});

/// https://www.w3.org/TR/xpath-functions-31/#func-max
final fnMax = XPathFunctionItem.overloaded(XmlName('fn:max'), {
  1: XPathFunctionItem.fn1(XmlName('fn:max'), (context, arg) => _evalMax(arg)),
  2: XPathFunctionItem.fn2(
    XmlName('fn:max'),
    (context, arg, collation) => _evalMax(arg),
  ),
});

List<XPathAtomic> _prepareMinMax(XPathSequence arg) {
  final rawItems = arg.atomize().toList();
  if (rawItems.isEmpty) return const [];
  var hasNumeric = false;
  var hasString = false;
  final items = <XPathAtomic>[];
  for (final raw in rawItems) {
    var val = raw;
    if (val is XPathUntypedAtomic) {
      final d = XPathDouble.tryParse(val.value)?.value;
      if (d != null) {
        val = XPathDouble(d);
      } else {
        throw XPathEvaluationException(
          XPathErrorCode.FORG0001,
          'Cannot cast untypedAtomic to double in min/max',
        );
      }
    }
    if (val is XPathNumeric) {
      hasNumeric = true;
    } else if (val is XPathString) {
      hasString = true;
    }
    items.add(val);
  }
  if (hasNumeric && hasString) {
    throw XPathEvaluationException(
      XPathErrorCode.FORG0006,
      'fn:min/fn:max cannot compare numeric and string values',
    );
  }
  return items;
}

XPathSequence _evalMax(XPathSequence arg) {
  final items = _prepareMinMax(arg);
  if (items.isEmpty) return XPathSequence.empty;
  for (final item in items) {
    if (item is XPathDouble && item.value.isNaN) {
      return const XPathSequence.single(XPathDouble.nan);
    }
  }
  var max = items.first;
  for (var i = 1; i < items.length; i++) {
    final item = items[i];
    if (item.compareTo(max) > 0) {
      max = item;
    }
  }
  return XPathSequence.single(max);
}

/// https://www.w3.org/TR/xpath-functions-31/#func-min
final fnMin = XPathFunctionItem.overloaded(XmlName('fn:min'), {
  1: XPathFunctionItem.fn1(XmlName('fn:min'), (context, arg) => _evalMin(arg)),
  2: XPathFunctionItem.fn2(
    XmlName('fn:min'),
    (context, arg, collation) => _evalMin(arg),
  ),
});

XPathSequence _evalMin(XPathSequence arg) {
  final items = _prepareMinMax(arg);
  if (items.isEmpty) return XPathSequence.empty;
  for (final item in items) {
    if (item is XPathDouble && item.value.isNaN) {
      return const XPathSequence.single(XPathDouble.nan);
    }
  }
  var min = items.first;
  for (var i = 1; i < items.length; i++) {
    final item = items[i];
    if (item.compareTo(min) < 0) {
      min = item;
    }
  }
  return XPathSequence.single(min);
}

/// https://www.w3.org/TR/xpath-functions-31/#func-sum
final fnSum = XPathFunctionItem.overloaded(XmlName('fn:sum'), {
  1: XPathFunctionItem.fn1(
    XmlName('fn:sum'),
    (context, arg) => _evalSum(arg, null),
  ),
  2: XPathFunctionItem.fn2(
    XmlName('fn:sum'),
    (context, arg, zero) => _evalSum(arg, zero),
  ),
});

XPathSequence _evalSum(XPathSequence arg, XPathSequence? zero) {
  final items = arg.atomize().map((a) {
    if (a is XPathUntypedAtomic) {
      final d = XPathDouble.tryParse(a.value)?.value;
      if (d != null) return XPathDouble(d);
      throw XPathEvaluationException(
        XPathErrorCode.FORG0001,
        'Cannot cast untypedAtomic "${a.value}" to double',
      );
    }
    return a;
  }).toList();

  if (items.isEmpty) {
    return zero ?? XPathSequence.single(XPathInteger.fromInt(0));
  }

  final allNumeric = items.every((e) => e is XPathNumeric);
  final allDuration = items.every((e) => e is XPathDuration);

  if (!allNumeric && !allDuration) {
    throw XPathEvaluationException(
      XPathErrorCode.FORG0006,
      'fn:sum: mixed or unsupported argument types',
    );
  }

  if (allNumeric) {
    var sum = items.first as XPathNumeric;
    for (var i = 1; i < items.length; i++) {
      sum = sum + (items[i] as XPathNumeric);
    }
    return XPathSequence.single(sum);
  } else {
    final allYearMonth = items.every(
      (e) => e is XPathDuration && e.isYearMonth,
    );
    final allDayTime = items.every((e) => e is XPathDuration && e.isDayTime);

    if (!allYearMonth && !allDayTime) {
      throw XPathEvaluationException(
        XPathErrorCode.FORG0006,
        'fn:sum: mixed or unsupported duration types',
      );
    }

    if (allYearMonth) {
      var sumMonths = 0;
      for (final item in items) {
        sumMonths += (item as XPathDuration).totalMonths;
      }
      return XPathSequence.single(XPathDuration.yearMonth(sumMonths));
    } else {
      var sumMicroseconds = 0;
      for (final item in items) {
        sumMicroseconds += (item as XPathDuration).inMicroseconds;
      }
      return XPathSequence.single(XPathDuration.dayTime(sumMicroseconds));
    }
  }
}
