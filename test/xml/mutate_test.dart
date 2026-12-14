import 'package:checks/checks.dart';
import 'package:meta/meta.dart';
import 'package:test/scaffolding.dart';
import 'package:xml/xml.dart';

import '../utils/assertions.dart';
import '../utils/checks.dart';

@isTest
void mutatingTest<T extends XmlNode>(
  String description,
  String before,
  void Function(T node) action,
  String after,
) {
  test(description, () {
    final document = XmlDocument.parse(before);
    final node = <XmlNode>[document]
        .followedBy(document.descendants)
        .whereType<T>()
        .first;
    action(node);
    document.normalize();
    check(because: 'should be modified', document.toXmlString()).equals(after);
    assertDocumentTreeInvariants(document);
  });
}

@isTest
void throwingTest<T extends XmlNode>(
  String description,
  String before,
  void Function(T node) action,
  Condition<void Function()> assertion,
) {
  test(description, () {
    final document = XmlDocument.parse(before);
    final node = <XmlNode>[document]
        .followedBy(document.descendants)
        .whereType<T>()
        .first;
    check(() => action(node)).which(assertion);
    check(
      because: 'should not be modified',
      document.toXmlString(),
    ).equals(before);
    assertDocumentTreeInvariants(document);
  });
}

void main() {
  group('update', () {
    mutatingTest<XmlAttribute>(
      'element (attribute value)',
      '<element attr="value"/>',
      (node) => node.value = 'update',
      '<element attr="update"/>',
    );
    mutatingTest<XmlElement>(
      'element (self-closing: false)',
      '<element/>',
      (node) => node.isSelfClosing = false,
      '<element></element>',
    );
    mutatingTest<XmlElement>(
      'element (self-closing: true)',
      '<element></element>',
      (node) => node.isSelfClosing = true,
      '<element/>',
    );
    mutatingTest<XmlCDATA>(
      'cdata (value)',
      '<element><![CDATA[text]]></element>',
      (node) => node.value = 'update',
      '<element><![CDATA[update]]></element>',
    );
    mutatingTest<XmlCDATA>(
      'cdata (text)',
      '<element><![CDATA[text]]></element>',
      // ignore: deprecated_member_use_from_same_package
      (node) => node.text = 'update',
      '<element><![CDATA[update]]></element>',
    );
    mutatingTest<XmlComment>(
      'comment (value)',
      '<element><!--comment--></element>',
      (node) => node.value = 'update',
      '<element><!--update--></element>',
    );
    mutatingTest<XmlComment>(
      'comment (text)',
      '<element><!--comment--></element>',
      // ignore: deprecated_member_use_from_same_package
      (node) => node.text = 'update',
      '<element><!--update--></element>',
    );
    mutatingTest<XmlText>(
      'text (value)',
      '<element>text</element>',
      (node) => node.value = 'update',
      '<element>update</element>',
    );
    mutatingTest<XmlText>(
      'text (text)',
      '<element>text</element>',
      // ignore: deprecated_member_use_from_same_package
      (node) => node.text = 'update',
      '<element>update</element>',
    );
    mutatingTest<XmlProcessing>(
      'processing (value)',
      '<?processing text?><element/>',
      (node) => node.value = 'update',
      '<?processing update?><element/>',
    );
    mutatingTest<XmlProcessing>(
      'processing (text)',
      '<?processing text?><element/>',
      // ignore: deprecated_member_use_from_same_package
      (node) => node.text = 'update',
      '<?processing update?><element/>',
    );
    mutatingTest<XmlDeclaration>(
      'declaration (version)',
      '<?xml version="1.0"?><element/>',
      (node) => node.version = '1.5',
      '<?xml version="1.5"?><element/>',
    );
    mutatingTest<XmlDeclaration>(
      'declaration (encoding)',
      '<?xml encoding="latin"?><element/>',
      (node) => node.encoding = 'utf-8',
      '<?xml encoding="utf-8"?><element/>',
    );
    mutatingTest<XmlDeclaration>(
      'declaration (standalone)',
      '<?xml standalone="yes"?><element/>',
      (node) => node.standalone = false,
      '<?xml standalone="no"?><element/>',
    );
  });
  group('add', () {
    mutatingTest<XmlElement>(
      'element (attributes)',
      '<element/>',
      (node) => node.attributes.add(XmlAttribute(XmlName('attr'), 'value')),
      '<element attr="value"/>',
    );
    mutatingTest<XmlElement>(
      'element (children)',
      '<element/>',
      (node) => node.children.add(XmlText('Hello World')),
      '<element>Hello World</element>',
    );
    mutatingTest<XmlElement>(
      'element (copy attribute)',
      '<element1 attr="value"><element2/></element1>',
      (node) =>
          node.children.first.attributes.add(node.attributes.first.copy()),
      '<element1 attr="value"><element2 attr="value"/></element1>',
    );
    mutatingTest<XmlElement>(
      'element (copy children)',
      '<element1><element2/></element1>',
      (node) => node.children.add(node.children.first.copy()),
      '<element1><element2/><element2/></element1>',
    );
    mutatingTest<XmlElement>('element (fragment children)', '<element1/>', (
      node,
    ) {
      final fragment = XmlDocumentFragment([
        XmlText('Hello'),
        XmlElement(XmlName('element2')),
        XmlComment('comment'),
      ]);
      node.children.add(fragment);
    }, '<element1>Hello<element2/><!--comment--></element1>');
    mutatingTest<XmlElement>(
      'element (repeated fragment children)',
      '<element1/>',
      (node) {
        final fragment = XmlDocumentFragment([XmlElement(XmlName('element2'))]);
        node.children
          ..add(fragment)
          ..add(fragment);
      },
      '<element1><element2/></element1>',
    );
    final wrong = XmlAttribute(XmlName('invalid'), 'invalid');
    throwingTest<XmlDocument>(
      'element (attribute children)',
      '<element/>',
      (node) => node.children.add(wrong),
      Condition.it()
        ..throws<XmlNodeTypeException>().which(
          isXmlNodeTypeException(
            node: wrong,
            typesCondition: Condition.it()..contains(XmlNodeType.ELEMENT),
          ),
        ),
    );
    mutatingTest<XmlDocument>(
      'element (parent move)',
      '<element1><element2/></element1>',
      (node) => node.children.add(node.firstChild!),
      '<element1><element2/></element1>',
    );
  });
  group('addAll', () {
    mutatingTest<XmlElement>(
      'element (attributes)',
      '<element/>',
      (node) =>
          node.attributes.addAll([XmlAttribute(XmlName('attr'), 'value')]),
      '<element attr="value"/>',
    );
    mutatingTest<XmlElement>(
      'element (children)',
      '<element/>',
      (node) => node.children.addAll([XmlText('Hello World')]),
      '<element>Hello World</element>',
    );
    mutatingTest<XmlElement>(
      'element (copy attribute)',
      '<element1 attr="value"><element2/></element1>',
      (node) =>
          node.children.first.attributes.addAll([node.attributes.first.copy()]),
      '<element1 attr="value"><element2 attr="value"/></element1>',
    );
    mutatingTest<XmlElement>(
      'element (copy children)',
      '<element1><element2/></element1>',
      (node) => node.children.addAll([node.children.first.copy()]),
      '<element1><element2/><element2/></element1>',
    );
    mutatingTest<XmlElement>('element (fragment children)', '<element1/>', (
      node,
    ) {
      final fragment = XmlDocumentFragment([
        XmlText('Hello'),
        XmlElement(XmlName('element2')),
        XmlComment('comment'),
      ]);
      node.children.addAll([fragment]);
    }, '<element1>Hello<element2/><!--comment--></element1>');
    mutatingTest<XmlElement>(
      'element (repeated fragment children)',
      '<element1/>',
      (node) {
        final fragment = XmlDocumentFragment([XmlElement(XmlName('element2'))]);
        node.children.addAll([fragment, fragment]);
      },
      '<element1><element2/></element1>',
    );
    final wrong = XmlAttribute(XmlName('invalid'), 'invalid');
    throwingTest<XmlDocument>(
      'element (attribute children)',
      '<element/>',
      (node) => node.children.addAll([wrong]),
      Condition.it()
        ..throws<XmlNodeTypeException>().which(
          isXmlNodeTypeException(
            node: wrong,
            typesCondition: Condition.it()..contains(XmlNodeType.ELEMENT),
          ),
        ),
    );
    mutatingTest<XmlDocument>(
      'element (parent move)',
      '<element1><element2/></element1>',
      (node) => node.children.addAll([node.firstChild!]),
      '<element1><element2/></element1>',
    );
  });
  group('innerText', () {
    mutatingTest<XmlElement>('empty with text', '<element/>', (node) {
      check(node.innerText).equals('');
      node.innerText = 'inner text';
      check(node.innerText).equals('inner text');
    }, '<element>inner text</element>');
    mutatingTest<XmlElement>('empty with text (encoded)', '<element/>', (node) {
      check(node.innerText).equals('');
      node.innerText = '<child>';
      check(node.innerText).equals('<child>');
    }, '<element>&lt;child></element>');
    mutatingTest<XmlElement>(
      'multiple with text',
      '<element>multiple <child/>nodes</element>',
      (node) {
        check(node.innerText).equals('multiple nodes');
        node.innerText = 'replaced';
        check(node.innerText).equals('replaced');
      },
      '<element>replaced</element>',
    );
    mutatingTest<XmlElement>('text with empty', '<element>contents</element>', (
      node,
    ) {
      check(node.innerText).equals('contents');
      node.innerText = '';
      check(node.children).isEmpty;
      check(node.innerText).equals('');
    }, '<element/>');
    throwingTest<XmlElement>(
      'unsupported text node',
      '<element>contents</element>',
      (node) {
        check(node.firstChild).isA<XmlText>();
        node.firstChild!.innerText = 'error';
      },
      Condition.it()
        ..throws<XmlNodeTypeException>().which(
          isXmlNodeTypeException(
            message: 'XmlNodeType.TEXT cannot have child nodes.',
            nodeCondition: Condition.it()..isA<XmlText>(),
            typesCondition: Condition.it()..isEmpty,
          ),
        ),
    );
  });
  group('innerXml', () {
    mutatingTest<XmlElement>('empty with multiple', '<element/>', (node) {
      check(node.innerXml).equals('');
      node.innerXml = '<child1/> and <child2/>';
      check(node.innerXml).equals('<child1/> and <child2/>');
    }, '<element><child1/> and <child2/></element>');
    mutatingTest<XmlElement>(
      'multiple with empty',
      '<element><child1/> and <child2/></element>',
      (node) {
        check(node.innerXml).equals('<child1/> and <child2/>');
        node.innerXml = '';
        check(node.children).isEmpty;
        check(node.innerXml).equals('');
      },
      '<element/>',
    );
    throwingTest<XmlElement>(
      'unsupported text node',
      '<element>contents</element>',
      (node) {
        check(node.firstChild).isA<XmlText>();
        node.firstChild!.innerXml = 'error';
      },
      Condition.it()
        ..throws<XmlNodeTypeException>().which(
          isXmlNodeTypeException(
            message: 'XmlNodeType.TEXT cannot have child nodes.',
            nodeCondition: Condition.it()..isA<XmlText>(),
            typesCondition: Condition.it()..isEmpty,
          ),
        ),
    );
    throwingTest<XmlElement>(
      'invalid xml leaves existing children untouched',
      '<element><keep/></element>',
      (node) => node.innerXml = '<unclosed>',
      Condition.it()..throws<XmlTagException>(),
    );
    throwingTest<XmlElement>(
      'invalid child node type leaves existing children untouched',
      '<element><keep/></element>',
      (node) => node.innerXml = '<?xml version="1.0"?><a/>',
      Condition.it()..throws<XmlNodeTypeException>(),
    );
  });
  group('outerXml', () {
    mutatingTest<XmlElement>(
      'single with other',
      '<element><child/></element>',
      (node) {
        check(node.firstChild!.outerXml).equals('<child/>');
        node.firstChild!.outerXml = '<other/>';
        check(node.firstChild!.outerXml).equals('<other/>');
      },
      '<element><other/></element>',
    );
    mutatingTest<XmlElement>(
      'single with multiple',
      '<element><child/></element>',
      (node) {
        final child = node.firstChild!;
        check(child.outerXml).equals('<child/>');
        child.outerXml = '<child1/> and <child2/>';
      },
      '<element><child1/> and <child2/></element>',
    );
    mutatingTest<XmlElement>(
      'multiple with empty',
      '<element><child1/> and <child2/></element>',
      (node) {
        check(node.children[1].outerXml).equals(' and ');
        node.children[1].outerXml = '';
        check(node.children.length).equals(2);
      },
      '<element><child1/><child2/></element>',
    );
  });
  group('insert', () {
    mutatingTest<XmlElement>(
      'element (attributes)',
      '<element attr1="value1"/>',
      (node) =>
          node.attributes.insert(1, XmlAttribute(XmlName('attr2'), 'value2')),
      '<element attr1="value1" attr2="value2"/>',
    );
    mutatingTest<XmlElement>(
      'element (children)',
      '<element>Hello</element>',
      (node) => node.children.insert(1, XmlText(' World')),
      '<element>Hello World</element>',
    );
    mutatingTest<XmlElement>(
      'element (copy attribute)',
      '<element1 attr1="value1"><element2 attr2="value2"/></element1>',
      (node) => node.children.first.attributes.insert(
        1,
        node.attributes.first.copy(),
      ),
      '<element1 attr1="value1"><element2 attr2="value2" attr1="value1"/></element1>',
    );
    mutatingTest<XmlElement>(
      'element (copy children)',
      '<element1><element2/></element1>',
      (node) => node.children.insert(1, node.children.first.copy()),
      '<element1><element2/><element2/></element1>',
    );
    mutatingTest<XmlElement>(
      'element (fragment children)',
      '<element1><element2/></element1>',
      (node) {
        final fragment = XmlDocumentFragment([
          XmlText('Hello'),
          XmlElement(XmlName('element3')),
          XmlComment('comment'),
        ]);
        node.children.insert(1, fragment);
      },
      '<element1><element2/>Hello<element3/><!--comment--></element1>',
    );
    mutatingTest<XmlElement>(
      'element (repeated fragment children)',
      '<element1><element2/></element1>',
      (node) {
        final fragment = XmlDocumentFragment([XmlElement(XmlName('element3'))]);
        node.children
          ..insert(0, fragment)
          ..insert(2, fragment);
      },
      '<element1><element3/><element2/></element1>',
    );
    throwingTest<XmlElement>(
      'element (attribute range error)',
      '<element attr1="value1"/>',
      (node) =>
          node.attributes.insert(2, XmlAttribute(XmlName('attr2'), 'value2')),
      throwsRangeError,
    );
    throwingTest<XmlElement>(
      'element (children range error)',
      '<element>Hello</element>',
      (node) => node.children.insert(2, XmlText(' World')),
      throwsRangeError,
    );
    final wrong = XmlAttribute(XmlName('invalid'), 'invalid');
    throwingTest<XmlDocument>(
      'element (attribute children)',
      '<element/>',
      (node) => node.children.insert(0, wrong),
      Condition.it()
        ..throws<XmlNodeTypeException>().which(
          isXmlNodeTypeException(
            node: wrong,
            typesCondition: Condition.it()..contains(XmlNodeType.ELEMENT),
          ),
        ),
    );
    mutatingTest<XmlDocument>(
      'element (parent move)',
      '<element1><element2/></element1>',
      (node) => node.children.insert(0, node.firstChild!),
      '<element1><element2/></element1>',
    );
  });
  group('insertAll', () {
    mutatingTest<XmlElement>(
      'element (attributes)',
      '<element attr1="value1"/>',
      (node) => node.attributes.insertAll(1, [
        XmlAttribute(XmlName('attr2'), 'value2'),
      ]),
      '<element attr1="value1" attr2="value2"/>',
    );
    mutatingTest<XmlElement>(
      'element (children)',
      '<element>Hello</element>',
      (node) => node.children.insertAll(1, [XmlText(' World')]),
      '<element>Hello World</element>',
    );
    mutatingTest<XmlElement>(
      'element (copy attribute)',
      '<element1 attr1="value1"><element2 attr2="value2"/></element1>',
      (node) => node.children.first.attributes.insertAll(1, [
        node.attributes.first.copy(),
      ]),
      '<element1 attr1="value1"><element2 attr2="value2" attr1="value1"/></element1>',
    );
    mutatingTest<XmlElement>(
      'element (copy children)',
      '<element1><element2/></element1>',
      (node) => node.children.insertAll(1, [node.children.first.copy()]),
      '<element1><element2/><element2/></element1>',
    );
    mutatingTest<XmlElement>(
      'element (fragment children)',
      '<element1><element2/></element1>',
      (node) {
        final fragment = XmlDocumentFragment([
          XmlText('Hello'),
          XmlElement(XmlName('element3')),
          XmlComment('comment'),
        ]);
        node.children.insertAll(1, [fragment]);
      },
      '<element1><element2/>Hello<element3/><!--comment--></element1>',
    );
    mutatingTest<XmlElement>(
      'element (repeated fragment children)',
      '<element1><element2/></element1>',
      (node) {
        final fragment = XmlDocumentFragment([XmlElement(XmlName('element3'))]);
        node.children.insertAll(0, [fragment, fragment]);
      },
      '<element1><element3/><element2/></element1>',
    );
    throwingTest<XmlElement>(
      'element (attribute range error)',
      '<element attr1="value1"/>',
      (node) => node.attributes.insertAll(2, [
        XmlAttribute(XmlName('attr2'), 'value2'),
      ]),
      throwsRangeError,
    );
    throwingTest<XmlElement>(
      'element (children range error)',
      '<element>Hello</element>',
      (node) => node.children.insertAll(2, [XmlText(' World')]),
      throwsRangeError,
    );
    final wrong = XmlAttribute(XmlName('invalid'), 'invalid');
    throwingTest<XmlDocument>(
      'element (attribute children)',
      '<element/>',
      (node) => node.children.insertAll(0, [wrong]),
      Condition.it()
        ..throws<XmlNodeTypeException>().which(
          isXmlNodeTypeException(
            node: wrong,
            typesCondition: Condition.it()..contains(XmlNodeType.ELEMENT),
          ),
        ),
    );
    mutatingTest<XmlDocument>(
      'element (parent move)',
      '<element1><element2/></element1>',
      (node) => node.children.insertAll(0, [node.firstChild!]),
      '<element1><element2/></element1>',
    );
  });
  group('[]=', () {
    mutatingTest<XmlElement>(
      'element (attributes)',
      '<element attr1="value1"/>',
      (node) => node.attributes[0] = XmlAttribute(XmlName('attr2'), 'value2'),
      '<element attr2="value2"/>',
    );
    mutatingTest<XmlElement>(
      'element (children)',
      '<element>Hello World</element>',
      (node) => node.children[0] = XmlText('Dart rocks'),
      '<element>Dart rocks</element>',
    );
    throwingTest<XmlElement>(
      'element (attribute range error)',
      '<element attr1="value1"/>',
      (node) => node.attributes[2] = XmlAttribute(XmlName('attr2'), 'value2'),
      throwsRangeError,
    );
    throwingTest<XmlElement>(
      'element (children range error)',
      '<element>Hello</element>',
      (node) => node.children[2] = XmlText(' World'),
      throwsRangeError,
    );
    final wrong = XmlAttribute(XmlName('invalid'), 'invalid');
    throwingTest<XmlDocument>(
      'element (attribute children)',
      '<element1><element2/></element1>',
      (node) => node.children[0] = wrong,
      Condition.it()
        ..throws<XmlNodeTypeException>().which(
          isXmlNodeTypeException(
            node: wrong,
            typesCondition: Condition.it()..contains(XmlNodeType.ELEMENT),
          ),
        ),
    );
    mutatingTest<XmlDocument>(
      'element (parent move, same index)',
      '<element1><element2/></element1>',
      (node) => node.children[0] = node.firstChild!,
      '<element1><element2/></element1>',
    );
  });
  group('remove', () {
    mutatingTest<XmlElement>(
      'attribute',
      '<element attr="value"/>',
      (node) => node.attributes.first.remove(),
      '<element/>',
    );
    mutatingTest<XmlElement>(
      'element',
      '<element>Hello World</element>',
      (node) => node.children.first.remove(),
      '<element/>',
    );
    mutatingTest<XmlElement>(
      'element (attributes)',
      '<element attr="value"/>',
      (node) => node.attributes.remove(node.attributes.first),
      '<element/>',
    );
    mutatingTest<XmlElement>(
      'element (children)',
      '<element>Hello World</element>',
      (node) => node.children.remove(node.children.first),
      '<element/>',
    );
    mutatingTest<XmlElement>(
      'element (attribute children)',
      '<element>Hello World</element>',
      (node) {
        final wrong = XmlAttribute(XmlName('invalid'), 'invalid');
        node.children.remove(wrong);
      },
      '<element>Hello World</element>',
    );
  });
  group('removeAt', () {
    mutatingTest<XmlElement>(
      'element (attributes)',
      '<element attr1="value1" attr2="value2"/>',
      (node) => node.attributes.removeAt(1),
      '<element attr1="value1"/>',
    );
    throwingTest<XmlElement>(
      'element (attribute range error)',
      '<element attr1="value1" attr2="value2"/>',
      (node) => node.attributes.removeAt(2),
      throwsRangeError,
    );
    mutatingTest<XmlElement>(
      'element (children)',
      '<element>Hello World</element>',
      (node) => node.children.removeAt(0),
      '<element/>',
    );
    throwingTest<XmlDocument>(
      'element (children range error)',
      '<element>Hello World</element>',
      (node) => node.children.removeAt(2),
      throwsRangeError,
    );
  });
  group('removeWhere', () {
    mutatingTest<XmlElement>(
      'element (attributes)',
      '<element attr1="value1" attr2="value2"/>',
      (node) =>
          node.attributes.removeWhere((node) => node.localName == 'attr2'),
      '<element attr1="value1"/>',
    );
    mutatingTest<XmlElement>(
      'element (children)',
      '<element1><element2/><element3/></element1>',
      (node) => node.children.removeWhere(
        (node) => node is XmlElement && node.localName == 'element3',
      ),
      '<element1><element2/></element1>',
    );
  });
  group('retainWhere', () {
    mutatingTest<XmlElement>(
      'element (attributes)',
      '<element attr1="value1" attr2="value2"/>',
      (node) =>
          node.attributes.retainWhere((node) => node.localName == 'attr1'),
      '<element attr1="value1"/>',
    );
    mutatingTest<XmlElement>(
      'element (children)',
      '<element1><element2/><element3/></element1>',
      (node) => node.children.retainWhere(
        (node) => node is XmlElement && node.localName == 'element2',
      ),
      '<element1><element2/></element1>',
    );
  });
  group('clear', () {
    mutatingTest<XmlElement>(
      'element (attributes)',
      '<element attr1="value1" attr2="value2"/>',
      (node) => node.attributes.clear(),
      '<element/>',
    );
    mutatingTest<XmlElement>(
      'element (children)',
      '<element1><element2/><element3/></element1>',
      (node) => node.children.clear(),
      '<element1/>',
    );
  });
  group('removeLast', () {
    mutatingTest<XmlElement>(
      'element (attributes)',
      '<element attr1="value1" attr2="value2"/>',
      (node) => node.attributes.removeLast(),
      '<element attr1="value1"/>',
    );
    throwingTest<XmlElement>(
      'element (attribute range error)',
      '<element/>',
      (node) => node.attributes.removeLast(),
      throwsRangeError,
    );
    mutatingTest<XmlElement>(
      'element (children)',
      '<element>Hello World</element>',
      (node) => node.children.removeLast(),
      '<element/>',
    );
    throwingTest<XmlElement>(
      'element (children range error)',
      '<element/>',
      (node) => node.children.removeLast(),
      throwsRangeError,
    );
  });
  group('removeRange', () {
    mutatingTest<XmlElement>(
      'element (attributes)',
      '<element attr1="value1" attr2="value2"/>',
      (node) => node.attributes.removeRange(0, 1),
      '<element attr2="value2"/>',
    );
    throwingTest<XmlElement>(
      'element (attribute range error)',
      '<element attr1="value1" attr2="value2"/>',
      (node) => node.attributes.removeRange(0, 3),
      throwsRangeError,
    );
    mutatingTest<XmlElement>(
      'element (children)',
      '<element1><element2/><element3/></element1>',
      (node) => node.children.removeRange(1, 2),
      '<element1><element2/></element1>',
    );
    throwingTest<XmlElement>(
      'element (children range error)',
      '<element1><element2/><element3/></element1>',
      (node) => node.children.removeRange(0, 3),
      throwsRangeError,
    );
  });
  group('setRange', () {
    mutatingTest<XmlElement>(
      'element (attributes)',
      '<element attr1="value1" attr2="value2"/>',
      (node) => node.attributes.setRange(0, 1, [
        XmlAttribute(XmlName('attr3'), 'value3'),
      ]),
      '<element attr3="value3" attr2="value2"/>',
    );
    throwingTest<XmlElement>(
      'element (attribute range error)',
      '<element attr1="value1" attr2="value2"/>',
      (node) => node.attributes.setRange(0, 3, [
        XmlAttribute(XmlName('attr3'), 'value3'),
        XmlAttribute(XmlName('attr4'), 'value4'),
        XmlAttribute(XmlName('attr5'), 'value5'),
      ]),
      throwsRangeError,
    );
    mutatingTest<XmlElement>(
      'element (children)',
      '<element1><element2/><element3/></element1>',
      (node) => node.children.setRange(1, 2, [XmlElement(XmlName('element4'))]),
      '<element1><element2/><element4/></element1>',
    );
    throwingTest<XmlElement>(
      'element (children range error)',
      '<element1><element2/><element3/></element1>',
      (node) => node.children.setRange(0, 3, [
        XmlElement(XmlName('element4')),
        XmlElement(XmlName('element5')),
        XmlElement(XmlName('element6')),
      ]),
      throwsRangeError,
    );
    mutatingTest<XmlElement>(
      'element (children takes only end - start elements)',
      '<element1><a/><b/><c/></element1>',
      (node) => node.children.setRange(0, 1, [
        XmlElement.tag('x'),
        XmlElement.tag('y'),
      ]),
      '<element1><x/><b/><c/></element1>',
    );
    mutatingTest<XmlElement>(
      'element (children with skipCount)',
      '<element1><a/><b/><c/></element1>',
      (node) => node.children.setRange(0, 1, [
        XmlElement.tag('x'),
        XmlElement.tag('y'),
        XmlElement.tag('z'),
      ], 1),
      '<element1><y/><b/><c/></element1>',
    );
    mutatingTest<XmlElement>(
      'element (empty range is a no-op)',
      '<element1><a/><b/></element1>',
      (node) => node.children.setRange(1, 1, []),
      '<element1><a/><b/></element1>',
    );
    throwingTest<XmlElement>(
      'element (too few elements throws StateError)',
      '<element1><a/><b/><c/></element1>',
      (node) => node.children.setRange(0, 2, [XmlElement.tag('x')]),
      Condition.it()..throws<StateError>(),
    );
    throwingTest<XmlElement>(
      'element (negative skipCount throws RangeError)',
      '<element1><a/><b/></element1>',
      (node) => node.children.setRange(0, 1, [XmlElement.tag('x')], -1),
      throwsRangeError,
    );
  });
  group('replace', () {
    mutatingTest<XmlElement>(
      'element node with text',
      '<element><child/></element>',
      (node) => node.firstChild!.replace(XmlText('child')),
      '<element>child</element>',
    );
    mutatingTest<XmlElement>(
      'element text with node',
      '<element>child</element>',
      (node) => node.firstChild!.replace(XmlElement(XmlName('child'))),
      '<element><child/></element>',
    );
    mutatingTest<XmlElement>(
      'element attribute with attribute',
      '<element attr1="value1"/>',
      (node) => node.attributes.first.replace(
        XmlAttribute(XmlName('attr2'), 'value2'),
      ),
      '<element attr2="value2"/>',
    );
    mutatingTest<XmlElement>(
      'element text with empty fragment',
      '<element><child/></element>',
      (node) => node.firstChild!.replace(XmlDocumentFragment()),
      '<element/>',
    );
    mutatingTest<XmlElement>(
      'element text with one element fragment',
      '<element><child/></element>',
      (node) =>
          node.firstChild!.replace(XmlDocumentFragment([XmlText('child')])),
      '<element>child</element>',
    );
    mutatingTest<XmlElement>(
      'element text with multiple element fragment',
      '<element><child/></element>',
      (node) => node.firstChild!.replace(
        XmlDocumentFragment([
          XmlElement(XmlName('child1')),
          XmlElement(XmlName('child2')),
        ]),
      ),
      '<element><child1/><child2/></element>',
    );
    mutatingTest<XmlElement>(
      'element node with multiple element fragment',
      '<element>before<child/>after</element>',
      (node) => node.children[1].replace(
        XmlDocumentFragment([
          XmlElement(XmlName('child1')),
          XmlElement(XmlName('child2')),
        ]),
      ),
      '<element>before<child1/><child2/>after</element>',
    );
    throwingTest<XmlAttribute>(
      'replace attribute with non-attribute throws XmlNodeTypeException',
      '<element attr="1"/>',
      (node) => node.replace(XmlElement.tag('other')),
      Condition.it()..throws<XmlNodeTypeException>(),
    );
  });
  group('before and after', () {
    mutatingTest<XmlElement>(
      'before',
      '<element><child/></element>',
      (node) => node.firstChild!.before(XmlElement(XmlName('sibling'))),
      '<element><sibling/><child/></element>',
    );
    mutatingTest<XmlElement>(
      'after',
      '<element><child/></element>',
      (node) => node.firstChild!.after(XmlElement(XmlName('sibling'))),
      '<element><child/><sibling/></element>',
    );
    mutatingTest<XmlAttribute>(
      'before attribute',
      '<element b="2"/>',
      (node) => node.before(XmlAttribute(XmlName('a'), '1')),
      '<element a="1" b="2"/>',
    );
    mutatingTest<XmlAttribute>(
      'after attribute',
      '<element a="1"/>',
      (node) => node.after(XmlAttribute(XmlName('b'), '2')),
      '<element a="1" b="2"/>',
    );
    throwingTest<XmlAttribute>(
      'before attribute with non-attribute throws XmlNodeTypeException',
      '<element attr="1"/>',
      (node) => node.before(XmlElement.tag('other')),
      Condition.it()..throws<XmlNodeTypeException>(),
    );
    throwingTest<XmlAttribute>(
      'after attribute with non-attribute throws XmlNodeTypeException',
      '<element attr="1"/>',
      (node) => node.after(XmlElement.tag('other')),
      Condition.it()..throws<XmlNodeTypeException>(),
    );
  });
  group('wrap and unwrap', () {
    mutatingTest<XmlElement>(
      'wrap',
      '<element><child/></element>',
      (node) => node.firstChild!.wrap(XmlElement(XmlName('wrapper'))),
      '<element><wrapper><child/></wrapper></element>',
    );
    throwingTest<XmlDoctype>(
      'wrap doctype throws XmlNodeTypeException without mutating document',
      '<!DOCTYPE root><root/>',
      (node) => node.wrap(XmlElement.tag('wrapper')),
      Condition.it()..throws<XmlNodeTypeException>(),
    );
    throwingTest<XmlDeclaration>(
      'wrap declaration throws XmlNodeTypeException without mutating document',
      '<?xml version="1.0"?><root/>',
      (node) => node.wrap(XmlElement.tag('wrapper')),
      Condition.it()..throws<XmlNodeTypeException>(),
    );
    throwingTest<XmlAttribute>(
      'wrap attribute throws XmlNodeTypeException without mutating element',
      '<root attr="1"/>',
      (node) => node.wrap(XmlElement.tag('wrapper')),
      Condition.it()..throws<XmlNodeTypeException>(),
    );
    mutatingTest<XmlElement>(
      'unwrap',
      '<element><wrapper><child1/><child2/></wrapper></element>',
      (node) => node.firstChild!.unwrap(),
      '<element><child1/><child2/></element>',
    );
    mutatingTest<XmlElement>(
      'unwrap empty element',
      '<element><wrapper/></element>',
      (node) => node.firstChild!.unwrap(),
      '<element/>',
    );
    mutatingTest<XmlAttribute>(
      'unwrap attribute',
      '<element attr="1"/>',
      (node) => node.unwrap(),
      '<element/>',
    );
  });
  group('prepend', () {
    mutatingTest<XmlElement>(
      'prepend',
      '<element><child2/></element>',
      (node) => node.prepend(XmlElement(XmlName('child1'))),
      '<element><child1/><child2/></element>',
    );
  });
  group('replaceRange', () {
    mutatingTest<XmlElement>(
      'element (attributes)',
      '<element attr1="value1" attr2="value2"/>',
      (node) => node.attributes.replaceRange(0, 1, [
        XmlAttribute(XmlName('attr3'), 'value3'),
      ]),
      '<element attr3="value3" attr2="value2"/>',
    );
    throwingTest<XmlElement>(
      'element (attribute range error)',
      '<element attr1="value1" attr2="value2"/>',
      (node) => node.attributes.replaceRange(0, 3, [
        XmlAttribute(XmlName('attr3'), 'value3'),
        XmlAttribute(XmlName('attr4'), 'value4'),
        XmlAttribute(XmlName('attr5'), 'value5'),
      ]),
      throwsRangeError,
    );
    mutatingTest<XmlElement>(
      'element (children)',
      '<element1><element2/><element3/></element1>',
      (node) =>
          node.children.replaceRange(1, 2, [XmlElement(XmlName('element4'))]),
      '<element1><element2/><element4/></element1>',
    );
    throwingTest<XmlElement>(
      'element (children range error)',
      '<element1><element2/><element3/></element1>',
      (node) => node.children.replaceRange(0, 3, [
        XmlElement(XmlName('element4')),
        XmlElement(XmlName('element5')),
        XmlElement(XmlName('element6')),
      ]),
      throwsRangeError,
    );
  });
  group('unsupported method', () {
    throwingTest<XmlDocument>(
      'fillRange',
      '<element/>',
      (node) => node.children.fillRange(0, 1),
      throwsUnsupportedError,
    );
    throwingTest<XmlDocument>(
      'setAll',
      '<element/>',
      (node) => node.children.setAll(0, []),
      throwsUnsupportedError,
    );
    throwingTest<XmlDocument>(
      'length',
      '<element/>',
      (node) => node.children.length = 2,
      throwsUnsupportedError,
    );
  });
}
