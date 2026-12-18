import 'package:checks/checks.dart';
import 'package:test/scaffolding.dart';
import 'package:xml/xml.dart';

import '../utils/assertions.dart';
import '../utils/checks.dart';

void main() {
  test('basic', () {
    final builder = XmlNodeBuilder();
    builder.declaration(encoding: 'UTF-8');
    builder.processing(
      'xml-stylesheet',
      'href="/style.css" type="text/css" title="default stylesheet"',
    );
    builder.element(
      'bookstore',
      nest: () {
        builder.comment('Only one book?');
        builder.element(
          'book',
          nest: () {
            builder.element(
              'title',
              nest: () {
                builder.attribute('lang', 'en');
                builder.text('Harry ');
                builder.cdata('Potter');
              },
            );
            builder.element('price', nest: 29.99);
          },
        );
      },
    );
    final document = builder.buildDocument();
    final actual = document.toString();
    const expected =
        '<?xml version="1.0" encoding="UTF-8"?>'
        '<?xml-stylesheet href="/style.css" type="text/css" title="default stylesheet"?>'
        '<bookstore>'
        '<!--Only one book?-->'
        '<book>'
        '<title lang="en">Harry <![CDATA[Potter]]></title>'
        '<price>29.99</price>'
        '</book>'
        '</bookstore>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(document);
  });
  test('all', () {
    final builder = XmlNodeBuilder();
    builder.declaration();
    builder.doctype('note', systemId: 'Note.dtd');
    builder.processing('processing', 'instruction');
    builder.element(
      'element1',
      attributes: {'attribute1': 'value1'},
      nest: () {
        builder.attribute(
          'attribute2',
          'value2',
          attributeType: XmlAttributeType.DOUBLE_QUOTE,
        );
        builder.attribute(
          'attribute3',
          'value3',
          attributeType: XmlAttributeType.SINGLE_QUOTE,
        );
        builder.element('element2');
        builder.comment('comment');
        builder.cdata('cdata');
        builder.text('textual');
      },
    );
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected =
        '<?xml version="1.0"?>'
        '<!DOCTYPE note SYSTEM "Note.dtd">'
        '<?processing instruction?>'
        '<element1 attribute1="value1" attribute2="value2" '
        'attribute3=\'value3\'>'
        '<element2/>'
        '<!--comment-->'
        '<![CDATA[cdata]]>'
        'textual'
        '</element1>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('self-closing', () {
    final builder = XmlNodeBuilder();
    builder.element(
      'element',
      nest: () {
        builder.element('self-closing-default');
        builder.element('self-closing-true', isSelfClosing: true);
        builder.element(
          'self-closing-true-with-children',
          isSelfClosing: true,
          nest: '!',
        );
        builder.element('self-closing-false', isSelfClosing: false);
      },
    );
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected =
        '<element>'
        '<self-closing-default/>'
        '<self-closing-true/>'
        '<self-closing-true-with-children>!</self-closing-true-with-children>'
        '<self-closing-false></self-closing-false>'
        '</element>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('nested callback', () {
    final builder = XmlNodeBuilder();
    builder.element(
      'element',
      nest: () {
        builder.element('nested');
      },
    );
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected = '<element><nested/></element>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('nested callback with inner builder', () {
    final builder = XmlNodeBuilder();
    builder.element(
      'element',
      nest: (XmlNodeBuilder innerBuilder) {
        check(innerBuilder).identicalTo(builder);
        innerBuilder.element('nested');
      },
    );
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected = '<element><nested/></element>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('nested string', () {
    final builder = XmlNodeBuilder();
    builder.element('element', nest: 'string');
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected = '<element>string</element>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('nested iterable', () {
    final builder = XmlNodeBuilder();
    builder.element(
      'element',
      nest: [
        () => builder.text('st'),
        'ri',
        ['n', 'g'],
      ],
    );
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected = '<element>string</element>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('nested node (element)', () {
    final builder = XmlNodeBuilder();
    final nested = XmlElement(XmlName('nested'));
    builder.element('element', nest: nested);
    final xml = builder.buildDocument();
    check(xml.children[0].children[0].toXmlString())
        .equals(nested.toXmlString());
    check(xml.children[0].children[0]).not(Condition.it()..identicalTo(nested));
    final actual = xml.toString();
    const expected = '<element><nested/></element>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('nested node (element, repeated)', () {
    final builder = XmlNodeBuilder();
    final nested = XmlElement(XmlName('nested'));
    builder.element('element', nest: [nested, nested]);
    final xml = builder.buildDocument();
    check(xml.children[0].children[0].toXmlString())
        .equals(nested.toXmlString());
    check(xml.children[0].children[0]).not(Condition.it()..identicalTo(nested));
    check(xml.children[0].children[1].toXmlString())
        .equals(nested.toXmlString());
    check(xml.children[0].children[1]).not(Condition.it()..identicalTo(nested));
    final actual = xml.toString();
    const expected = '<element><nested/><nested/></element>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('nested node (text)', () {
    final builder = XmlNodeBuilder();
    final nested = XmlText('text');
    builder.element('element', nest: nested);
    final xml = builder.buildDocument();
    check(xml.children[0].children[0].toXmlString())
        .equals(nested.toXmlString());
    check(xml.children[0].children[0]).not(Condition.it()..identicalTo(nested));
    final actual = xml.toString();
    const expected = '<element>text</element>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('nested node (text, repeated)', () {
    final builder = XmlNodeBuilder();
    final nested = XmlText('text');
    builder.element('element', nest: [nested, nested]);
    final xml = builder.buildDocument();
    check(xml.children[0].children[0].value).equals('texttext');
    check(xml.children[0].children[0]).not(Condition.it()..identicalTo(nested));
    final actual = xml.toString();
    const expected = '<element>texttext</element>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('nested node (data)', () {
    final builder = XmlNodeBuilder();
    final nested = XmlComment('abc');
    builder.element('element', nest: nested);
    final xml = builder.buildDocument();
    check(xml.children[0].children[0].toXmlString())
        .equals(nested.toXmlString());
    check(xml.children[0].children[0]).not(Condition.it()..identicalTo(nested));
    final actual = xml.toString();
    const expected = '<element><!--abc--></element>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('nested node (attribute)', () {
    final builder = XmlNodeBuilder();
    final nested = XmlAttribute(XmlName('foo'), 'bar');
    builder.element('element', nest: nested);
    final xml = builder.buildDocument();
    check(xml.children[0].attributes[0].toXmlString())
        .equals(nested.toXmlString());
    check(xml.children[0].attributes[0])
        .not(Condition.it()..identicalTo(nested));
    final actual = xml.toString();
    const expected = '<element foo="bar"/>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('nested node (document, declaration, doctype, namespace)', () {
    final builder = XmlNodeBuilder();
    check(() => builder.element('element', nest: XmlDocument([])))
        .throws<ArgumentError>();
    check(() => builder.element('element', nest: XmlDeclaration()))
        .throws<ArgumentError>();
    check(() => builder.element('element', nest: XmlDoctype('element')))
        .throws<ArgumentError>();
    check(
      () => builder.element(
        'element',
        nest: XmlNamespace('p', 'http://a.example.com/'),
      ),
    ).throws<ArgumentError>();
  });
  test('nested node (document fragment)', () {
    final builder = XmlNodeBuilder();
    final nested = XmlDocumentFragment([XmlText('foo'), XmlComment('bar')]);
    builder.element('element', nest: nested);
    final xml = builder.buildDocument();
    check(xml.children[0].children[0].toXmlString())
        .equals(nested.children[0].toXmlString());
    check(xml.children[0].children[0])
        .not(Condition.it()..identicalTo(nested.children[0]));
    check(xml.children[0].children[1].toXmlString())
        .equals(nested.children[1].toXmlString());
    check(xml.children[0].children[1])
        .not(Condition.it()..identicalTo(nested.children[1]));
    final actual = xml.toString();
    const expected = '<element>foo<!--bar--></element>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('text', () {
    final builder = XmlNodeBuilder();
    builder.element(
      'text',
      nest: () {
        builder.text('abc');
        builder.text('');
        builder.text('def');
      },
    );
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected = '<text>abcdef</text>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('doctype (plain)', () {
    final builder = XmlNodeBuilder()
      ..doctype('note')
      ..element('root');
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected = '<!DOCTYPE note><root/>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('doctype (system ID)', () {
    final builder = XmlNodeBuilder()
      ..doctype('note', systemId: 'system.dtd')
      ..element('root');
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected = '<!DOCTYPE note SYSTEM "system.dtd"><root/>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('doctype (public ID)', () {
    final builder = XmlNodeBuilder()
      ..doctype('note', publicId: 'public.dtd', systemId: 'system.dtd')
      ..element('root');
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected = '<!DOCTYPE note PUBLIC "public.dtd" "system.dtd"><root/>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('doctype (internal subset)', () {
    final builder = XmlNodeBuilder()
      ..doctype('note', internalSubset: '<!ELEMENT br EMPTY>')
      ..element('root');
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected = '<!DOCTYPE note [<!ELEMENT br EMPTY>]><root/>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('doctype (error)', () {
    final builder = XmlNodeBuilder();
    check(() => builder.doctype('note', publicId: 'public.dtd'))
        .throws<ArgumentError>();
  });
  test('attribute', () {
    final builder = XmlNodeBuilder();
    builder.element(
      'element',
      nest: () {
        builder.attribute('foo', 'bar');
      },
    );
    final xml = builder.buildDocument();
    final actual = xml.toString();
    check(actual).equals('<element foo="bar"/>');
    assertDocumentInvariants(xml);
  });
  test('attribute (single quote)', () {
    final builder = XmlNodeBuilder();
    builder.element(
      'element',
      nest: () {
        builder.attribute(
          'foo',
          'bar',
          attributeType: XmlAttributeType.SINGLE_QUOTE,
        );
      },
    );
    final xml = builder.buildDocument();
    final actual = xml.toString();
    check(actual).equals('<element foo=\'bar\'/>');
    assertDocumentInvariants(xml);
  });
  test('attribute (replaced)', () {
    final builder = XmlNodeBuilder();
    builder.element(
      'element',
      nest: () {
        builder.attribute('foo', 'bar');
        builder.attribute('foo', 'zork');
      },
    );
    final xml = builder.buildDocument();
    final actual = xml.toString();
    check(actual).equals('<element foo="zork"/>');
    assertDocumentInvariants(xml);
  });
  test('attribute (removed)', () {
    final builder = XmlNodeBuilder();
    builder.element(
      'element',
      nest: () {
        builder.attribute('foo', 'bar');
        builder.attribute('foo', null);
      },
    );
    final xml = builder.buildDocument();
    final actual = xml.toString();
    check(actual).equals('<element/>');
    assertDocumentInvariants(xml);
  });
  test('attribute (multiple)', () {
    final builder = XmlNodeBuilder();
    builder.element(
      'element',
      nest: () {
        for (var i = 1; i <= 5; i++) {
          builder.attribute('a$i', i);
        }
      },
    );
    final xml = builder.buildDocument();
    final actual = xml.toString();
    check(actual).equals('<element a1="1" a2="2" a3="3" a4="4" a5="5"/>');
    assertDocumentInvariants(xml);
  });
  test('attribute (update)', () {
    final builder = XmlNodeBuilder();
    builder.element(
      'element',
      nest: () {
        builder.attribute('lang', 'en');
        builder.attribute('lang', 'de');
      },
    );
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected = '<element lang="de"/>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('attribute (update with namespace)', () {
    const namespaceUris = {
      'xhtml': 'http://www.w3.org/1999/xhtml',
      'xlink': 'http://www.w3.org/1999/xlink',
    };
    final builder = XmlNodeBuilder();
    builder.element(
      'element',
      namespaceUris: namespaceUris,
      nest: () {
        for (final prefix in namespaceUris.keys) {
          builder.attribute('lang', 'en', namespacePrefix: prefix);
        }
        for (final uri in namespaceUris.values) {
          builder.attribute('lang', 'de', namespaceUri: uri);
        }
      },
    );
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected =
        '<element '
        'xmlns:xhtml="http://www.w3.org/1999/xhtml" '
        'xmlns:xlink="http://www.w3.org/1999/xlink" '
        'xhtml:lang="de" xlink:lang="de"/>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('attribute (update with namespace, deprecated)', () {
    const namespaces = {
      'http://www.w3.org/1999/xhtml': 'xhtml',
      'http://www.w3.org/1999/xlink': 'xlink',
    };
    final builder = XmlNodeBuilder();
    builder.element(
      'element',
      // ignore: deprecated_member_use_from_same_package
      namespaces: namespaces,
      nest: () {
        for (final uri in namespaces.keys) {
          // ignore: deprecated_member_use_from_same_package
          builder.attribute('lang', 'en', namespace: uri);
        }
        for (final uri in namespaces.keys) {
          // ignore: deprecated_member_use_from_same_package
          builder.attribute('lang', 'de', namespace: uri);
        }
      },
    );
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected =
        '<element '
        'xmlns:xhtml="http://www.w3.org/1999/xhtml" '
        'xmlns:xlink="http://www.w3.org/1999/xlink" '
        'xhtml:lang="de" xlink:lang="de"/>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('attribute (update with unknown namespace)', () {
    final builder = XmlNodeBuilder();
    builder.element(
      'element',
      nest: () {
        builder.attribute('xhtml:lang', 'en');
        builder.attribute('xhtml:lang', 'de');
      },
    );
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected = '<element xhtml:lang="de"/>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('xml', () {
    final builder = XmlNodeBuilder();
    builder.xml('<element attr="value"/>');
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected = '<element attr="value"/>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('xml (nested)', () {
    final builder = XmlNodeBuilder();
    builder.element(
      'outer',
      nest: () {
        builder.xml('<inner attr="value"/>');
      },
    );
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected = '<outer><inner attr="value"/></outer>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('xml (multiple)', () {
    final builder = XmlNodeBuilder();
    builder.element(
      'outer',
      nest: () {
        builder.xml('<inner1/>');
        builder.xml('<inner2>hello</inner2>');
      },
    );
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected = '<outer><inner1/><inner2>hello</inner2></outer>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('xml (invalid)', () {
    final builder = XmlNodeBuilder();
    builder.element(
      'outer',
      nest: () {
        check(() => builder.xml('<broken>')).throws<XmlTagException>()
          ..message.contains('Missing closing tag </broken>')
          ..expectedName.equals('broken')
          ..actualName.isNull
          ..buffer.equals('<broken>')
          ..position.equals(8);
      },
    );
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected = '<outer/>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('namespace binding', () {
    const uri = 'http://www.w3.org/2001/XMLSchema';
    final builder = XmlNodeBuilder();
    builder.element(
      'schema',
      nest: () {
        builder.namespaceUri('xsd', uri);
        builder.attribute('lang', 'en', namespacePrefix: 'xsd');
        builder.attribute('country', 'uk', namespaceUri: uri);
        builder.element('element1', namespacePrefix: 'xsd');
        builder.element('element2', namespaceUri: uri);
      },
      namespaceUri: uri,
    );
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected =
        '<xsd:schema xmlns:xsd="http://www.w3.org/2001/XMLSchema" xsd:lang="en" xsd:country="uk">'
        '<xsd:element1/>'
        '<xsd:element2/>'
        '</xsd:schema>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('namespace binding (deprecated)', () {
    const uri = 'http://www.w3.org/2001/XMLSchema';
    final builder = XmlNodeBuilder();
    builder.element(
      'schema',
      nest: () {
        // ignore: deprecated_member_use_from_same_package
        builder.namespace(uri, 'xsd');
        // ignore: deprecated_member_use_from_same_package
        builder.attribute('lang', 'en', namespace: uri);
        // ignore: deprecated_member_use_from_same_package
        builder.element('element', namespace: uri);
      },
      // ignore: deprecated_member_use_from_same_package
      namespace: uri,
    );
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected =
        '<xsd:schema xmlns:xsd="http://www.w3.org/2001/XMLSchema" xsd:lang="en">'
        '<xsd:element/>'
        '</xsd:schema>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('default namespace binding', () {
    const uri = 'http://www.w3.org/2001/XMLSchema';
    final builder = XmlNodeBuilder();
    builder.element(
      'schema',
      nest: () {
        builder.namespaceUri(null, uri);
        builder.attribute('lang', 'en');
        builder.attribute('country', 'en', namespaceUri: uri);
        builder.element('element1');
        builder.element('element2', namespaceUri: uri);
      },
      namespaceUri: uri,
    );
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected =
        '<schema xmlns="http://www.w3.org/2001/XMLSchema" lang="en" country="en">'
        '<element1/>'
        '<element2/>'
        '</schema>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('prefixed element with default namespace in scope', () {
    const gpxUri = 'http://www.topografix.com/GPX/1/1';
    const garminUri = 'http://www.garmin.com/xmlschemas/TrackPointExtension/v1';
    final builder = XmlNodeBuilder();
    builder.element(
      'gpx',
      namespaceUris: {null: gpxUri, 'gpxtpx': garminUri},
      nest: () {
        builder.element('gpxtpx:hr', nest: '142');
      },
    );
    final xml = builder.buildDocument();
    check(xml.toXmlString()).equals(
      '<gpx xmlns="$gpxUri" xmlns:gpxtpx="$garminUri">'
      '<gpxtpx:hr>142</gpxtpx:hr>'
      '</gpx>',
    );
    final hr = xml.rootElement.firstElementChild!;
    check(hr.name)
      ..prefix.equals('gpxtpx')
      ..local.equals('hr')
      ..namespaceUri.equals(garminUri);
    assertDocumentTreeInvariants(xml);
  });
  test('prefixed element with default namespace in scope (optimized)', () {
    const gpxUri = 'http://www.topografix.com/GPX/1/1';
    const garminUri = 'http://www.garmin.com/xmlschemas/TrackPointExtension/v1';
    final builder = XmlNodeBuilder(optimizeNamespaces: true);
    builder.element(
      'gpx',
      namespaceUris: {
        null: gpxUri,
        'gpxtpx': garminUri,
        'unused': 'http://unused.example.com/',
      },
      nest: () {
        builder.element('gpxtpx:hr', nest: '142');
      },
    );
    final xml = builder.buildDocument();
    check(xml.toXmlString()).equals(
      '<gpx xmlns="$gpxUri" xmlns:gpxtpx="$garminUri">'
      '<gpxtpx:hr>142</gpxtpx:hr>'
      '</gpx>',
    );
    assertDocumentTreeInvariants(xml);
  });
  test('undeclared prefix on element with default namespace in scope', () {
    const gpxUri = 'http://www.topografix.com/GPX/1/1';
    final builder = XmlNodeBuilder();
    builder.element(
      'gpx',
      namespaceUris: {null: gpxUri},
      nest: () {
        builder.element('unknown:hr');
      },
    );
    final xml = builder.buildDocument();
    check(xml.toXmlString()).equals('<gpx xmlns="$gpxUri"><unknown:hr/></gpx>');
    final hr = xml.rootElement.firstElementChild!;
    check(hr.name)
      ..prefix.equals('unknown')
      ..local.equals('hr')
      ..namespaceUri.isNull;
    assertDocumentTreeInvariants(xml);
  });
  test('prefixed attribute with default namespace in scope', () {
    const gpxUri = 'http://www.topografix.com/GPX/1/1';
    const garminUri = 'http://www.garmin.com/xmlschemas/TrackPointExtension/v1';
    final builder = XmlNodeBuilder();
    builder.element(
      'gpx',
      namespaceUris: {null: gpxUri, 'gpxtpx': garminUri},
      nest: () {
        builder.attribute('gpxtpx:attr', '1');
        builder.attribute('unknown:attr', '2');
      },
    );
    final xml = builder.buildDocument();
    check(xml.toXmlString()).equals(
      '<gpx xmlns="$gpxUri" xmlns:gpxtpx="$garminUri" '
      'gpxtpx:attr="1" unknown:attr="2"/>',
    );
    final declaredAttr = xml.rootElement.getAttributeNode('gpxtpx:attr')!;
    check(declaredAttr.name)
      ..prefix.equals('gpxtpx')
      ..local.equals('attr')
      ..namespaceUri.equals(garminUri);
    final unknownAttr = xml.rootElement.getAttributeNode('unknown:attr')!;
    check(unknownAttr.name)
      ..prefix.equals('unknown')
      ..local.equals('attr')
      ..namespaceUri.isNull;
    assertDocumentTreeInvariants(xml);
  });
  test('built-in xml namespace with default namespace in scope', () {
    const defaultUri = 'http://example.com/ns';
    const xmlUri = 'http://www.w3.org/XML/1998/namespace';
    final builder = XmlNodeBuilder();
    builder.element(
      'root',
      namespaceUris: {null: defaultUri},
      nest: () {
        builder.attribute('xml:lang', 'en');
        builder.attribute('xml:space', 'preserve');
      },
    );
    final xml = builder.buildDocument();
    check(
      xml.toXmlString(),
    ).equals('<root xmlns="$defaultUri" xml:lang="en" xml:space="preserve"/>');
    final lang = xml.rootElement.getAttributeNode('xml:lang')!;
    check(lang.name)
      ..prefix.equals('xml')
      ..local.equals('lang')
      ..namespaceUri.equals(xmlUri);
    final space = xml.rootElement.getAttributeNode('xml:space')!;
    check(space.name)
      ..prefix.equals('xml')
      ..local.equals('space')
      ..namespaceUri.equals(xmlUri);
    assertDocumentTreeInvariants(xml);
  });
  test('built-in xml namespace by prefix and uri', () {
    const xmlUri = 'http://www.w3.org/XML/1998/namespace';
    for (final autoDeclare in [false, true]) {
      final builder = XmlNodeBuilder(autoDeclareNamespaces: autoDeclare);
      builder.element(
        'root',
        nest: () {
          builder.attribute('lang', 'en', namespacePrefix: 'xml');
          builder.attribute('space', 'preserve', namespaceUri: xmlUri);
        },
      );
      final xml = builder.buildDocument();
      check(xml.toXmlString())
          .equals('<root xml:lang="en" xml:space="preserve"/>');
      check(xml.rootElement.getAttributeNode('xml:lang')!.name)
        ..prefix.equals('xml')
        ..local.equals('lang')
        ..namespaceUri.equals(xmlUri);
      check(xml.rootElement.getAttributeNode('xml:space')!.name)
        ..prefix.equals('xml')
        ..local.equals('space')
        ..namespaceUri.equals(xmlUri);
      assertDocumentTreeInvariants(xml);
    }
  });
  test('shadowed default namespace by uri', () {
    const uriA = 'http://a.example.com/';
    const uriB = 'http://b.example.com/';
    final builder = XmlNodeBuilder();
    builder.element(
      'outer',
      namespaceUris: {null: uriA},
      nest: () {
        builder.element(
          'inner',
          namespaceUris: {null: uriB},
          nest: () {
            check(() => builder.element('child', namespaceUri: uriA))
                .throws<ArgumentError>();
          },
        );
      },
    );
    final xml = builder.buildDocument();
    check(xml.toXmlString())
        .equals('<outer xmlns="$uriA"><inner xmlns="$uriB"/></outer>');
    assertDocumentTreeInvariants(xml);
  });
  test('shadowed default namespace by uri with autoDeclareNamespaces', () {
    const uriA = 'http://a.example.com/';
    const uriB = 'http://b.example.com/';
    final builder = XmlNodeBuilder(autoDeclareNamespaces: true);
    builder.element(
      'outer',
      namespaceUris: {null: uriA},
      nest: () {
        builder.element(
          'inner',
          namespaceUris: {null: uriB},
          nest: () {
            builder.element('child', namespaceUri: uriA);
          },
        );
      },
    );
    final xml = builder.buildDocument();
    check(xml.toXmlString()).equals(
      '<outer xmlns="$uriA">'
      '<inner xmlns="$uriB">'
      '<ns0:child xmlns:ns0="$uriA"/>'
      '</inner>'
      '</outer>',
    );
    final child = xml.rootElement.firstElementChild!.firstElementChild!;
    check(child.name)
      ..prefix.equals('ns0')
      ..local.equals('child')
      ..namespaceUri.equals(uriA);
    assertDocumentTreeInvariants(xml);
  });
  test('shadowed prefix falls back to active alias by uri', () {
    const uriA = 'http://a.example.com/';
    const uriB = 'http://b.example.com/';
    final builder = XmlNodeBuilder();
    builder.element(
      'outer',
      namespaceUris: {'p1': uriA, 'p2': uriA},
      nest: () {
        builder.element(
          'inner',
          namespaceUris: {'p2': uriB},
          nest: () {
            builder.element('child', namespaceUri: uriA);
          },
        );
      },
    );
    final xml = builder.buildDocument();
    check(xml.toXmlString()).equals(
      '<outer xmlns:p1="$uriA" xmlns:p2="$uriA">'
      '<inner xmlns:p2="$uriB">'
      '<p1:child/>'
      '</inner>'
      '</outer>',
    );
    final child = xml.rootElement.firstElementChild!.firstElementChild!;
    check(child.name)
      ..prefix.equals('p1')
      ..local.equals('child')
      ..namespaceUri.equals(uriA);
    assertDocumentTreeInvariants(xml);
  });
  test('default namespace binding (deprecated)', () {
    const uri = 'http://www.w3.org/2001/XMLSchema';
    final builder = XmlNodeBuilder();
    builder.element(
      'schema',
      nest: () {
        // ignore: deprecated_member_use_from_same_package
        builder.namespace(uri);
        // ignore: deprecated_member_use_from_same_package
        builder.attribute('lang', 'en', namespace: uri);
        // ignore: deprecated_member_use_from_same_package
        builder.element('element', namespace: uri);
      },
      // ignore: deprecated_member_use_from_same_package
      namespace: uri,
    );
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected =
        '<schema xmlns="http://www.w3.org/2001/XMLSchema" lang="en">'
        '<element/>'
        '</schema>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('empty prefix normalizes to default namespace', () {
    const uri = 'http://example.com/';
    final builder = XmlNodeBuilder();
    builder.element(
      'root',
      namespaceUris: {'': uri},
      nest: () {
        builder.element('child');
      },
    );
    final doc = builder.buildDocument();
    check(doc.toXmlString()).equals('<root xmlns="$uri"><child/></root>');
    check(doc.rootElement.name)
      ..prefix.isNull
      ..local.equals('root')
      ..namespaceUri.equals(uri);
    check(doc.rootElement.firstElementChild!.name.namespaceUri).equals(uri);
    assertDocumentTreeInvariants(doc);
  });
  test('empty uri undeclares default namespace to null', () {
    const uri = 'http://example.com/';
    final builder = XmlNodeBuilder();
    builder.element(
      'outer',
      namespaceUris: {null: uri},
      nest: () {
        builder.element(
          'inner',
          namespaceUris: {null: ''},
          nest: () {
            builder.element('child');
          },
        );
      },
    );
    final doc = builder.buildDocument();
    check(doc.toXmlString())
        .equals('<outer xmlns="$uri"><inner xmlns=""><child/></inner></outer>');
    final inner = doc.rootElement.firstElementChild!;
    check(inner.name.namespaceUri).isNull;
    check(inner.firstElementChild!.name.namespaceUri).isNull;
    assertDocumentTreeInvariants(doc);
  });
  test('undeclared prefix is treated as unbound on lookup', () {
    const uri = 'http://example.com/';
    final builder = XmlNodeBuilder();
    builder.element(
      'outer',
      namespaceUris: {'p': uri},
      nest: () {
        builder.element(
          'inner',
          namespaceUris: {'p': null},
          nest: () {
            check(() => builder.element('child', namespacePrefix: 'p'))
                .throws<ArgumentError>();
            check(() => builder.element('child', namespaceUri: uri))
                .throws<ArgumentError>();
            builder.element('p:inline');
          },
        );
      },
    );
    final doc = builder.buildDocument();
    check(doc.toXmlString()).equals(
      '<outer xmlns:p="$uri"><inner xmlns:p=""><p:inline/></inner></outer>',
    );
    final inline = doc.rootElement.firstElementChild!.firstElementChild!;
    check(inline.name)
      ..prefix.equals('p')
      ..local.equals('inline')
      ..namespaceUri.isNull;
    assertDocumentTreeInvariants(doc);
  });
  test('empty namespaceUri on element throws ArgumentError', () {
    for (final autoDeclare in [false, true]) {
      final builder = XmlNodeBuilder(autoDeclareNamespaces: autoDeclare);
      check(() => builder.element('root', namespaceUri: ''))
          .throws<ArgumentError>();
    }
  });
  test('undefined namespace', () {
    final builder = XmlNodeBuilder();
    check(() => builder.element('element', namespaceUri: 'http://foo.com/'))
        .throws<ArgumentError>();
    check(() => builder.element('element', namespacePrefix: 'http://foo.com/'))
        .throws<ArgumentError>();
  });
  test('autoDeclareNamespaces', () {
    final builder = XmlNodeBuilder(autoDeclareNamespaces: true);
    builder.element(
      'root',
      namespaceUri: 'http://foo.com/',
      nest: () {
        builder.element('p:child', namespaceUri: 'http://bar.com/');
        builder.attribute('attr', 'val', namespaceUri: 'http://baz.com/');
      },
    );
    final doc = builder.buildDocument();
    check(doc.toXmlString()).equals(
      '<root xmlns="http://foo.com/" xmlns:ns0="http://baz.com/" ns0:attr="val">'
      '<p:child xmlns:p="http://bar.com/"/>'
      '</root>',
    );
    assertDocumentTreeInvariants(doc);
  });
  test('autoDeclareNamespaces makes parent namespace visible to children', () {
    const uri = 'http://example.com/';
    final builder = XmlNodeBuilder(
      autoDeclareNamespaces: true,
      optimizeNamespaces: true,
    );
    builder.element(
      'root',
      namespaceUri: uri,
      nest: () {
        builder.element('explicit', namespaceUri: uri);
        builder.element('inherited');
      },
    );
    final doc = builder.buildDocument();
    check(doc.toXmlString())
        .equals('<root xmlns="$uri"><explicit/><inherited/></root>');
    final children = doc.rootElement.childElements.toList();
    check(children[0].name.namespaceUri).equals(uri);
    check(children[1].name.namespaceUri).equals(uri);
    assertDocumentTreeInvariants(doc);
  });
  test('autoDeclareNamespaces makes prefixed parent visible by prefix', () {
    const uri = 'http://example.com/';
    final builder = XmlNodeBuilder(autoDeclareNamespaces: true);
    builder.element(
      'p:root',
      namespaceUri: uri,
      nest: () {
        builder.element('child', namespacePrefix: 'p');
      },
    );
    final doc = builder.buildDocument();
    check(doc.toXmlString())
        .equals('<p:root xmlns:p="$uri"><p:child/></p:root>');
    check(doc.rootElement.firstElementChild!.name)
      ..prefix.equals('p')
      ..local.equals('child')
      ..namespaceUri.equals(uri);
    assertDocumentTreeInvariants(doc);
  });
  test(
    'autoDeclareNamespaces avoids silent corruption when shadowing prefix',
    () {
      const uriA = 'http://a.example.com/';
      const uriB = 'http://b.example.com/';
      final builder = XmlNodeBuilder(autoDeclareNamespaces: true);
      builder.element(
        'outer',
        namespaceUris: {'p': uriA},
        nest: () {
          builder.element(
            'p:mid',
            namespaceUri: uriB,
            nest: () {
              builder.element('child', namespaceUri: uriA);
            },
          );
        },
      );
      final doc = builder.buildDocument();
      final reparsed = XmlDocument.parse(doc.toXmlString());
      final child = doc.rootElement.firstElementChild!.firstElementChild!;
      final reparsedChild =
          reparsed.rootElement.firstElementChild!.firstElementChild!;
      check(child.name.namespaceUri).equals(uriA);
      check(reparsedChild.name.namespaceUri).equals(uriA);
      assertDocumentTreeInvariants(doc);
    },
  );
  test(
    'autoDeclareNamespaces allows matching explicit declaration in nest',
    () {
      const uri = 'http://example.com/';
      final builder = XmlNodeBuilder(autoDeclareNamespaces: true);
      builder.element(
        'schema',
        namespaceUri: uri,
        nest: () {
          builder.namespaceUri(null, uri);
          builder.element('item');
        },
      );
      final doc = builder.buildDocument();
      check(doc.toXmlString()).equals('<schema xmlns="$uri"><item/></schema>');
      assertDocumentTreeInvariants(doc);
    },
  );
  test(
    'autoDeclareNamespaces allocates fresh prefix on inline prefix collision',
    () {
      const uriA = 'http://a.example.com/';
      const uriB = 'http://b.example.com/';
      final builder = XmlNodeBuilder(autoDeclareNamespaces: true);
      builder.element(
        'p:root',
        namespaceUris: {'p': uriA},
        nest: () {
          builder.attribute('p:attr', 'val', namespaceUri: uriB);
        },
      );
      final doc = builder.buildDocument();
      check(doc.toXmlString())
          .equals('<p:root xmlns:p="$uriA" xmlns:ns0="$uriB" ns0:attr="val"/>');
      check(doc.rootElement.getAttributeNode('attr', namespaceUri: uriB)?.name)
          .isNotNull()
        ..prefix.equals('ns0')
        ..local.equals('attr')
        ..namespaceUri.equals(uriB);
      assertDocumentTreeInvariants(doc);
    },
  );
  test('autoDeclareNamespaces does not shadow active ancestor prefix on inline attribute', () {
    const uriA = 'http://a.example.com/';
    const uriB = 'http://b.example.com/';
    final builder = XmlNodeBuilder(autoDeclareNamespaces: true);
    builder.element(
      'outer',
      namespaceUris: {'p': uriA},
      nest: () {
        builder.element(
          'inner',
          nest: () {
            builder.attribute('first', '1', namespaceUri: uriA);
            builder.attribute('p:second', '2', namespaceUri: uriB);
          },
        );
        builder.element(
          'p:other',
          nest: () {
            builder.attribute('p:attr', '3', namespaceUri: uriB);
          },
        );
      },
    );
    final doc = builder.buildDocument();
    final xml = doc.toXmlString();
    check(xml).equals(
      '<outer xmlns:p="$uriA">'
      '<inner xmlns:ns0="$uriB" p:first="1" ns0:second="2"/>'
      '<p:other xmlns:ns0="$uriB" ns0:attr="3"/>'
      '</outer>',
    );
    final reparsed = XmlDocument.parse(xml).rootElement;
    final inner = reparsed.childElements.first;
    check(inner.getAttribute('first', namespaceUri: uriA)).equals('1');
    check(inner.getAttribute('second', namespaceUri: uriB)).equals('2');
    final other = reparsed.childElements.last;
    check(other.name.namespaceUri).equals(uriA);
    check(other.getAttribute('attr', namespaceUri: uriB)).equals('3');
    assertDocumentTreeInvariants(doc);
  });
  test('autoDeclareNamespaces respects imperative namespaceUri declarations in nest', () {
    const uriA = 'http://a.example.com/';
    const uriB = 'http://b.example.com/';
    for (final optimize in [false, true]) {
      // Explicit prefixed binding for same URI overrides auto-declared default.
      final prefixedBuilder = XmlNodeBuilder(
        autoDeclareNamespaces: true,
        optimizeNamespaces: optimize,
      );
      prefixedBuilder.element(
        'schema',
        namespaceUri: uriA,
        nest: () {
          prefixedBuilder.namespaceUri('xsd', uriA);
          prefixedBuilder.attribute('lang', 'en', namespaceUri: uriA);
          prefixedBuilder.element('item', namespaceUri: uriA);
        },
      );
      final prefixedDoc = prefixedBuilder.buildDocument();
      check(prefixedDoc.toXmlString()).equals(
        '<xsd:schema xmlns:xsd="$uriA" xsd:lang="en">'
        '<xsd:item/>'
        '</xsd:schema>',
      );
      assertDocumentTreeInvariants(prefixedDoc);

      // Explicit default namespace for different URI evicts auto-declared default.
      final defaultBuilder = XmlNodeBuilder(
        autoDeclareNamespaces: true,
        optimizeNamespaces: optimize,
      );
      defaultBuilder.element(
        'schema',
        namespaceUri: uriA,
        nest: () {
          defaultBuilder.namespaceUri(null, uriB);
          defaultBuilder.element('child');
        },
      );
      final defaultDoc = defaultBuilder.buildDocument();
      check(defaultDoc.toXmlString()).equals(
        '<ns0:schema xmlns="$uriB" xmlns:ns0="$uriA">'
        '<child/>'
        '</ns0:schema>',
      );
      check(defaultDoc.rootElement.name.namespaceUri).equals(uriA);
      check(defaultDoc.rootElement.firstElementChild!.name.namespaceUri)
          .equals(uriB);
      assertDocumentTreeInvariants(defaultDoc);
    }

    // Matching explicit declaration after a child used the auto-declared
    // namespace succeeds once and rejects a duplicate explicit declaration.
    final afterUseBuilder = XmlNodeBuilder(autoDeclareNamespaces: true);
    afterUseBuilder.element(
      'schema',
      namespaceUri: uriA,
      nest: () {
        afterUseBuilder.element('item', namespaceUri: uriA);
        afterUseBuilder.namespaceUri(null, uriA);
        check(() => afterUseBuilder.namespaceUri(null, uriA))
            .throws<ArgumentError>();
      },
    );
    check(afterUseBuilder.buildDocument().toXmlString())
        .equals('<schema xmlns="$uriA"><item/></schema>');
  });
  test(
    'empty namespacePrefix resolves default namespace on lookup and removal',
    () {
      const uri = 'http://example.com/';
      final builder = XmlNodeBuilder();
      builder.element(
        'root',
        namespaceUris: {'': uri},
        nest: () {
          builder.attribute('a', '1', namespacePrefix: '');
          builder.attribute('b', '2', namespacePrefix: '');
          builder.attribute('b', null, namespacePrefix: '');
          builder.element('child', namespacePrefix: '');
        },
      );
      final doc = builder.buildDocument();
      check(doc.toXmlString())
          .equals('<root xmlns="$uri" a="1"><child/></root>');
      check(doc.rootElement.getAttributeNode('a')!.name.namespaceUri)
          .equals(uri);
      check(doc.rootElement.getAttributeNode('b')).isNull;
      check(doc.rootElement.firstElementChild!.name)
        ..prefix.isNull
        ..local.equals('child')
        ..namespaceUri.equals(uri);
      assertDocumentTreeInvariants(doc);

      // Unbound empty prefix still throws ArgumentError.
      final unbound = XmlNodeBuilder();
      check(() => unbound.element('root', namespacePrefix: ''))
          .throws<ArgumentError>();
    },
  );
  test('shadowed prefix count stays accurate across eviction and reuse', () {
    const uriA = 'http://a.example.com/';
    const uriB = 'http://b.example.com/';
    const xmlUri = 'http://www.w3.org/XML/1998/namespace';
    final builder = XmlNodeBuilder(autoDeclareNamespaces: true);
    builder.element(
      'outer',
      namespaceUris: {null: uriA},
      nest: () {
        builder.element(
          'undeclared',
          namespaceUris: {null: ''},
          nest: () {
            // Auto-declares default on top of undeclaration (shadows null),
            // then evicts it when nest declares an explicit default namespace.
            builder.element(
              'inner',
              namespaceUri: uriA,
              nest: () {
                builder.namespaceUri(null, uriB);
              },
            );
            // Outside inner, uriA is still shadowed by undeclared's xmlns="".
            builder.element('after', namespaceUri: uriA);
          },
        );
      },
    );
    final doc1 = builder.buildDocument();
    check(doc1.toXmlString()).equals(
      '<outer xmlns="$uriA">'
      '<undeclared xmlns="">'
      '<ns0:inner xmlns="$uriB" xmlns:ns0="$uriA"/>'
      '<after xmlns="$uriA"/>'
      '</undeclared>'
      '</outer>',
    );
    assertDocumentTreeInvariants(doc1);

    // Reusing the same builder still resolves built-in xml namespace and
    // removes xml:* attributes cleanly.
    builder.element(
      'root',
      nest: () {
        builder.attribute('lang', 'en', namespacePrefix: 'xml');
        builder.attribute('space', 'preserve', namespaceUri: xmlUri);
        builder.attribute('lang', null, namespacePrefix: 'xml');
      },
    );
    final doc2 = builder.buildDocument();
    check(doc2.toXmlString()).equals('<root xml:space="preserve"/>');
    assertDocumentTreeInvariants(doc2);
  });
  test('autoDeclareNamespaces avoids reserved xml/xmlns inline prefix', () {
    const uri = 'http://example.com/';
    final builder = XmlNodeBuilder(autoDeclareNamespaces: true);
    builder.element(
      'root',
      nest: () {
        builder.attribute('xml:foo', '1', namespaceUri: uri);
        builder.attribute('xmlns:bar', '2', namespaceUri: 'http://other.com/');
      },
    );
    final doc = builder.buildDocument();
    check(doc.toXmlString()).equals(
      '<root xmlns:ns0="$uri" xmlns:ns1="http://other.com/" '
      'ns0:foo="1" ns1:bar="2"/>',
    );
    assertDocumentTreeInvariants(doc);
  });
  test(
    'attribute removal with null does not auto-declare or mark namespace used',
    () {
      const uri = 'http://unused.example.com/';
      final autoBuilder = XmlNodeBuilder(
        autoDeclareNamespaces: true,
        optimizeNamespaces: true,
      );
      autoBuilder.element(
        'root',
        nest: () {
          autoBuilder.attribute('a', null, namespaceUri: uri);
        },
      );
      check(autoBuilder.buildDocument().toXmlString()).equals('<root/>');

      final optBuilder = XmlNodeBuilder(optimizeNamespaces: true);
      optBuilder.element(
        'root',
        namespaceUris: {'p': uri},
        nest: () {
          optBuilder.attribute('a', null, namespacePrefix: 'p');
        },
      );
      check(optBuilder.buildDocument().toXmlString()).equals('<root/>');

      final removeBuilder = XmlNodeBuilder();
      removeBuilder.element(
        'root',
        namespaceUris: {'p': uri},
        nest: () {
          removeBuilder.attribute('a', '1', namespacePrefix: 'p');
          removeBuilder.attribute('a', null, namespaceUri: uri);
        },
      );
      check(removeBuilder.buildDocument().toXmlString())
          .equals('<root xmlns:p="$uri"/>');
    },
  );
  test('both prefix and uri', () {
    final builder = XmlNodeBuilder();
    check(
      () => builder.element(
        'element',
        namespacePrefix: 'foo',
        namespaceUri: 'http://foo.com/',
      ),
    ).throws<ArgumentError>();
    builder.element(
      'element',
      nest: () {
        check(
          () => builder.attribute(
            'attr',
            'value',
            namespacePrefix: 'foo',
            namespaceUri: 'http://foo.com/',
          ),
        ).throws<ArgumentError>();
      },
    );
  });
  test('undefined namespace (deprecated)', () {
    final builder = XmlNodeBuilder();
    // ignore: deprecated_member_use_from_same_package
    check(() => builder.element('element', namespace: 'http://foo.com/'))
        .throws<ArgumentError>();
  });
  test('invalid namespace', () {
    final builder = XmlNodeBuilder();
    builder.element(
      'element',
      nest: () {
        check(() => builder.namespaceUri('xml', 'http://foo.com/'))
            .throws<ArgumentError>();
        check(() => builder.namespaceUri('xmlns', 'http://2.foo.com/'))
            .throws<ArgumentError>();
      },
    );
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected = '<element/>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('invalid namespace prefix (URL)', () {
    final builder = XmlNodeBuilder();
    check(() => builder.namespaceUri('http://foo.com/', 'uri'))
        .throws<AssertionError>();
  }, skip: !hasAssertionsEnabled());
  test('invalid namespace (deprecated)', () {
    final builder = XmlNodeBuilder();
    builder.element(
      'element',
      nest: () {
        // ignore: deprecated_member_use_from_same_package
        check(() => builder.namespace('http://foo.com/', 'xml'))
            .throws<ArgumentError>();
        // ignore: deprecated_member_use_from_same_package
        check(() => builder.namespace('http://2.foo.com/', 'xmlns'))
            .throws<ArgumentError>();
      },
    );
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected = '<element/>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('conflicting namespace', () {
    final builder = XmlNodeBuilder();
    builder.element(
      'element',
      nest: () {
        builder.namespaceUri('foo', 'http://foo.com/');
        check(() => builder.namespaceUri('foo', 'http://2.foo.com/'))
            .throws<ArgumentError>();
      },
      namespaceUri: 'http://foo.com/',
    );
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected = '<foo:element xmlns:foo="http://foo.com/"/>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('conflicting namespace (deprecated)', () {
    final builder = XmlNodeBuilder();
    builder.element(
      'element',
      nest: () {
        // ignore: deprecated_member_use_from_same_package
        builder.namespace('http://foo.com/', 'foo');
        // ignore: deprecated_member_use_from_same_package
        check(() => builder.namespace('http://2.foo.com/', 'foo'))
            .throws<ArgumentError>();
      },
      // ignore: deprecated_member_use_from_same_package
      namespace: 'http://foo.com/',
    );
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected = '<foo:element xmlns:foo="http://foo.com/"/>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('unused namespace', () {
    final builder = XmlNodeBuilder();
    builder.element(
      'element',
      nest: () {
        builder.namespaceUri('foo', 'http://foo.com/');
      },
    );
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected = '<element xmlns:foo="http://foo.com/"/>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('unused namespace (deprecated)', () {
    final builder = XmlNodeBuilder();
    builder.element(
      'element',
      nest: () {
        // ignore: deprecated_member_use_from_same_package
        builder.namespace('http://foo.com/', 'foo');
      },
    );
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected = '<element xmlns:foo="http://foo.com/"/>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('unused namespace (optimized)', () {
    final builder = XmlNodeBuilder(optimizeNamespaces: true);
    builder.element(
      'element',
      nest: () {
        builder.namespaceUri('foo', 'http://foo.com/');
      },
    );
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected = '<element/>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('unused namespace (optimized, deprecated)', () {
    final builder = XmlNodeBuilder(optimizeNamespaces: true);
    builder.element(
      'element',
      nest: () {
        // ignore: deprecated_member_use_from_same_package
        builder.namespace('http://foo.com/', 'foo');
      },
    );
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected = '<element/>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('duplicate namespace', () {
    final builder = XmlNodeBuilder();
    builder.element(
      'element',
      nest: () {
        builder.namespaceUri('foo', 'http://foo.com/');
        builder.element(
          'outer',
          nest: () {
            builder.namespaceUri('foo', 'http://foo.com/');
            builder.element(
              'inner',
              nest: () {
                builder.namespaceUri('foo', 'http://foo.com/');
                builder.attribute('lang', 'en', namespacePrefix: 'foo');
              },
            );
          },
        );
      },
    );
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected =
        '<element xmlns:foo="http://foo.com/">'
        '<outer xmlns:foo="http://foo.com/">'
        '<inner xmlns:foo="http://foo.com/" foo:lang="en"/>'
        '</outer>'
        '</element>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('duplicate namespace (deprecated)', () {
    final builder = XmlNodeBuilder();
    builder.element(
      'element',
      nest: () {
        // ignore: deprecated_member_use_from_same_package
        builder.namespace('http://foo.com/', 'foo');
        builder.element(
          'outer',
          nest: () {
            // ignore: deprecated_member_use_from_same_package
            builder.namespace('http://foo.com/', 'foo');
            builder.element(
              'inner',
              nest: () {
                // ignore: deprecated_member_use_from_same_package
                builder.namespace('http://foo.com/', 'foo');
                // ignore: deprecated_member_use_from_same_package
                builder.attribute('lang', 'en', namespace: 'http://foo.com/');
              },
            );
          },
        );
      },
    );
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected =
        '<element xmlns:foo="http://foo.com/">'
        '<outer xmlns:foo="http://foo.com/">'
        '<inner xmlns:foo="http://foo.com/" foo:lang="en"/>'
        '</outer>'
        '</element>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('duplicate namespace on attribute (optimized)', () {
    final builder = XmlNodeBuilder(optimizeNamespaces: true);
    builder.element(
      'element',
      nest: () {
        builder.namespaceUri('foo', 'http://foo.com/');
        builder.element(
          'outer',
          nest: () {
            builder.namespaceUri('foo', 'http://foo.com/');
            builder.element(
              'inner',
              nest: () {
                builder.namespaceUri('foo', 'http://foo.com/');
                builder.attribute('lang', 'en', namespacePrefix: 'foo');
              },
            );
          },
        );
      },
    );
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected =
        '<element xmlns:foo="http://foo.com/">'
        '<outer>'
        '<inner foo:lang="en"/>'
        '</outer>'
        '</element>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('duplicate namespace on attribute (optimized, deprecated)', () {
    final builder = XmlNodeBuilder(optimizeNamespaces: true);
    builder.element(
      'element',
      nest: () {
        // ignore: deprecated_member_use_from_same_package
        builder.namespace('http://foo.com/', 'foo');
        builder.element(
          'outer',
          nest: () {
            // ignore: deprecated_member_use_from_same_package
            builder.namespace('http://foo.com/', 'foo');
            builder.element(
              'inner',
              nest: () {
                // ignore: deprecated_member_use_from_same_package
                builder.namespace('http://foo.com/', 'foo');
                // ignore: deprecated_member_use_from_same_package
                builder.attribute('lang', 'en', namespace: 'http://foo.com/');
              },
            );
          },
        );
      },
    );
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected =
        '<element xmlns:foo="http://foo.com/">'
        '<outer>'
        '<inner foo:lang="en"/>'
        '</outer>'
        '</element>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('duplicate namespace on element (optimized)', () {
    final builder = XmlNodeBuilder(optimizeNamespaces: true);
    builder.element(
      'element',
      nest: () {
        builder.namespaceUri('foo', 'http://foo.com/');
        builder.element(
          'outer',
          nest: () {
            builder.namespaceUri('foo', 'http://foo.com/');
            builder.element('inner', namespaceUri: 'http://foo.com/');
          },
        );
      },
    );
    final actual = builder.buildDocument().toString();
    const expected =
        '<element xmlns:foo="http://foo.com/">'
        '<outer>'
        '<foo:inner/>'
        '</outer>'
        '</element>';
    check(actual).equals(expected);
  });
  test('auto prefix increments counter when ns0 is taken', () {
    final builder = XmlNodeBuilder(autoDeclareNamespaces: true);
    builder.element(
      'root',
      nest: () {
        builder.namespaceUri('ns0', 'http://first.com/');
        builder.attribute('attr', 'val', namespaceUri: 'http://second.com/');
      },
    );
    final actual = builder.buildDocument().toString();
    const expected =
        '<root xmlns:ns0="http://first.com/" xmlns:ns1="http://second.com/" ns1:attr="val"/>';
    check(actual).equals(expected);
  });
  test('auto prefix reuses counter across sibling scopes', () {
    final builder = XmlNodeBuilder(autoDeclareNamespaces: true);
    builder.element(
      'root',
      nest: () {
        builder.element(
          'first',
          nest: () {
            builder.attribute('attr', '1', namespaceUri: 'http://first.com/');
          },
        );
        builder.element(
          'second',
          nest: () {
            builder.attribute('attr', '2', namespaceUri: 'http://second.com/');
          },
        );
      },
    );
    final xml = builder.buildDocument();
    check(xml.toXmlString()).equals(
      '<root>'
      '<first xmlns:ns0="http://first.com/" ns0:attr="1"/>'
      '<second xmlns:ns0="http://second.com/" ns0:attr="2"/>'
      '</root>',
    );
    assertDocumentTreeInvariants(xml);
  });
  test('duplicate namespace on element (optimized, deprecated)', () {
    final builder = XmlNodeBuilder(optimizeNamespaces: true);
    builder.element(
      'element',
      nest: () {
        // ignore: deprecated_member_use_from_same_package
        builder.namespace('http://foo.com/', 'foo');
        builder.element(
          'outer',
          nest: () {
            // ignore: deprecated_member_use_from_same_package
            builder.namespace('http://foo.com/', 'foo');
            // ignore: deprecated_member_use_from_same_package
            builder.element('inner', namespace: 'http://foo.com/');
          },
        );
      },
    );
    final actual = builder.buildDocument().toString();
    const expected =
        '<element xmlns:foo="http://foo.com/">'
        '<outer>'
        '<foo:inner/>'
        '</outer>'
        '</element>';
    check(actual).equals(expected);
  });
  test('namespace defined with element', () {
    final builder = XmlNodeBuilder();
    builder.element(
      'element',
      namespaceUris: {'foo': 'http://foo.com/', null: 'http://bar.com/'},
    );
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected =
        '<element xmlns:foo="http://foo.com/" '
        'xmlns="http://bar.com/"/>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('namespace defined with element (deprecated)', () {
    final builder = XmlNodeBuilder();
    builder.element(
      'element',
      // ignore: deprecated_member_use_from_same_package
      namespaces: {'http://foo.com/': 'foo', 'http://bar.com/': null},
    );
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected =
        '<element xmlns:foo="http://foo.com/" '
        'xmlns="http://bar.com/"/>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('entities cdata escape', () {
    final builder = XmlNodeBuilder();
    builder.element('element', nest: '<test><![CDATA[string]]></test>');
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected =
        '<element>&lt;test>&lt;![CDATA[string]]&gt;&lt;/test></element>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('declaration', () {
    final builder = XmlNodeBuilder();
    builder.declaration(
      version: '0.5',
      encoding: 'ASCII',
      standalone: true,
      attributes: {'foo': 'bar'},
    );
    builder.element('data');
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected =
        '<?xml version="0.5" encoding="ASCII" standalone="yes" foo="bar"?>'
        '<data/>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('declaration outside of document', () {
    final builder = XmlNodeBuilder();
    check(() => builder.element('data', nest: builder.declaration))
        .throws<XmlNodeTypeException>()
      ..message.startsWith('Got XmlNodeType.DECLARATION')
      ..node.isNotNull()
      ..types.contains(XmlNodeType.ELEMENT);
  });
  test(
    'declaration, doctype, and xml root-only nodes fail fast inside element',
    () {
      final builder = XmlNodeBuilder();
      builder.element(
        'data',
        nest: () {
          check(builder.declaration).throws<XmlNodeTypeException>();
          check(() => builder.doctype('note')).throws<XmlNodeTypeException>();
          check(() => builder.xml('<?xml version="1.0"?>'))
              .throws<XmlNodeTypeException>();
          check(() => builder.xml('<!DOCTYPE note>'))
              .throws<XmlNodeTypeException>();
          builder.text('clean');
        },
      );
      final doc = builder.buildDocument();
      check(doc.toXmlString()).equals('<data>clean</data>');
      assertDocumentTreeInvariants(doc);
    },
  );
  test('exception during nesting', () {
    final builder = XmlNodeBuilder();
    builder.element(
      'outer',
      nest: () {
        check(
          () =>
              builder.element('inner', nest: () => throw UnimplementedError()),
        ).throws<UnsupportedError>();
      },
    );
    final document = builder.buildDocument();
    final actual = document.toString();
    const expected = '<outer/>';
    check(actual).equals(expected);
  });
  test('exception during nesting cleans up namespace bindings', () {
    final builder = XmlNodeBuilder();
    builder.element(
      'outer',
      nest: () {
        check(
          () => builder.element(
            'inner',
            namespaceUris: {'p': 'http://leaked.example/'},
            nest: () => throw StateError('boom'),
          ),
        ).throws<StateError>();
        check(() => builder.element('sibling', namespacePrefix: 'p'))
            .throws<ArgumentError>();
        check(
          () => builder.element(
            'sibling',
            namespaceUri: 'http://leaked.example/',
          ),
        ).throws<ArgumentError>();
      },
    );
    final document = builder.buildDocument();
    check(document.toXmlString()).equals('<outer/>');
    assertDocumentTreeInvariants(document);
  });
  test('exception during nesting restores shadowed outer namespace', () {
    final builder = XmlNodeBuilder();
    builder.element(
      'root',
      nest: () {
        builder.element(
          'outer',
          namespaceUris: {'p': 'http://outer.example/'},
          nest: () {
            check(
              () => builder.element(
                'inner',
                namespaceUris: {'p': 'http://inner.example/'},
                nest: () => throw StateError('boom'),
              ),
            ).throws<StateError>();
            builder.element('sibling', namespacePrefix: 'p');
          },
        );
        check(() => builder.element('after', namespacePrefix: 'p'))
            .throws<ArgumentError>();
      },
    );
    final document = builder.buildDocument();
    check(document.toXmlString()).equals(
      '<root><outer xmlns:p="http://outer.example/"><p:sibling/></outer></root>',
    );
    final sibling = document.rootElement.firstElementChild!.firstElementChild!;
    check(sibling.name)
      ..prefix.equals('p')
      ..local.equals('sibling')
      ..namespaceUri.equals('http://outer.example/');
    assertDocumentTreeInvariants(document);
  });
  test('incomplete builder', () {
    final builder = XmlNodeBuilder();
    builder.element(
      'element',
      nest: () {
        check(builder.buildDocument).throws<StateError>();
      },
    );
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected = '<element/>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('reused builder', () {
    final builder = XmlNodeBuilder();
    builder.element('element-one');
    final firstDocument = builder.buildDocument();
    check(firstDocument.toString()).equals('<element-one/>');
    builder.element('element-two');
    final secondDocument = builder.buildDocument();
    check(secondDocument.toString()).equals('<element-two/>');
  });
  test('fragment builder', () {
    final builder = XmlNodeBuilder();
    builder.element('element-one');
    builder.element('element-two');
    final xml = builder.buildFragment();
    assertFragmentInvariants(xml);
  });
  test('remove attribute rejects both prefix and uri', () {
    final builder = XmlNodeBuilder();
    builder.element(
      'root',
      nest: () {
        check(
          () => builder.attribute(
            'a',
            null,
            namespacePrefix: 'p',
            namespaceUri: 'http://example.com/',
          ),
        ).throws<ArgumentError>();
      },
    );
  });
  group('xml and xmlns reserved namespaces', () {
    const xmlUri = 'http://www.w3.org/XML/1998/namespace';
    const xmlnsUri = 'http://www.w3.org/2000/xmlns/';

    test('xml:lang via namespaceUri across builder options and default ns', () {
      const defaultUri = 'http://example.com/default';
      for (final optimize in [false, true]) {
        for (final autoDeclare in [false, true]) {
          for (final withDefault in [false, true]) {
            final builder = XmlNodeBuilder(
              optimizeNamespaces: optimize,
              autoDeclareNamespaces: autoDeclare,
            );
            builder.element(
              'root',
              namespaceUris: withDefault ? const {null: defaultUri} : const {},
              nest: () {
                if (withDefault) {
                  builder.attribute('lang', 'en');
                }
                builder.attribute('lang', 'und', namespaceUri: xmlUri);
              },
            );
            final doc = builder.buildDocument();
            final expected = withDefault
                ? '<root xmlns="$defaultUri" lang="en" xml:lang="und"/>'
                : '<root xml:lang="und"/>';
            check(doc.toXmlString()).equals(expected);
            final xmlLang = doc.rootElement.getAttributeNode('xml:lang')!;
            check(xmlLang.name)
              ..prefix.equals('xml')
              ..local.equals('lang')
              ..namespaceUri.equals(xmlUri);
            check(xmlLang.value).equals('und');
            if (withDefault) {
              final plainLang = doc.rootElement.getAttributeNode('lang')!;
              check(plainLang.name)
                ..prefix.isNull
                ..local.equals('lang')
                ..namespaceUri.equals(defaultUri);
              check(plainLang.value).equals('en');
            }
            assertDocumentTreeInvariants(doc);
          }
        }
      }
    });

    test('legal explicit xml namespace declaration', () {
      final nonOpt = XmlNodeBuilder();
      nonOpt.element(
        'root',
        nest: () {
          nonOpt.namespaceUri('xml', xmlUri);
          nonOpt.attribute('lang', 'en', namespaceUri: xmlUri);
          check(() => nonOpt.namespaceUri('xml', xmlUri))
              .throws<ArgumentError>();
        },
      );
      final nonOptDoc = nonOpt.buildDocument();
      check(nonOptDoc.toXmlString())
          .equals('<root xmlns:xml="$xmlUri" xml:lang="en"/>');
      assertDocumentTreeInvariants(nonOptDoc);

      final opt = XmlNodeBuilder(optimizeNamespaces: true);
      opt.element(
        'root',
        nest: () {
          opt.namespaceUri('xml', xmlUri);
          opt.attribute('lang', 'en', namespaceUri: xmlUri);
          check(() => opt.namespaceUri('xml', xmlUri)).throws<ArgumentError>();
        },
      );
      final optDoc = opt.buildDocument();
      check(optDoc.toXmlString()).equals('<root xml:lang="en"/>');
      assertDocumentTreeInvariants(optDoc);
    });

    test('rejects illegal xml and xmlns namespace bindings', () {
      for (final optimize in [false, true]) {
        final builder = XmlNodeBuilder(optimizeNamespaces: optimize);
        builder.element(
          'root',
          nest: () {
            check(() => builder.namespaceUri('xml', 'http://other.com/'))
                .throws<ArgumentError>();
            check(() => builder.namespaceUri('xml', null))
                .throws<ArgumentError>();
            check(() => builder.namespaceUri('xml', ''))
                .throws<ArgumentError>();
            check(() => builder.namespaceUri('xmlns', 'http://other.com/'))
                .throws<ArgumentError>();
            check(() => builder.namespaceUri('xmlns', xmlnsUri))
                .throws<ArgumentError>();
            check(() => builder.namespaceUri('xmlns', null))
                .throws<ArgumentError>();
            check(() => builder.namespaceUri('xmlns', ''))
                .throws<ArgumentError>();
            check(() => builder.namespaceUri('p', xmlUri))
                .throws<ArgumentError>();
            check(() => builder.namespaceUri(null, xmlUri))
                .throws<ArgumentError>();
            check(() => builder.namespaceUri('', xmlUri))
                .throws<ArgumentError>();
            check(() => builder.namespaceUri('p', xmlnsUri))
                .throws<ArgumentError>();
            check(() => builder.namespaceUri(null, xmlnsUri))
                .throws<ArgumentError>();
            check(() => builder.namespaceUri('', xmlnsUri))
                .throws<ArgumentError>();
          },
        );
        final doc = builder.buildDocument();
        check(doc.toXmlString()).equals('<root/>');
        assertDocumentTreeInvariants(doc);
      }
    });

    test(
      'rejects xmlns URI on element and attribute even with autoDeclare',
      () {
        for (final autoDeclare in [false, true]) {
          final builder = XmlNodeBuilder(autoDeclareNamespaces: autoDeclare);
          check(() => builder.element('root', namespaceUri: xmlnsUri))
              .throws<ArgumentError>();
          check(() => builder.element('root', namespacePrefix: 'xmlns'))
              .throws<ArgumentError>();
          builder.element(
            'root',
            nest: () {
              check(() => builder.attribute('a', '1', namespaceUri: xmlnsUri))
                  .throws<ArgumentError>();
              check(() => builder.attribute('a', '1', namespacePrefix: 'xmlns'))
                  .throws<ArgumentError>();
            },
          );
          check(builder.buildDocument().toXmlString()).equals('<root/>');
        }
      },
    );

    test('emits xmlns declarations before regular attributes', () {
      const uri = 'http://example.com/';
      final builder = XmlNodeBuilder();
      builder.element(
        'root',
        attributes: {'a': '1'},
        nest: () {
          builder.attribute('b', '2');
          builder.namespaceUri('p', uri);
          builder.attribute('c', '3', namespacePrefix: 'p');
        },
      );
      final doc = builder.buildDocument();
      check(doc.toXmlString())
          .equals('<root xmlns:p="$uri" a="1" b="2" p:c="3"/>');
      assertDocumentTreeInvariants(doc);
    });
  });

  group('post-nest auto-declaration', () {
    const uriA = 'http://a.example.com/';
    const uriB = 'http://b.example.com/';

    test(
      'never claims default xmlns when outer prefix is shadowed in nest',
      () {
        for (final optimize in [false, true]) {
          final builder = XmlNodeBuilder(
            autoDeclareNamespaces: true,
            optimizeNamespaces: optimize,
          );
          builder.element(
            'outer',
            namespaceUris: {'p': uriA},
            nest: () {
              builder.element(
                'inner',
                namespaceUri: uriA,
                nest: () {
                  builder.namespaceUri('p', uriB);
                  builder.element('child');
                  builder.element('used', namespacePrefix: 'p');
                },
              );
            },
          );
          final doc = builder.buildDocument();
          final outerTag = optimize ? '<outer>' : '<outer xmlns:p="$uriA">';
          check(doc.toXmlString()).equals(
            '$outerTag'
            '<ns0:inner xmlns:p="$uriB" xmlns:ns0="$uriA">'
            '<child/>'
            '<p:used/>'
            '</ns0:inner>'
            '</outer>',
          );
          final inner = doc.rootElement.firstElementChild!;
          check(inner.name)
            ..prefix.equals('ns0')
            ..local.equals('inner')
            ..namespaceUri.equals(uriA);
          final child = inner.firstElementChild!;
          check(child.name)
            ..prefix.isNull
            ..local.equals('child')
            ..namespaceUri.isNull;
          assertDocumentTreeInvariants(doc);
        }
      },
    );

    test('never claims default xmlns after namespaceUri(null, "") evicts pre-declared default', () {
      for (final optimize in [false, true]) {
        final builder = XmlNodeBuilder(
          autoDeclareNamespaces: true,
          optimizeNamespaces: optimize,
        );
        builder.element(
          'schema',
          namespaceUri: uriA,
          nest: () {
            builder.namespaceUri(null, '');
            builder.element('child');
          },
        );
        final doc = builder.buildDocument();
        final expected = optimize
            ? '<ns0:schema xmlns:ns0="$uriA"><child/></ns0:schema>'
            : '<ns0:schema xmlns="" xmlns:ns0="$uriA"><child/></ns0:schema>';
        check(doc.toXmlString()).equals(expected);
        check(doc.rootElement.name)
          ..prefix.equals('ns0')
          ..local.equals('schema')
          ..namespaceUri.equals(uriA);
        check(doc.rootElement.firstElementChild!.name.namespaceUri).isNull;
        assertDocumentTreeInvariants(doc);
      }
    });
  });

  group('element attributes resolved against nest namespaces', () {
    const uriA = 'http://a.example.com/';
    const uriB = 'http://b.example.com/';

    test('prefixed attributes resolve against nest namespace declarations', () {
      for (final optimize in [false, true]) {
        final builder = XmlNodeBuilder(optimizeNamespaces: optimize);
        builder.element(
          'schema',
          attributes: {'xsd:lang': 'en', 'plain': '1'},
          nest: () {
            builder.namespaceUri('xsd', uriA);
          },
        );
        final doc = builder.buildDocument();
        check(doc.toXmlString())
            .equals('<schema xmlns:xsd="$uriA" xsd:lang="en" plain="1"/>');
        check(doc.rootElement.getAttributeNode('xsd:lang')!.name)
          ..prefix.equals('xsd')
          ..local.equals('lang')
          ..namespaceUri.equals(uriA);
        assertDocumentTreeInvariants(doc);
      }
    });

    test('attributes do not block auto-declared default eviction in nest', () {
      for (final optimize in [false, true]) {
        final prefixedBuilder = XmlNodeBuilder(
          autoDeclareNamespaces: true,
          optimizeNamespaces: optimize,
        );
        prefixedBuilder.element(
          'schema',
          namespaceUri: uriA,
          attributes: {'lang': 'en'},
          nest: () {
            prefixedBuilder.namespaceUri('xsd', uriA);
          },
        );
        final prefixedDoc = prefixedBuilder.buildDocument();
        check(prefixedDoc.toXmlString())
            .equals('<xsd:schema xmlns:xsd="$uriA" lang="en"/>');
        check(prefixedDoc.rootElement.getAttributeNode('lang')!.name)
            .namespaceUri
            .isNull;
        assertDocumentTreeInvariants(prefixedDoc);

        final defaultBuilder = XmlNodeBuilder(
          autoDeclareNamespaces: true,
          optimizeNamespaces: optimize,
        );
        defaultBuilder.element(
          'schema',
          namespaceUri: uriA,
          attributes: {'lang': 'en'},
          nest: () {
            defaultBuilder.namespaceUri(null, uriB);
          },
        );
        final defaultDoc = defaultBuilder.buildDocument();
        check(defaultDoc.toXmlString())
            .equals('<ns0:schema xmlns="$uriB" xmlns:ns0="$uriA" lang="en"/>');
        check(
          defaultDoc.rootElement.getAttributeNode('lang')!.name.namespaceUri,
        ).equals(uriB);
        assertDocumentTreeInvariants(defaultDoc);
      }
    });

    test('preserves insertion order and nest overrides/removals', () {
      final builder = XmlNodeBuilder();
      builder.element(
        'el',
        attributes: {'a': '1', 'b': '2', 'c': '3'},
        nest: () {
          builder.attribute('a', 'updated');
          builder.attribute('b', null);
          builder.attribute('d', '4');
          builder.attribute('c', null);
          builder.attribute('c', 'readded');
        },
      );
      final doc = builder.buildDocument();
      check(doc.toXmlString()).equals('<el a="updated" d="4" c="readded"/>');
      assertDocumentTreeInvariants(doc);
    });

    test('multi-prefix overrides and removals in nest', () {
      // Override via another prefix bound to the same URI.
      final overrideBuilder = XmlNodeBuilder(optimizeNamespaces: true);
      overrideBuilder.element(
        'el',
        attributes: {'p1:lang': 'en', 'other': '1'},
        nest: () {
          overrideBuilder.namespaceUri('p1', uriA);
          overrideBuilder.namespaceUri('p2', uriA);
          overrideBuilder.attribute('lang', 'de', namespacePrefix: 'p2');
        },
      );
      final overrideDoc = overrideBuilder.buildDocument();
      check(overrideDoc.toXmlString())
          .equals('<el xmlns:p2="$uriA" p2:lang="de" other="1"/>');
      assertDocumentTreeInvariants(overrideDoc);

      // Remove via another prefix bound to the same URI.
      final removePrefixBuilder = XmlNodeBuilder(optimizeNamespaces: true);
      removePrefixBuilder.element(
        'el',
        attributes: {'p1:lang': 'en', 'other': '1'},
        nest: () {
          removePrefixBuilder.namespaceUri('p1', uriA);
          removePrefixBuilder.namespaceUri('p2', uriA);
          removePrefixBuilder.attribute('lang', null, namespacePrefix: 'p2');
        },
      );
      final removePrefixDoc = removePrefixBuilder.buildDocument();
      check(removePrefixDoc.toXmlString()).equals('<el other="1"/>');
      assertDocumentTreeInvariants(removePrefixDoc);

      // Remove via namespaceUri.
      final removeUriBuilder = XmlNodeBuilder(optimizeNamespaces: true);
      removeUriBuilder.element(
        'el',
        attributes: {'p1:lang': 'en', 'other': '1'},
        nest: () {
          removeUriBuilder.namespaceUri('p1', uriA);
          removeUriBuilder.namespaceUri('p2', uriA);
          removeUriBuilder.attribute('lang', null, namespaceUri: uriA);
        },
      );
      final removeUriDoc = removeUriBuilder.buildDocument();
      check(removeUriDoc.toXmlString()).equals('<el other="1"/>');
      assertDocumentTreeInvariants(removeUriDoc);

      // Remove by qualified name before prefix is declared in nest.
      final removeBeforeDecl = XmlNodeBuilder(optimizeNamespaces: true);
      removeBeforeDecl.element(
        'el',
        attributes: {'p1:lang': 'en', 'other': '1'},
        nest: () {
          removeBeforeDecl.attribute('p1:lang', null);
          removeBeforeDecl.namespaceUri('p1', uriA);
        },
      );
      final removeBeforeDoc = removeBeforeDecl.buildDocument();
      check(removeBeforeDoc.toXmlString()).equals('<el other="1"/>');
      assertDocumentTreeInvariants(removeBeforeDoc);
    });

    test('attributes see post-nest element auto-declared prefix', () {
      final builder = XmlNodeBuilder(autoDeclareNamespaces: true);
      builder.element(
        'outer',
        namespaceUris: {'q': uriA},
        nest: () {
          builder.element(
            'p:inner',
            namespaceUri: uriA,
            attributes: {'p:attr': '1'},
            nest: () {
              builder.namespaceUri('q', uriB);
            },
          );
        },
      );
      final doc = builder.buildDocument();
      check(doc.toXmlString()).equals(
        '<outer xmlns:q="$uriA">'
        '<p:inner xmlns:q="$uriB" xmlns:p="$uriA" p:attr="1"/>'
        '</outer>',
      );
      final inner = doc.rootElement.firstElementChild!;
      check(inner.getAttributeNode('p:attr')!.name.namespaceUri).equals(uriA);
      assertDocumentTreeInvariants(doc);
    });
  });

  group('optimizeNamespaces invariants', () {
    const uriA = 'http://a.example.com/';
    const uriB = 'http://b.example.com/';

    test('preserves same-element duplicate and conflict checks', () {
      final builder = XmlNodeBuilder(optimizeNamespaces: true);
      builder.element(
        'outer',
        namespaceUris: {'p': uriA},
        nest: () {
          check(() => builder.namespaceUri('p', uriA)).throws<ArgumentError>();
          builder.element(
            'inner1',
            nest: () {
              builder.namespaceUri('p', uriA);
              check(() => builder.namespaceUri('p', uriA))
                  .throws<ArgumentError>();
              check(() => builder.namespaceUri('p', uriB))
                  .throws<ArgumentError>();
              builder.element('child', namespacePrefix: 'p');
            },
          );
          builder.element(
            'inner2',
            nest: () {
              builder.namespaceUri(null, '');
              check(() => builder.namespaceUri(null, uriA))
                  .throws<ArgumentError>();
              check(() => builder.namespaceUri(null, ''))
                  .throws<ArgumentError>()
                  .has('toString', (e) => e.toString())
                  .not(Condition.it()..contains('"null"'));
            },
          );
          builder.element(
            'inner3',
            nest: () {
              builder.namespaceUri('q', '');
              check(() => builder.namespaceUri('q', uriB))
                  .throws<ArgumentError>();
            },
          );
        },
      );
      final doc = builder.buildDocument();
      check(doc.toXmlString()).equals(
        '<outer xmlns:p="$uriA">'
        '<inner1><p:child/></inner1>'
        '<inner2/>'
        '<inner3/>'
        '</outer>',
      );
      assertDocumentTreeInvariants(doc);
    });

    test(
      'default namespace conflict error message does not contain "null"',
      () {
        for (final optimize in [false, true]) {
          final builder = XmlNodeBuilder(optimizeNamespaces: optimize);
          builder.element(
            'root',
            nest: () {
              builder.namespaceUri(null, uriA);
              check(() => builder.namespaceUri(null, ''))
                  .throws<ArgumentError>()
                  .has('toString', (e) => e.toString())
                  .not(Condition.it()..contains('"null"'));
            },
          );
        }
      },
    );

    test(
      'promotes used auto-declared binding when optimizeNamespaces is true',
      () {
        final builder = XmlNodeBuilder(
          autoDeclareNamespaces: true,
          optimizeNamespaces: true,
        );
        builder.element(
          'schema',
          namespaceUri: uriA,
          nest: () {
            builder.element('item', namespaceUri: uriA);
            builder.namespaceUri(null, uriA);
            check(() => builder.namespaceUri(null, uriA))
                .throws<ArgumentError>();
            check(() => builder.namespaceUri(null, uriB))
                .throws<ArgumentError>();
          },
        );
        final doc = builder.buildDocument();
        check(doc.toXmlString())
            .equals('<schema xmlns="$uriA"><item/></schema>');
        assertDocumentTreeInvariants(doc);
      },
    );

    test('rejects conflicting explicit declaration after used auto-declared binding', () {
      for (final optimize in [false, true]) {
        final builder = XmlNodeBuilder(
          autoDeclareNamespaces: true,
          optimizeNamespaces: optimize,
        );
        builder.element(
          'schema',
          namespaceUri: uriA,
          nest: () {
            builder.element('item', namespaceUri: uriA);
            check(() => builder.namespaceUri(null, uriB))
                .throws<ArgumentError>();
          },
        );
        final doc = builder.buildDocument();
        check(doc.toXmlString())
            .equals('<schema xmlns="$uriA"><item/></schema>');
        assertDocumentTreeInvariants(doc);
      }
    });

    test('autoDeclareNamespaces does not reuse explicitly undeclared prefix on same element', () {
      for (final optimize in [false, true]) {
        final builder = XmlNodeBuilder(
          autoDeclareNamespaces: true,
          optimizeNamespaces: optimize,
        );
        builder.element(
          'root',
          namespaceUris: {'p': null, 'ns0': null},
          nest: () {
            builder.attribute('p:attr', '1', namespaceUri: uriA);
          },
        );
        final doc = builder.buildDocument();
        final expected = optimize
            ? '<root xmlns:ns1="$uriA" ns1:attr="1"/>'
            : '<root xmlns:p="" xmlns:ns0="" xmlns:ns1="$uriA" ns1:attr="1"/>';
        check(doc.toXmlString()).equals(expected);
        assertDocumentTreeInvariants(doc);
      }
    });
  });

  test(
    'atomic eviction validates conflict before evicting auto-declared binding',
    () {
      const uriA = 'http://a.example.com/';
      const uriB = 'http://b.example.com/';
      final builder = XmlNodeBuilder(autoDeclareNamespaces: true);
      builder.element(
        'schema',
        namespaceUri: uriA,
        nest: () {
          builder.namespaceUri('p', uriB);
          check(() => builder.namespaceUri('p', uriA)).throws<ArgumentError>();
        },
      );
      final doc = builder.buildDocument();
      check(doc.toXmlString())
          .equals('<schema xmlns="$uriA" xmlns:p="$uriB"/>');
      assertDocumentTreeInvariants(doc);
    },
  );

  group('xmlns delegation through attributes and XmlAttribute', () {
    const uriA = 'http://a.example.com/';
    const uriB = 'http://b.example.com/';

    test('attribute() delegates xmlns and xmlns:* to namespaceUri()', () {
      for (final optimize in [false, true]) {
        final builder = XmlNodeBuilder(optimizeNamespaces: optimize);
        builder.element(
          'root',
          nest: () {
            builder.attribute('xmlns', uriA);
            builder.attribute('a', '1');
            builder.attribute(
              'xmlns:p',
              uriB,
              attributeType: XmlAttributeType.SINGLE_QUOTE,
            );
            builder.attribute('xmlns:unused', 'http://unused.example.com/');
            builder.element('child', namespacePrefix: 'p');
            check(() => builder.attribute('xmlns', null))
                .throws<ArgumentError>();
            check(() => builder.attribute('xmlns:p', null))
                .throws<ArgumentError>();
            check(() => builder.attribute('xmlns:', uriA))
                .throws<ArgumentError>();
            check(() => builder.attribute('xmlns:p', uriA))
                .throws<ArgumentError>();
            check(() => builder.attribute('xmlns:xml', uriA))
                .throws<ArgumentError>();
          },
        );
        final doc = builder.buildDocument();
        final expected = optimize
            ? '<root xmlns="$uriA" xmlns:p=\'$uriB\' a="1"><p:child/></root>'
            : '<root xmlns="$uriA" xmlns:p=\'$uriB\' '
                  'xmlns:unused="http://unused.example.com/" a="1">'
                  '<p:child/></root>';
        check(doc.toXmlString()).equals(expected);
        check(doc.rootElement.name.namespaceUri).equals(uriA);
        check(doc.rootElement.firstElementChild!.name)
          ..prefix.equals('p')
          ..local.equals('child')
          ..namespaceUri.equals(uriB);
        assertDocumentTreeInvariants(doc);
      }
    });

    test('element attributes map delegates xmlns and xmlns:*', () {
      for (final optimize in [false, true]) {
        final builder = XmlNodeBuilder(optimizeNamespaces: optimize);
        builder.element(
          'root',
          attributes: {'p:attr': '1', 'xmlns:p': uriA, 'xmlns:unused': uriB},
          nest: () {
            builder.element('child', namespacePrefix: 'p');
          },
        );
        final doc = builder.buildDocument();
        final expected = optimize
            ? '<root xmlns:p="$uriA" p:attr="1"><p:child/></root>'
            : '<root xmlns:p="$uriA" xmlns:unused="$uriB" p:attr="1">'
                  '<p:child/></root>';
        check(doc.toXmlString()).equals(expected);
        check(doc.rootElement.getAttributeNode('p:attr')!.name.namespaceUri)
            .equals(uriA);
        assertDocumentTreeInvariants(doc);
      }

      final invalidBuilder = XmlNodeBuilder();
      check(() => invalidBuilder.element('root', attributes: {'xmlns:': uriA}))
          .throws<ArgumentError>();
    });

    test('nested XmlAttribute delegates namespace declarations', () {
      for (final optimize in [false, true]) {
        final builder = XmlNodeBuilder(optimizeNamespaces: optimize);
        builder.element(
          'root',
          nest: [
            XmlAttribute(XmlName('plain', namespaceUri: uriA), '1'),
            XmlAttribute(XmlName('xmlns'), uriA),
            XmlAttribute(
              const XmlName.namespace(name: 'p'),
              uriB,
              XmlAttributeType.SINGLE_QUOTE,
            ),
            XmlAttribute(XmlName('xmlns:unused'), 'http://unused.example.com/'),
            () => builder.element('child', namespacePrefix: 'p'),
          ],
        );
        final doc = builder.buildDocument();
        final expected = optimize
            ? '<root xmlns="$uriA" xmlns:p=\'$uriB\' plain="1"><p:child/></root>'
            : '<root xmlns="$uriA" xmlns:p=\'$uriB\' '
                  'xmlns:unused="http://unused.example.com/" plain="1">'
                  '<p:child/></root>';
        check(doc.toXmlString()).equals(expected);
        check(doc.rootElement.name.namespaceUri).equals(uriA);
        check(doc.rootElement.firstElementChild!.name.namespaceUri)
            .equals(uriB);
        assertDocumentTreeInvariants(doc);
      }

      final invalidBuilder = XmlNodeBuilder();
      check(
        () => invalidBuilder.element(
          'root',
          nest: XmlAttribute(XmlName('xmlns:'), uriA),
        ),
      ).throws<ArgumentError>();
    });

    test('rejects resolved regular attributes with reserved xmlns declaration name', () {
      const otherUri = 'http://other.example.com/';
      for (final optimize in [false, true]) {
        for (final autoDeclare in [false, true]) {
          final builder = XmlNodeBuilder(
            optimizeNamespaces: optimize,
            autoDeclareNamespaces: autoDeclare,
          );
          builder.element(
            'root',
            namespaceUris: {null: uriA},
            nest: () {
              check(
                () => builder.attribute('xmlns', otherUri, namespacePrefix: ''),
              ).throws<ArgumentError>();
              check(
                () => builder.attribute('xmlns', otherUri, namespaceUri: uriA),
              ).throws<ArgumentError>();
              check(
                () => builder.attribute(
                  'foo:xmlns',
                  otherUri,
                  namespaceUri: uriA,
                ),
              ).throws<ArgumentError>();
              check(
                () => builder.attribute(
                  'foo:xmlns',
                  otherUri,
                  namespacePrefix: '',
                ),
              ).throws<ArgumentError>();
              check(
                () => builder.attribute(
                  'xmlns:xmlns',
                  otherUri,
                  namespacePrefix: '',
                ),
              ).throws<ArgumentError>();
              check(
                () => builder.attribute(
                  'foo:xmlns:bar',
                  otherUri,
                  namespacePrefix: '',
                ),
              ).throws<ArgumentError>();
              check(
                () => builder.attribute(
                  'foo:xmlns:bar',
                  otherUri,
                  namespaceUri: uriA,
                ),
              ).throws<ArgumentError>();
            },
          );
          final doc = builder.buildDocument();
          check(doc.toXmlString()).equals('<root xmlns="$uriA"/>');
          assertDocumentTreeInvariants(doc);
        }
      }

      // Rejected calls must not mark an unused default namespace as used.
      final optBuilder = XmlNodeBuilder(optimizeNamespaces: true);
      optBuilder.element(
        'root',
        namespacePrefix: 'p',
        namespaceUris: {null: uriA, 'p': uriB},
        nest: () {
          check(
            () => optBuilder.attribute('xmlns', otherUri, namespacePrefix: ''),
          ).throws<ArgumentError>();
          check(
            () => optBuilder.attribute('xmlns', otherUri, namespaceUri: uriA),
          ).throws<ArgumentError>();
        },
      );
      final optDoc = optBuilder.buildDocument();
      check(optDoc.toXmlString()).equals('<p:root xmlns:p="$uriB"/>');
      assertDocumentTreeInvariants(optDoc);

      // Raw XmlAttribute with malformed XmlName.parts('xmlns:*') via nest is
      // rejected instead of emitting duplicate or non-declaration xmlns:*.
      final rawBuilder = XmlNodeBuilder();
      rawBuilder.element(
        'root',
        namespaceUris: {'p': uriA},
        nest: () {
          check(
            () => rawBuilder.element(
              'child',
              namespaceUris: {'p': uriA},
              nest: XmlAttribute(const XmlName.parts('xmlns:p'), otherUri),
            ),
          ).throws<ArgumentError>();
          check(
            () => rawBuilder.element(
              'child',
              nest: XmlAttribute(const XmlName.parts('xmlns:'), otherUri),
            ),
          ).throws<ArgumentError>();
        },
      );
      final rawDoc = rawBuilder.buildDocument();
      check(rawDoc.toXmlString()).equals('<root xmlns:p="$uriA"/>');
      assertDocumentTreeInvariants(rawDoc);

      // Removing a reserved namespace declaration via namespacePrefix or
      // xmlns namespaceUri is rejected, while valid removals still work.
      const xmlnsUri = 'http://www.w3.org/2000/xmlns/';
      final removeBuilder = XmlNodeBuilder();
      removeBuilder.element(
        'root',
        namespaceUris: {null: uriA, 'p': uriB},
        nest: () {
          removeBuilder.attribute('foo', '1', namespacePrefix: '');
          removeBuilder.attribute('xmlns:foo', null, namespacePrefix: '');
          check(
            () => removeBuilder.attribute('xmlns', null, namespacePrefix: ''),
          ).throws<ArgumentError>();
          check(
            () =>
                removeBuilder.attribute('foo:xmlns', null, namespacePrefix: ''),
          ).throws<ArgumentError>();
          check(
            () => removeBuilder.attribute(
              'foo:xmlns:bar',
              null,
              namespacePrefix: '',
            ),
          ).throws<ArgumentError>();
          check(
            () => removeBuilder.attribute('p', null, namespacePrefix: 'xmlns'),
          ).throws<ArgumentError>();
          check(
            () => removeBuilder.attribute('p', null, namespaceUri: xmlnsUri),
          ).throws<ArgumentError>();
          // Valid no-op removal by default namespace URI when no *:xmlns exists.
          removeBuilder.attribute('xmlns', null, namespaceUri: uriA);
        },
      );
      final removeDoc = removeBuilder.buildDocument();
      check(removeDoc.toXmlString())
          .equals('<root xmlns="$uriA" xmlns:p="$uriB"/>');
      assertDocumentTreeInvariants(removeDoc);
    });

    test('allows prefixed regular attributes with local name xmlns', () {
      const uriC = 'http://c.example.com/';
      const uriD = 'http://d.example.com/';
      const uriE = 'http://e.example.com/';
      final builder = XmlNodeBuilder(autoDeclareNamespaces: true);
      builder.element(
        'root',
        namespaceUris: {null: uriA, 'p': uriB, 'q': uriE},
        nest: () {
          builder.attribute('xmlns', '1', namespacePrefix: 'p');
          builder.attribute('xmlns', '2', namespaceUri: uriC);
          builder.attribute('xmlns:xmlns', '3', namespaceUri: uriD);
          builder.attribute('xmlns', '4', namespacePrefix: 'xml');
          builder.attribute('xmlns', '5', namespaceUri: uriE);
          builder.attribute('xmlns', 'temp', namespacePrefix: 'q');
          builder.attribute('xmlns', null, namespaceUri: uriE);
        },
      );
      final doc = builder.buildDocument();
      const expected =
          '<root xmlns="$uriA" xmlns:p="$uriB" xmlns:q="$uriE" '
          'xmlns:ns0="$uriC" xmlns:ns1="$uriD" '
          'p:xmlns="1" ns0:xmlns="2" ns1:xmlns="3" xml:xmlns="4"/>';
      check(doc.toXmlString()).equals(expected);
      check(XmlDocument.parse(doc.toXmlString()).toXmlString())
          .equals(expected);
      final pXmlns = doc.rootElement.getAttributeNode('p:xmlns')!;
      check(pXmlns.isNamespaceDeclaration).isFalse;
      check(pXmlns.name)
        ..prefix.equals('p')
        ..local.equals('xmlns')
        ..namespaceUri.equals(uriB);
      assertDocumentTreeInvariants(doc);

      // Prefixed raw XmlAttribute with local name xmlns works under
      // optimizeNamespaces and keeps its prefix binding.
      final rawOptBuilder = XmlNodeBuilder(optimizeNamespaces: true);
      rawOptBuilder.element(
        'root',
        namespaceUris: {'p': uriB},
        nest: XmlAttribute(
          const XmlName.parts('xmlns', prefix: 'p', namespaceUri: uriB),
          '1',
        ),
      );
      final rawOptDoc = rawOptBuilder.buildDocument();
      check(rawOptDoc.toXmlString())
          .equals('<root xmlns:p="$uriB" p:xmlns="1"/>');
      assertDocumentTreeInvariants(rawOptDoc);
    });
  });

  group('multi-prefix same-URI attributes', () {
    const uri = 'http://example.com/';

    test('deduplicates prefixed attributes by (local, namespaceUri)', () {
      final builder = XmlNodeBuilder();
      builder.element(
        'root',
        namespaceUris: {'p1': uri, 'p2': uri},
        nest: () {
          builder.attribute('a', '1', namespacePrefix: 'p1');
          builder.attribute('b', '2');
          builder.attribute('a', '3', namespacePrefix: 'p2');
        },
      );
      final doc = builder.buildDocument();
      check(doc.toXmlString())
          .equals('<root xmlns:p1="$uri" xmlns:p2="$uri" p2:a="3" b="2"/>');
      assertDocumentTreeInvariants(doc);
    });

    test('does not clobber unprefixed default-ns attribute', () {
      final builder = XmlNodeBuilder();
      builder.element(
        'root',
        namespaceUris: {null: uri, 'p': uri},
        nest: () {
          builder.attribute('a', '1');
          builder.attribute('a', '2', namespacePrefix: 'p');
          builder.attribute('b', '3', namespacePrefix: 'p');
          builder.attribute('b', '4');
        },
      );
      final doc = builder.buildDocument();
      check(doc.toXmlString()).equals(
        '<root xmlns="$uri" xmlns:p="$uri" a="1" p:a="2" p:b="3" b="4"/>',
      );
      assertDocumentTreeInvariants(doc);
    });

    test(
      'removes prefixed attribute by namespaceUri regardless of last prefix',
      () {
        // p2 bound after p1: removing by namespaceUri removes p1:a.
        final builder1 = XmlNodeBuilder();
        builder1.element(
          'root',
          namespaceUris: {'p1': uri, 'p2': uri},
          nest: () {
            builder1.attribute('a', '1', namespacePrefix: 'p1');
            builder1.attribute('a', null, namespaceUri: uri);
          },
        );
        check(builder1.buildDocument().toXmlString())
            .equals('<root xmlns:p1="$uri" xmlns:p2="$uri"/>');

        // Default ns bound after p1: removing by namespaceUri removes p1:a
        // without clobbering unprefixed a, and removing again removes a.
        final builder2 = XmlNodeBuilder();
        builder2.element(
          'root',
          namespaceUris: {'p1': uri, null: uri},
          nest: () {
            builder2.attribute('a', '1', namespacePrefix: 'p1');
            builder2.attribute('a', '2');
            builder2.attribute('a', null, namespaceUri: uri);
          },
        );
        final doc2 = builder2.buildDocument();
        check(doc2.toXmlString())
            .equals('<root xmlns:p1="$uri" xmlns="$uri" a="2"/>');
        assertDocumentTreeInvariants(doc2);

        // Removing by namespacePrefix p2 removes p1:a (same URI).
        final builder3 = XmlNodeBuilder();
        builder3.element(
          'root',
          namespaceUris: {'p1': uri, 'p2': uri},
          nest: () {
            builder3.attribute('a', '1', namespacePrefix: 'p1');
            builder3.attribute('a', null, namespacePrefix: 'p2');
          },
        );
        check(builder3.buildDocument().toXmlString())
            .equals('<root xmlns:p1="$uri" xmlns:p2="$uri"/>');

        // Removing by inline qualified name p2:a removes p1:a (same URI).
        final builder4 = XmlNodeBuilder();
        builder4.element(
          'root',
          namespaceUris: {'p1': uri, 'p2': uri},
          nest: () {
            builder4.attribute('a', '1', namespacePrefix: 'p1');
            builder4.attribute('p2:a', null);
          },
        );
        check(builder4.buildDocument().toXmlString())
            .equals('<root xmlns:p1="$uri" xmlns:p2="$uri"/>');

        // Removing unprefixed attribute with default ns only.
        final builder5 = XmlNodeBuilder();
        builder5.element(
          'root',
          namespaceUris: {null: uri},
          nest: () {
            builder5.attribute('a', '1', namespaceUri: uri);
            builder5.attribute('a', null, namespaceUri: uri);
          },
        );
        check(builder5.buildDocument().toXmlString())
            .equals('<root xmlns="$uri"/>');
      },
    );
  });

  group('fail-fast validation and root-level errors', () {
    test('element validates arguments before running nest', () {
      var nestCalled = false;
      final builder = XmlNodeBuilder(autoDeclareNamespaces: true);
      check(
        () => builder.element(
          'el',
          namespacePrefix: 'p',
          namespaceUri: 'http://example.com/',
          nest: () => nestCalled = true,
        ),
      ).throws<ArgumentError>();
      check(nestCalled).isFalse;

      check(
        () => builder.element(
          'el',
          namespaceUri: '',
          nest: () => nestCalled = true,
        ),
      ).throws<ArgumentError>();
      check(nestCalled).isFalse;

      check(
        () => builder.element(
          'el',
          namespaceUri: 'http://www.w3.org/2000/xmlns/',
          nest: () => nestCalled = true,
        ),
      ).throws<ArgumentError>();
      check(nestCalled).isFalse;

      check(
        () => builder.element(
          'el',
          namespacePrefix: 'xmlns',
          nest: () => nestCalled = true,
        ),
      ).throws<ArgumentError>();
      check(nestCalled).isFalse;
    });

    test('root-level attribute and namespaceUri throw StateError', () {
      final builder = XmlNodeBuilder();
      check(() => builder.attribute('a', '1')).throws<StateError>();
      check(() => builder.attribute('a', null)).throws<StateError>();
      check(() => builder.attribute('xmlns:p', 'http://example.com/'))
          .throws<StateError>();
      check(() => builder.namespaceUri('p', 'http://example.com/'))
          .throws<StateError>();
      check(() => builder.namespaceUri(null, 'http://example.com/'))
          .throws<StateError>();
    });

    test('attribute with empty namespaceUri throws ArgumentError', () {
      for (final autoDeclare in [false, true]) {
        final builder = XmlNodeBuilder(autoDeclareNamespaces: autoDeclare);
        builder.element(
          'root',
          nest: () {
            check(() => builder.attribute('a', '1', namespaceUri: ''))
                .throws<ArgumentError>();
            // Removing with empty namespaceUri or unbound prefix is a no-op.
            builder.attribute('a', null, namespaceUri: '');
            builder.attribute('a', null, namespacePrefix: 'unbound');
          },
        );
      }
    });

    test('additional attribute and namespace edge cases', () {
      const uriA = 'http://a.example.com/';
      const uriB = 'http://b.example.com/';
      const xmlUri = 'http://www.w3.org/XML/1998/namespace';

      // Nested XmlAttribute overriding pending element attribute.
      final b1 = XmlNodeBuilder();
      b1.element(
        'el',
        attributes: {'a': '1', 'b': '2'},
        nest: XmlAttribute(XmlName('a'), 'override'),
      );
      check(b1.buildDocument().toXmlString())
          .equals('<el a="override" b="2"/>');

      // Multi-prefix duplicate inside attributes map with optimizeNamespaces.
      final b2 = XmlNodeBuilder(optimizeNamespaces: true);
      b2.element(
        'el',
        attributes: {'p1:a': '1', 'p2:a': '2'},
        nest: () {
          b2.namespaceUri('p1', uriA);
          b2.namespaceUri('p2', uriA);
        },
      );
      final doc2 = b2.buildDocument();
      check(doc2.toXmlString()).equals('<el xmlns:p2="$uriA" p2:a="2"/>');
      assertDocumentTreeInvariants(doc2);

      // Multi-prefix duplicate inside attributes map without nest.
      final b2NoNest = XmlNodeBuilder(optimizeNamespaces: true);
      b2NoNest.element(
        'el',
        namespaceUris: {'p1': uriA, 'p2': uriA},
        attributes: {'p1:a': '1', 'p2:a': '2'},
      );
      final doc2NoNest = b2NoNest.buildDocument();
      check(doc2NoNest.toXmlString()).equals('<el xmlns:p2="$uriA" p2:a="2"/>');
      assertDocumentTreeInvariants(doc2NoNest);

      // Attributes map without nest (non-optimized path).
      final b2Simple = XmlNodeBuilder();
      b2Simple.element('el', attributes: {'a': '1', 'b': '2'});
      check(b2Simple.buildDocument().toXmlString()).equals('<el a="1" b="2"/>');

      // Overwriting a prefixed attribute with an unresolved XmlAttribute cleans
      // up expanded-name tracking even when expanded-name index exists.
      final b2RawOverwrite = XmlNodeBuilder();
      b2RawOverwrite.element(
        'el',
        namespaceUris: {'p': uriA},
        nest: [
          () {
            b2RawOverwrite.attribute('a', '1', namespacePrefix: 'p');
            b2RawOverwrite.attribute('b', '2', namespacePrefix: 'p');
          },
          XmlAttribute(XmlName('p:a'), 'raw'),
          () => b2RawOverwrite.attribute('a', null, namespaceUri: uriA),
        ],
      );
      check(b2RawOverwrite.buildDocument().toXmlString())
          .equals('<el xmlns:p="$uriA" p:a="raw" p:b="2"/>');

      // Removing an unbound-prefix attribute when expanded-name index exists.
      final b3Expanded = XmlNodeBuilder();
      b3Expanded.element(
        'el',
        namespaceUris: {'p': uriA},
        nest: () {
          b3Expanded.attribute('a', '1', namespacePrefix: 'p');
          b3Expanded.attribute('b', '2', namespacePrefix: 'p');
          b3Expanded.attribute('unknown:c', '3');
          b3Expanded.attribute('unknown:c', null);
        },
      );
      check(b3Expanded.buildDocument().toXmlString())
          .equals('<el xmlns:p="$uriA" p:a="1" p:b="2"/>');

      // Removing an unbound-prefix attribute by qualified name.
      final b3 = XmlNodeBuilder();
      b3.element(
        'el',
        nest: () {
          b3.attribute('unknown:a', '1');
          b3.attribute('unknown:a', null);
        },
      );
      check(b3.buildDocument().toXmlString()).equals('<el/>');

      // Default namespace undeclaration kept when used, dropped when unused.
      final b4 = XmlNodeBuilder(optimizeNamespaces: true);
      b4.element(
        'outer',
        namespaceUris: {null: uriA},
        nest: () {
          b4.element('inner', namespaceUris: {null: ''});
          b4.element('p:other', namespaceUris: {'p': uriB, null: ''});
        },
      );
      final doc4 = b4.buildDocument();
      check(doc4.toXmlString()).equals(
        '<outer xmlns="$uriA"><inner xmlns=""/><p:other xmlns:p="$uriB"/></outer>',
      );
      assertDocumentTreeInvariants(doc4);

      // Element with explicit xml namespace URI and prefix.
      final b5 = XmlNodeBuilder(
        autoDeclareNamespaces: true,
        optimizeNamespaces: true,
      );
      b5.element(
        'root',
        nest: () {
          b5.element('a', namespaceUri: xmlUri);
          b5.element('b', namespacePrefix: 'xml');
        },
      );
      final doc5 = b5.buildDocument();
      check(doc5.toXmlString()).equals('<root><xml:a/><xml:b/></root>');
      assertDocumentTreeInvariants(doc5);

      // Explicit default undeclaration in namespaceUris prevents pre-nest
      // auto-declare from claiming default xmlns.
      for (final optimize in [false, true]) {
        final b6 = XmlNodeBuilder(
          autoDeclareNamespaces: true,
          optimizeNamespaces: optimize,
        );
        b6.element('el', namespaceUri: uriA, namespaceUris: {null: ''});
        final doc6 = b6.buildDocument();
        final expected = optimize
            ? '<ns0:el xmlns:ns0="$uriA"/>'
            : '<ns0:el xmlns="" xmlns:ns0="$uriA"/>';
        check(doc6.toXmlString()).equals(expected);
        assertDocumentTreeInvariants(doc6);
      }

      // Namespace declared in attributes avoids spurious pre-nest auto-declare.
      final b7 = XmlNodeBuilder(autoDeclareNamespaces: true);
      b7.element('p:root', namespaceUri: uriA, attributes: {'xmlns:p': uriA});
      final doc7 = b7.buildDocument();
      check(doc7.toXmlString()).equals('<p:root xmlns:p="$uriA"/>');
      assertDocumentTreeInvariants(doc7);
    });
  });

  group('cross-key deduplication, raw XmlAttribute, and unwind invariants', () {
    const uriA = 'http://a.example.com/';
    const uriB = 'http://b.example.com/';

    test('never emits duplicate lexical attributes across key transitions', () {
      // Pending attribute resolved with namespaceUri vs nest attribute added
      // before namespaceUri declaration.
      final b1 = XmlNodeBuilder();
      b1.element(
        'el',
        attributes: {'p:a': '1', 'b': '2'},
        nest: () {
          b1.attribute('p:a', '2');
          b1.namespaceUri('p', uriA);
        },
      );
      final doc1 = b1.buildDocument();
      check(doc1.toXmlString()).equals('<el xmlns:p="$uriA" p:a="2" b="2"/>');
      check(XmlDocument.parse(doc1.toXmlString()).toXmlString())
          .equals('<el xmlns:p="$uriA" p:a="2" b="2"/>');

      // Raw XmlAttribute without namespaceUri overriding bound attribute in place.
      final b2 = XmlNodeBuilder();
      b2.element(
        'el',
        namespaceUris: {'p': uriA},
        attributes: {'p:a': '1', 'b': '2'},
        nest: XmlAttribute(XmlName('p:a'), 'override'),
      );
      final doc2 = b2.buildDocument();
      check(doc2.toXmlString())
          .equals('<el xmlns:p="$uriA" p:a="override" b="2"/>');
      check(XmlDocument.parse(doc2.toXmlString()).toXmlString())
          .equals('<el xmlns:p="$uriA" p:a="override" b="2"/>');

      // Bound attribute replacing earlier unbound attribute with same lexical name.
      final b3 = XmlNodeBuilder();
      b3.element(
        'el',
        nest: () {
          b3.attribute('p:a', '1');
          b3.attribute('b', '2');
          b3.namespaceUri('p', uriA);
          b3.attribute('p:a', '3');
        },
      );
      final doc3 = b3.buildDocument();
      check(doc3.toXmlString()).equals('<el xmlns:p="$uriA" p:a="3" b="2"/>');
      assertDocumentTreeInvariants(doc3);

      // Multi-prefix bound p1:a + unbound p2:a + bound p2:a replaces both
      // without leaving duplicate lexical or expanded attributes.
      final b4 = XmlNodeBuilder();
      b4.element(
        'el',
        namespaceUris: {'p1': uriA, 'p2': uriA},
        nest: [
          () => b4.attribute('a', '1', namespacePrefix: 'p1'),
          () => b4.attribute('b', '2'),
          XmlAttribute(XmlName('p2:a'), '3'),
          () => b4.attribute('a', '4', namespacePrefix: 'p2'),
        ],
      );
      final doc4 = b4.buildDocument();
      check(doc4.toXmlString())
          .equals('<el xmlns:p1="$uriA" xmlns:p2="$uriA" b="2" p2:a="4"/>');
      assertDocumentTreeInvariants(doc4);
    });

    test('raw XmlAttribute preserves namespaces under optimizeNamespaces', () {
      // Copying attributes from a parsed element under optimizeNamespaces.
      final parsed = XmlDocument.parse('<src xmlns:p="$uriA" p:a="1"/>')
          .rootElement;
      final b1 = XmlNodeBuilder(optimizeNamespaces: true);
      b1.element('root', nest: parsed.attributes);
      final doc1 = b1.buildDocument();
      check(doc1.toXmlString()).equals('<root xmlns:p="$uriA" p:a="1"/>');
      assertDocumentTreeInvariants(doc1);

      // Copying attributes from a parsed element where p:a precedes xmlns:p.
      final parsedReverse = XmlDocument.parse('<src p:a="1" xmlns:p="$uriA"/>')
          .rootElement;
      final b2 = XmlNodeBuilder(optimizeNamespaces: true);
      b2.element('root', nest: parsedReverse.attributes);
      final doc2 = b2.buildDocument();
      check(doc2.toXmlString()).equals('<root xmlns:p="$uriA" p:a="1"/>');
      assertDocumentTreeInvariants(doc2);

      // Raw XmlAttribute without namespaceUri appearing before xmlns:p.
      final b2Raw = XmlNodeBuilder(optimizeNamespaces: true);
      b2Raw.element(
        'root',
        nest: [
          XmlAttribute(XmlName('p:a'), '1'),
          XmlAttribute(const XmlName.namespace(name: 'p'), uriA),
        ],
      );
      final doc2Raw = b2Raw.buildDocument();
      check(doc2Raw.toXmlString()).equals('<root xmlns:p="$uriA" p:a="1"/>');
      check(XmlDocument.parse(doc2Raw.toXmlString()).toXmlString())
          .equals('<root xmlns:p="$uriA" p:a="1"/>');

      // Raw XmlAttribute with prefix prevents eviction of auto-declared prefix.
      final b3 = XmlNodeBuilder(autoDeclareNamespaces: true);
      b3.element(
        'p:root',
        namespaceUri: uriA,
        nest: [
          XmlAttribute(XmlName('p:a', namespaceUri: uriA), '1'),
          () => b3.namespaceUri('q', uriA),
        ],
      );
      final doc3 = b3.buildDocument();
      check(doc3.toXmlString())
          .equals('<q:root xmlns:p="$uriA" xmlns:q="$uriA" p:a="1"/>');
      assertDocumentTreeInvariants(doc3);

      // Raw XmlAttribute removed later does not spuriously retain unused xmlns.
      final b4 = XmlNodeBuilder(optimizeNamespaces: true);
      b4.element(
        'root',
        namespaceUris: {'p': uriA},
        nest: [
          XmlAttribute(XmlName('p:a'), '1'),
          () => b4.attribute('p:a', null),
        ],
      );
      final doc4 = b4.buildDocument();
      check(doc4.toXmlString()).equals('<root/>');
      assertDocumentTreeInvariants(doc4);

      // Removing raw XmlAttribute without namespaceUri by namespacePrefix.
      final b5 = XmlNodeBuilder();
      b5.element(
        'root',
        namespaceUris: {'p': uriA},
        nest: [
          XmlAttribute(XmlName('p:a'), '1'),
          () => b5.attribute('a', null, namespacePrefix: 'p'),
        ],
      );
      final doc5 = b5.buildDocument();
      check(doc5.toXmlString()).equals('<root xmlns:p="$uriA"/>');
      assertDocumentTreeInvariants(doc5);
    });

    test('removes unprefixed default-ns attribute by namespaceUri regardless of prefix order', () {
      // Default namespace declared before prefix for same URI.
      final b1 = XmlNodeBuilder();
      b1.element(
        'root',
        namespaceUris: {null: uriA, 'p': uriA},
        nest: () {
          b1.attribute('a', '1');
          b1.attribute('a', null, namespaceUri: uriA);
        },
      );
      final doc1 = b1.buildDocument();
      check(doc1.toXmlString()).equals('<root xmlns="$uriA" xmlns:p="$uriA"/>');
      assertDocumentTreeInvariants(doc1);

      // Pending attribute removed by namespaceUri before default ns is declared.
      final b2 = XmlNodeBuilder();
      b2.element(
        'root',
        attributes: {'a': '1'},
        nest: () {
          b2.attribute('a', null, namespaceUri: uriA);
          b2.namespaceUri(null, uriA);
        },
      );
      final doc2 = b2.buildDocument();
      check(doc2.toXmlString()).equals('<root xmlns="$uriA"/>');
      assertDocumentTreeInvariants(doc2);

      // Does not remove unprefixed attribute belonging to a different default ns.
      final b3 = XmlNodeBuilder();
      b3.element(
        'root',
        namespaceUris: {null: uriB},
        nest: () {
          b3.attribute('a', '1');
          b3.attribute('a', null, namespaceUri: uriA);
        },
      );
      final doc3 = b3.buildDocument();
      check(doc3.toXmlString()).equals('<root xmlns="$uriB" a="1"/>');
      assertDocumentTreeInvariants(doc3);
    });

    test('promoting used auto-declared binding preserves attributeType', () {
      final builder = XmlNodeBuilder(autoDeclareNamespaces: true);
      builder.element(
        'schema',
        namespaceUri: uriA,
        nest: () {
          builder.element('item', namespaceUri: uriA);
          builder.attribute(
            'xmlns',
            uriA,
            attributeType: XmlAttributeType.SINGLE_QUOTE,
          );
        },
      );
      final doc = builder.buildDocument();
      check(doc.toXmlString()).equals("<schema xmlns='$uriA'><item/></schema>");
      assertDocumentTreeInvariants(doc);
    });

    test('unwinds scope cleanly after exceptions mid-element', () {
      final builder = XmlNodeBuilder(
        autoDeclareNamespaces: true,
        optimizeNamespaces: true,
      );
      builder.element(
        'outer',
        namespaceUris: {'p': uriA},
        nest: () {
          // Exception mid-attributes (second xmlns invalid).
          check(
            () => builder.element(
              'bad1',
              attributes: {'xmlns:q': uriB, 'xmlns:': uriA},
            ),
          ).throws<ArgumentError>();
          // Exception mid-nest after shadowing, auto-declare, and eviction.
          check(
            () => builder.element(
              'bad2',
              namespaceUri: uriB,
              nest: () {
                builder.namespaceUri('p', uriB);
                builder.namespaceUri('r', uriA);
                throw StateError('boom');
              },
            ),
          ).throws<StateError>();
          // Outer scope must remain intact and unaffected.
          builder.element('good', namespacePrefix: 'p');
          builder.element('byUri', namespaceUri: uriA);
        },
      );
      final doc = builder.buildDocument();
      check(doc.toXmlString())
          .equals('<outer xmlns:p="$uriA"><p:good/><p:byUri/></outer>');
      assertDocumentTreeInvariants(doc);
    });
  });
  test('deprecated XmlBuilder alias and XmlBaseBuilder supertype', () {
    // ignore: deprecated_member_use_from_same_package
    final legacy = XmlBuilder();
    check(legacy).isA<XmlNodeBuilder>();
    check(legacy).isA<XmlBaseBuilder>();
    legacy.element(
      'root',
      nest: (XmlBaseBuilder base) {
        base.attribute('lang', 'en');
        base.text('hello');
      },
    );
    final doc = legacy.buildDocument();
    check(doc.toXmlString()).equals('<root lang="en">hello</root>');
    assertDocumentTreeInvariants(doc);
  });
}
