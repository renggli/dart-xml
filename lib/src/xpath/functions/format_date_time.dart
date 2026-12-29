import '../exceptions/error_code.dart';
import '../exceptions/evaluation_exception.dart';
import '../xdm/atomic/date_time.dart';
import '../xdm/atomic/string.dart';
import '../xdm/sequence.dart';
import '../xdm/types.dart';
import 'format_integer.dart';

/// Implements `fn:format-date`, `fn:format-time` and `fn:format-dateTime`.
///
/// Only English names and the ISO calendar are supported, so the language,
/// calendar and place arguments do not change the result.
XPathSequence formatDateTime(
  XPathSequence value,
  XPathSequence picture,
  XPathType type,
) {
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
  final pictures = picture.atomize().toList();
  if (pictures.length != 1 ||
      (pictures.first is! XPathString &&
          pictures.first is! XPathUntypedAtomic)) {
    throw _typeError('a single xs:string picture');
  }
  return XPathSequence.single(
    XPathString(_format(item, pictures.first.stringValue)),
  );
}

XPathEvaluationException _typeError(String expected) =>
    XPathEvaluationException(XPathErrorCode.XPTY0004, 'Expected $expected');

XPathEvaluationException _invalid(String picture) => XPathEvaluationException(
  XPathErrorCode.FOFD1340,
  'Invalid date/time picture: $picture',
);

// A literal `[[` or `]]`, a variable marker, or an unmatched bracket.
final _markerPattern = RegExp(r'\[\[|\]\]|\[([^\[\]]*)\]|[\[\]]');

String _format(XPathDateTime value, String picture) =>
    picture.replaceAllMapped(_markerPattern, (match) {
      final text = match[0]!;
      if (text == '[[') return '[';
      if (text == ']]') return ']';
      final marker = match[1]?.replaceAll(RegExp(r'\s'), '');
      if (marker == null || marker.isEmpty) throw _invalid(picture);
      return _formatMarker(value, marker, picture);
    });

final _digitPattern = RegExp(r'\p{Nd}', unicode: true);
final _digitSignPattern = RegExp(r'[\p{Nd}#]', unicode: true);
final _numberPattern = RegExp(r'^\p{Nd}+$', unicode: true);
final _fractionPattern = RegExp(r'^\p{Nd}+#*$', unicode: true);
final _timezonePattern = RegExp(
  r'^(\p{Nd}+)(?:([^\p{L}\p{N}])(\p{Nd}+))?$',
  unicode: true,
);
// An ordinal or cardinal marker, an alphabetic or traditional one, or both.
final _modifierPattern = RegExp(r'^(.+?)([co][at]?|[at][co]?)$');
final _widthPattern = RegExp(r'^(\*|\d+)(?:-(\*|\d+))?$');

String _formatMarker(XPathDateTime value, String marker, String picture) {
  final component = marker[0];
  var presentation = marker.substring(1);
  int? minWidth, maxWidth;
  final comma = presentation.lastIndexOf(',');
  if (comma >= 0) {
    final widths = _widthPattern.firstMatch(presentation.substring(comma + 1));
    if (widths == null) throw _invalid(picture);
    minWidth = int.tryParse(widths[1]!);
    maxWidth = int.tryParse(widths[2] ?? '');
    if (minWidth == 0 ||
        maxWidth == 0 ||
        (minWidth != null && maxWidth != null && minWidth > maxWidth)) {
      throw _invalid(picture);
    }
    presentation = presentation.substring(0, comma);
  }
  // The second presentation modifier: ordinal, cardinal, or traditional.
  var ordinal = false;
  if (_modifierPattern.firstMatch(presentation) case final match?) {
    presentation = match[1]!;
    ordinal = match[2]!.contains('o');
  }
  if (presentation.isEmpty) {
    presentation = switch (component) {
      'F' || 'P' || 'C' || 'E' => 'n',
      'm' || 's' => '01',
      'Z' || 'z' => '01:01',
      _ => '1',
    };
  }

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
            traditional: marker.substring(1).contains('t'),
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
      if (!_digitSignPattern.hasMatch(presentation)) presentation = '1';
      if (!_fractionPattern.hasMatch(presentation)) throw _invalid(picture);
      final micros = value.millisecond * 1000 + value.microsecond;
      var digits = micros.toString().padLeft(6, '0');
      // A single digit does not limit the precision, several digits do.
      final count = _digitPattern.allMatches(presentation).length;
      final optional = '#'.allMatches(presentation).length;
      final min = minWidth ?? (count > 1 ? count : 1);
      final max = maxWidth ?? (count + optional > 1 ? count + optional : null);
      if (max != null && max < digits.length) {
        digits = digits.substring(0, max);
      }
      while (digits.length > min && digits.endsWith('0')) {
        digits = digits.substring(0, digits.length - 1);
      }
      return _toFamily(digits.padRight(min, '0'), presentation);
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
  if (component == 'Y' && _digitPattern.hasMatch(presentation)) {
    // A width limit keeps only the lowest digits of the year.
    final digits = _digitSignPattern.allMatches(presentation).length;
    final width = maxWidth ?? (digits > 1 ? digits : null);
    if (width != null && width < number.toString().length) {
      number = int.parse(
        number.toString().substring(number.toString().length - width),
      );
    }
  }
  if (minWidth != null && _numberPattern.hasMatch(presentation)) {
    presentation = presentation.padLeft(minWidth, _toFamily('0', presentation));
  }
  try {
    // The separator is always added, so a `;` in the pattern stays a grouping
    // separator.
    return formatIntegerPicture(
      BigInt.from(number),
      '$presentation;${ordinal ? 'o' : ''}',
    );
  } on XPathEvaluationException {
    throw _invalid(picture);
  }
}

/// Writes the ASCII [digits] in the digit family of the first digit of
/// [pattern].
String _toFamily(String digits, String pattern) {
  final zero = digitFamilyZero(
    _digitPattern.stringMatch(pattern)!.runes.single,
  )!;
  return String.fromCharCodes(
    digits.codeUnits.map((c) => c >= 0x30 && c <= 0x39 ? zero + c - 0x30 : c),
  );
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
  final parts = _timezonePattern.firstMatch(presentation);
  // Timezone names are not supported and fall back to the numeric form.
  if (parts == null && !const ['Z', 'N', 'n', 'Nn'].contains(presentation)) {
    return null;
  }
  if (offset == null) return military ? 'J' : '';
  if (military && offset % 60 == 0 && offset.abs() <= 12 * 60) {
    const zones = 'YXWVUTSRQPONZABCDEFGHIKLM';
    return zones[offset ~/ 60 + 12];
  }
  if (offset == 0 && traditional) return 'Z';
  final sign = offset < 0 ? '-' : '+';
  final hours = offset.abs() ~/ 60;
  final minutes = offset.abs() % 60;
  final hourDigits = parts?[1] ?? '01';
  var separator = parts == null ? ':' : parts[2];
  final String result;
  if (parts != null && separator == null && hourDigits.length > 2) {
    result =
        '${hours.toString().padLeft(hourDigits.length - 2, '0')}'
        '${minutes.toString().padLeft(2, '0')}';
  } else {
    final showMinutes = separator != null || minutes != 0;
    separator ??= ':';
    result =
        '${hours.toString().padLeft(hourDigits.length, '0')}'
        '${showMinutes ? '$separator${minutes.toString().padLeft(2, '0')}' : ''}';
  }
  return '${gmt ? 'GMT' : ''}$sign'
      '${parts == null ? result : _toFamily(result, hourDigits)}';
}
