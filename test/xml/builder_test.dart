import 'package:checks/checks.dart';
import 'package:test/scaffolding.dart';
import 'package:xml/xml.dart';

import '../utils/assertions.dart';
import '../utils/checks.dart';

void main() {
  test('basic', () {
    final builder = XmlBuilder();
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
    final builder = XmlBuilder();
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
    final builder = XmlBuilder();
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
    final builder = XmlBuilder();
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
    final builder = XmlBuilder();
    builder.element(
      'element',
      nest: (XmlBuilder innerBuilder) {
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
    final builder = XmlBuilder();
    builder.element('element', nest: 'string');
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected = '<element>string</element>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('nested iterable', () {
    final builder = XmlBuilder();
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
    final builder = XmlBuilder();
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
    final builder = XmlBuilder();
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
    final builder = XmlBuilder();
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
    final builder = XmlBuilder();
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
    final builder = XmlBuilder();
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
    final builder = XmlBuilder();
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
  test('nested node (document)', () {
    final builder = XmlBuilder();
    final nested = XmlDocument([]);
    check(() => builder.element('element', nest: nested))
        .throws<ArgumentError>();
  });
  test('nested node (document fragment)', () {
    final builder = XmlBuilder();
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
    final builder = XmlBuilder();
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
    final builder = XmlBuilder()
      ..doctype('note')
      ..element('root');
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected = '<!DOCTYPE note><root/>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('doctype (system ID)', () {
    final builder = XmlBuilder()
      ..doctype('note', systemId: 'system.dtd')
      ..element('root');
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected = '<!DOCTYPE note SYSTEM "system.dtd"><root/>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('doctype (public ID)', () {
    final builder = XmlBuilder()
      ..doctype('note', publicId: 'public.dtd', systemId: 'system.dtd')
      ..element('root');
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected = '<!DOCTYPE note PUBLIC "public.dtd" "system.dtd"><root/>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('doctype (internal subset)', () {
    final builder = XmlBuilder()
      ..doctype('note', internalSubset: '<!ELEMENT br EMPTY>')
      ..element('root');
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected = '<!DOCTYPE note [<!ELEMENT br EMPTY>]><root/>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('doctype (error)', () {
    final builder = XmlBuilder();
    check(() => builder.doctype('note', publicId: 'public.dtd'))
        .throws<ArgumentError>();
  });
  test('attribute', () {
    final builder = XmlBuilder();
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
    final builder = XmlBuilder();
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
    final builder = XmlBuilder();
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
    final builder = XmlBuilder();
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
    final builder = XmlBuilder();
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
    final builder = XmlBuilder();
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
    final builder = XmlBuilder();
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
    final builder = XmlBuilder();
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
    final builder = XmlBuilder();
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
    final builder = XmlBuilder();
    builder.xml('<element attr="value"/>');
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected = '<element attr="value"/>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('xml (nested)', () {
    final builder = XmlBuilder();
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
    final builder = XmlBuilder();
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
    final builder = XmlBuilder();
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
    final builder = XmlBuilder();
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
    final builder = XmlBuilder();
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
    final builder = XmlBuilder();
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
    final builder = XmlBuilder();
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
    final builder = XmlBuilder(optimizeNamespaces: true);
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
    final builder = XmlBuilder();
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
    final builder = XmlBuilder();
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
    final builder = XmlBuilder();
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
      final builder = XmlBuilder(autoDeclareNamespaces: autoDeclare);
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
    final builder = XmlBuilder();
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
    final builder = XmlBuilder(autoDeclareNamespaces: true);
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
    final builder = XmlBuilder();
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
    final builder = XmlBuilder();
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
    final builder = XmlBuilder();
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
    final builder = XmlBuilder();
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
    final builder = XmlBuilder();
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
      final builder = XmlBuilder(autoDeclareNamespaces: autoDeclare);
      check(() => builder.element('root', namespaceUri: ''))
          .throws<ArgumentError>();
    }
  });
  test('undefined namespace', () {
    final builder = XmlBuilder();
    check(() => builder.element('element', namespaceUri: 'http://foo.com/'))
        .throws<ArgumentError>();
    check(() => builder.element('element', namespacePrefix: 'http://foo.com/'))
        .throws<ArgumentError>();
  });
  test('autoDeclareNamespaces', () {
    final builder = XmlBuilder(autoDeclareNamespaces: true);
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
    final builder = XmlBuilder(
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
    final builder = XmlBuilder(autoDeclareNamespaces: true);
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
      final builder = XmlBuilder(autoDeclareNamespaces: true);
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
      final builder = XmlBuilder(autoDeclareNamespaces: true);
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
      final builder = XmlBuilder(autoDeclareNamespaces: true);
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
    final builder = XmlBuilder(autoDeclareNamespaces: true);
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
      '<inner p:first="1" xmlns:ns0="$uriB" ns0:second="2"/>'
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
      final prefixedBuilder = XmlBuilder(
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
      final defaultBuilder = XmlBuilder(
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
    final afterUseBuilder = XmlBuilder(autoDeclareNamespaces: true);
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
      final builder = XmlBuilder();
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
      final unbound = XmlBuilder();
      check(() => unbound.element('root', namespacePrefix: ''))
          .throws<ArgumentError>();
    },
  );
  test('shadowed prefix count stays accurate across eviction and reuse', () {
    const uriA = 'http://a.example.com/';
    const uriB = 'http://b.example.com/';
    const xmlUri = 'http://www.w3.org/XML/1998/namespace';
    final builder = XmlBuilder(autoDeclareNamespaces: true);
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
    final builder = XmlBuilder(autoDeclareNamespaces: true);
    builder.element(
      'root',
      nest: () {
        builder.attribute('xml:foo', '1', namespaceUri: uri);
        builder.attribute('xmlns:bar', '2', namespaceUri: 'http://other.com/');
      },
    );
    final doc = builder.buildDocument();
    check(doc.toXmlString()).equals(
      '<root xmlns:ns0="$uri" ns0:foo="1" '
      'xmlns:ns1="http://other.com/" ns1:bar="2"/>',
    );
    assertDocumentTreeInvariants(doc);
  });
  test(
    'attribute removal with null does not auto-declare or mark namespace used',
    () {
      const uri = 'http://unused.example.com/';
      final autoBuilder = XmlBuilder(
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

      final optBuilder = XmlBuilder(optimizeNamespaces: true);
      optBuilder.element(
        'root',
        namespaceUris: {'p': uri},
        nest: () {
          optBuilder.attribute('a', null, namespacePrefix: 'p');
        },
      );
      check(optBuilder.buildDocument().toXmlString()).equals('<root/>');

      final removeBuilder = XmlBuilder();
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
    final builder = XmlBuilder();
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
    final builder = XmlBuilder();
    // ignore: deprecated_member_use_from_same_package
    check(() => builder.element('element', namespace: 'http://foo.com/'))
        .throws<ArgumentError>();
  });
  test('invalid namespace', () {
    final builder = XmlBuilder();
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
    final builder = XmlBuilder();
    check(() => builder.namespaceUri('http://foo.com/', 'uri'))
        .throws<AssertionError>();
  }, skip: !hasAssertionsEnabled());
  test('invalid namespace (deprecated)', () {
    final builder = XmlBuilder();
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
    final builder = XmlBuilder();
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
    final builder = XmlBuilder();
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
    final builder = XmlBuilder();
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
    final builder = XmlBuilder();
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
    final builder = XmlBuilder(optimizeNamespaces: true);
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
    final builder = XmlBuilder(optimizeNamespaces: true);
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
    final builder = XmlBuilder();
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
    final builder = XmlBuilder();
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
    final builder = XmlBuilder(optimizeNamespaces: true);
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
    final builder = XmlBuilder(optimizeNamespaces: true);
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
    final builder = XmlBuilder(optimizeNamespaces: true);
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
    final builder = XmlBuilder(autoDeclareNamespaces: true);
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
    final builder = XmlBuilder(autoDeclareNamespaces: true);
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
    final builder = XmlBuilder(optimizeNamespaces: true);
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
    final builder = XmlBuilder();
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
    final builder = XmlBuilder();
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
    final builder = XmlBuilder();
    builder.element('element', nest: '<test><![CDATA[string]]></test>');
    final xml = builder.buildDocument();
    final actual = xml.toString();
    const expected =
        '<element>&lt;test>&lt;![CDATA[string]]&gt;&lt;/test></element>';
    check(actual).equals(expected);
    assertDocumentTreeInvariants(xml);
  });
  test('declaration', () {
    final builder = XmlBuilder();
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
    final builder = XmlBuilder();
    check(() => builder.element('data', nest: builder.declaration))
        .throws<XmlNodeTypeException>()
      ..message.startsWith('Got XmlNodeType.DECLARATION')
      ..node.isNotNull()
      ..types.contains(XmlNodeType.ELEMENT);
  });
  test('exception during nesting', () {
    final builder = XmlBuilder();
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
    final builder = XmlBuilder();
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
    final builder = XmlBuilder();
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
    final builder = XmlBuilder();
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
    final builder = XmlBuilder();
    builder.element('element-one');
    final firstDocument = builder.buildDocument();
    check(firstDocument.toString()).equals('<element-one/>');
    builder.element('element-two');
    final secondDocument = builder.buildDocument();
    check(secondDocument.toString()).equals('<element-two/>');
  });
  test('fragment builder', () {
    final builder = XmlBuilder();
    builder.element('element-one');
    builder.element('element-two');
    final xml = builder.buildFragment();
    assertFragmentInvariants(xml);
  });
  test('remove attribute rejects both prefix and uri', () {
    final builder = XmlBuilder();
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
}
