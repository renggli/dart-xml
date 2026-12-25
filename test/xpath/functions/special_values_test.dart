import 'package:checks/checks.dart';
import 'package:test/scaffolding.dart';
import 'package:xml/xml.dart';
import 'package:xml/xpath.dart';

void main() {
  final document = XmlDocument.parse('<a>Infinity</a>');
  String evaluate(String expression) => document
      .xpathEvaluate(expression)
      .map((item) => item.toString())
      .join(' ');

  test('distinct-values keeps a single NaN', () {
    check(evaluate('distinct-values((0 div 0e0, 1, 0 div 0e0))'))
        .equals('NaN 1');
  });

  test('Infinity is not a valid xs:double', () {
    check(evaluate('number("Infinity")')).equals('NaN');
    check(evaluate('number("-Infinity")')).equals('NaN');
    check(evaluate('"Infinity" castable as xs:double')).equals('false');
    check(() => evaluate('sum(/a)')).throws<XPathEvaluationException>();
    check(() => evaluate('/a > 1')).throws<XPathEvaluationException>();
    check(evaluate('number("INF")')).equals('INF');
  });
}
