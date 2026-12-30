import 'package:petitparser/petitparser.dart';

import '../../xml/utils/cache.dart';
import '../exceptions/error_code.dart';
import '../exceptions/evaluation_exception.dart';
import '../xdm/atomic/date_time.dart';
import '../xdm/atomic/string.dart';
import '../xdm/sequence.dart';
import '../xdm/types.dart';
import 'arguments.dart';
import 'format_integer.dart';
import 'format_utils.dart';

/// Implements `fn:format-date`, `fn:format-time` and `fn:format-dateTime`.
///
/// Only English names and the ISO calendar are supported, so the language,
/// calendar and place arguments are validated but do not change the result.
XPathSequence formatDateTime(
  XPathSequence value,
  XPathSequence picture,
  XPathType type, {
  XPathSequence? language,
  XPathSequence? calendar,
  XPathSequence? place,
}) {
  final fnName = switch (type) {
    xsDate => 'fn:format-date',
    xsTime => 'fn:format-time',
    _ => 'fn:format-dateTime',
  };
  final pictureString = requireStringArg(picture, fnName, 'picture');
  optionalStringArg(language, fnName, 'language');
  optionalStringArg(calendar, fnName, 'calendar');
  optionalStringArg(place, fnName, 'place');
  final items = value.atomize().toList();
  if (items.isEmpty) return XPathSequence.empty;
  if (items.length > 1) throw _typeError('a single $type value');
  var item = items.first;
  if (item is XPathUntypedAtomic) {
    final text = item.stringValue.trim();
    item =
        (type == xsDate
            ? XPathDateTime.tryParseDate(text)
            : type == xsTime
            ? XPathDateTime.tryParseTime(text)
            : XPathDateTime.tryParse(text)) ??
        (throw XPathEvaluationException(
          XPathErrorCode.FORG0001,
          'Cannot convert untypedAtomic "$text" to $type',
        ));
  }
  if (item is! XPathDateTime || !item.type.isSubtypeOf(type)) {
    throw _typeError('a $type value, got ${item.type}');
  }
  return XPathSequence.single(XPathString(_format(item, pictureString)));
}

XPathEvaluationException _typeError(String expected) =>
    XPathEvaluationException(XPathErrorCode.XPTY0004, 'Expected $expected');

XPathEvaluationException _invalid(String picture) => XPathEvaluationException(
  XPathErrorCode.FOFD1340,
  'Invalid date/time picture: $picture',
);

sealed class _PictureToken {
  const new();
}

final class _LiteralToken extends _PictureToken {
  const new(this.text);

  final String text;
}

final class _RawMarkerToken extends _PictureToken {
  const new(this.raw);

  final String raw;
}

sealed class _DateTimePart {
  const new();

  String format(XPathDateTime value, String picture);
}

final class _LiteralPart extends _DateTimePart {
  const new(this.text);

  final String text;

  @override
  String format(XPathDateTime value, String picture) => text;
}

final class _VariableMarker extends _DateTimePart {
  const new({
    required this.component,
    required this.presentation,
    required this.ordinal,
    required this.traditional,
    required this.minWidth,
    required this.maxWidth,
  });

  final String component;
  final String presentation;
  final bool ordinal;
  final bool traditional;
  final int? minWidth;
  final int? maxWidth;

  @override
  String format(XPathDateTime value, String picture) =>
      _formatMarker(value, this, picture);
}

final _xmlWhitespacePattern = RegExp(r'[ \t\r\n]+');

final _dateTimePictureTokenParser = [
  string('[[').map<_PictureToken>((_) => const _LiteralToken('[')),
  string(']]').map<_PictureToken>((_) => const _LiteralToken(']')),
  noneOf('[]')
      .plusString()
      .skip(before: char('['), after: char(']'))
      .map<_PictureToken>(_RawMarkerToken.new),
  noneOf('[]').plusString().map<_PictureToken>(_LiteralToken.new),
].toChoiceParser().star().end();

final _widthBoundParser = [
  char('*').map<int?>((_) => null),
  digit().plusString().map(int.parse).where((n) => n > 0),
].toChoiceParser();

final _widthModifierParser =
    seq2(
      _widthBoundParser,
      seq2(char('-'), _widthBoundParser).map2((_, max) => max).optional(),
    ).skip(before: char(',')).where((bounds) {
      final (min, max) = bounds;
      return min == null || max == null || min <= max;
    });

final _cardinalOrdinalParser = seq2(
  anyOf('co'),
  seq3(
    char('('),
    noneOf(')', unicode: true).plusString(),
    char(')'),
  ).optional(),
).map2((kind, _) => kind == 'o');

final _alphaTradParser = anyOf('at').map((c) => c == 't');

final _secondModifierParser = [
  seq2(_cardinalOrdinalParser, _alphaTradParser.optional()).map2(
    (ordinal, traditional) =>
        (ordinal: ordinal, traditional: traditional ?? false),
  ),
  seq2(_alphaTradParser, _cardinalOrdinalParser.optional()).map2(
    (traditional, ordinal) =>
        (ordinal: ordinal ?? false, traditional: traditional),
  ),
].toChoiceParser();

final _presentationWithModifierParser = seq2(
  any(unicode: true)
      .plusLazy(seq2(_secondModifierParser, endOfInput()))
      .flatten(message: 'presentation expected'),
  _secondModifierParser,
).end();

final _componentParser = anyOf('YMDdFWwHhmsfZzPCE');
final _widthAtEndParser = seq2(_widthModifierParser, endOfInput());

final _markerBodyParser = seq2(
  _componentParser,
  [
    seq2(
      any(unicode: true)
          .starGreedy(_widthAtEndParser)
          .flatten(message: 'presentation expected'),
      _widthModifierParser,
    ),
    seq2(noneOf(',').starString(), epsilonWith<(int?, int?)?>(null)),
  ].toChoiceParser(),
).end();

final _digitsOnlyParser = decimalDigitParser.plus().end();

final _fractionPresentationParser =
    seq2(decimalDigitParser.plus(), char('#').starString()).end().where(
      (parts) => _singleDigitFamily(parts.$1) != null,
      message: 'fractional digits must share a digit family',
    );

final _timezoneNamedParser = [
  string('Nn'),
  anyOf('ZNn'),
].toChoiceParser().end();

final _timezoneNumericParser =
    seq2(
      decimalDigitParser.plus(),
      seq2(nonAlphanumericParser, decimalDigitParser.plus()).optional(),
    ).end().where((parts) {
      final hourFamily = _singleDigitFamily(parts.$1);
      if (hourFamily == null) return false;
      final minuteDigits = parts.$2?.$2;
      if (minuteDigits == null) return true;
      return _singleDigitFamily(minuteDigits) == hourFamily;
    }, message: 'timezone digits must share a digit family');

final _dateTimePictureCache = XmlCache<String, List<_DateTimePart>>(
  _parseDateTimePicture,
  64,
);

List<_DateTimePart> _parseDateTimePicture(String picture) {
  final tokens = _dateTimePictureTokenParser.parse(picture);
  if (tokens is Failure) throw _invalid(picture);
  final parts = <_DateTimePart>[];
  for (final token in tokens.value) {
    switch (token) {
      case _LiteralToken(:final text):
        parts.add(_LiteralPart(text));
      case _RawMarkerToken(:final raw):
        parts.add(_parseMarker(raw, picture));
    }
  }
  return parts;
}

_VariableMarker _parseMarker(String raw, String picture) {
  final marker = raw.replaceAll(_xmlWhitespacePattern, '');
  if (marker.isEmpty) throw _invalid(picture);
  final parsed = _markerBodyParser.parse(marker);
  if (parsed is Failure) throw _invalid(picture);
  final (component, (rawPresentation, widths)) = parsed.value;
  var presentation = rawPresentation;
  var ordinal = false;
  var traditional = false;
  if ((component == 'Z' || component == 'z') && presentation == 't') {
    presentation = '';
    traditional = true;
  } else {
    final withModifier = _presentationWithModifierParser.parse(presentation);
    if (withModifier is Success<(String, ({bool ordinal, bool traditional}))>) {
      final (base, modifier) = withModifier.value;
      presentation = base;
      ordinal = modifier.ordinal;
      traditional = modifier.traditional;
    }
  }
  if (presentation.isEmpty) {
    presentation = switch (component) {
      'F' || 'P' || 'C' || 'E' => 'n',
      'm' || 's' => '01',
      'Z' || 'z' => '01:01',
      _ => '1',
    };
  }
  return _VariableMarker(
    component: component,
    presentation: presentation,
    ordinal: ordinal,
    traditional: traditional,
    minWidth: widths?.$1,
    maxWidth: widths?.$2,
  );
}

int? _singleDigitFamily(List<String> digits) {
  if (digits.isEmpty) return null;
  final familyZero = digitFamilyZero(digits.first.runes.single);
  if (familyZero == null) return null;
  for (var i = 1; i < digits.length; i++) {
    if (digitFamilyZero(digits[i].runes.single) != familyZero) {
      return null;
    }
  }
  return familyZero;
}

String _format(XPathDateTime value, String picture) {
  final parts = _dateTimePictureCache[picture];
  final buffer = StringBuffer();
  for (final part in parts) {
    buffer.write(part.format(value, picture));
  }
  return buffer.toString();
}

String _formatMarker(
  XPathDateTime value,
  _VariableMarker marker,
  String picture,
) {
  final component = marker.component;
  var presentation = marker.presentation;
  final minWidth = marker.minWidth;
  final maxWidth = marker.maxWidth;

  T require<T>(T? field) =>
      field ??
      (throw XPathEvaluationException(
        XPathErrorCode.FOFD1350,
        'Component [$component] is not available in ${value.stringValue}',
      ));
  DateTime date() => DateTime.utc(
    require(value.year),
    require(value.month),
    require(value.day),
  );

  switch (component) {
    case 'Z' || 'z':
      return _formatTimezone(
            value.timezoneOffsetMinutes,
            presentation,
            traditional: marker.traditional,
            gmt: component == 'z',
          ) ??
          (throw _invalid(picture));
    case 'P':
      return _formatName(
        require(value.hour) < 12 ? 'am' : 'pm',
        presentation,
        minWidth,
        maxWidth,
      );
    case 'C':
      require(value.year);
      return _formatName('iso', presentation, minWidth, maxWidth);
    case 'E':
      return _formatName(
        require(value.year) < 0 ? 'bc' : 'ad',
        presentation,
        minWidth,
        maxWidth,
      );
    case 'f':
      require(value.second);
      // A presentation without digits is not supported and falls back to `1`.
      if (!presentation.runes.any((r) => r == 0x23 || isDecimalDigit(r))) {
        presentation = '1';
      }
      final parsedFraction = _fractionPresentationParser.parse(presentation);
      if (parsedFraction is Failure) throw _invalid(picture);
      final (fractionDigits, hashes) = parsedFraction.value;
      final familyZero = _singleDigitFamily(fractionDigits) ?? 0x30;
      final micros = value.millisecond * 1000 + value.microsecond;
      var digits = micros.toString().padLeft(6, '0');
      // A single digit does not limit the precision, several digits do.
      final count = fractionDigits.length;
      final optional = hashes.length;
      final min = minWidth ?? (count > 1 ? count : 1);
      final max = maxWidth ?? (count + optional > 1 ? count + optional : null);
      if (max != null && max < digits.length) {
        digits = digits.substring(0, max);
      }
      while (digits.length > min && digits.endsWith('0')) {
        digits = digits.substring(0, digits.length - 1);
      }
      return localizeDigits(digits.padRight(min, '0'), familyZero);
  }

  var number = switch (component) {
    'Y' => require(value.year).abs(),
    'M' => require(value.month),
    'D' => require(value.day),
    'd' => _dayOfYear(date()),
    'F' => date().weekday,
    'W' => _isoWeek(date()),
    'w' => _weekInMonth(date()),
    'H' => require(value.hour),
    'h' => (require(value.hour) + 11) % 12 + 1,
    'm' => require(value.minute),
    's' => require(value.second),
    _ => throw _invalid(picture),
  };
  if (presentation == 'n' || presentation == 'N' || presentation == 'Nn') {
    final name = switch (component) {
      'M' => _months[number - 1],
      'F' => _days[number - 1],
      _ => null,
    };
    if (name != null) {
      return _formatName(name, presentation, minWidth, maxWidth);
    }
    presentation = '1';
  }
  if (component == 'Y' && presentation.runes.any(isDecimalDigit)) {
    // A width limit keeps only the lowest digits of the year.
    final digitSigns = presentation.runes
        .where((rune) => rune == 0x23 || isDecimalDigit(rune))
        .length;
    final width = maxWidth ?? (digitSigns > 1 ? digitSigns : null);
    final text = number.toString();
    if (width != null && width < text.length) {
      number = int.parse(text.substring(text.length - width));
    }
  }
  if (minWidth != null) {
    final parsedDigits = _digitsOnlyParser.parse(presentation);
    if (parsedDigits is Success<List<String>>) {
      final familyZero = _singleDigitFamily(parsedDigits.value);
      if (familyZero != null && parsedDigits.value.length < minWidth) {
        final zeroChar = String.fromCharCode(familyZero);
        presentation =
            '${zeroChar * (minWidth - parsedDigits.value.length)}$presentation';
      }
    }
  }
  return tryFormatIntegerToken(
        BigInt.from(number),
        presentation,
        ordinal: marker.ordinal,
      ) ??
      (throw _invalid(picture));
}

const _months = [
  'january',
  'february',
  'march',
  'april',
  'may',
  'june',
  'july',
  'august',
  'september',
  'october',
  'november',
  'december',
];

const _days = [
  'monday',
  'tuesday',
  'wednesday',
  'thursday',
  'friday',
  'saturday',
  'sunday',
];

/// Cases and abbreviates a lower case [name] as requested by the picture.
String _formatName(String name, String presentation, int? min, int? max) {
  var result = name;
  if (max != null && result.length > max) result = result.substring(0, max);
  if (presentation == 'N') {
    result = result.toUpperCase();
  } else if (presentation == 'Nn') {
    result = '${result[0].toUpperCase()}${result.substring(1)}';
  }
  return result.padRight(min ?? 0);
}

int _dayOfYear(DateTime date) =>
    date.difference(DateTime.utc(date.year)).inDays + 1;

/// The ISO 8601 week of the year, in which a week belongs to the year that
/// contains its Thursday.
int _isoWeek(DateTime date) {
  final thursday = date.add(Duration(days: DateTime.thursday - date.weekday));
  return (_dayOfYear(thursday) - 1) ~/ 7 + 1;
}

int _weekInMonth(DateTime date) {
  final thursday = date.add(Duration(days: DateTime.thursday - date.weekday));
  return (thursday.day - 1) ~/ 7 + 1;
}

/// Formats a timezone, or returns `null` for an invalid [presentation].
String? _formatTimezone(
  int? offset,
  String presentation, {
  required bool traditional,
  required bool gmt,
}) {
  final military = presentation == 'Z';
  final numeric = _timezoneNumericParser.parse(presentation);
  final isNamed = _timezoneNamedParser.accept(presentation);
  // Timezone names are not supported and fall back to the numeric form.
  if (numeric is Failure && !isNamed) return null;
  if (offset == null) return military ? 'J' : '';
  if (military && offset % 60 == 0 && offset.abs() <= 12 * 60) {
    const zones = 'YXWVUTSRQPONZABCDEFGHIKLM';
    return zones[offset ~/ 60 + 12];
  }
  if (offset == 0 && traditional) return 'Z';
  final sign = offset < 0 ? '-' : '+';
  final hours = offset.abs() ~/ 60;
  final minutes = offset.abs() % 60;
  if (numeric is Success<(List<String>, (String, List<String>)?)>) {
    final (hourDigits, minutePart) = numeric.value;
    final familyZero = _singleDigitFamily(hourDigits) ?? 0x30;
    final minuteDigits = minutePart?.$2;
    var separator = minutePart?.$1;
    final String result;
    if (separator == null && hourDigits.length > 2) {
      result =
          '${hours.toString().padLeft(hourDigits.length - 2, '0')}'
          '${minutes.toString().padLeft(2, '0')}';
    } else {
      final showMinutes = separator != null || minutes != 0;
      separator ??= ':';
      final minuteWidth = minuteDigits?.length ?? 2;
      result =
          '${hours.toString().padLeft(hourDigits.length, '0')}'
          '${showMinutes ? '$separator${minutes.toString().padLeft(minuteWidth, '0')}' : ''}';
    }
    return '${gmt ? 'GMT' : ''}$sign${localizeDigits(result, familyZero)}';
  }
  final result =
      '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}';
  return '${gmt ? 'GMT' : ''}$sign$result';
}
