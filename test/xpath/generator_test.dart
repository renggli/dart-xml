import 'package:checks/checks.dart';
import 'package:test/scaffolding.dart';
import 'package:xml/xml.dart';
import 'package:xml/xpath.dart';

import '../utils/examples.dart';

void main() {
  test('attribute', () {
    final node = XmlAttribute(XmlName('foo'), 'bar');
    check(node.xpathGenerate()).equals('@foo');
  });
  test('element', () {
    final node = XmlElement(XmlName('foo'));
    check(node.xpathGenerate()).equals('Q{}foo[1]');
  });
  test('element with parent', () {
    final node = XmlElement(XmlName('foo'));
    final parent = XmlElement(XmlName('bar'));
    parent.children.add(node);
    check(node.xpathGenerate()).equals('Q{}bar[1]/Q{}foo[1]');
  });
  test('element with siblings', () {
    final node1 = XmlElement(XmlName('foo'));
    final node2 = XmlElement(XmlName('foo'));
    final parent = XmlElement(XmlName('bar'));
    parent.children.addAll([node1, node2]);
    check(node1.xpathGenerate()).equals('Q{}bar[1]/Q{}foo[1]');
    check(node2.xpathGenerate()).equals('Q{}bar[1]/Q{}foo[2]');
  });
  test('text', () {
    final node = XmlText('foo');
    check(node.xpathGenerate()).equals('text()[1]');
  });
  test('cdata', () {
    final node = XmlCDATA('foo');
    check(node.xpathGenerate()).equals('text()[1]');
  });
  test('comment', () {
    final node = XmlComment('foo');
    check(node.xpathGenerate()).equals('comment()[1]');
  });
  test('processing', () {
    final node = XmlProcessing('foo', 'bar');
    check(node.xpathGenerate()).equals('processing-instruction(foo)[1]');
  });
  test('processing with empty target', () {
    final node = XmlProcessing('', 'bar');
    check(node.xpathGenerate()).equals('processing-instruction()[1]');
  });
  test('document', () {
    final node = XmlDocument([]);
    check(node.xpathGenerate()).equals('/');
  });
  test('declaration', () {
    final node = XmlDeclaration();
    check(node.xpathGenerate()).equals('');
    final doc = XmlDocument.parse('<?xml version="1.0"?><root/>');
    check(doc.declaration!.xpathGenerate()).equals('');
  });
  test('doctype', () {
    final node = XmlDoctype('root');
    check(node.xpathGenerate()).equals('');
    final doc = XmlDocument.parse('<!DOCTYPE root><root/>');
    check(doc.doctypeElement!.xpathGenerate()).equals('');
  });
  test('fragment', () {
    final node = XmlDocumentFragment();
    check(node.xpathGenerate()).equals('');
    final fragment = XmlDocumentFragment.parse('<a/><a/>');
    check(fragment.childElements.first.xpathGenerate()).equals('Q{}a[1]');
    check(fragment.childElements.last.xpathGenerate()).equals('Q{}a[2]');
  });
  test('element with mixed namespaced and no-namespace siblings', () {
    final document = XmlDocument.parse(
      '<root><a xmlns="http://example.com"/><a/><a xmlns="http://example.com"/><a/></root>',
    );
    final children = document.rootElement.childElements.toList();
    check(children[0].xpathGenerate())
        .equals('/Q{}root[1]/Q{http://example.com}a[1]');
    check(children[1].xpathGenerate()).equals('/Q{}root[1]/Q{}a[1]');
    check(children[2].xpathGenerate())
        .equals('/Q{}root[1]/Q{http://example.com}a[2]');
    check(children[3].xpathGenerate()).equals('/Q{}root[1]/Q{}a[2]');
    for (final child in children) {
      final path = child.xpathGenerate();
      check(document.xpath(path).single).equals(child);
      check(child.xpathEvaluate('path(.)').single.stringValue).equals(path);
    }
  });
  test('nested structure', () {
    final document = XmlDocument.parse('''
        <root>
          <a id="1"/>
          <b id="2">
            <c/>
          </b>
        </root>
      ''');
    final root = document.rootElement;
    final aNode = root.findElements('a').first;
    final bNode = root.findElements('b').first;
    final cNode = bNode.findElements('c').first;

    check(root.xpathGenerate()).equals('/Q{}root[1]');
    check(aNode.xpathGenerate()).equals('/Q{}root[1]/Q{}a[1]');
    check(bNode.xpathGenerate()).equals('/Q{}root[1]/Q{}b[1]');
    check(cNode.xpathGenerate()).equals('/Q{}root[1]/Q{}b[1]/Q{}c[1]');
  });
  test('byId', () {
    final document = XmlDocument.parse('''
        <root>
          <a id="1"/>
          <b id="2">
            <c/>
          </b>
          <d id='with "double" quotes'/>
          <e id="with 'single' and &quot;double&quot; quotes"/>
        </root>
      ''');
    final root = document.rootElement;
    final aNode = root.findElements('a').first;
    final bNode = root.findElements('b').first;
    final cNode = bNode.findElements('c').first;
    final dNode = root.findElements('d').first;
    final eNode = root.findElements('e').first;
    check(aNode.xpathGenerate(byId: 'id')).equals('//*[@id="1"]');
    check(bNode.xpathGenerate(byId: 'id')).equals('//*[@id="2"]');
    check(cNode.xpathGenerate(byId: 'id')).equals('//*[@id="2"]/Q{}c[1]');
    check(dNode.xpathGenerate(byId: 'id'))
        .equals('''//*[@id='with "double" quotes']''');
    check(eNode.xpathGenerate(byId: 'id')).equals(
      '''//*[@id=concat('with ', "'", 'single', "'", ' and "double" quotes')]''',
    );
    for (final node in [aNode, bNode, cNode, dNode, eNode]) {
      final expression = node.xpathGenerate(byId: 'id');
      check(
        because: expression,
        document.xpath(expression).single,
      ).equals(node);
    }
  });
  group('examples', () {
    for (final MapEntry(key: key, value: value) in allXml.entries) {
      test(key, () {
        final document = XmlDocument.parse(value);
        for (final node in [document, ...document.descendants]) {
          if ((node is XmlAttribute &&
                  (node.isNamespaceDeclaration ||
                      node.parent is! XmlElement)) ||
              (node is XmlText && node.parent is XmlDocument) ||
              node is XmlDeclaration ||
              node is XmlDoctype) {
            continue;
          }

          final expression = node.xpathGenerate();
          final result = document.xpath(expression);
          check(because: expression, result.single).equals(node);
        }
      });
    }
  });
}
