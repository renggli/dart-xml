import 'package:checks/checks.dart';
import 'package:test/scaffolding.dart';
import 'package:xml/xml.dart';

void main() {
  test('basic', () {
    final node = XmlDocument.parse('<data/>');
    check(node.parent).isNull;
    check(node.parentElement).isNull;
    check(node.root).identicalTo(node);
    check(node.document).identicalTo(node);
    check(node.depth).equals(0);
    check(node.attributes).isEmpty;
    check(node.elementAttributes).isEmpty;
    check(node.children).length.equals(1);
    check(node.value).isNull;
    // ignore: deprecated_member_use_from_same_package
    check(node.text).isEmpty;
    check(node.nodeType).equals(XmlNodeType.DOCUMENT);
    check(node.toString()).equals('<data/>');
  });
  test('definition', () {
    final node = XmlDocument.parse(
      '<?xml version="1.0" encoding="UTF-8"?>'
      '<element/>',
    );
    check(node.children).length.equals(2);
    check(node.toString()).equals(
      '<?xml version="1.0" encoding="UTF-8"?>'
      '<element/>',
    );
  });
  test('comments and whitespace', () {
    final node = XmlDocument.parse(
      '<?xml version="1.0" encoding="UTF-8"?> '
      '<!-- before -->\n<element/>\t<!-- after -->',
    );
    check(node.attributes).isEmpty;
    check(node.elementAttributes).isEmpty;
    check(node.children).length.equals(7);
    check(node.toString()).equals(
      '<?xml version="1.0" encoding="UTF-8"?> '
      '<!-- before -->\n<element/>\t<!-- after -->',
    );
    check(node.toXmlString(pretty: true)).equals(
      '<?xml version="1.0" encoding="UTF-8"?>\n'
      '<!-- before -->\n<element/>\n<!-- after -->',
    );
  });
  test('empty', () {
    final document = XmlDocument();
    check(document.declaration).isNull;
    check(document.doctypeElement).isNull;
    check(() => document.rootElement).throws<StateError>();
  });
  test('attributes', () {
    final document = XmlDocument();
    check(document.attributes).isEmpty;
    check(document.elementAttributes).isEmpty;
    check(document.getAttribute('attr')).isNull;
    check(document.getAttributeNode('attr')).isNull;
    check(() => document.setAttribute('attr', 'value'))
        .throws<UnsupportedError>();
    check(() => document.removeAttribute('attr')).throws<UnsupportedError>();
    check(() => document.attributes.add(XmlAttribute(XmlName('attr'), 'value')))
        .throws<UnsupportedError>();
  });
  group('getElementById', () {
    test('id, xml:id, and simple DTD ID', () {
      final document = XmlDocument.parse('''
<!DOCTYPE root [
  <!ATTLIST item customId ID #REQUIRED>
]>
<root>
  <user id="u1" name="Alice"/>
  <user xml:id="u2" name="Bob"/>
  <item customId="i1" value="Widget"/>
</root>
''');
      check(document.getElementById('u1')?.getAttribute('name'))
          .equals('Alice');
      check(document.getElementById('u2')?.getAttribute('name')).equals('Bob');
      check(document.getElementById('i1')?.getAttribute('value'))
          .equals('Widget');
      check(document.getElementById('u3')).isNull;
    });
    test('multi-attribute ATTLIST declarations', () {
      final document = XmlDocument.parse('''
<!DOCTYPE root [
  <!ATTLIST item
    name CDATA "a > b"
    size (small | large) "small"
    fmt NOTATION (png | svg) #IMPLIED
    fixed CDATA #FIXED "ID"
    key ID #IMPLIED
    altKey ID #IMPLIED>
]>
<root>
  <item name="foo" fixed="ID" key="k1" altKey="k2"/>
</root>
''');
      check(document.getElementById('k1')?.getAttribute('name')).equals('foo');
      check(document.getElementById('k2')?.getAttribute('name')).equals('foo');
      check(document.getElementById('ID')).isNull;
    });
    test('prefixed element and attribute names in ATTLIST', () {
      final document = XmlDocument.parse('''
<!DOCTYPE root [
  <!ATTLIST ns:item ns:key ID #IMPLIED>
  <!ATTLIST item plainKey ID #IMPLIED>
]>
<root xmlns:ns="urn:ns" xmlns:other="urn:other">
  <ns:item ns:key="k1" label="prefixed"/>
  <other:item other:plainKey="k2" label="wrong-prefix"/>
  <item plainKey="k3" label="plain"/>
</root>
''');
      check(document.getElementById('k1')?.getAttribute('label'))
          .equals('prefixed');
      check(document.getElementById('k2')).isNull;
      check(document.getElementById('k3')?.getAttribute('label'))
          .equals('plain');
    });
    test('ignores commented, PI, entity-literal, and wrong-case ATTLIST', () {
      final document = XmlDocument.parse('''
<!DOCTYPE root [
  <!-- <!ATTLIST item commentedId ID #IMPLIED> -->
  <?pi <!ATTLIST item piId ID #IMPLIED> ?>
  <!ENTITY fake "<!ATTLIST item entityId ID #IMPLIED>">
  <!ATTLIST item lowerType id #IMPLIED>
]>
<root>
  <item commentedId="c1" piId="p1" entityId="e1" lowerType="l1"/>
</root>
''');
      check(document.getElementById('c1')).isNull;
      check(document.getElementById('p1')).isNull;
      check(document.getElementById('e1')).isNull;
      check(document.getElementById('l1')).isNull;
    });
    test('enforces DTD first-declaration-wins for attribute types', () {
      final cdataFirst = XmlDocument.parse('''
<!DOCTYPE root [
  <!ATTLIST item code CDATA #IMPLIED>
  <!ATTLIST item code ID #IMPLIED>
]>
<root>
  <item code="x1"/>
</root>
''');
      check(cdataFirst.getElementById('x1')).isNull;

      final idFirst = XmlDocument.parse('''
<!DOCTYPE root [
  <!ATTLIST item code ID #IMPLIED>
  <!ATTLIST item code CDATA #IMPLIED>
]>
<root>
  <item code="x1" name="winner"/>
</root>
''');
      check(idFirst.getElementById('x1')?.getAttribute('name'))
          .equals('winner');

      final sameAttlist = XmlDocument.parse('''
<!DOCTYPE root [
  <!ATTLIST item
    code CDATA #IMPLIED
    code ID #IMPLIED
    other ID #IMPLIED
    other CDATA #IMPLIED>
]>
<root>
  <item code="x1" other="x2" name="same"/>
</root>
''');
      check(sameAttlist.getElementById('x1')).isNull;
      check(sameAttlist.getElementById('x2')?.getAttribute('name'))
          .equals('same');
    });
    test('handles apostrophes in DTD comments and processing instructions', () {
      final document = XmlDocument.parse('''
<!DOCTYPE root [
  <!-- don't treat <!ATTLIST item bad1 ID #IMPLIED> as real -->
  <?pi don't <!ATTLIST item bad2 ID #IMPLIED> ?>
  <!ATTLIST item realId ID #IMPLIED>
]>
<root>
  <item bad1="b1" bad2="b2" realId="r1" label="ok"/>
</root>
''');
      check(document.getElementById('b1')).isNull;
      check(document.getElementById('b2')).isNull;
      check(document.getElementById('r1')?.getAttribute('label')).equals('ok');
    });
    test('handles tight ATTLIST syntax without optional whitespace', () {
      final document = XmlDocument.parse('''
<!DOCTYPE root [
  <!ATTLIST item a CDATA #FIXED"ID" b(x|y)"x" key ID #IMPLIED>
]>
<root>
  <item a="ID" b="x" key="k1" label="tight"/>
</root>
''');
      check(document.getElementById('ID')).isNull;
      check(document.getElementById('x')).isNull;
      check(document.getElementById('k1')?.getAttribute('label'))
          .equals('tight');
    });
    test('handles malformed and unterminated ATTLIST declarations safely', () {
      for (final subset in [
        '<!ATTLIST >',
        '<!ATTLIST item',
        '<!ATTLIST item attr',
        '<!ATTLIST item attr (x|y',
        '<!ATTLIST item attr CDATA "unterminated',
        '<!ATTLIST item (x|y) attr ID #IMPLIED>',
        '<!ATTLIST item attr>',
        '<!-- unterminated comment',
        '<?pi unterminated pi',
      ]) {
        final document = XmlDocument([
          XmlDoctype('root', null, subset),
          XmlElement(XmlName('root'), [], [
            XmlElement(XmlName('item'), [XmlAttribute(XmlName('id'), 'ok')]),
          ]),
        ]);
        check(document.getElementById('ok')?.name.local).equals('item');
        check(document.getElementById('missing')).isNull;
      }
    });
    test('handles single-quoted #FIXED attribute defaults in ATTLIST', () {
      final document = XmlDocument.parse('''
<!DOCTYPE root [
  <!ATTLIST item fixed CDATA #FIXED 'fixed-val' uid ID #IMPLIED>
]>
<root><item uid="id1"/></root>
''');
      check(document.getElementById('id1')?.getAttribute('uid')).equals('id1');
      check(document.getElementById('fixed-val')).isNull;
    });
  });
  test('validateNamespace', () {
    check(() => XmlDocument.parse('<a:b/>')).returnsNormally();
    check(() => XmlDocument.parse('<a:b/>', validateNamespace: true))
        .throws<XmlNamespaceException>();
  });
  test('validateAttributes', () {
    check(
      () => XmlDocument.parse(
        '<user role="guest" role="admin"/>',
        validateAttributes: true,
      ),
    ).throws<XmlAttributeException>();
    check(() => XmlDocument.parse('<user role="guest" role="admin"/>'))
        .returnsNormally();
  });
}
