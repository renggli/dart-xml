import 'package:checks/checks.dart';
import 'package:test/scaffolding.dart';
import 'package:xml/src/xpath/operators/date_time.dart';
import 'package:xml/src/xpath/xdm/types.dart';
import 'package:xml/xpath.dart';

XPathSequence seq(XPathItem value) => XPathSequence.single(value);

void main() {
  // Reference values.
  final dt1 = XPathDateTime.fromDateTime(
    DateTime.utc(2023, 10, 26, 12, 30, 45),
    0,
  );
  final dt2 = XPathDateTime.fromDateTime(
    DateTime.utc(2023, 10, 27, 12, 30, 45),
    0,
  );
  const dtd1 = XPathDuration.dayTime(86400000000);
  const ymd1 = XPathDuration.yearMonth(1); // 1 month
  const date1 = XPathDateTime.date(2020, 1, 1, 0);
  final time1 = XPathDateTime.time(
    12,
    0,
    0,
    0,
    0,
    DateTime(1970, 1, 1, 12, 0, 0).timeZoneOffset.inMinutes,
  );

  group('opSubtractDateTimes', () {
    test('subtract', () {
      check(opSubtractDateTimes(seq(dt2), seq(dt1)).first)
          .equals(const XPathDuration.dayTime(86400000000));
    });
    test('empty left', () {
      check(opSubtractDateTimes(XPathSequence.empty, seq(dt1))).isEmpty;
    });
    test('empty right', () {
      check(opSubtractDateTimes(seq(dt1), XPathSequence.empty)).isEmpty;
    });
  });

  group('opAddDurationToDateTime', () {
    test('add dayTime duration', () {
      check(opAddDurationToDateTime(seq(dt1), seq(dtd1)).first).equals(dt2);
    });
    test('empty sequence left', () {
      check(opAddDurationToDateTime(XPathSequence.empty, seq(dtd1))).isEmpty;
    });
    test('empty sequence right', () {
      check(opAddDurationToDateTime(seq(dt1), XPathSequence.empty)).isEmpty;
    });
  });

  group('opSubtractDurationFromDateTime', () {
    test('subtract dayTime duration', () {
      check(opSubtractDurationFromDateTime(seq(dt2), seq(dtd1)).first)
          .equals(dt1);
    });
    test('empty sequence left', () {
      check(opSubtractDurationFromDateTime(XPathSequence.empty, seq(dtd1)))
          .isEmpty;
    });
    test('empty sequence right', () {
      check(opSubtractDurationFromDateTime(seq(dt1), XPathSequence.empty))
          .isEmpty;
    });
    test('subtract duration returns dateTime without DST or offset shift', () {
      final dst = XPathDateTime.tryParse('2000-10-30T11:12:00')!;
      final dur = XPathDuration.tryParseDayTime('P3DT1H15M')!;
      check(opSubtractDurationFromDateTime(seq(dst), seq(dur)).first.toString())
          .equals('2000-10-27T09:57:00');

      final zoned = XPathDateTime.tryParse('2000-10-30T11:12:00+02:00')!;
      check(
        opSubtractDurationFromDateTime(seq(zoned), seq(dur)).first.toString(),
      ).equals('2000-10-27T09:57:00+02:00');
    });
  });

  group('opSubtractDates', () {
    test('subtract', () {
      const d1 = XPathDateTime.date(2021, 1, 1, 0);
      const d2 = XPathDateTime.date(2020, 1, 1, 0);
      final result = opSubtractDates(seq(d1), seq(d2)).first;
      check(result).isA<XPathDuration>();
      check((result as XPathDuration).type).equals(xsDayTimeDuration);

      const dst1 = XPathDateTime.date(1999, 7, 19);
      const dst2 = XPathDateTime.date(1969, 11, 30);
      check(opSubtractDates(seq(dst1), seq(dst2)).first).equals(
        const XPathDuration.dayTime(10823 * Duration.microsecondsPerDay),
      );
    });
  });

  group('opSubtractTimes', () {
    test('subtract', () {
      final t1 = XPathDateTime.time(
        12,
        0,
        0,
        0,
        0,
        DateTime(1970, 1, 1, 12, 0, 0).timeZoneOffset.inMinutes,
      );
      final t2 = XPathDateTime.time(
        10,
        0,
        0,
        0,
        0,
        DateTime(1970, 1, 1, 10, 0, 0).timeZoneOffset.inMinutes,
      );
      final result = opSubtractTimes(seq(t1), seq(t2)).first;
      check(result).isA<XPathDuration>();
      check((result as XPathDuration).type).equals(xsDayTimeDuration);
    });
  });

  group('opAddYearMonthDurationToDate', () {
    test('add duration returns date', () {
      final result = opAddYearMonthDurationToDate(seq(date1), seq(ymd1));
      check(result.first).isA<XPathDateTime>();
      check((result.first as XPathDateTime).type).equals(xsDate);
    });
  });

  group('opAddDayTimeDurationToDate', () {
    test('add duration returns date', () {
      final result = opAddDayTimeDurationToDate(seq(date1), seq(dtd1));
      check(result.first).isA<XPathDateTime>();
      check((result.first as XPathDateTime).type).equals(xsDate);
    });
    test('add duration preserves non-zero timezone offset', () {
      const zonedDate = XPathDateTime.date(2020, 1, 1, 120);
      check(
        opAddYearMonthDurationToDate(
          seq(zonedDate),
          seq(ymd1),
        ).first.toString(),
      ).equals('2020-02-01+02:00');
      check(
        opAddDayTimeDurationToDate(seq(zonedDate), seq(dtd1)).first.toString(),
      ).equals('2020-01-02+02:00');
    });
  });

  group('opSubtractYearMonthDurationFromDate', () {
    test('subtract duration returns date', () {
      final result = opSubtractYearMonthDurationFromDate(seq(date1), seq(ymd1));
      check(result.first).isA<XPathDateTime>();
      check((result.first as XPathDateTime).type).equals(xsDate);
    });
  });

  group('opSubtractDayTimeDurationFromDate', () {
    test('subtract duration returns date', () {
      final result = opSubtractDayTimeDurationFromDate(seq(date1), seq(dtd1));
      check(result.first).isA<XPathDateTime>();
      check((result.first as XPathDateTime).type).equals(xsDate);
    });
  });

  group('opAddDayTimeDurationToTime', () {
    test('add duration returns time', () {
      final result = opAddDayTimeDurationToTime(seq(time1), seq(dtd1));
      check(result.first).isA<XPathDateTime>();
      check((result.first as XPathDateTime).type).equals(xsTime);
    });
    test('add duration preserves non-zero timezone offset', () {
      const zonedTime = XPathDateTime.time(12, 0, 0, 0, 0, 120);
      const twoHours = XPathDuration.dayTime(2 * Duration.microsecondsPerHour);
      check(
        opAddDayTimeDurationToTime(
          seq(zonedTime),
          seq(twoHours),
        ).first.toString(),
      ).equals('14:00:00+02:00');
    });
  });

  group('opSubtractDayTimeDurationFromTime', () {
    test('subtract duration returns time', () {
      final result = opSubtractDayTimeDurationFromTime(seq(time1), seq(dtd1));
      check(result.first).isA<XPathDateTime>();
      check((result.first as XPathDateTime).type).equals(xsTime);
    });
  });
}
