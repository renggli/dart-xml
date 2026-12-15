import 'package:checks/checks.dart';
import 'package:test/scaffolding.dart';
import 'package:xml/src/xpath/xdm/types.dart';
import 'package:xml/xml.dart';
import 'package:xml/xpath.dart';

import '../../../utils/checks.dart';

final document = XmlDocument.parse('<r/>');
final context = const XPathConfiguration.raw().context(document);

void main() {
  group('XPathMap', () {
    test('construction and basic properties', () {
      final map = XPathMap({
        const XPathString('a'): XPathSequence.single(XPathInteger.fromInt(1)),
        const XPathString('b'): XPathSequence.single(XPathInteger.fromInt(2)),
      });
      check(map.type).equals(xsMap);
      check(map.arity).equals(1);
      check(map.length).equals(2);
      check(map.isEmpty).isFalse;
      check(map.isNotEmpty).isTrue;
      check(map.keys.map((k) => k.stringValue).toSet()).deepEquals({'a', 'b'});
      check(map.get(const XPathString('a'))).isNotNull().isXPathSequence([1]);
      check(map.get(const XPathString('missing'))).isNull;
      check(map.toString()).contains('a: (1)');
    });

    test('empty map', () {
      const map = XPathMap.empty;
      check(map.isEmpty).isTrue;
      check(map.length).equals(0);
      check(map.toString()).equals('map{}');
    });

    test('callable as function with key lookup', () {
      final map = XPathMap({
        const XPathString('name'): const XPathSequence.single(
          XPathString('Antigravity'),
        ),
        XPathInteger.fromInt(10): const XPathSequence.single(
          XPathString('ten'),
        ),
      });

      check(map(context, [const XPathSequence.single(XPathString('name'))]))
          .isXPathSequence(['Antigravity']);
      check(map(context, [XPathSequence.single(XPathInteger.fromInt(10))]))
          .isXPathSequence(['ten']);
      check(
        map(context, [const XPathSequence.single(XPathString('not-found'))]),
      ).isXPathSequence(isEmpty);

      check(() => map(context, [XPathSequence.empty]))
          .throws<XPathEvaluationException>()
          .which(isXPathEvaluationException());
      check(() => map(context, []))
          .throws<XPathEvaluationException>()
          .which(isXPathEvaluationException());
      check(
        () => map(context, [
          const XPathSequence.single(XPathString('a')),
          const XPathSequence.single(XPathString('b')),
        ]),
      ).throws<XPathEvaluationException>().which(isXPathEvaluationException());

      check(
        map(context, [const XPathSequence.single(XPathUntypedAtomic('name'))]),
      ).isXPathSequence(['Antigravity']);
      check(
        () => map(context, [
          XPathSequence([
            const XPathString('name'),
            const XPathString('other'),
          ]),
        ]),
      ).throws<XPathEvaluationException>().which(
        isXPathEvaluationException(errorCode: XPathErrorCode.XPTY0004),
      );
    });

    test('sameKey logic for numeric equivalence and NaN', () {
      check(XPathMap.sameKey(XPathInteger.fromInt(1), const XPathDouble(1.0)))
          .isTrue;
      check(
        XPathMap.sameKey(
          const XPathDouble(double.nan),
          const XPathDouble(double.nan),
        ),
      ).isTrue;
      check(XPathMap.sameKey(const XPathString('x'), const XPathString('x')))
          .isTrue;
      check(XPathMap.sameKey(const XPathString('x'), const XPathString('y')))
          .isFalse;

      // Exact precision above 2^53 and between double/decimal
      final pow53 = XPathInteger(BigInt.from(1) << 53);
      final pow53Plus1 = XPathInteger((BigInt.from(1) << 53) + BigInt.one);
      const pow53Dbl = XPathDouble(9007199254740992.0);
      check(XPathMap.sameKey(pow53, pow53Plus1)).isFalse;
      check(XPathMap.sameKey(pow53, pow53Dbl)).isTrue;
      check(XPathMap.sameKey(pow53Dbl, pow53)).isTrue;
      check(XPathMap.sameKey(pow53Plus1, pow53Dbl)).isFalse;
      check(XPathMap.sameKey(pow53Dbl, pow53Plus1)).isFalse;
      check(XPathMap.sameKey(XPathDecimal.parse('1.5'), const XPathDouble(1.5)))
          .isTrue;
      check(
        XPathMap.sameKey(const XPathDouble(-1.5), XPathDecimal.parse('-1.5')),
      ).isTrue;
      check(XPathMap.sameKey(XPathDecimal.zero, const XPathDouble(-0.0)))
          .isTrue;
      check(XPathMap.sameKey(XPathDecimal.parse('1.1'), const XPathDouble(1.1)))
          .isFalse;
      check(
        XPathMap.sameKey(
          const XPathDouble(double.nan),
          const XPathDouble(double.nan),
        ),
      ).isTrue;
      final nan1 = XPathDouble(double.parse('NaN'));
      final nan2 = XPathDouble(double.parse('NaN'));
      check(XPathMap.sameKey(nan1, nan2)).isTrue;
      check(XPathMap.sameKey(nan1, const XPathDouble(1.0))).isFalse;
      check(XPathMap.sameKey(const XPathDouble(double.nan), XPathInteger.zero))
          .isFalse;
      check(
        document.xpathEvaluate(
          "map:size(map{9007199254740992: 'a', 9007199254740993: 'b'})",
        ),
      ).isXPathSequence([2]);

      // Exact decimal/double equivalence at scale >= 19 and >= 309
      final decNeg19 = XPathDecimal.parse('0.0000019073486328125');
      const dblNeg19 = XPathDouble(1.9073486328125e-6);
      check(XPathMap.sameKey(decNeg19, dblNeg19)).isTrue;
      check(XPathMap.keyHashCode(decNeg19))
          .equals(XPathMap.keyHashCode(dblNeg19));
      check(
        () => document.xpathEvaluate(
          'map{0.0000019073486328125: 1, 1.9073486328125e-6: 2}',
        ),
      ).throws<XPathEvaluationException>().which(
        isXPathEvaluationException(errorCode: XPathErrorCode.XQDY0137),
      );

      final decNeg310 = XPathDecimal(BigInt.from(5).pow(310), 310);
      const dblNeg310 = XPathDouble(4.794036587204811e-94);
      check(XPathMap.sameKey(decNeg310, dblNeg310)).isTrue;
      check(XPathMap.keyHashCode(decNeg310))
          .equals(XPathMap.keyHashCode(dblNeg310));
      final highScaleEntries = XPathMap.createEntries()
        ..[decNeg310] = const XPathSequence.single(XPathString('a'))
        ..[dblNeg310] = const XPathSequence.single(XPathString('b'));
      check(highScaleEntries).length.equals(1);

      // Mixed integer/double hits and misses
      final numericMap = XPathMap(
        XPathMap.createEntries({
          XPathInteger.fromInt(0): const XPathSequence.single(
            XPathString('zero'),
          ),
          XPathInteger.fromInt(42): const XPathSequence.single(
            XPathString('forty-two'),
          ),
          pow53Plus1: const XPathSequence.single(XPathString('big')),
        }),
      );
      check(numericMap.get(const XPathDouble(-0.0)))
          .isNotNull()
          .isXPathSequence(['zero']);
      check(numericMap.get(const XPathDouble(42.0)))
          .isNotNull()
          .isXPathSequence(['forty-two']);
      check(numericMap.get(const XPathDouble(42.5))).isNull;
      check(numericMap.get(const XPathDouble(99.0))).isNull;
      check(numericMap.get(pow53Dbl)).isNull;

      // Temporal keys distinguish timezone presence per XPath 3.1 op:same-key
      final withTz = XPathDateTime.tryParse('2021-01-01T12:00:00Z')!;
      final withOtherTz = XPathDateTime.tryParse('2021-01-01T14:00:00+02:00')!;
      final withoutTz = XPathDateTime.tryParse('2021-01-01T12:00:00')!;
      check(XPathMap.sameKey(withTz, withOtherTz)).isTrue;
      check(XPathMap.keyHashCode(withTz))
          .equals(XPathMap.keyHashCode(withOtherTz));
      check(XPathMap.sameKey(withTz, withoutTz)).isFalse;
      check(
        document.xpathEvaluate(
          'map:get(map{current-dateTime(): 100, adjust-dateTime-to-timezone(current-dateTime(), ()): 101}, current-dateTime())',
        ),
      ).isXPathSequence([100]);
    });

    test('keyHashCode is consistent with sameKey', () {
      final i1 = XPathInteger.fromInt(1);
      const d1 = XPathDouble(1.0);
      final dec1 = XPathDecimal.parse('1.0');
      check(XPathMap.keyHashCode(i1)).equals(XPathMap.keyHashCode(d1));
      check(XPathMap.keyHashCode(i1)).equals(XPathMap.keyHashCode(dec1));
      check(XPathMap.keyHashCode(const XPathDouble(double.nan)))
          .equals(XPathMap.keyHashCode(const XPathDouble(double.nan)));
    });

    test('createEntries creates a hash map adhering to sameKey', () {
      final entries = XPathMap.createEntries();
      entries[XPathInteger.fromInt(1)] = const XPathSequence.single(
        XPathString('one'),
      );
      entries[const XPathDouble(double.nan)] = const XPathSequence.single(
        XPathString('nan'),
      );

      check(entries[const XPathDouble(1.0)])
          .isNotNull()
          .isXPathSequence(['one']);
      check(entries[XPathDecimal.parse('1.0')])
          .isNotNull()
          .isXPathSequence(['one']);
      check(entries[const XPathDouble(double.nan)])
          .isNotNull()
          .isXPathSequence(['nan']);

      final map = XPathMap(entries);
      check(map.get(XPathDecimal.parse('1.0')))
          .isNotNull()
          .isXPathSequence(['one']);
      check(map.get(const XPathDouble(double.nan)))
          .isNotNull()
          .isXPathSequence(['nan']);
    });

    test('equality and hashCode', () {
      final m1 = XPathMap({
        const XPathString('k'): XPathSequence.single(XPathInteger.fromInt(1)),
      });
      final m2 = XPathMap({
        const XPathString('k'): XPathSequence.single(XPathInteger.fromInt(1)),
      });
      final m3 = XPathMap({
        const XPathString('k'): XPathSequence.single(XPathInteger.fromInt(2)),
      });
      const m4 = XPathMap({});

      check(m1).equals(m2);
      check(m1.hashCode).equals(m2.hashCode);
      check(m1 == m3).isFalse;
      check(m1 == m4).isFalse;
      check(m1 == Object()).isFalse;
    });
  });
}
