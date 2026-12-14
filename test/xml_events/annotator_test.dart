import 'package:checks/checks.dart';
import 'package:test/scaffolding.dart';
import 'package:xml/src/xml_events/annotations/has_name.dart';
import 'package:xml/xml.dart' hide XmlHasName;
import 'package:xml/xml_events.dart';

import '../utils/checks.dart';

Future<void> verify(
  String input, {
  Iterable<XmlEvent> Function(String input)? iterable,
  Stream<List<XmlEvent>> Function(Stream<String> input)? stream,
  XmlEventCodec? codec,
  required List<String> Function(XmlEvent event) formatter,
  required List<String> exected,
}) async {
  if (iterable != null) {
    final events = iterable(input);
    check(because: 'parseEvents', events.expand(formatter)).deepEquals(exected);
  }
  if (stream != null) {
    final events = await stream(Stream.value(input))
        .expand((each) => each)
        .expand(formatter)
        .toList();
    check(because: 'toXmlEvents', events).deepEquals(exected);
  }
  if (codec != null) {
    final events = codec.decode(input);
    check(
      because: 'XmlEventCodec',
      events.expand(formatter),
    ).deepEquals(exected);
  }
}

Future<void> verifyError<T extends XmlException>(
  String input, {
  Iterable<XmlEvent> Function(String input)? iterable,
  Stream<List<XmlEvent>> Function(Stream<String> input)? stream,
  XmlEventCodec? codec,
  Condition<T>? matcher,
}) async {
  if (iterable != null) {
    final checkSub = check(
      because: 'parseEvents',
      () => iterable(input).toList(),
    ).throws<T>();
    if (matcher != null) {
      checkSub.which(matcher);
    }
    check(
      because: 'parseEvents',
      () => parseEvents(input).toList(),
    ).returnsNormally();
  }
  if (stream != null) {
    await check(
      because: 'toXmlEvents',
      stream(Stream.value(input)).drain<void>(),
    ).throws<T>(matcher);
    await check(
      because: 'toXmlEvents',
      Stream.value(input).toXmlEvents().drain<void>(),
    ).completes();
  }
  if (codec != null) {
    final checkSub = check(
      because: 'XmlEventCodec',
      () => codec.decode(input),
    ).throws<T>();
    if (matcher != null) {
      checkSub.which(matcher);
    }
    check(
      because: 'XmlEventCodec',
      () => XmlEventCodec().decode(input),
    ).returnsNormally();
  }
}

void main() {
  group('entityMapping', () {
    const input = '<a b="&amp;">&Aacute;&Abreve;';
    List<String> formatter(XmlEvent event) => [
      if (event is XmlTextEvent) event.value,
      if (event is XmlStartElementEvent)
        ...event.attributes.map((attr) => attr.value),
    ];
    test('default', () async {
      await verify(
        input,
        iterable: parseEvents,
        stream: (input) => input.toXmlEvents(),
        codec: XmlEventCodec(),
        formatter: formatter,
        exected: ['&', '&Aacute;&Abreve;'],
      );
    });
    test('null', () async {
      await verify(
        input,
        iterable: (input) =>
            parseEvents(input, entityMapping: const XmlNullEntityMapping()),
        stream: (input) =>
            input.toXmlEvents(entityMapping: const XmlNullEntityMapping()),
        codec: XmlEventCodec(entityMapping: const XmlNullEntityMapping()),
        formatter: formatter,
        exected: ['&amp;', '&Aacute;&Abreve;'],
      );
    });
    test('html5', () async {
      await verify(
        input,
        iterable: (input) => parseEvents(
          input,
          entityMapping: const XmlDefaultEntityMapping.html5(),
        ),
        stream: (input) => input.toXmlEvents(
          entityMapping: const XmlDefaultEntityMapping.html5(),
        ),
        codec: XmlEventCodec(
          entityMapping: const XmlDefaultEntityMapping.html5(),
        ),
        formatter: formatter,
        exected: ['&', 'ÁĂ'],
      );
    });
  });
  group('validateNesting', () {
    test('missing closing tag', () async {
      await verifyError(
        '<a>',
        iterable: (input) => parseEvents(input, validateNesting: true),
        stream: (input) => input.toXmlEvents(validateNesting: true),
        codec: XmlEventCodec(validateNesting: true),
        matcher: isXmlTagException(
          message: 'Missing closing tag </a>',
          position: 3,
        ),
      );
    });
    test('unexpected closing tag', () async {
      await verifyError(
        '</a>',
        iterable: (input) => parseEvents(input, validateNesting: true),
        stream: (input) => input.toXmlEvents(validateNesting: true),
        codec: XmlEventCodec(validateNesting: true),
        matcher: isXmlTagException(
          message: 'Unexpected closing tag </a>',
          position: 0,
        ),
      );
    });
    test('mismatched closing tag', () async {
      await verifyError(
        '<a></b>',
        iterable: (input) => parseEvents(input, validateNesting: true),
        stream: (input) => input.toXmlEvents(validateNesting: true),
        codec: XmlEventCodec(validateNesting: true),
        matcher: isXmlTagException(
          message: 'Expected </a>, but found </b>',
          position: 3,
        ),
      );
    });
  });
  group('validateNamespace', () {
    test('unknown namespace prefix', () async {
      await verifyError(
        '<ns:root/>',
        iterable: (input) => parseEvents(input, validateNamespace: true),
        stream: (input) => input.toXmlEvents(validateNamespace: true),
        codec: XmlEventCodec(validateNamespace: true),
        matcher: isXmlNamespaceException(
          message: 'Unknown namespace prefix: ns',
          position: 0,
        ),
      );
    });
    test('undefined namespace prefix', () async {
      await verifyError(
        '<ns:root xmlns:ns="http://example.com"><ns:child xmlns:ns=""/></root>',
        iterable: (input) => parseEvents(input, validateNamespace: true),
        stream: (input) => input.toXmlEvents(validateNamespace: true),
        codec: XmlEventCodec(validateNamespace: true),
        matcher: isXmlNamespaceException(
          message: 'Unknown namespace prefix: ns',
          position: 39,
        ),
      );
    });
  });
  group('validateDocument', () {
    test('at most one XML declaration', () async {
      await verifyError(
        '<?xml version="1.0"?><?xml encoding="utf-8"?>',
        iterable: (input) => parseEvents(input, validateDocument: true),
        stream: (input) => input.toXmlEvents(validateDocument: true),
        codec: XmlEventCodec(validateDocument: true),
        matcher: isXmlParserException(
          message: 'Expected at most one XML declaration',
          position: 21,
        ),
      );
    });
    test('unexpected XML declaration', () async {
      await verifyError(
        '<root/><?xml version="1.0"?>',
        iterable: (input) => parseEvents(input, validateDocument: true),
        stream: (input) => input.toXmlEvents(validateDocument: true),
        codec: XmlEventCodec(validateDocument: true),
        matcher: isXmlParserException(
          message: 'Unexpected XML declaration',
          position: 7,
        ),
      );
    });
    test('at most one doctype declaration', () async {
      await verifyError(
        '<!DOCTYPE note><!DOCTYPE note>',
        iterable: (input) => parseEvents(input, validateDocument: true),
        stream: (input) => input.toXmlEvents(validateDocument: true),
        codec: XmlEventCodec(validateDocument: true),
        matcher: isXmlParserException(
          message: 'Expected at most one doctype declaration',
          position: 15,
        ),
      );
    });
    test('unexpected doctype declaration', () async {
      await verifyError(
        '<root/><!DOCTYPE note>',
        iterable: (input) => parseEvents(input, validateDocument: true),
        stream: (input) => input.toXmlEvents(validateDocument: true),
        codec: XmlEventCodec(validateDocument: true),
        matcher: isXmlParserException(
          message: 'Unexpected doctype declaration',
          position: 7,
        ),
      );
    });
    test('unexpected root element', () async {
      await verifyError(
        '<r1/><r2/>',
        iterable: (input) => parseEvents(input, validateDocument: true),
        stream: (input) => input.toXmlEvents(validateDocument: true),
        codec: XmlEventCodec(validateDocument: true),
        matcher: isXmlParserException(
          message: 'Unexpected root element',
          position: 5,
        ),
      );
    });
    test('missing root element', () async {
      await verifyError(
        '<?xml version="1.0"?>',
        iterable: (input) => parseEvents(input, validateDocument: true),
        stream: (input) => input.toXmlEvents(validateDocument: true),
        codec: XmlEventCodec(validateDocument: true),
        matcher: isXmlParserException(
          message: 'Expected a single root element',
          position: 21,
        ),
      );
    });
    test('missing root element (empty document)', () async {
      await verifyError(
        '',
        iterable: (input) => parseEvents(input, validateDocument: true),
        stream: (input) => input.toXmlEvents(validateDocument: true),
        codec: XmlEventCodec(validateDocument: true),
        matcher: isXmlParserException(
          message: 'Expected a single root element',
          position: 0,
        ),
      );
    });
  });
  group('validateAttributes', () {
    test('duplicate element attribute', () async {
      await verifyError(
        '<user role="guest" role="admin"/>',
        iterable: (input) => parseEvents(input, validateAttributes: true),
        stream: (input) => input.toXmlEvents(validateAttributes: true),
        codec: XmlEventCodec(validateAttributes: true),
        matcher: isXmlAttributeException(
          message: 'Duplicate attribute "role"',
          attributeName: 'role',
          position: 0,
        ),
      );
    });
    test('duplicate declaration attribute', () async {
      await verifyError(
        '<?xml version="1.0" version="1.1"?><root/>',
        iterable: (input) => parseEvents(input, validateAttributes: true),
        stream: (input) => input.toXmlEvents(validateAttributes: true),
        codec: XmlEventCodec(validateAttributes: true),
        matcher: isXmlAttributeException(
          message: 'Duplicate attribute "version"',
          attributeName: 'version',
          position: 0,
        ),
      );
    });
    test(
      'duplicate namespace-equivalent attribute with withNamespace',
      () async {
        await verifyError(
          '<a xmlns:p="urn:1" xmlns:q="urn:1" p:x="1" q:x="2"/>',
          iterable: (input) =>
              parseEvents(input, validateAttributes: true, withNamespace: true),
          stream: (input) =>
              input.toXmlEvents(validateAttributes: true, withNamespace: true),
          codec: XmlEventCodec(validateAttributes: true, withNamespace: true),
          matcher: isXmlAttributeException(
            message: 'Duplicate attribute "q:x"',
            attributeName: 'q:x',
            position: 0,
          ),
        );
      },
    );
    test(
      'duplicate namespace-equivalent attribute with validateNamespace only',
      () async {
        await verifyError(
          '<a xmlns:p="urn:1" xmlns:q="urn:1" p:x="1" q:x="2"/>',
          iterable: (input) => parseEvents(
            input,
            validateAttributes: true,
            validateNamespace: true,
          ),
          stream: (input) => input.toXmlEvents(
            validateAttributes: true,
            validateNamespace: true,
          ),
          codec: XmlEventCodec(
            validateAttributes: true,
            validateNamespace: true,
          ),
          matcher: isXmlAttributeException(
            message: 'Duplicate attribute "q:x"',
            attributeName: 'q:x',
            position: 0,
          ),
        );
      },
    );
    test('duplicate namespace-equivalent attribute from ancestor scope', () async {
      await verifyError(
        '<root xmlns:p="urn:1"><child xmlns:q="urn:1" p:x="1" q:x="2"/></root>',
        iterable: (input) =>
            parseEvents(input, validateAttributes: true, withNamespace: true),
        stream: (input) =>
            input.toXmlEvents(validateAttributes: true, withNamespace: true),
        codec: XmlEventCodec(validateAttributes: true, withNamespace: true),
        matcher: isXmlAttributeException(
          message: 'Duplicate attribute "q:x"',
          attributeName: 'q:x',
          position: 22,
        ),
      );
    });
    test('distinct namespaces or unprefixed attribute are allowed', () {
      check(
        () => parseEvents(
          '<a xmlns:p="urn:1" xmlns:q="urn:2" p:x="1" q:x="2"/>',
          validateAttributes: true,
          validateNamespace: true,
          withNamespace: true,
        ).toList(),
      ).returnsNormally();
      check(
        () => parseEvents(
          '<a xmlns="urn:1" xmlns:p="urn:1" x="1" p:x="2"/>',
          validateAttributes: true,
          validateNamespace: true,
          withNamespace: true,
        ).toList(),
      ).returnsNormally();
      check(
        () => XmlDocument.parse(
          '<a xmlns:p="urn:1" xmlns:q="urn:1" p:x="1" q:x="2"/>',
          validateAttributes: true,
        ),
      ).throws<XmlAttributeException>().which(
        isXmlAttributeException(
          message: 'Duplicate attribute "q:x"',
          attributeName: 'q:x',
          position: 0,
        ),
      );
      check(
        () => XmlDocumentFragment.parse(
          '<a xmlns:p="urn:1" xmlns:q="urn:1" p:x="1" q:x="2"/>',
          validateAttributes: true,
        ),
      ).throws<XmlAttributeException>().which(
        isXmlAttributeException(
          message: 'Duplicate attribute "q:x"',
          attributeName: 'q:x',
          position: 0,
        ),
      );
    });
    test('duplicate xml:lang and prefix bound to xml namespace URI', () async {
      const xmlUri = 'http://www.w3.org/XML/1998/namespace';
      await verifyError(
        '<a xml:lang="en" p:lang="fr" xmlns:p="$xmlUri"/>',
        iterable: (input) =>
            parseEvents(input, validateAttributes: true, withNamespace: true),
        stream: (input) =>
            input.toXmlEvents(validateAttributes: true, withNamespace: true),
        codec: XmlEventCodec(validateAttributes: true, withNamespace: true),
        matcher: isXmlAttributeException(
          message: 'Duplicate attribute "p:lang"',
          attributeName: 'p:lang',
          position: 0,
        ),
      );
      await verifyError(
        '<a xmlns:p="$xmlUri" xml:lang="en" p:lang="fr"/>',
        iterable: (input) => parseEvents(
          input,
          validateAttributes: true,
          validateNamespace: true,
        ),
        stream: (input) => input.toXmlEvents(
          validateAttributes: true,
          validateNamespace: true,
        ),
        codec: XmlEventCodec(validateAttributes: true, validateNamespace: true),
        matcher: isXmlAttributeException(
          message: 'Duplicate attribute "p:lang"',
          attributeName: 'p:lang',
          position: 0,
        ),
      );
    });
    test('namespace-equivalent duplicates are not checked without namespace tracking', () {
      check(
        () => parseEvents(
          '<a xmlns:p="urn:1" xmlns:q="urn:1" p:x="1" q:x="2"/>',
          validateAttributes: true,
        ).toList(),
      ).returnsNormally();
    });
    test(
      'validateNamespace error takes precedence over validateAttributes',
      () async {
        await verifyError(
          '<a bad:x="1" bad:x="2"/>',
          iterable: (input) => parseEvents(
            input,
            validateNamespace: true,
            validateAttributes: true,
          ),
          stream: (input) => input.toXmlEvents(
            validateNamespace: true,
            validateAttributes: true,
          ),
          codec: XmlEventCodec(
            validateNamespace: true,
            validateAttributes: true,
          ),
          matcher: isXmlNamespaceException(
            message: 'Unknown namespace prefix: bad',
            position: 0,
          ),
        );
      },
    );
  });
  group('withBuffer', () {
    const input = '<a><b c="d"/><e:f>g</e:f></h>';
    List<String> formatter(XmlEvent event) => ['$event: ${event.buffer}'];
    test('false', () async {
      await verify(
        input,
        iterable: (input) => parseEvents(input, withBuffer: false),
        formatter: formatter,
        exected: [
          '<a>: null',
          '<b c="d"/>: null',
          '<e:f>: null',
          'g: null',
          '</e:f>: null',
          '</h>: null',
        ],
      );
    });
    test('true', () async {
      await verify(
        input,
        iterable: (input) => parseEvents(input, withBuffer: true),
        formatter: formatter,
        exected: [
          '<a>: $input',
          '<b c="d"/>: $input',
          '<e:f>: $input',
          'g: $input',
          '</e:f>: $input',
          '</h>: $input',
        ],
      );
    });
  });
  group('withLocation', () {
    const input = '<a><b c="d"/><e:f>g</e:f></h>';
    List<String> formatter(XmlEvent event) => [
      '$event: ${event.start}-${event.stop}',
    ];
    test('false', () async {
      await verify(
        input,
        iterable: (input) => parseEvents(input, withLocation: false),
        stream: (input) => input.toXmlEvents(withLocation: false),
        codec: XmlEventCodec(withLocation: false),
        formatter: formatter,
        exected: [
          '<a>: null-null',
          '<b c="d"/>: null-null',
          '<e:f>: null-null',
          'g: null-null',
          '</e:f>: null-null',
          '</h>: null-null',
        ],
      );
    });
    test('true', () async {
      await verify(
        input,
        iterable: (input) => parseEvents(input, withLocation: true),
        stream: (input) => input.toXmlEvents(withLocation: true),
        codec: XmlEventCodec(withLocation: true),
        formatter: formatter,
        exected: [
          '<a>: 0-3',
          '<b c="d"/>: 3-13',
          '<e:f>: 13-18',
          'g: 18-19',
          '</e:f>: 19-25',
          '</h>: 25-29',
        ],
      );
    });
  });
  group('withNamespace', () {
    List<String> formatter(XmlEvent event) => [
      if (event is XmlHasName)
        '${(event as XmlHasName).name}: ${(event as XmlHasName).namespaceUri}',
      if (event is XmlStartElementEvent)
        ...event.attributes.map((attr) => '${attr.name}: ${attr.namespaceUri}'),
    ];
    group('default namespace', () {
      const input = '<a xmlns="a-ns" b="c"><d xmlns="e-ns" e="f"/></a><g/>';
      test('false, default-namespace', () {
        verify(
          input,
          iterable: (input) => parseEvents(input, withNamespace: false),
          stream: (input) => input.toXmlEvents(withNamespace: false),
          codec: XmlEventCodec(withNamespace: false),
          formatter: formatter,
          exected: [
            'a: null',
            'xmlns: null',
            'b: null',
            'd: null',
            'xmlns: null',
            'e: null',
            'a: null',
            'g: null',
          ],
        );
      });
      test('true, default-namespace', () {
        verify(
          input,
          iterable: (input) => parseEvents(input, withNamespace: true),
          stream: (input) => input.toXmlEvents(withNamespace: true),
          codec: XmlEventCodec(withNamespace: true),
          formatter: formatter,
          exected: [
            'a: a-ns',
            'xmlns: http://www.w3.org/2000/xmlns/',
            'b: a-ns',
            'd: e-ns',
            'xmlns: http://www.w3.org/2000/xmlns/',
            'e: e-ns',
            'a: a-ns',
            'g: null',
          ],
        );
      });
    });
    group('standard namespace', () {
      const input =
          '<a:a xmlns:a="a-ns" a:b="c"><a:d xmlns:a="b-ns" a:e="f"/></a><a:g/>';
      test('false, standard-namespace', () {
        verify(
          input,
          iterable: (input) => parseEvents(input, withNamespace: false),
          stream: (input) => input.toXmlEvents(withNamespace: false),
          codec: XmlEventCodec(withNamespace: false),
          formatter: formatter,
          exected: [
            'a:a: null',
            'xmlns:a: null',
            'a:b: null',
            'a:d: null',
            'xmlns:a: null',
            'a:e: null',
            'a: null',
            'a:g: null',
          ],
        );
      });
      test('true, standard-namespace', () {
        verify(
          input,
          iterable: (input) => parseEvents(input, withNamespace: true),
          stream: (input) => input.toXmlEvents(withNamespace: true),
          codec: XmlEventCodec(withNamespace: true),
          formatter: formatter,
          exected: [
            'a:a: a-ns',
            'xmlns:a: http://www.w3.org/2000/xmlns/',
            'a:b: a-ns',
            'a:d: b-ns',
            'xmlns:a: http://www.w3.org/2000/xmlns/',
            'a:e: b-ns',
            'a: null',
            'a:g: null',
          ],
        );
      });
    });
  });
  group('withParent', () {
    const input = '<a><b c="d"/><e:f>g</e:f></h>';
    List<String> formatter(XmlEvent event) => ['$event: ${event.parent}'];
    test('false', () async {
      await verify(
        input,
        iterable: (input) => parseEvents(input, withParent: false),
        stream: (input) => input.toXmlEvents(withParent: false),
        codec: XmlEventCodec(withParent: false),
        formatter: formatter,
        exected: [
          '<a>: null',
          '<b c="d"/>: null',
          '<e:f>: null',
          'g: null',
          '</e:f>: null',
          '</h>: null',
        ],
      );
    });
    test('true', () async {
      await verify(
        input,
        iterable: (input) => parseEvents(input, withParent: true),
        stream: (input) => input.toXmlEvents(withParent: true),
        codec: XmlEventCodec(withParent: true),
        formatter: formatter,
        exected: [
          '<a>: null',
          '<b c="d"/>: <a>',
          '<e:f>: <a>',
          'g: <e:f>',
          '</e:f>: <e:f>',
          '</h>: <a>',
        ],
      );
    });
  });
  group('error recovery', () {
    test('mismatched closing tag preserves namespace stack on resume', () {
      final iterator = parseEvents(
        '<a xmlns="urn:a"></b></a><c/>',
        validateNesting: true,
        withNamespace: true,
      ).iterator;
      check(iterator.moveNext()).isTrue;
      check((iterator.current as XmlStartElementEvent).namespaceUri)
          .equals('urn:a');
      check(iterator.moveNext).throws<XmlTagException>().which(
        isXmlTagException(expectedName: 'a', actualName: 'b', position: 17),
      );
      check(iterator.moveNext()).isTrue;
      final endEvent = iterator.current as XmlEndElementEvent;
      check(endEvent.name).equals('a');
      check(endEvent.namespaceUri).equals('urn:a');
      check(iterator.moveNext()).isTrue;
      final afterEvent = iterator.current as XmlStartElementEvent;
      check(afterEvent.name).equals('c');
      check(afterEvent.namespaceUri).isNull;
      check(iterator.moveNext()).isFalse;
    });
    test('self-closing namespace error does not leak declared namespaces', () {
      final iterator = parseEvents(
        '<bad:a xmlns:p="urn:p"/><p:b/>',
        validateNamespace: true,
        withNamespace: true,
      ).iterator;
      check(iterator.moveNext).throws<XmlNamespaceException>().which(
        isXmlNamespaceException(
          message: 'Unknown namespace prefix: bad',
          position: 0,
        ),
      );
      check(iterator.moveNext).throws<XmlNamespaceException>().which(
        isXmlNamespaceException(
          message: 'Unknown namespace prefix: p',
          position: 24,
        ),
      );
      check(iterator.moveNext()).isFalse;
    });
    test('duplicate attribute error does not leak declared namespaces', () {
      final iterator = parseEvents(
        '<a xmlns:p="urn:p" x="1" x="2"></a><p:b/>',
        validateAttributes: true,
        validateNamespace: true,
        withNamespace: true,
      ).iterator;
      check(iterator.moveNext).throws<XmlAttributeException>().which(
        isXmlAttributeException(
          message: 'Duplicate attribute "x"',
          attributeName: 'x',
          position: 0,
        ),
      );
      check(iterator.moveNext()).isTrue;
      check((iterator.current as XmlEndElementEvent).name).equals('a');
      check(iterator.moveNext).throws<XmlNamespaceException>().which(
        isXmlNamespaceException(
          message: 'Unknown namespace prefix: p',
          position: 35,
        ),
      );
      check(iterator.moveNext()).isFalse;
    });
    test('document root error does not leak declared namespaces', () {
      final iterator = parseEvents(
        '<a/><b xmlns:p="urn:p"></b><p:c/>',
        validateDocument: true,
        validateNamespace: true,
        withNamespace: true,
      ).iterator;
      check(iterator.moveNext()).isTrue;
      check(iterator.moveNext).throws<XmlParserException>().which(
        isXmlParserException(message: 'Unexpected root element', position: 4),
      );
      check(iterator.moveNext()).isTrue;
      check((iterator.current as XmlEndElementEvent).name).equals('b');
      check(iterator.moveNext).throws<XmlNamespaceException>().which(
        isXmlNamespaceException(
          message: 'Unknown namespace prefix: p',
          position: 27,
        ),
      );
      check(iterator.moveNext()).isFalse;
    });
  });
}
