import 'package:checks/checks.dart';
import 'package:test/scaffolding.dart';
import 'package:xml/src/xpath/functions/date_time.dart';
import 'package:xml/xml.dart';
import 'package:xml/xpath.dart';

import '../helpers.dart';

final document = XmlDocument.parse('<r><a>1</a><b>2</b></r>');
final context = const XPathConfiguration.raw().context(document);

void main() {
  group('fn:adjust-dateTime-to-timezone', () {
    final dt = DateTime.utc(2020, 1, 1, 10, 0, 0);

    test('adjusts to UTC', () {
      check(
        fnAdjustDateTimeToTimezone(context, [
          seq(dt),
          seq(const XPathDuration.dayTime(0)),
        ]),
      ).isXPathSequence([XPathDateTime.fromDateTime(dt, 0)]);
    });

    test('adjusts to implicit (local) timezone', () {
      final result =
          fnAdjustDateTimeToTimezone(context, [seq(dt)]).first as XPathDateTime;
      check(result.timezoneOffsetMinutes)
          .equals(DateTime.now().timeZoneOffset.inMinutes);
    });

    test('returns empty for empty sequence', () {
      check(
        fnAdjustDateTimeToTimezone(context, [
          XPathSequence.empty,
          seq(const XPathDuration.dayTime(0)),
        ]),
      ).isXPathSequence(isEmpty);
    });

    test('adjusts to empty timezone (returns timezone-less)', () {
      check(fnAdjustDateTimeToTimezone(context, [seq(dt), XPathSequence.empty]))
          .isXPathSequence([const XPathDateTime(2020, 1, 1, 10, 0, 0)]);
    });

    test('throws exception for invalid offset', () {
      final now = DateTime.now();
      check(
        () => fnAdjustDateTimeToTimezone(context, [
          seq(now),
          seq(const XPathDuration.dayTime(54000000000)),
        ]),
      ).throws<XPathEvaluationException>();
    });

    test('throws exception for timezone with non-integral minutes', () {
      final now = DateTime.now();
      check(
        () => fnAdjustDateTimeToTimezone(context, [
          seq(now),
          seq(const XPathDuration.dayTime(1000)), // 1 ms
        ]),
      ).throws<XPathEvaluationException>();
    });

    test('returns null for out of bounds year', () {
      check(XPathDateTime.tryParseDate('-25252734927766555-06-07+02:00'))
          .isNull;
    });
  });

  group('fn:adjust-date-to-timezone', () {
    test('adjusts to implicit (local) timezone', () {
      const dt = XPathDateTime.date(2020, 1, 1, 0);
      final result =
          fnAdjustDateToTimezone(context, [seq(dt)]).first as XPathDateTime;
      check(result.timezoneOffsetMinutes)
          .equals(DateTime.now().timeZoneOffset.inMinutes);
    });
  });

  group('fn:adjust-time-to-timezone', () {
    test('adjusts to implicit (local) timezone', () {
      const dt = XPathDateTime.time(10, 0, 0, 0, 0, 0);
      final result =
          fnAdjustTimeToTimezone(context, [seq(dt)]).first as XPathDateTime;
      check(result.timezoneOffsetMinutes)
          .equals(DateTime.now().timeZoneOffset.inMinutes);
    });
  });

  group('fn:format-dateTime', () {
    final dt = DateTime.utc(2020, 1, 1, 12, 0, 0);

    test('formats date time', () {
      check(fnFormatDateTime(context, [seq(dt), seq('[Y]-[M]-[D]')]))
          .isXPathSequence(['2020-1-1']);
    });

    test('returns empty for empty sequence', () {
      check(fnFormatDateTime(context, [XPathSequence.empty, seq('[Y]')]))
          .isXPathSequence(isEmpty);
    });
  });

  group('fn:format-date', () {
    test('formats date', () {
      const dt = XPathDateTime.date(2020, 1, 1, 0);
      check(fnFormatDate(context, [seq(dt), seq('[Y]')]))
          .isXPathSequence(['2020']);
    });
  });

  group('fn:format-time', () {
    test('formats time', () {
      const dt = XPathDateTime.time(10, 30, 0, 0, 0, 0);
      check(fnFormatTime(context, [seq(dt), seq('[H]:[m]')]))
          .isXPathSequence(['10:30']);
    });
  });

  group('fn:dateTime', () {
    test('combines date and time', () {
      // Both args are timezone-less.
      check(
        (fnDateTime(context, [
                  seq(const XPathDateTime.date(2023, 10, 26)),
                  seq(const XPathDateTime.time(12, 30, 45)),
                ]).first
                as XPathDateTime)
            .toDateTime(),
      ).equals(DateTime(2023, 10, 26, 12, 30, 45));
    });

    test('returns empty if first argument is empty', () {
      check(
        fnDateTime(context, [
          XPathSequence.empty,
          seq(const XPathDateTime.time(12, 0, 0)),
        ]),
      ).isXPathSequence(isEmpty);
    });

    test('returns empty if second argument is empty', () {
      check(
        fnDateTime(context, [
          seq(const XPathDateTime.date(2023, 1, 1)),
          XPathSequence.empty,
        ]),
      ).isXPathSequence(isEmpty);
    });
  });

  group('fn:year-from-dateTime', () {
    test('returns year', () {
      check(fnYearFromDateTime(context, [seq(DateTime.utc(2023, 10, 26))]))
          .isXPathSequence([2023]);
    });

    test('returns empty for empty sequence', () {
      check(fnYearFromDateTime(context, [XPathSequence.empty]))
          .isXPathSequence(isEmpty);
    });
  });

  group('fn:month-from-dateTime', () {
    test('returns month', () {
      check(
        fnMonthFromDateTime(context, [
          seq(DateTime.utc(2023, 10, 26, 12, 30, 45)),
        ]),
      ).isXPathSequence([10]);
    });

    test('returns empty for empty sequence', () {
      check(fnMonthFromDateTime(context, [XPathSequence.empty]))
          .isXPathSequence(isEmpty);
    });
  });

  group('fn:day-from-dateTime', () {
    test('returns day', () {
      check(
        fnDayFromDateTime(context, [
          seq(DateTime.utc(2023, 10, 26, 12, 30, 45)),
        ]),
      ).isXPathSequence([26]);
    });

    test('returns empty for empty sequence', () {
      check(fnDayFromDateTime(context, [XPathSequence.empty]))
          .isXPathSequence(isEmpty);
    });
  });

  group('fn:hours-from-dateTime', () {
    test('returns hours', () {
      check(
        fnHoursFromDateTime(context, [
          seq(DateTime.utc(2023, 10, 26, 12, 30, 45)),
        ]),
      ).isXPathSequence([12]);
    });

    test('returns empty for empty sequence', () {
      check(fnHoursFromDateTime(context, [XPathSequence.empty]))
          .isXPathSequence(isEmpty);
    });
  });

  group('fn:minutes-from-dateTime', () {
    test('returns minutes', () {
      check(
        fnMinutesFromDateTime(context, [
          seq(DateTime.utc(2023, 10, 26, 12, 30, 45)),
        ]),
      ).isXPathSequence([30]);
    });

    test('returns empty for empty sequence', () {
      check(fnMinutesFromDateTime(context, [XPathSequence.empty]))
          .isXPathSequence(isEmpty);
    });
  });

  group('fn:seconds-from-dateTime', () {
    test('returns seconds', () {
      check(
        fnSecondsFromDateTime(context, [
          seq(DateTime.utc(2023, 10, 26, 12, 30, 45)),
        ]),
      ).isXPathSequence([45.0]);
    });

    test('returns empty for empty sequence', () {
      check(fnSecondsFromDateTime(context, [XPathSequence.empty]))
          .isXPathSequence(isEmpty);
    });
  });

  group('fn:timezone-from-dateTime', () {
    test('returns timezone', () {
      check(
        fnTimezoneFromDateTime(context, [
          seq(DateTime.utc(2023, 10, 26, 12, 30, 45)),
        ]),
      ).isXPathSequence([const XPathDuration.dayTime(0)]);
    });

    test('returns empty for empty sequence', () {
      check(fnTimezoneFromDateTime(context, [XPathSequence.empty]))
          .isXPathSequence(isEmpty);
    });
  });

  group('fn:year-from-date', () {
    test('returns year', () {
      check(
        fnYearFromDate(context, [
          seq(const XPathDateTime.date(2023, 10, 26, 0)),
        ]),
      ).isXPathSequence([2023]);
    });

    test('returns empty for empty sequence', () {
      check(fnYearFromDate(context, [XPathSequence.empty]))
          .isXPathSequence(isEmpty);
    });
  });

  group('fn:month-from-date', () {
    test('returns month', () {
      check(
        fnMonthFromDate(context, [
          seq(const XPathDateTime.date(2023, 10, 26, 0)),
        ]),
      ).isXPathSequence([10]);
    });

    test('returns empty for empty sequence', () {
      check(fnMonthFromDate(context, [XPathSequence.empty]))
          .isXPathSequence(isEmpty);
    });
  });

  group('fn:day-from-date', () {
    test('returns day', () {
      check(
        fnDayFromDate(context, [
          seq(const XPathDateTime.date(2023, 10, 26, 0)),
        ]),
      ).isXPathSequence([26]);
    });

    test('returns empty for empty sequence', () {
      check(fnDayFromDate(context, [XPathSequence.empty]))
          .isXPathSequence(isEmpty);
    });
  });

  group('fn:timezone-from-date', () {
    test('returns timezone', () {
      check(
        fnTimezoneFromDate(context, [
          seq(const XPathDateTime.date(2023, 10, 26, 0)),
        ]),
      ).isXPathSequence([const XPathDuration.dayTime(0)]);
    });

    test('returns empty for empty sequence', () {
      check(fnTimezoneFromDate(context, [XPathSequence.empty]))
          .isXPathSequence(isEmpty);
    });
  });

  group('fn:hours-from-time', () {
    test('returns hours', () {
      check(
        fnHoursFromTime(context, [
          seq(const XPathDateTime.time(12, 30, 45, 0, 0, 0)),
        ]),
      ).isXPathSequence([12]);
    });

    test('returns empty for empty sequence', () {
      check(fnHoursFromTime(context, [XPathSequence.empty]))
          .isXPathSequence(isEmpty);
    });
  });

  group('fn:minutes-from-time', () {
    test('returns minutes', () {
      check(
        fnMinutesFromTime(context, [
          seq(const XPathDateTime.time(12, 30, 45, 0, 0, 0)),
        ]),
      ).isXPathSequence([30]);
    });

    test('returns empty for empty sequence', () {
      check(fnMinutesFromTime(context, [XPathSequence.empty]))
          .isXPathSequence(isEmpty);
    });
  });

  group('fn:seconds-from-time', () {
    test('returns seconds', () {
      check(
        fnSecondsFromTime(context, [
          seq(const XPathDateTime.time(12, 30, 45, 0, 0, 0)),
        ]),
      ).isXPathSequence([45.0]);
    });

    test('returns empty for empty sequence', () {
      check(fnSecondsFromTime(context, [XPathSequence.empty]))
          .isXPathSequence(isEmpty);
    });
  });

  group('fn:timezone-from-time', () {
    test('returns timezone', () {
      check(
        fnTimezoneFromTime(context, [
          seq(const XPathDateTime.time(12, 30, 45, 0, 0, 0)),
        ]),
      ).isXPathSequence([const XPathDuration.dayTime(0)]);
    });

    test('returns empty for empty sequence', () {
      check(fnTimezoneFromTime(context, [XPathSequence.empty]))
          .isXPathSequence(isEmpty);
    });
  });

  group('fn:parse-ietf-date', () {
    test('returns empty for empty sequence', () {
      final result = fnParseIetfDate(context, [XPathSequence.empty]);
      check(result).isEmpty;
    });

    test('parses RFC 2822 format', () {
      final result = fnParseIetfDate(context, const [
        XPathSequence.single(XPathString('Wed, 20 Aug 2014 19:36:01 GMT')),
      ]);
      check(result.first.stringValue).equals('2014-08-20T19:36:01Z');
    });

    test('parses RFC 850 format', () {
      final result = fnParseIetfDate(context, const [
        XPathSequence.single(XPathString('Wednesday, 20-Aug-14 19:36:01 GMT')),
      ]);
      check(result.first.stringValue).equals('1914-08-20T19:36:01Z');
    });

    test('parses asctime format', () {
      final result = fnParseIetfDate(context, const [
        XPathSequence.single(XPathString('Wed Aug 20 19:36:01 2014')),
      ]);
      check(result.first.stringValue).equals('2014-08-20T19:36:01Z');
    });

    test('parses with timezone offset and comment', () {
      final result = fnParseIetfDate(context, const [
        XPathSequence.single(
          XPathString('Wed, 20 Aug 2014 14:36:01 -05:00 (EST)'),
        ),
      ]);
      check(result.first.stringValue).equals('2014-08-20T14:36:01-05:00');
    });

    test('keeps the timezone of the input', () {
      const examples = {
        'Wed Jun 06 11:54:45 EST 2013': '2013-06-06T11:54:45-05:00',
        'Wed, 6 Jun 94 07:29:35 +0500': '1994-06-06T07:29:35+05:00',
        'Wed, 06 Mar 2024 21:15:00 -0800': '2024-03-06T21:15:00-08:00',
        'Mon, 01 Jan 2024 03:00:00.25 +0530': '2024-01-01T03:00:00.25+05:30',
        'Sun, 31 Dec 2023 23:59:59 PST': '2023-12-31T23:59:59-08:00',
        'Sun, 31 Dec 2023 24:00:00 PST': '2024-01-01T00:00:00-08:00',
      };
      for (final MapEntry(:key, :value) in examples.entries) {
        final result = fnParseIetfDate(context, [
          XPathSequence.single(XPathString(key)),
        ]);
        check(because: key, result.first.stringValue).equals(value);
      }
    });

    test('components are those of the input', () {
      final document = XmlDocument.parse(
        '<item><pubDate>Wed, 06 Mar 2024 21:15:00 -0500</pubDate></item>',
      );
      String evaluate(String expression) =>
          document.xpathEvaluate(expression).single.stringValue;
      check(evaluate('day-from-dateTime(parse-ietf-date(//pubDate))'))
          .equals('6');
      check(evaluate('hours-from-dateTime(parse-ietf-date(//pubDate))'))
          .equals('21');
      check(evaluate('timezone-from-dateTime(parse-ietf-date(//pubDate))'))
          .equals('-PT5H');
    });

    test('handles 24:00:00 midnight rollover', () {
      final result = fnParseIetfDate(context, const [
        XPathSequence.single(XPathString('Aug 20 24:00:00 2014')),
      ]);
      check(result.first.stringValue).equals('2014-08-21T00:00:00Z');
    });

    test('throws for invalid input', () {
      check(
        () => fnParseIetfDate(context, const [
          XPathSequence.single(XPathString('invalid-date')),
        ]),
      ).throws<XPathEvaluationException>();
    });
  });

  group('fn:format-dateTime, fn:format-date, fn:format-time', () {
    final dt = XPathDateTime.tryParse('2021-05-20T12:30:00Z')!;
    final d = XPathDateTime.tryParseDate('2021-05-20')!;
    final t = XPathDateTime.tryParseTime('12:30:00')!;

    test('fn:format-dateTime with 2, 3, 4, 5 arguments', () {
      check(fnFormatDateTime(context, [seq(dt), seq('[Y0001]-[M01]-[D01]')]))
          .isXPathSequence(['2021-05-20']);
      check(fnFormatDateTime(context, [seq(dt), seq('[Y]'), seq('en')]))
          .isXPathSequence(['2021']);
      check(
        fnFormatDateTime(context, [seq(dt), seq('[Y]'), seq('en'), seq('AD')]),
      ).isXPathSequence(['2021']);
      check(
        fnFormatDateTime(context, [
          seq(dt),
          seq('[Y]'),
          seq('en'),
          seq('AD'),
          seq('US'),
        ]),
      ).isXPathSequence(['2021']);
      check(fnFormatDateTime(context, [XPathSequence.empty, seq('[Y]')]))
          .isXPathSequence(isEmpty);
    });

    test('fn:format-date with 2, 3, 4, 5 arguments', () {
      check(fnFormatDate(context, [seq(d), seq('[Y0001]-[M01]-[D01]')]))
          .isXPathSequence(['2021-05-20']);
      check(fnFormatDate(context, [seq(d), seq('[Y]'), seq('en')]))
          .isXPathSequence(['2021']);
      check(fnFormatDate(context, [seq(d), seq('[Y]'), seq('en'), seq('AD')]))
          .isXPathSequence(['2021']);
      check(
        fnFormatDate(context, [
          seq(d),
          seq('[Y]'),
          seq('en'),
          seq('AD'),
          seq('US'),
        ]),
      ).isXPathSequence(['2021']);
      check(fnFormatDate(context, [XPathSequence.empty, seq('[Y]')]))
          .isXPathSequence(isEmpty);
    });

    test('fn:format-time with 2, 3, 4, 5 arguments', () {
      check(fnFormatTime(context, [seq(t), seq('[H01]:[m01]:[s01]')]))
          .isXPathSequence(['12:30:00']);
      check(fnFormatTime(context, [seq(t), seq('[H]'), seq('en')]))
          .isXPathSequence(['12']);
      check(fnFormatTime(context, [seq(t), seq('[H]'), seq('en'), seq('AD')]))
          .isXPathSequence(['12']);
      check(
        fnFormatTime(context, [
          seq(t),
          seq('[H]'),
          seq('en'),
          seq('AD'),
          seq('US'),
        ]),
      ).isXPathSequence(['12']);
      check(fnFormatTime(context, [XPathSequence.empty, seq('[H]')]))
          .isXPathSequence(isEmpty);
    });
  });

  group('date and time pictures', () {
    final values = {
      'd': XPathDateTime.tryParseDate('2002-12-31')!,
      't': XPathDateTime.tryParseTime('15:58:05.5+05:30')!,
      'u': XPathDateTime.tryParseDate('2002-01-01Z')!,
      'n': XPathDateTime.tryParseTime('00:00:00')!,
    };
    for (final (name, picture, expected) in const [
      ('d', '[D01]/[M01]/[Y0001]', '31/12/2002'),
      ('d', '[MNn] [D1o], [Y]', 'December 31st, 2002'),
      ('d', '[MN,3-3] [D] [FNn,*-3]', 'DEC 31 Tue'),
      ('d', '[d] [W] [w] [F1] [Y,2-2] [YI]', '365 1 1 2 02 MMII'),
      ('d', '[[[Y]]] [E]', '[2002] ad'),
      ('d', '[Dwo] [Dw] [DW]', 'thirty-first thirty-one THIRTY-ONE'),
      ('t', '[h]:[m01] [PN]', '3:58 PM'),
      ('t', '[H]-[m]-[s]-[f]-[f001]', '15-58-05-5-500'),
      (
        't',
        '[H01][m01] [Z] [z] [ZZ] [Z0000]',
        '1558 +05:30 GMT+05:30 +05:30 +0530',
      ),
      ('u', '[Z][Z0t] [ZZ]|[z0]', '+00:00Z Z|GMT+0'),
      ('u', '[Zt]', 'Z'),
      ('u', '[Z01o(t)]', '+00'),
      ('d', '[D1o(st)]', '31st'),
      ('d', '[Y#\u00A0##0]', '2\u00A0002'),
      ('t', '[Z01:1]', '+05:30'),
      ('t', '[Z0]', '+5:30'),
      ('n', '[H]:[m][Z]', '0:00'),
      ('d', '[Y9;999]', '2;002'),
      ('d', '[Y๐๑]', '๐๒'),
      ('d', '[CN]', 'ISO'),
      ('d', '[Yw,2-2]', 'two thousand and two'),
      ('d', '[Y๐,4]', '๒๐๐๒'),
      ('d', '[Y1ot]', '2002nd'),
      ('t', '[f๐๐๑]', '๕๐๐'),
      ('t', '[fi]', '5'),
      ('t', '[Z๐๑:๐๑]', '+๐๕:๓๐'),
    ]) {
      test(picture, () {
        final format = switch (name) {
          'd' || 'u' => fnFormatDate,
          _ => fnFormatTime,
        };
        check(format(context, [seq(values[name]), seq(picture)]))
            .isXPathSequence([expected]);
      });
    }

    test('rejects invalid pictures and missing components', () {
      for (final (picture, code) in const [
        ('[Y', XPathErrorCode.FOFD1340),
        ('Y]', XPathErrorCode.FOFD1340),
        ('[]', XPathErrorCode.FOFD1340),
        ('[q]', XPathErrorCode.FOFD1340),
        ('[Y,3-2]', XPathErrorCode.FOFD1340),
        ('[Y,x]', XPathErrorCode.FOFD1340),
        ('[Y0#]', XPathErrorCode.FOFD1340),
        ('[H]', XPathErrorCode.FOFD1350),
      ]) {
        check(() => fnFormatDate(context, [seq(values['d']), seq(picture)]))
            .throws<XPathEvaluationException>()
            .which(isXPathEvaluationException(errorCode: code));
      }
      for (final picture in [
        '[f#]',
        '[f1x]',
        '[f0\u0660]',
        '[Za]',
        '[z#0]',
        '[Z0\u0660:01]',
        '[Z01:\u0660\u0661]',
        '[Z01t01]',
      ]) {
        check(() => fnFormatTime(context, [seq(values['t']), seq(picture)]))
            .throws<XPathEvaluationException>()
            .which(
              isXPathEvaluationException(errorCode: XPathErrorCode.FOFD1340),
            );
      }
    });

    test('rejects arguments of the wrong type or cardinality', () {
      for (final (function, value, picture) in [
        (fnFormatDateTime, seq(values['d']), seq('[Y]')),
        (fnFormatDate, seq(values['t']), seq('[Y]')),
        (fnFormatTime, seq(values['d']), seq('[H]')),
        (fnFormatDate, seq('2002-12-31'), seq('[Y]')),
        (fnFormatDate, XPathSequence([values['d']!, values['d']!]), seq('[Y]')),
        (fnFormatDate, seq(values['d']), seq(1)),
        (fnFormatDate, seq(values['d']), XPathSequence.empty),
        (fnFormatDate, XPathSequence.empty, seq(1)),
      ]) {
        check(() => function(context, [value, picture]))
            .throws<XPathEvaluationException>()
            .which(
              isXPathEvaluationException(errorCode: XPathErrorCode.XPTY0004),
            );
      }
      for (final args in [
        [seq(values['d']), seq('[Y]'), seq(1)],
        [seq(values['d']), seq('[Y]'), seq('en'), seq(1)],
        [seq(values['d']), seq('[Y]'), seq('en'), seq('ISO'), seq(1)],
      ]) {
        check(() => fnFormatDate(context, args))
            .throws<XPathEvaluationException>()
            .which(
              isXPathEvaluationException(errorCode: XPathErrorCode.XPTY0004),
            );
      }
      check(
        fnFormatDate(context, [
          seq(values['d']),
          seq('[Y]'),
          XPathSequence.empty,
          XPathSequence.empty,
          XPathSequence.empty,
        ]),
      ).isXPathSequence(['2002']);
    });

    test('casts untyped atomic values', () {
      for (final (function, text, picture, expected) in [
        (fnFormatDateTime, '2002-12-31T15:58:05', '[D]/[H]', '31/15'),
        (fnFormatDate, '2002-12-31', '[D]', '31'),
        (fnFormatTime, '15:58:05', '[H]', '15'),
      ]) {
        check(function(context, [seq(XPathUntypedAtomic(text)), seq(picture)]))
            .isXPathSequence([expected]);
      }
      check(
        () => fnFormatDate(context, [
          seq(const XPathUntypedAtomic('no')),
          seq('[Y]'),
        ]),
      ).throws<XPathEvaluationException>().which(
        isXPathEvaluationException(errorCode: XPathErrorCode.FORG0001),
      );
    });
  });

  group('fn:dateTime and adjust-to-timezone edge cases', () {
    test('fn:dateTime throws FORG0008 on conflicting timezones', () {
      check(
        () => fnDateTime(context, [
          seq(const XPathDateTime.date(2020, 1, 1, 60)),
          seq(const XPathDateTime.time(10, 0, 0, 0, 0, 120)),
        ]),
      ).throws<XPathEvaluationException>().which(
        isXPathEvaluationException(errorCode: XPathErrorCode.FORG0008),
      );
    });

    test('fn:adjust-date-to-timezone and fn:adjust-time-to-timezone with 2 arguments', () {
      final adjustedDate = fnAdjustDateToTimezone(context, [
        seq(const XPathDateTime.date(2020, 1, 1)),
        seq(const XPathDuration.dayTime(0)),
      ]);
      check(adjustedDate.first.stringValue).equals('2020-01-01Z');

      final adjustedTime = fnAdjustTimeToTimezone(context, [
        seq(const XPathDateTime.time(10, 0, 0)),
        seq(const XPathDuration.dayTime(0)),
      ]);
      check(adjustedTime.first.stringValue).equals('10:00:00Z');
    });
  });

  group('fn:parse-ietf-date edge cases', () {
    test('handles fractional seconds, leap and non-leap February', () {
      final res = fnParseIetfDate(context, [
        seq('Wed, 06 Jun 1994 07:29:35.123 GMT'),
      ]);
      check(res.first.stringValue).contains('.123');

      final nonLeap = fnParseIetfDate(context, [
        seq('Sun, 28 Feb 1993 07:29:35 GMT'),
      ]);
      check(nonLeap.first.stringValue).contains('1993-02-28');

      final leap = fnParseIetfDate(context, [
        seq('Thu, 29 Feb 1996 07:29:35 GMT'),
      ]);
      check(leap.first.stringValue).contains('1996-02-29');
    });

    test('throws FORG0010 on empty or invalid inputs', () {
      void expectIetfError(String dateStr) {
        check(() => fnParseIetfDate(context, [seq(dateStr)]))
            .throws<XPathEvaluationException>()
            .which(
              isXPathEvaluationException(errorCode: XPathErrorCode.FORG0010),
            );
      }

      expectIetfError('');
      expectIetfError('Wed, 06 Foo 1994 07:29:35 GMT');
      expectIetfError('Wed, 06 Jun 1994 07:29:35 +1500');
      expectIetfError('Wed, 06 Jun 1994 07:29:35 +0000 (BAD)');
      expectIetfError('Wed, 06 Jun 1994 07:29:35 UNK');
      expectIetfError('Wed, 31 Apr 1994 07:29:35 GMT');
      expectIetfError('Wed, 06 Jun 1994 25:00:00 GMT');
    });
  });
}
