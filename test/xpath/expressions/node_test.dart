import 'package:checks/checks.dart';
import 'package:test/scaffolding.dart';
import 'package:xml/src/xpath/expressions/node.dart';
import 'package:xml/src/xpath/xdm/types.dart';
import 'package:xml/xml.dart';
import 'package:xml/xpath.dart';

import '../helpers.dart';

void main() {
  const input =
      '<?xml version="1.0"?>'
      '<r xmlns:ns1="uri1" xmlns:ns2="uri2">'
      '<!--comment-->'
      '<e1 a="1"/><e2 b="2"/>'
      '<ns1:e3/><ns2:e3/>'
      '<?p1?><?p2?>'
      'text'
      '<![CDATA[data]]>'
      '</r>';
  final document = XmlDocument.parse(input);
  final current = document.rootElement;
  test('fully qualified name', () {
    expectXPath(current, 'e1', ['<e1 a="1"/>']);
    expectXPath(current, 'e2', ['<e2 b="2"/>']);
    expectXPath(current, 'e3', []);
    expectXPath(current, 'ns1:e3', ['<ns1:e3/>']);
    expectXPath(current, 'ns2:e3', ['<ns2:e3/>']);
  });
  test('fully qualified name with URI namespace', () {
    expectXPath(current, 'Q{uri1}e3', ['<ns1:e3/>']);
    expectXPath(current, 'Q{uri2}e3', ['<ns2:e3/>']);
    expectXPath(current, 'Q{uri3}e3', []);
  });
  test('local name wildcard', () {
    expectXPath(current, 'ns1:*', ['<ns1:e3/>']);
    expectXPath(current, 'ns2:*', ['<ns2:e3/>']);
    expectXPath(current, 'ns3:*', []);
  });
  test('local name wildcard with URI namespace', () {
    expectXPath(current, 'Q{uri1}*', ['<ns1:e3/>']);
    expectXPath(current, 'Q{uri2}*', ['<ns2:e3/>']);
    expectXPath(current, 'Q{uri3}*', []);
  });
  test('namespace prefix wildcard', () {
    expectXPath(current, '*:e1', ['<e1 a="1"/>']);
    expectXPath(current, '*:e2', ['<e2 b="2"/>']);
    expectXPath(current, '*:e3', ['<ns1:e3/>', '<ns2:e3/>']);
  });
  test('wildcard', () {
    expectXPath(current, '*', [
      '<e1 a="1"/>',
      '<e2 b="2"/>',
      '<ns1:e3/>',
      '<ns2:e3/>',
    ]);
    expectXPath(document, 'self::*', []);
  });
  test('element()', () {
    expectXPath(current, 'element()', [
      '<e1 a="1"/>',
      '<e2 b="2"/>',
      '<ns1:e3/>',
      '<ns2:e3/>',
    ]);
  });
  test('element(*)', () {
    expectXPath(current, 'element(*)', [
      '<e1 a="1"/>',
      '<e2 b="2"/>',
      '<ns1:e3/>',
      '<ns2:e3/>',
    ]);
  });
  test('element(e1)', () {
    expectXPath(current, 'element(e1)', ['<e1 a="1"/>']);
  });
  test('element with TypeName', () {
    final elem = current.findElements('e1').first;
    check(const ElementTypeTest(typeName: 'xs:untyped').matches(elem)).isTrue;
    check(const ElementTypeTest(typeName: 'xs:anyType').matches(elem)).isTrue;
    check(
      const ElementTypeTest(
        typeName: 'Q{http://www.w3.org/2001/XMLSchema}untyped',
      ).matches(elem),
    ).isTrue;
    check(
      const ElementTypeTest(typeName: 'xs:int', nillable: true).matches(elem),
    ).isFalse;
    check(const ElementTypeTest(typeName: 'other:untyped').matches(elem))
        .isFalse;
    check(current.xpathEvaluate('e1 instance of element(e1, xs:untyped)'))
        .isXPathSequence([true]);
    check(current.xpathEvaluate('e1 instance of element(*, xs:int?)'))
        .isXPathSequence([false]);
  });
  test('attribute with TypeName', () {
    final attr = current.findElements('e1').first.attributes.first;
    check(const AttributeTypeTest(typeName: 'xs:untypedAtomic').matches(attr))
        .isTrue;
    check(const AttributeTypeTest(typeName: 'xs:anyAtomicType').matches(attr))
        .isTrue;
    check(const AttributeTypeTest(typeName: 'xs:anySimpleType').matches(attr))
        .isTrue;
    check(const AttributeTypeTest(typeName: 'xs:anyType').matches(attr)).isTrue;
    check(
      const AttributeTypeTest(
        typeName: 'Q{http://www.w3.org/2001/XMLSchema}untypedAtomic',
      ).matches(attr),
    ).isTrue;
    check(const AttributeTypeTest(typeName: 'xs:integer').matches(attr))
        .isFalse;
    check(
      const AttributeTypeTest(typeName: 'other:untypedAtomic').matches(attr),
    ).isFalse;
    check(
      current.xpathEvaluate('e1/@a instance of attribute(a, xs:untypedAtomic)'),
    ).isXPathSequence([true]);
    check(current.xpathEvaluate('e1/@a instance of attribute(*, xs:integer)'))
        .isXPathSequence([false]);
  });
  test('element(ns2:e3)', () {
    expectXPath(current, 'element(ns2:e3)', ['<ns2:e3/>']);
  });
  test('attribute()', () {
    expectXPath(current, 'attribute()', []);
    expectXPath(current, '*/@attribute()', ['a="1"', 'b="2"']);
  });
  test('attribute(*)', () {
    expectXPath(current, 'attribute(*)', []);
    expectXPath(current, '*/@attribute(*)', ['a="1"', 'b="2"']);
  });
  test('attribute(a)', () {
    expectXPath(current, 'attribute(a)', []);
    expectXPath(current, '*/@attribute(a)', ['a="1"']);
  });
  test('comment()', () {
    expectXPath(current, 'comment()', ['<!--comment-->']);
  });
  test('document-node()', () {
    expectXPath(current, 'document-node()', []);
    expectXPath(current, 'ancestor-or-self::document-node()', [document]);
    check(
      XmlDocument().xpathEvaluate('. instance of document-node(element(foo))'),
    ).isXPathSequence([false]);
    check(XmlDocument().xpathEvaluate('. instance of document-node()'))
        .isXPathSequence([true]);
  });
  test('namespace-node()', () {
    expectXPath(current, 'namespace::namespace-node()', [
      'xmlns:ns1="uri1"',
      'xmlns:ns2="uri2"',
      'xmlns:xml="http://www.w3.org/XML/1998/namespace"',
    ]);
  });
  test('element()', () {
    expectXPath(current, 'element()', [
      '<e1 a="1"/>',
      '<e2 b="2"/>',
      '<ns1:e3/>',
      '<ns2:e3/>',
    ]);
  });
  test('element(*)', () {
    expectXPath(current, 'element(*)', [
      '<e1 a="1"/>',
      '<e2 b="2"/>',
      '<ns1:e3/>',
      '<ns2:e3/>',
    ]);
  });
  test('element(e1)', () {
    expectXPath(current, 'element(e1)', ['<e1 a="1"/>']);
  });
  test('node()', () {
    expectXPath(current, 'node()', current.children);
    expectXPath(document, 'self::node()', [document]);
  });
  test('processing-instruction()', () {
    expectXPath(current, 'processing-instruction()', ['<?p1?>', '<?p2?>']);
  });
  test('processing-instruction(p2)', () {
    expectXPath(current, 'processing-instruction(p2)', ['<?p2?>']);
  });
  test('processing-instruction("p2")', () {
    expectXPath(current, 'processing-instruction("p2")', ['<?p2?>']);
  });
  test('text()', () {
    expectXPath(current, 'text()', ['text', '<![CDATA[data]]>']);
  });
  test('schema-element() is unimplemented', () {
    const test = SchemaElementTypeTest();
    check(() => test.matches(current)).throws<UnimplementedError>();
  });
  test('schema-attribute() is unimplemented', () {
    const test = SchemaAttributeTypeTest();
    check(() => test.matches(current)).throws<UnimplementedError>();
  });
  group('NodeTestType', () {
    test('matchesItem and properties', () {
      const type = NodeTestType(ElementTypeTest());
      check(type.name).equals('node-test');
      check(type.parent).equals(xsNode);
      check(type.isAtomic).isFalse;
      check(type.matchesItem(XPathNode(current))).isTrue;
      check(type.matchesItem(const XPathString('not-a-node'))).isFalse;
    });
  });
}
