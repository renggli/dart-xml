import 'package:checks/checks.dart';
import 'package:test/scaffolding.dart';
import 'package:xml/xml.dart';
import 'package:xml/xml_events.dart';
import 'package:xml/xpath.dart';

import 'utils/assertions.dart';
import 'utils/checks.dart';
import 'utils/examples.dart';

class TrimTextVisitor with XmlVisitor {
  @override
  void visitDocument(XmlDocument node) => node.children.forEach(visit);

  @override
  void visitElement(XmlElement node) => node.children.forEach(visit);

  @override
  void visitText(XmlText node) => node.value = node.value.trim();
}

void main() {
  test('https://github.com/renggli/dart-xml/issues/38', () {
    const input =
        '<?xml?><InstantaneousDemand><DeviceMacId>'
        '0xd8d5b9000000b3e8</DeviceMacId><MeterMacId>0x00135003007c27b4'
        '</MeterMacId><TimeStamp>0x2244aeb3</TimeStamp><Demand>0x0006c1'
        '</Demand><Multiplier>0x00000001</Multiplier><Divisor>0x000003e8'
        '</Divisor><DigitsRight>0x03</DigitsRight><DigitsLeft>0x0f'
        '</DigitsLeft><SuppressLeadingZero>Y</SuppressLeadingZero>'
        '</InstantaneousDemand>';
    assertDocumentParseInvariants(input);
  });
  test('https://github.com/renggli/dart-xml/issues/95', () {
    const input = '''
        <link type="text/html" title="View on Feedbooks" rel="alternate" href="https://www.feedbooks.com/book/2936"/>
        <link type="application/epub+zip" rel="http://opds-spec.org/acquisition" href="https://www.feedbooks.com/book/2936.epub"/>
        <link type="image/jpeg" rel="http://opds-spec.org/image" href="https://covers.feedbooks.net/book/2936.jpg?size=large&amp;t=1549045871"/>
        <link type="image/jpeg" rel="http://opds-spec.org/image/thumbnail" href="https://covers.feedbooks.net/book/2936.jpg?size=large&amp;t=1549045871"/>
    ''';
    assertFragmentParseInvariants(input);
    final fragment = XmlDocumentFragment.parse(input);
    final href = fragment
        .findElements('link')
        .where(
          (element) =>
              element.getAttribute('rel') ==
              'http://opds-spec.org/image/thumbnail',
        )
        .map((element) => element.getAttribute('href'))
        .single;
    check(href).equals(
      'https://covers.feedbooks.net/book/2936.jpg?size=large&t=1549045871',
    );
  });
  group('https://github.com/renggli/dart-xml/issues/99', () {
    const input = '''
        <root>
          <left> left</left>
          <both> both </both>
          <right>right </right>
        </root>''';
    test('transformation class', () {
      final document = XmlDocument.parse(input);
      TrimTextVisitor().visit(document);
      check(document.rootElement.children[1].innerText).equals('left');
      check(document.rootElement.children[3].innerText).equals('both');
      check(document.rootElement.children[5].innerText).equals('right');
    });
    test('transformation function', () {
      final document = XmlDocument.parse(input);
      for (final node in document.descendants.whereType<XmlText>()) {
        node.replace(XmlText(node.value.trim()));
      }
      check(document.rootElement.children[1].innerText).equals('left');
      check(document.rootElement.children[3].innerText).equals('both');
      check(document.rootElement.children[5].innerText).equals('right');
    });
  });
  test('https://github.com/renggli/dart-xml/issues/100', () {
    final document = XmlDocument.parse('''
        <?xml version="1.0" encoding="UTF-8"?>
        <feed xmlns:os="http://a9.com/-/spec/opensearch/1.1/" xmlns="http://www.w3.org/2005/Atom">
          <os:totalResults>0</os:totalResults>
          <os:itemsPerPage>50</os:itemsPerPage>
          <os:startIndex>1</os:startIndex>
        </feed>''');
    check(document.rootElement.getElement('os:totalResults')?.innerText)
        .equals('0');
    check(document.rootElement.getElement('os:itemsPerPage')?.innerText)
        .equals('50');
    check(document.rootElement.getElement('os:startIndex')?.innerText)
        .equals('1');
  });
  test('https://github.com/renggli/dart-xml/issues/104', () {
    final document = XmlDocument.parse('''
        <?xml version="1.0"?>
        <!DOCTYPE TEI.2 PUBLIC "-//TEI P4//DTD Main DTD Driver File//EN" "http://www.tei-c.org/Guidelines/DTD/tei2.dtd"[
        <!ENTITY % TEI.XML "INCLUDE">
        <!ENTITY % PersProse PUBLIC "-//Perseus P4//DTD Perseus Prose//EN" "http://www.perseus.tufts.edu/DTD/1.0/PersProse.dtd">
        %PersProse;
        ]>
        <TEI.2></TEI.2>
    ''');
    check(document.doctypeElement).isNotNull();
    check(document.doctypeElement!.name).equals('TEI.2');
    check(document.doctypeElement!.externalId!.publicId)
        .equals('-//TEI P4//DTD Main DTD Driver File//EN');
    check(document.doctypeElement!.externalId!.systemId)
        .equals('http://www.tei-c.org/Guidelines/DTD/tei2.dtd');
  });
  test('https://stackoverflow.com/questions/68100391', () {
    const number = 20;
    final document = XmlDocument.parse('''
        <Alarm>
          <Settings>
              <AlarmVolume type="int" min="0" max="100" unit="%">80</AlarmVolume>
          </Settings>
        </Alarm>
    ''');
    document.findAllElements('AlarmVolume').first.innerText = number.toString();
    check(document.toXmlString()).equals('''
        <Alarm>
          <Settings>
              <AlarmVolume type="int" min="0" max="100" unit="%">20</AlarmVolume>
          </Settings>
        </Alarm>
    ''');
  });
  test('https://github.com/renggli/dart-xml/issues/144', () {
    assertDocumentParseInvariants('''<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE kanjidic2 [
	<!-- Version 1.6 - April 2008
	This is the DTD of the XML-format kanji file combining information from
	the KANJIDIC and KANJD212 files. It is intended to be largely self-
	documenting, with each field being accompanied by an explanatory
	comment.

	The file covers the following kanji:
	(a) the 6,355 kanji from JIS X 0208;
	(b) the 5,801 kanji from JIS X 0212;
	(c) the 3,693 kanji from JIS X 0213 as follows:
		(i) the 2,741 kanji which are also in JIS X 0212 have
		JIS X 0213 code-points (kuten) added to the existing entry;
		(ii) the 952 "new" kanji have new entries.

	At the end of the explanation for a number of fields there is a tag
	with the format [N]. This indicates the leading letter(s) of the
	equivalent field in the KANJIDIC and KANJD212 files.

	The KANJIDIC documentation should also be read for additional 
	information about the information in the file.
	-->
<!ELEMENT kanjidic2 (header,character*)>
<!ELEMENT header (file_version,database_version,date_of_creation)>
]><root/>''');
  });
  test('https://github.com/renggli/dart-xml/discussions/142', () {
    final entityMapping = XmlDefaultEntityMapping({
      ...const XmlDefaultEntityMapping.html5().entities,
      'O': '\u201C',
      'C': '\u201D',
    });
    final document = XmlDocument.parse('''<?xml version="1.0" encoding="utf-8"?>
<!DOCTYPE html [
  <!ENTITY O "&#x201C;">
  <!ENTITY C "&#x201D;">
]>
<html xmlns="http://www.w3.org/1999/xhtml">
  <head><title>Alice's Adventures in Wonderland by Lewis Carroll</title></head>
  <body>&O;Who are <i>you</i>?&C; said the Caterpillar.</body>
</html>''', entityMapping: entityMapping);
    check(document.findAllElements('body').first.innerText)
        .equals('“Who are you?” said the Caterpillar.');
  });
  group('https://github.com/renggli/dart-xml/discussions/154', () {
    final document = XmlDocument.parse(
      '<a>'
      '<x>1</x>' // first match
      '<b><x>2</x></b>' // second match
      '<x>3<x></x></x>' // third match (does not descend into inner)
      '</a>',
    );
    bool predicate(XmlNode node) => node is XmlElement && node.localName == 'x';

    test('descendants & ancestors', () {
      final nodes = document.descendants
          // Find all the nodes that satisfy the condition.
          .where(predicate)
          // Exclude the nodes that have parents satisfying the condition.
          .where((node) => !node.ancestors.any(predicate));
      check(nodes.map((node) => node.innerText)).deepEquals(['1', '2', '3']);
    });
    test('recursive', () {
      List<XmlNode> find(XmlNode node, bool Function(XmlNode) predicate) {
        if (predicate(node)) {
          // Return a matching node, ...
          return [node];
        } else {
          // ... otherwise recurse into the children.
          return [
            ...node.attributes.expand((child) => find(child, predicate)),
            ...node.children.expand((child) => find(child, predicate)),
          ];
        }
      }

      final nodes = find(document, predicate);
      check(nodes.map((node) => node.innerText)).deepEquals(['1', '2', '3']);
    });
    test('iterative', () {
      List<XmlNode> find(XmlNode node, bool Function(XmlNode) predicate) {
        final todo = [node];
        final solutions = <XmlNode>[];
        while (todo.isNotEmpty) {
          final current = todo.removeAt(0);
          if (predicate(current)) {
            solutions.add(current);
          } else {
            todo.insertAll(0, current.nodes);
          }
        }
        return solutions;
      }

      final nodes = find(document, predicate);
      check(nodes.map((node) => node.innerText)).deepEquals(['1', '2', '3']);
    });
  });
  test('https://github.com/renggli/dart-xml/issues/156', () {
    const bookshelfXml = '''<?xml version="1.0"?>
      <car color:name="blue">
      </car>''';
    final document = XmlDocument.parse(bookshelfXml);
    final carElement = document.rootElement;
    check(carElement.getAttribute('color:name')).equals('blue');
    // In 6.2.1, this creates another color:name
    // attribute instead of overwriting the existing one.
    carElement.setAttribute('color:name', 'red');
    check(carElement.getAttribute('color:name')).equals('red');
  });
  test('https://github.com/renggli/dart-xml/issues/160', () {
    const xml =
        '<?xml version="1.0"?>\r\n'
        '<aaa>\r\n'
        '  <bbb ccc="ddd"/>\r\n'
        '</aaa>';
    final doc = XmlDocument.parse(xml);
    // https://www.w3.org/TR/xml11/#sec-line-ends
    doc.normalize(normalizeAllNewline: true);
    final textNode = doc.rootElement.firstChild!;
    check(textNode.nodeType).equals(XmlNodeType.TEXT);
    check(textNode.value).equals('\n  ');
  });
  test('https://github.com/renggli/dart-xml/discussions/168', () {
    final actual = XmlDocument.parse(
      '<XML><BOX><IMG><BLUR /><URL value="./" /></IMG></BOX></XML>',
    );
    final image = actual.findAllElements('IMG').single;
    final blur = image.findAllElements('BLUR').single;
    image.children.remove(blur);
    image.replace(blur);
    blur.children.add(image);
    final expected = XmlDocument.parse(
      '<XML><BOX><BLUR><IMG><URL value="./" /></IMG></BLUR></BOX></XML>',
    );
    check(expected.toXmlString()).equals(actual.toXmlString());
  });
  group('https://github.com/renggli/dart-xml/discussions/177', () {
    const input = '<rss><items><item>a</item><item>b</item></items></rss>';
    test('iterable', () {
      var started = false;
      final found = <XmlEvent>[];
      for (final event in parseEvents(input)) {
        if (event is XmlStartElementEvent && event.name == 'item') {
          started = true;
        } else if (event is XmlEndElementEvent && event.name == 'item') {
          started = false;
        } else if (started) {
          found.add(event); // an event that is part of `<item>...</item>`
        }
      }
      check(found).deepEquals([XmlTextEvent('a'), XmlTextEvent('b')]);
    });
    test('stream', () async {
      final result = await Stream.value(input)
          .toXmlEvents()
          .normalizeEvents()
          .selectSubtreeEvents((event) => event.name == 'item')
          .toXmlNodes()
          .expand((nodes) => nodes)
          .toList();
      check(result.map((each) => each.toString()))
          .deepEquals(['<item>a</item>', '<item>b</item>']);
    });
  });
  test('https://stackoverflow.com/questions/77055363', () {
    final xml = XmlDocument.parse(booksXml);
    final result = xml.xpath('//book[contains(@id, "106")]/title');
    check(result.map((each) => each.innerText)).deepEquals(['Lover Birds']);
  });
  test('https://github.com/renggli/dart-xml/issues/207', () {
    final doc = XmlDocument.parse('<root><x xmlns="ns" id="_0"/></root>');
    const url = 'https://github.com/renggli/dart-xml/issues/207';
    check(doc.xpath("//*[local-name()='x' and '_0' = @*[local-name()='id']]"))
        .length
        .equals(1);
    check(
      doc.xpath(
        "//*[local-name()='x' and '_0'=@*[local-name()='id' and namespace-uri()='ns']]",
      ),
    ).length.equals(1);
    check(
      doc.xpath(
        "//*[local-name()='x' and '_0'=@*[local-name()='id' and not(namespace-uri()='$url')]]",
      ),
    ).length.equals(1);
    check(
      doc.xpath(
        "//*[local-name()='x' and '_0'=@*[local-name()='id' and namespace-uri()!='$url']]",
      ),
    ).length.equals(1);
  });
  test('https://github.com/renggli/dart-xml/issues/231', () {
    const count = 10000;
    for (final input in [
      '<!DOCTYPE a [${'<!--' * count}]><a/>',
      '<!DOCTYPE a [${'<?a ' * count}]><a/>',
    ]) {
      check(() => XmlDocument.parse(input))
          .throws<XmlParserException>()
          .which(isXmlParserException(message: '"]" expected', position: 13));
      check(() => parseEvents(input).toList())
          .throws<XmlParserException>()
          .which(isXmlParserException(message: '"]" expected', position: 13));
    }
    for (final input in [
      '<!DOCTYPE a [${'<!ELEMENT ' * count}]',
      '<!DOCTYPE a [${'<!ATTLIST ' * count}]',
      '<!DOCTYPE a [${'<!ENTITY ' * count}]',
      '<!DOCTYPE a [${'<!NOTATION ' * count}]',
    ]) {
      check(() => XmlDocument.parse(input))
          .throws<XmlParserException>()
          .which(isXmlParserException(message: '"]" expected', position: 13));
    }
  });
}
