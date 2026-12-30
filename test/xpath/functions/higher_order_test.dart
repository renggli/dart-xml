import 'package:checks/checks.dart';
import 'package:test/scaffolding.dart';
import 'package:xml/src/xpath/functions/accessor.dart';
import 'package:xml/src/xpath/functions/higher_order.dart';
import 'package:xml/xml.dart';
import 'package:xml/xpath.dart';

import '../helpers.dart';

final document = XmlDocument.parse('<r><a>1</a><b>2</b></r>');
final context = XPathConfiguration().context(document);

void main() {
  group('fn:sort', () {
    test('sorts numbers', () {
      check(
        fnSort(context, [
          seq([3, 1, 2]),
        ]),
      ).isXPathSequence([1, 2, 3]);
    });

    test('sorts strings', () {
      check(
        fnSort(context, [
          seq(['b', 'a', 'c']),
        ]),
      ).isXPathSequence(['a', 'b', 'c']);
    });

    test('sorts with key function', () {
      check(
        fnSort(context, [
          seq(['apple', 'be', 'cat']),
          XPathSequence.empty, // collation
          seq((XPathContext context, List<XPathSequence> args) {
            final arg = args[0].first.stringValue;
            return seq(arg.length);
          }),
        ]),
      ).isXPathSequence(['be', 'cat', 'apple']);
    });

    test('sorts with 2 arguments (collation)', () {
      check(
        fnSort(context, [
          seq(['b', 'a']),
          const XPathSequence.single(
            XPathString(
              'http://www.w3.org/2005/xpath-functions/collation/codepoint',
            ),
          ),
        ]),
      ).isXPathSequence(['a', 'b']);
    });

    test('sorts with key function returning empty', () {
      check(
        fnSort(context, [
          seq([2, 1]),
          XPathSequence.empty,
          seq((XPathContext context, List<XPathSequence> args) {
            final arg = (args[0].first as XPathInteger).asInt;
            return arg == 2 ? XPathSequence.empty : seq(arg);
          }),
        ]),
      ).isXPathSequence([2, 1]);
      check(
        fnSort(context, [
          seq([1, 2, 3]),
          XPathSequence.empty,
          seq((XPathContext context, List<XPathSequence> args) {
            final arg = (args[0].first as XPathInteger).asInt;
            return arg == 2 ? XPathSequence.empty : seq(arg);
          }),
        ]),
      ).isXPathSequence([2, 1, 3]);
    });

    test('keeps the order of items with equal keys', () {
      check(
        document.xpathEvaluate(r'sort(1 to 40, (), function($x) { $x mod 2 })'),
      ).isXPathSequence([
        for (var i = 2; i <= 40; i += 2) i,
        for (var i = 1; i < 40; i += 2) i,
      ]);
    });

    test('compares keys item by item', () {
      check(
        document.xpathEvaluate(
          r'sort((4, 1, 3, 2), (), function($x) { ($x mod 2, -$x) })',
        ),
      ).isXPathSequence([4, 2, 3, 1]);
    });

    test('sorts NaN before other values', () {
      check(
        document.xpathEvaluate(
          'sort((xs:double("NaN"), 1, xs:double("NaN"), 0)) ! string()',
        ),
      ).isXPathSequence(['NaN', 'NaN', '0', '1']);
    });
  });

  group('fn:apply', () {
    test('applies function', () {
      XPathSequence add(XPathContext context, List<XPathSequence> args) {
        final a = (args[0].first as XPathInteger).asInt;
        final b = (args[1].first as XPathInteger).asInt;
        return seq(a + b);
      }

      check(
        fnApply(context, [
          XPathSequence.single(
            XPathFunction(name: XmlName('add'), arity: 2, function: add),
          ),
          XPathSequence.single(toXPathItem([1, 2])),
        ]),
      ).isXPathSequence([3]);
    });

    test('apply with nested array and data#1 (fn-apply-11)', () {
      check(
        fnApply(context, [
          XPathSequence.single(fnData),
          XPathSequence.single(
            toXPathItem([
              [1, 2, 3],
            ]),
          ),
        ]),
      ).isXPathSequence([1, 2, 3]);
    });

    test('throws FOAP0001 on wrong arity for fixed, variadic, overloaded', () {
      for (final expr in [
        'apply(false#0, [0])',
        'apply(upper-case#1, ["a", "b"])',
        'apply(concat#2, ["a"])',
        'apply(substring#2, ["a"])',
      ]) {
        check(
          because: expr,
          () => document.xpathEvaluate(expr),
        ).throws<XPathEvaluationException>().which(
          isXPathEvaluationException(errorCode: XPathErrorCode.FOAP0001),
        );
      }
      check(document.xpathEvaluate('apply(concat#2, ["a", "b"])'))
          .isXPathSequence(['ab']);
      check(document.xpathEvaluate('apply(substring#2, ["abc", 2])'))
          .isXPathSequence(['bc']);
    });

    test('throws XPTY0004 on arity mismatch outside fn:apply', () {
      for (final expr in [
        'for-each(("a", "b"), starts-with#2)',
        'for-each-pair((1), (2), map{1: "one"})',
        'for-each-pair((1), (2), [1])',
        'for-each-pair((1), (2), true#0)',
        'let \$f := function(\$x, \$y) { \$x } return \$f(1)',
        'let \$f := substring-before(?, ?) return \$f("abc")',
        'let \$f := substring-before(?, "b") return \$f("abc", "extra")',
      ]) {
        check(
          because: expr,
          () => document.xpathEvaluate(expr),
        ).throws<XPathEvaluationException>().which(
          isXPathEvaluationException(errorCode: XPathErrorCode.XPTY0004),
        );
      }
    });
  });

  group('fn:for-each', () {
    test('applies function to each item', () {
      XPathSequence double(XPathContext context, List<XPathSequence> args) {
        final arg = (args[0].first as XPathInteger).asInt;
        return seq(arg * 2);
      }

      check(
        fnForEach(context, [
          seq([1, 2, 3]),
          seq(double),
        ]),
      ).isXPathSequence([2, 4, 6]);
    });
  });

  group('fn:filter', () {
    test('filters items', () {
      XPathSequence isEven(XPathContext context, List<XPathSequence> args) {
        final arg = (args[0].first as XPathInteger).asInt;
        return seq(arg % 2 == 0);
      }

      check(
        fnFilter(context, [
          seq([1, 2, 3, 4]),
          seq(isEven),
        ]),
      ).isXPathSequence([2, 4]);
    });
  });

  group('fn:fold-left', () {
    test('processes list from left', () {
      XPathSequence add(XPathContext context, List<XPathSequence> args) {
        final acc = (args[0].single as XPathInteger).asInt;
        final item = (args[1].single as XPathInteger).asInt;
        return seq(acc + item);
      }

      check(
        fnFoldLeft(context, [
          seq([1, 2, 3, 4, 5]),
          seq(0),
          seq(add),
        ]),
      ).isXPathSequence([15]);
    });
  });

  group('fn:fold-right', () {
    test('processes list from right', () {
      XPathSequence sub(XPathContext context, List<XPathSequence> args) {
        final item = (args[0].single as XPathInteger).asInt;
        final acc = (args[1].single as XPathInteger).asInt;
        return seq(item - acc);
      }

      check(
        fnFoldRight(context, [
          seq([1, 2, 3, 4, 5]),
          seq(0),
          seq(sub),
        ]),
      ).isXPathSequence([3]);
    });
  });

  group('fn:for-each-pair', () {
    test('applies function to pairs', () {
      XPathSequence concat(XPathContext context, List<XPathSequence> args) {
        final a = args[0].first.stringValue;
        final b = args[1].first.stringValue;
        return seq('$a$b');
      }

      check(
        fnForEachPair(context, [
          seq(['a', 'b', 'c']),
          seq(['1', '2', '3']),
          seq(concat),
        ]),
      ).isXPathSequence(['a1', 'b2', 'c3']);
    });
  });

  group('fn:function-lookup', () {
    test('known function by prefixed name', () {
      final result = fnFunctionLookup(context, [
        seq(XmlName('fn:abs')),
        seq(1),
      ]);
      check(result).isXPathSequence([isA<XPathFunctionItem>()]);
    });
    test('known function by short name', () {
      final result = fnFunctionLookup(context, [seq(XmlName('abs')), seq(1)]);
      check(result).isXPathSequence([isA<XPathFunctionItem>()]);
    });

    test('unknown function returns empty', () {
      final result = fnFunctionLookup(context, [
        seq(XmlName('nonexistent')),
        seq(1),
      ]);
      check(result).isEmpty;
    });

    test('absent namespace does not match standard function', () {
      check(document.xpathEvaluate('function-lookup(QName("", "round"), 2)'))
          .isEmpty;
    });

    test('negative arity returns empty', () {
      check(document.xpathEvaluate('function-lookup(xs:QName("fn:abs"), -1)'))
          .isEmpty;
    });

    test('invalid argument cardinality throws XPTY0004', () {
      check(
            () => document.xpathEvaluate(
              'function-lookup((xs:QName("fn:abs"), xs:QName("fn:abs")), 1)',
            ),
          )
          .throws<XPathEvaluationException>()
          .which(isXPathEvaluationException(message: 'XPTY0004'));
      check(
        () => document.xpathEvaluate('function-lookup(xs:QName("fn:abs"), ())'),
      ).throws<XPathEvaluationException>().which(
        isXPathEvaluationException(message: 'XPTY0004'),
      );
    });

    test('invalid argument types throw XPTY0004', () {
      check(
        () => fnFunctionLookup(context, [
          const XPathSequence.single(XPathString('fn:abs')),
          XPathSequence.single(XPathInteger.fromInt(1)),
        ]),
      ).throws<XPathEvaluationException>().which(
        isXPathEvaluationException(errorCode: XPathErrorCode.XPTY0004),
      );
      check(
        () => fnFunctionLookup(context, [
          const XPathSequence.single(
            XPathQName(XmlName.parts('abs', prefix: 'fn')),
          ),
          const XPathSequence.single(XPathString('1')),
        ]),
      ).throws<XPathEvaluationException>().which(
        isXPathEvaluationException(errorCode: XPathErrorCode.XPTY0004),
      );
    });

    test('lookup and call arity 0 function', () {
      check(document.xpathEvaluate('function-lookup(xs:QName("fn:true"), 0)()'))
          .isXPathSequence([true]);
    });

    test('integration via xpathEvaluate', () {
      check(
        document.xpathEvaluate('function-lookup(xs:QName("fn:abs"), 1)(-42)'),
      ).isXPathSequence([42]);
    });
  });

  group('fn:function-name', () {
    test('returns empty for anonymous function', () {
      check(
        fnFunctionName(context, [
          seq(
            (XPathContext context, List<XPathSequence> args) =>
                XPathSequence.empty,
          ),
        ]),
      ).isXPathSequence(isEmpty);
    });

    test('returns empty for inline function', () {
      check(document.xpathEvaluate('function-name(function(\$x) { \$x })'))
          .isEmpty;
    });

    test('returns QName with namespace for named function ref', () {
      final result = document.xpathEvaluate('function-name(fn:abs#1)');
      check(result.length).equals(1);
      final qname = result.first as XPathQName;
      check(qname.value.local).equals('abs');
      check(qname.value.namespaceUri)
          .equals('http://www.w3.org/2005/xpath-functions');
    });
  });

  group('fn:function-arity', () {
    test('returns arity', () {
      check(
        fnFunctionArity(context, [
          seq(
            (XPathContext context, List<XPathSequence> args) =>
                XPathSequence.empty,
          ),
        ]),
      ).isXPathSequence([0]);
    });
  });

  group('fn:load-xquery-module', () {
    test('unimplemented without options', () {
      check(() => fnLoadXqueryModule(context, [seq('uri')]))
          .throws<UnimplementedError>();
    });

    test('unimplemented with options', () {
      check(
        () => fnLoadXqueryModule(context, [
          seq('uri'),
          const XPathSequence.single(XPathMap.empty),
        ]),
      ).throws<UnimplementedError>();
    });
  });

  group('fn:transform', () {
    test('unimplemented', () {
      check(
        () =>
            fnTransform(context, [const XPathSequence.single(XPathMap.empty)]),
      ).throws<UnimplementedError>();
    });
  });
}
