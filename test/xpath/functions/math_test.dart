import 'dart:math' as math;

import 'package:checks/checks.dart';
import 'package:test/scaffolding.dart';
import 'package:xml/src/xpath/functions/math.dart';
import 'package:xml/xml.dart';
import 'package:xml/xpath.dart';

import '../helpers.dart';

final context = const XPathConfiguration.raw().context(XmlDocument());
void main() {
  group('math:pi', () {
    test('returns pi', () {
      check(mathPi(context, [])).isXPathSequence([math.pi]);
    });
  });

  group('math:sqrt', () {
    test('returns square root', () {
      check(mathSqrt(context, [seq(4)])).isXPathSequence([2.0]);
    });

    test('returns empty for empty sequence', () {
      check(mathSqrt(context, [XPathSequence.empty])).isXPathSequence(<num>[]);
    });
  });

  group('math:exp', () {
    test('returns exp', () {
      check(mathExp(context, [seq(0)])).isXPathSequence([1.0]);
    });

    test('returns empty for empty sequence', () {
      check(mathExp(context, [XPathSequence.empty])).isXPathSequence(<num>[]);
    });
  });

  group('math:exp10', () {
    test('returns exp10', () {
      check(mathExp10(context, [seq(0)])).isXPathSequence([1.0]);
    });

    test('returns empty for empty sequence', () {
      check(mathExp10(context, [XPathSequence.empty])).isXPathSequence(<num>[]);
    });
  });

  group('math:log', () {
    test('returns log', () {
      check(mathLog(context, [seq(math.e)])).isXPathSequence([1.0]);
    });

    test('returns empty for empty sequence', () {
      check(mathLog(context, [XPathSequence.empty])).isXPathSequence(<num>[]);
    });
  });

  group('math:log10', () {
    test('returns log10', () {
      check(mathLog10(context, [seq(10)])).isXPathSequence([1.0]);
    });

    test('returns empty for empty sequence', () {
      check(mathLog10(context, [XPathSequence.empty])).isXPathSequence(<num>[]);
    });

    test('returns the values of the specification', () {
      check(mathLog10(context, [seq(0)]))
          .isXPathSequence([double.negativeInfinity]);
      check(mathLog10(context, [seq(1.0e3)])).isXPathSequence([3.0]);
      check(mathLog10(context, [seq(1.0e-3)])).isXPathSequence([-3.0]);
      check(mathLog10(context, [seq(2)])).isXPathSequence([0.3010299956639812]);
      check(mathLog10(context, [seq(-1)])).isXPathSequence([double.nan]);
      check(mathLog10(context, [seq(double.nan)]))
          .isXPathSequence([double.nan]);
      check(mathLog10(context, [seq(double.infinity)]))
          .isXPathSequence([double.infinity]);
      check(mathLog10(context, [seq(double.negativeInfinity)]))
          .isXPathSequence([double.nan]);
    });

    test('returns whole numbers for powers of ten', () {
      for (var exponent = -307; exponent <= 308; exponent++) {
        check(
          because: 'math:log10(1e$exponent)',
          mathLog10(context, [seq(double.parse('1e$exponent'))]),
        ).isXPathSequence([exponent.toDouble()]);
      }
    });

    test('returns log10 of the smallest and largest numbers', () {
      check(mathLog10(context, [seq(double.minPositive)]))
          .isXPathSequence([-323.3062153431158]);
      check(mathLog10(context, [seq(1e-310)])).isXPathSequence([-310.0]);
      check(mathLog10(context, [seq(double.maxFinite)]))
          .isXPathSequence([308.25471555991675]);
    });

    test('returns log10 of numbers just below one', () {
      check(mathLog10(context, [seq(0.8)]))
          .isXPathSequence([-0.09691001300805639]);
      check(mathLog10(context, [seq(0.999)]))
          .isXPathSequence([-0.0004345117740176917]);
    });
  });

  group('math:pow', () {
    test('returns power', () {
      check(mathPow(context, [seq(2), seq(3)])).isXPathSequence([8.0]);
    });

    test('returns empty for empty sequence', () {
      check(mathPow(context, [XPathSequence.empty, seq(2)]))
          .isXPathSequence(<num>[]);
    });
  });

  group('math:sin', () {
    test('returns sine', () {
      check(mathSin(context, [seq(0)])).isXPathSequence([0.0]);
    });

    test('returns empty for empty sequence', () {
      check(mathSin(context, [XPathSequence.empty])).isXPathSequence(<num>[]);
    });
  });

  group('math:cos', () {
    test('returns cosine', () {
      check(mathCos(context, [seq(0)])).isXPathSequence([1.0]);
    });

    test('returns empty for empty sequence', () {
      check(mathCos(context, [XPathSequence.empty])).isXPathSequence(<num>[]);
    });
  });

  group('math:tan', () {
    test('returns tangent', () {
      check(mathTan(context, [seq(0)])).isXPathSequence([0.0]);
    });

    test('returns empty for empty sequence', () {
      check(mathTan(context, [XPathSequence.empty])).isXPathSequence(<num>[]);
    });
  });

  group('math:asin', () {
    test('returns arcsine', () {
      check(mathAsin(context, [seq(0)])).isXPathSequence([0.0]);
    });

    test('returns empty for empty sequence', () {
      check(mathAsin(context, [XPathSequence.empty])).isXPathSequence(<num>[]);
    });
  });

  group('math:acos', () {
    test('returns arccosine', () {
      check(mathAcos(context, [seq(1)])).isXPathSequence([0.0]);
    });

    test('returns empty for empty sequence', () {
      check(mathAcos(context, [XPathSequence.empty])).isXPathSequence(<num>[]);
    });
  });

  group('math:atan', () {
    test('returns arctangent', () {
      check(mathAtan(context, [seq(0)])).isXPathSequence([0.0]);
    });

    test('returns empty for empty sequence', () {
      check(mathAtan(context, [XPathSequence.empty])).isXPathSequence(<num>[]);
    });
  });

  group('math:atan2', () {
    test('returns arctangent2', () {
      check(mathAtan2(context, [seq(0), seq(1)])).isXPathSequence([0.0]);
    });
  });

  group('argument conversion', () {
    final document = XmlDocument.parse(
      '<r a="0.5"><n>0.5</n><n> 4 </n><n>abc</n><n/></r>',
    );
    final unary = [
      mathExp,
      mathExp10,
      mathLog,
      mathLog10,
      mathSqrt,
      mathSin,
      mathCos,
      mathTan,
      mathAsin,
      mathAcos,
      mathAtan,
    ];

    test('accepts an element and an attribute', () {
      final element = seq(document.rootElement.childElements.first);
      final attribute = seq(document.rootElement.attributes.first);
      for (final function in unary) {
        final expected = function(context, [seq(0.5)]).toList();
        check(
          because: function.name.qualified,
          function(context, [element]),
        ).isXPathSequence(expected);
        check(
          because: function.name.qualified,
          function(context, [attribute]),
        ).isXPathSequence(expected);
      }
      check(mathPow(context, [element, seq(2)])).isXPathSequence([0.25]);
      check(mathPow(context, [seq(4), attribute])).isXPathSequence([2.0]);
      check(mathAtan2(context, [element, attribute]))
          .isXPathSequence([math.pi / 4]);
    });

    test('accepts an untyped atomic value', () {
      const half = XPathSequence.single(XPathUntypedAtomic('0.5'));
      for (final function in unary) {
        check(
          because: function.name.qualified,
          function(context, [half]),
        ).isXPathSequence(function(context, [seq(0.5)]).toList());
      }
      check(mathPow(context, [half, half])).isXPathSequence([math.sqrt(0.5)]);
      check(mathAtan2(context, [half, half])).isXPathSequence([math.pi / 4]);
      check(
        mathSqrt(context, [
          const XPathSequence.single(XPathUntypedAtomic(' 1e2 ')),
        ]),
      ).isXPathSequence([10.0]);
      check(
        mathSqrt(context, [
          const XPathSequence.single(XPathUntypedAtomic('INF')),
        ]),
      ).isXPathSequence([double.infinity]);
    });

    test('accepts an array with one member', () {
      check(
        mathSqrt(context, [
          seq([
            [4],
          ]),
        ]),
      ).isXPathSequence([2.0]);
    });

    test('integration via xpathEvaluate', () {
      expectEvaluate(document, 'math:sqrt(/r/n[2])', [2.0]);
      expectEvaluate(document, 'math:sqrt(/r/n[2]/text())', [2.0]);
      expectEvaluate(document, 'math:pow(/r/n[2], /r/@a)', [2.0]);
      expectEvaluate(document, 'math:atan2(/r/n[1], /r/@a)', [math.pi / 4]);
      expectEvaluate(document, '/r/n[2]/math:sqrt(.)', [2.0]);
      expectEvaluate(
        document,
        '/r/n[position() < 3][math:sqrt(.) > 1]/string()',
        [' 4 '],
      );
      expectEvaluate(document, 'for-each(/r/n[2], math:sqrt#1)', [2.0]);
    });

    void checkFails(
      XPathFunctionItem function,
      List<XPathSequence> arguments,
      XPathErrorCode errorCode,
    ) =>
        check(
          because: function.name.qualified,
          () => function(context, arguments),
        ).throws<XPathEvaluationException>().which(
          isXPathEvaluationException(errorCode: errorCode),
        );

    test('fails for a value that is not a number', () {
      final texts = [
        seq(document.rootElement.childElements.elementAt(2)),
        seq(document.rootElement.childElements.elementAt(3)),
        const XPathSequence.single(XPathUntypedAtomic('Infinity')),
      ];
      for (final text in texts) {
        for (final function in unary) {
          checkFails(function, [text], XPathErrorCode.FORG0001);
        }
        checkFails(mathPow, [text, seq(2)], XPathErrorCode.FORG0001);
        checkFails(mathPow, [seq(2), text], XPathErrorCode.FORG0001);
        checkFails(mathAtan2, [text, seq(1)], XPathErrorCode.FORG0001);
        checkFails(mathAtan2, [seq(1), text], XPathErrorCode.FORG0001);
      }
    });

    test('type errors on other arguments', () {
      final invalid = [
        seq([4, 9]),
        seq('4'),
        seq(true),
      ];
      for (final argument in invalid) {
        for (final function in unary) {
          checkFails(function, [argument], XPathErrorCode.XPTY0004);
        }
        checkFails(mathPow, [argument, seq(2)], XPathErrorCode.XPTY0004);
      }
      for (final argument in [...invalid, XPathSequence.empty]) {
        checkFails(mathPow, [seq(2), argument], XPathErrorCode.XPTY0004);
        checkFails(mathPow, [
          XPathSequence.empty,
          argument,
        ], XPathErrorCode.XPTY0004);
        checkFails(mathAtan2, [argument, seq(1)], XPathErrorCode.XPTY0004);
        checkFails(mathAtan2, [seq(1), argument], XPathErrorCode.XPTY0004);
      }
    });
  });
}
