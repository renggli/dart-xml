import 'package:checks/checks.dart';
import 'package:test/scaffolding.dart';
import 'package:xml/xml.dart';
import 'package:xml/xpath.dart';

import '../helpers.dart';

void main() {
  const input =
      '<?xml version="1.0"?>'
      '<r><a0/><a1><b1/></a1><a2 b1="1" b2="2"><c1/><c2>'
      '<d1></d1></c2></a2><a3><b2/></a3><a4/></r>';
  final document = XmlDocument.parse(input);
  final current = document.findAllElements('a2').single;
  test('..', () {
    expectXPath(current, '..', [document.rootElement]);
  });
  test('.', () {
    expectXPath(current, '.', [
      '<a2 b1="1" b2="2"><c1/><c2><d1></d1></c2></a2>',
    ]);
  });
  test('/', () {
    final document = XmlDocument.parse('<r/>');
    expectXPath(document, '/', [document]);
  });
  test('/*', () {
    expectXPath(current, '/*', [document.rootElement]);
  });
  test('//*', () {
    expectXPath(current, '//*', [
      document.rootElement,
      '<a0/>',
      '<a1><b1/></a1>',
      '<b1/>',
      '<a2 b1="1" b2="2"><c1/><c2><d1></d1></c2></a2>',
      '<c1/>',
      '<c2><d1></d1></c2>',
      '<d1></d1>',
      '<a3><b2/></a3>',
      '<b2/>',
      '<a4/>',
    ]);
  });
  test('@*', () {
    expectXPath(current, '@*', ['b1="1"', 'b2="2"']);
  });
  test('ancestor::*', () {
    expectXPath(current, 'ancestor::*', [document.rootElement]);
    expectXPath(current.firstElementChild, 'ancestor::*', [
      document.rootElement,
      current,
    ], axisDirection: AxisDirection.reverse);
  });
  test('ancestor-or-self::*', () {
    expectXPath(current, 'ancestor-or-self::*', [
      document.rootElement,
      current,
    ], axisDirection: AxisDirection.reverse);
  });
  test('attribute::*', () {
    expectXPath(current, 'attribute::*', [
      'b1="1"',
      'b2="2"',
    ], axisDirection: AxisDirection.forward);
  });
  test('child::*', () {
    expectXPath(current, 'child::*', [
      '<c1/>',
      '<c2><d1></d1></c2>',
    ], axisDirection: AxisDirection.forward);
  });
  test('descendant::*', () {
    expectXPath(current, 'descendant::*', [
      '<c1/>',
      '<c2><d1></d1></c2>',
      '<d1></d1>',
    ], axisDirection: AxisDirection.forward);
  });
  test('descendant-or-self::*', () {
    expectXPath(current, 'descendant-or-self::*', [
      '<a2 b1="1" b2="2"><c1/><c2><d1></d1></c2></a2>',
      '<c1/>',
      '<c2><d1></d1></c2>',
      '<d1></d1>',
    ], axisDirection: AxisDirection.forward);
  });
  test('following::*', () {
    expectXPath(current, 'following::*', [
      '<a3><b2/></a3>',
      '<b2/>',
      '<a4/>',
    ], axisDirection: AxisDirection.forward);
  });
  test('following-sibling::*', () {
    expectXPath(current, 'following-sibling::*', [
      '<a3><b2/></a3>',
      '<a4/>',
    ], axisDirection: AxisDirection.forward);
  });
  test('parent::*', () {
    expectXPath(current, 'parent::*', [
      document.rootElement,
    ], axisDirection: AxisDirection.forward);
  });
  test('namespace::*', () {
    expectXPath(current, 'namespace::*', [
      'xmlns:xml="http://www.w3.org/XML/1998/namespace"',
    ], axisDirection: AxisDirection.forward);
  });
  test('preceding::*', () {
    expectXPath(current, 'preceding::*', [
      '<a0/>',
      '<a1><b1/></a1>',
      '<b1/>',
    ], axisDirection: AxisDirection.reverse);
  });
  test('preceding-sibling::*', () {
    expectXPath(current, 'preceding-sibling::*', [
      '<a0/>',
      '<a1><b1/></a1>',
    ], axisDirection: AxisDirection.reverse);
  });
  test('self::*', () {
    expectXPath(current, 'self::*', [
      '<a2 b1="1" b2="2"><c1/><c2><d1></d1></c2></a2>',
    ], axisDirection: AxisDirection.forward);
  });

  group('document-level filtering', () {
    const inputWithProlog = '''<?xml version="1.0"?>
<!DOCTYPE root>
<root>
  <child/>
</root>''';
    final doc = XmlDocument.parse(inputWithProlog);

    test('child axis on document excludes declaration and doctype', () {
      expectXPath(doc, 'child::node()', ['<root>\n  <child/>\n</root>']);
      expectXPath(doc, '/child::*', ['<root>\n  <child/>\n</root>']);
    });

    test('descendant axis from document excludes declaration and doctype', () {
      final nodes = doc.xpath('//node()');
      check(nodes.any((n) => n is XmlDeclaration || n is XmlDoctype)).isFalse;
    });

    test('preceding-sibling and following-sibling on root element ignore non-xpath nodes', () {
      final root = doc.rootElement;
      expectXPath(root, 'preceding-sibling::node()', const []);
      expectXPath(root, 'following-sibling::node()', const []);
    });

    test('sibling axes on document node return empty', () {
      expectXPath(doc, 'following-sibling::node()', const []);
      expectXPath(doc, 'preceding-sibling::node()', const []);
    });

    test('sibling axes on attribute node return empty', () {
      final attr = current.attributes.first;
      expectXPath(attr, 'following-sibling::node()', const []);
      expectXPath(attr, 'preceding-sibling::node()', const []);
    });

    test('sibling axes on namespace node return empty', () {
      final ns = current.namespaces.first;
      expectXPath(ns, 'following-sibling::node()', const []);
      expectXPath(ns, 'preceding-sibling::node()', const []);
    });

    test(
      'preceding axis on attribute node returns preceding nodes of parent',
      () {
        final attr = current.attributes.first;
        expectXPath(attr, 'preceding::*', [
          '<a0/>',
          '<a1><b1/></a1>',
          '<b1/>',
        ], axisDirection: AxisDirection.reverse);
      },
    );

    test(
      'preceding axis on namespace node returns preceding nodes of parent',
      () {
        final ns = current.xpath('namespace::*').first;
        expectXPath(ns, 'preceding::*', [
          '<a0/>',
          '<a1><b1/></a1>',
          '<b1/>',
        ], axisDirection: AxisDirection.reverse);
      },
    );

    test(
      'following axis on namespace node returns children and following nodes',
      () {
        final ns = current.xpath('namespace::*').first;
        expectXPath(ns, 'following::*', [
          '<c1/>',
          '<c2><d1></d1></c2>',
          '<d1></d1>',
          '<a3><b2/></a3>',
          '<b2/>',
          '<a4/>',
        ], axisDirection: AxisDirection.forward);
      },
    );
  });

  test('following axis on namespace retains nested document order', () {
    final doc = XmlDocument.parse(
      '<root xmlns:p="urn:p"><a><b><c/></b></a><d/></root>',
    );
    final nodes = doc.rootElement.xpath('namespace::p/following::*');
    check(nodes.map((node) => (node as XmlElement).name.local).toList())
        .deepEquals(['a', 'b', 'c', 'd']);
  });

  test(
    'namespace followers cross ancestor boundaries and filter attributes',
    () {
      final doc = XmlDocument.parse(
        '<root xmlns:p="urn:p"><before/><branch><context a="1">'
        'text<!--inside--><child b="2"/></context><sibling/>'
        '</branch><after c="3"><last/></after></root>',
      );
      final context = doc.findAllElements('context').single;
      final namespace = context.xpath('namespace::p').single;
      expectXPath(namespace, 'following::node()', [
        'text',
        '<!--inside-->',
        '<child b="2"/>',
        '<sibling/>',
        '<after c="3"><last/></after>',
        '<last/>',
      ], axisDirection: AxisDirection.forward);
      expectXPath(namespace, 'following::*[1]', ['<child b="2"/>']);
      expectXPath(namespace, 'following::*[last()]', ['<last/>']);
      final followers = namespace.xpath('following::*');
      check(followers.toList()).deepEquals(followers.toList());
      check(context.toXmlString())
          .equals('<context a="1">text<!--inside--><child b="2"/></context>');
    },
  );

  group('namespace axis edge cases', () {
    const nsXml = '''<root xmlns="http://default.com" xmlns:ns="http://ns.com">
  <child xmlns:c="http://child.com"/>
</root>''';
    final doc = XmlDocument.parse(nsXml);
    final root = doc.rootElement;
    final child = root.findAllElements('child').single;

    test('parent of namespace node is the element itself', () {
      final parentOfNs = root.xpath('namespace::*[local-name()="ns"]/..');
      check(parentOfNs.single).equals(root);
    });

    test('parent of inherited namespace node is the inheriting element', () {
      final parentOfInheritedNs = child.xpath(
        'namespace::*[local-name()="ns"]/..',
      );
      check(parentOfInheritedNs.single).equals(child);
    });

    test('node comparison "is" on namespace nodes', () {
      check(doc.xpathEvaluate('/*[1]/namespace::ns is /*[1]/namespace::ns'))
          .isXPathSequence([true]);
      check(
        doc.xpathEvaluate(
          '/*[1]/namespace::ns is /*[1]/child[1]/namespace::ns',
        ),
      ).isXPathSequence([false]);
    });

    test('axes on detached namespace node return empty', () {
      final detached = XmlNamespace('p', 'urn:p');
      expectXPath(detached, 'following::*', []);
      expectXPath(detached, 'preceding::*', []);
      expectXPath(detached, 'following-sibling::*', []);
      expectXPath(detached, 'preceding-sibling::*', []);
    });
  });
}
