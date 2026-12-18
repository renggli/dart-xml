import 'dart:async';

import 'package:checks/checks.dart';
import 'package:test/scaffolding.dart';
import 'package:xml/xml.dart';
import 'package:xml/xml_events.dart';

import '../utils/assertions.dart';
import '../utils/checks.dart';
import '../utils/examples.dart';

class _RecordingSink<T> implements Sink<T> {
  final events = <T>[];
  var closeCount = 0;

  @override
  void add(T data) => events.add(data);

  @override
  void close() => closeCount++;
}

class _ThrowingSink implements Sink<XmlEvent> {
  new(this._shouldThrow);

  final bool Function(XmlEvent event) _shouldThrow;
  final events = <XmlEvent>[];

  @override
  void add(XmlEvent data) {
    if (_shouldThrow(data)) {
      throw StateError('sink failure');
    }
    events.add(data);
  }

  @override
  void close() {}
}

String _buildString(
  void Function(XmlEventBuilder builder) callback, {
  XmlEntityMapping? entityMapping,
  bool autoDeclareNamespaces = false,
}) {
  final buffer = StringBuffer();
  final builder = XmlEventBuilder.string(
    buffer,
    entityMapping: entityMapping,
    autoDeclareNamespaces: autoDeclareNamespaces,
  );
  callback(builder);
  builder.close();
  return buffer.toString();
}

List<XmlEvent> _buildEvents(
  void Function(XmlEventBuilder builder) callback, {
  bool autoDeclareNamespaces = false,
}) {
  final sink = _RecordingSink<XmlEvent>();
  final builder = XmlEventBuilder(
    sink,
    autoDeclareNamespaces: autoDeclareNamespaces,
  );
  callback(builder);
  builder.close();
  return sink.events;
}

void main() {
  group('basic event streaming', () {
    test('builds full document events and round-trips to XML', () {
      final sink = _RecordingSink<XmlEvent>();
      final builder = XmlEventBuilder(sink);
      builder.declaration(
        version: '1.1',
        encoding: 'UTF-8',
        standalone: true,
        attributes: {'custom': 'val'},
      );
      builder.doctype(
        'root',
        publicId: '-//Example//DTD//EN',
        systemId: 'example.dtd',
        internalSubset: '<!ELEMENT root (#PCDATA)>',
      );
      builder.processing('xml-stylesheet', 'href="style.css"');
      builder.comment('Header comment');
      builder.element(
        'root',
        attributes: {'id': '1'},
        nest: () {
          builder.attribute(
            'lang',
            'en',
            attributeType: XmlAttributeType.DOUBLE_QUOTE,
          );
          builder.attribute(
            'quote',
            'single',
            attributeType: XmlAttributeType.SINGLE_QUOTE,
          );
          builder.text('Hello ');
          builder.text('');
          builder.text('World');
          builder.cdata('<raw>');
          builder.element('empty');
          builder.element('explicit-empty', isSelfClosing: false);
        },
      );
      builder.close();

      check(sink.closeCount).equals(1);
      // Idempotent close.
      builder.close();
      check(sink.closeCount).equals(1);

      // Consecutive text() calls emit separate XmlTextEvents immediately.
      check(sink.events.whereType<XmlTextEvent>().map((e) => e.value))
          .deepEquals(['Hello ', '', 'World']);

      final encoded = XmlEventEncoder().convert(sink.events);
      check(encoded).equals(
        '<?xml version="1.1" encoding="UTF-8" standalone="yes" custom="val"?>'
        '<!DOCTYPE root PUBLIC "-//Example//DTD//EN" "example.dtd" '
        '[<!ELEMENT root (#PCDATA)>]>'
        '<?xml-stylesheet href="style.css"?>'
        '<!--Header comment-->'
        '<root id="1" lang="en" quote=\'single\'>'
        'Hello World'
        '<![CDATA[<raw>]]>'
        '<empty/>'
        '<explicit-empty></explicit-empty>'
        '</root>',
      );

      final doc = XmlDocument(
        const XmlNodeDecoder().convertIterable(sink.events),
      )..normalize();
      assertDocumentTreeInvariants(doc);
      assertDocumentTreeInvariants(XmlDocument.parse(encoded));
    });

    test('declaration defaults and standalone false', () {
      check(
        _buildString((builder) {
          builder.declaration();
          builder.element('data');
        }),
      ).equals('<?xml version="1.0"?><data/>');

      check(
        _buildString((builder) {
          builder.declaration(
            version: '0.5',
            encoding: 'ASCII',
            standalone: false,
            attributes: {'foo': 'bar'},
          );
          builder.element('data');
        }),
      ).equals(
        '<?xml version="0.5" encoding="ASCII" standalone="no" foo="bar"?>'
        '<data/>',
      );
    });

    test('doctype variants and invalid publicId without systemId', () {
      check(
        _buildString((builder) {
          builder.doctype('note');
          builder.element('root');
        }),
      ).equals('<!DOCTYPE note><root/>');

      check(
        _buildString((builder) {
          builder.doctype('note', systemId: 'system.dtd');
          builder.element('root');
        }),
      ).equals('<!DOCTYPE note SYSTEM "system.dtd"><root/>');

      check(
        _buildString((builder) {
          builder.doctype(
            'note',
            publicId: 'public.dtd',
            systemId: 'system.dtd',
          );
          builder.element('root');
        }),
      ).equals('<!DOCTYPE note PUBLIC "public.dtd" "system.dtd"><root/>');

      check(
        _buildString((builder) {
          builder.doctype('note', internalSubset: '<!ELEMENT br EMPTY>');
          builder.element('root');
        }),
      ).equals('<!DOCTYPE note [<!ELEMENT br EMPTY>]><root/>');

      final errBuffer = StringBuffer();
      final errBuilder = XmlEventBuilder.string(errBuffer);
      check(() => errBuilder.doctype('note', publicId: '-//Public//EN'))
          .throws<ArgumentError>();
      errBuilder.close();
    });

    test('self-closing combinations', () {
      final events = _buildEvents((builder) {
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
      });
      check(XmlEventEncoder().convert(events)).equals(
        '<element>'
        '<self-closing-default/>'
        '<self-closing-true/>'
        '<self-closing-true-with-children>!</self-closing-true-with-children>'
        '<self-closing-false></self-closing-false>'
        '</element>',
      );
      final doc = XmlDocument(const XmlNodeDecoder().convertIterable(events));
      assertDocumentTreeInvariants(doc);
    });

    test('nested callbacks, strings, numbers, and iterables', () {
      check(
        _buildString((builder) {
          builder.element(
            'element',
            nest: () {
              builder.element('nested');
            },
          );
        }),
      ).equals('<element><nested/></element>');

      check(
        _buildString((builder) {
          builder.element(
            'element',
            nest: (XmlEventBuilder innerBuilder) {
              check(innerBuilder).identicalTo(builder);
              innerBuilder.element('nested');
            },
          );
        }),
      ).equals('<element><nested/></element>');

      check(
        _buildString((builder) {
          builder.element(
            'element',
            nest: (XmlBaseBuilder baseBuilder) {
              check(baseBuilder).identicalTo(builder);
              baseBuilder.element('nested');
            },
          );
        }),
      ).equals('<element><nested/></element>');

      check(
        _buildString((builder) {
          builder.element('element', nest: 'string');
        }),
      ).equals('<element>string</element>');

      check(
        _buildString((builder) {
          builder.element('price', nest: 29.99);
        }),
      ).equals('<price>29.99</price>');

      check(
        _buildString((builder) {
          builder.element(
            'element',
            nest: [
              () => builder.text('st'),
              'ri',
              ['n', 'g'],
            ],
          );
        }),
      ).equals('<element>string</element>');
    });

    test('flushes start element immediately on first child', () {
      final sink = _RecordingSink<XmlEvent>();
      final builder = XmlEventBuilder(sink);

      builder.element(
        'outer',
        nest: () {
          builder.attribute('a', '1');
          // Not flushed yet before any child.
          check(sink.events).isEmpty;

          builder.text('first');
          // Start tag and text must already be emitted in sink.
          check(sink.events).deepEquals([
            XmlStartElementEvent('outer', [
              XmlEventAttribute('a', '1', XmlAttributeType.DOUBLE_QUOTE),
            ], false),
            XmlTextEvent('first'),
          ]);
        },
      );

      check(sink.events.last).equals(XmlEndElementEvent('outer'));
      builder.close();
    });

    test('XmlEventBuilder.string escapes entities and supports custom mapping', () {
      check(
        _buildString((builder) {
          builder.element('element', nest: '<test><![CDATA[string]]></test>');
        }),
      ).equals(
        '<element>&lt;test>&lt;![CDATA[string]]&gt;&lt;/test></element>',
      );

      check(
        _buildString((builder) {
          builder.element(
            'raw',
            attributes: {'attr': 'a&b'},
            nest: '1 < 2 & 3',
          );
        }, entityMapping: const XmlNullEntityMapping()),
      ).equals('<raw attr="a&b">1 < 2 & 3</raw>');

      // Custom StringSink can continue to be written to after builder.close().
      final buffer = StringBuffer();
      final builder = XmlEventBuilder.string(buffer);
      builder.declaration();
      builder.element('root', nest: 'ok');
      builder.close();
      buffer.write('<!--after-->');
      check(buffer.toString())
          .equals('<?xml version="1.0"?><root>ok</root><!--after-->');
    });

    test('XmlEventBuilder.chunked streams through StreamController', () async {
      final controller = StreamController<List<XmlEvent>>();
      final outputFuture = controller.stream.toXmlString().join();
      final builder = XmlEventBuilder.chunked(controller.sink);
      builder.element(
        'items',
        nest: (XmlEventBuilder b) {
          b.element('item', nest: 1);
          b.element('item', nest: 2);
        },
      );
      builder.close();
      final xml = await outputFuture;
      check(xml).equals('<items><item>1</item><item>2</item></items>');
    });
  });

  group('XmlBaseBuilder polymorphism', () {
    void buildBooks(XmlBaseBuilder builder) {
      builder.declaration(encoding: 'UTF-8');
      builder.element(
        'bookshelf',
        namespaceUris: {null: 'http://example.com/books'},
        nest: (XmlBaseBuilder root) {
          root.element(
            'book',
            attributes: {'id': 'b1'},
            nest: () {
              root.element(
                'title',
                nest: () {
                  root.attribute('lang', 'en');
                  root.text('Dart XML');
                },
              );
              root.element('price', nest: 29.99);
            },
          );
        },
      );
    }

    test('produces equivalent XML on XmlNodeBuilder and XmlEventBuilder', () {
      final nodeBuilder = XmlNodeBuilder();
      buildBooks(nodeBuilder);
      final nodeXml = nodeBuilder.buildDocument().toXmlString();

      final eventXml = _buildString(buildBooks);
      check(eventXml).equals(nodeXml);
    });
  });

  group('attributes', () {
    const uriA = 'http://a.example.com/';
    const uriB = 'http://b.example.com/';

    test('basic, single quote, replaced, removed, multiple, update', () {
      check(
        _buildString((builder) {
          builder.element(
            'element',
            nest: () {
              builder.attribute('foo', 'bar');
            },
          );
        }),
      ).equals('<element foo="bar"/>');

      check(
        _buildString((builder) {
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
        }),
      ).equals("<element foo='bar'/>");

      check(
        _buildString((builder) {
          builder.element(
            'element',
            nest: () {
              builder.attribute('foo', 'bar');
              builder.attribute('foo', 'zork');
            },
          );
        }),
      ).equals('<element foo="zork"/>');

      check(
        _buildString((builder) {
          builder.element(
            'element',
            nest: () {
              builder.attribute('foo', 'bar');
              builder.attribute('foo', null);
            },
          );
        }),
      ).equals('<element/>');

      check(
        _buildString((builder) {
          builder.element(
            'element',
            nest: () {
              for (var i = 1; i <= 5; i++) {
                builder.attribute('a$i', i);
              }
            },
          );
        }),
      ).equals('<element a1="1" a2="2" a3="3" a4="4" a5="5"/>');

      check(
        _buildString((builder) {
          builder.element(
            'element',
            nest: () {
              builder.attribute('xhtml:lang', 'en');
              builder.attribute('xhtml:lang', 'de');
            },
          );
        }),
      ).equals('<element xhtml:lang="de"/>');
    });

    test('update with namespace and deprecated namespace arguments', () {
      const namespaceUris = {
        'xhtml': 'http://www.w3.org/1999/xhtml',
        'xlink': 'http://www.w3.org/1999/xlink',
      };
      check(
        _buildString((builder) {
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
        }),
      ).equals(
        '<element '
        'xmlns:xhtml="http://www.w3.org/1999/xhtml" '
        'xmlns:xlink="http://www.w3.org/1999/xlink" '
        'xhtml:lang="de" xlink:lang="de"/>',
      );

      const deprecatedNamespaces = {
        'http://www.w3.org/1999/xhtml': 'xhtml',
        'http://www.w3.org/1999/xlink': 'xlink',
      };
      check(
        _buildString((builder) {
          builder.element(
            'element',
            // ignore: deprecated_member_use_from_same_package
            namespaces: deprecatedNamespaces,
            nest: () {
              for (final uri in deprecatedNamespaces.keys) {
                // ignore: deprecated_member_use_from_same_package
                builder.attribute('lang', 'en', namespace: uri);
              }
              for (final uri in deprecatedNamespaces.keys) {
                // ignore: deprecated_member_use_from_same_package
                builder.attribute('lang', 'de', namespace: uri);
              }
            },
          );
        }),
      ).equals(
        '<element '
        'xmlns:xhtml="http://www.w3.org/1999/xhtml" '
        'xmlns:xlink="http://www.w3.org/1999/xlink" '
        'xhtml:lang="de" xlink:lang="de"/>',
      );
    });

    test('removal with null, empty uri, unbound prefix, and both args', () {
      // Does not auto-declare when removing by namespaceUri.
      check(
        _buildString((builder) {
          builder.element(
            'root',
            nest: () {
              builder.attribute('a', null, namespaceUri: uriA);
            },
          );
        }, autoDeclareNamespaces: true),
      ).equals('<root/>');

      // Empty namespaceUri throws on set; empty uri & unbound prefix are no-ops
      // on removal.
      for (final autoDeclare in [false, true]) {
        check(
          _buildString((builder) {
            builder.element(
              'root',
              nest: () {
                check(() => builder.attribute('a', '1', namespaceUri: ''))
                    .throws<ArgumentError>();
                builder.attribute('a', null, namespaceUri: '');
                builder.attribute('a', null, namespacePrefix: 'unbound');
                check(
                  () => builder.attribute(
                    'a',
                    null,
                    namespacePrefix: 'p',
                    namespaceUri: uriA,
                  ),
                ).throws<ArgumentError>();
              },
            );
          }, autoDeclareNamespaces: autoDeclare),
        ).equals('<root/>');
      }

      // Removing prefixed attribute on an element with no attributes is a no-op.
      check(
        _buildString((builder) {
          builder.element(
            'el',
            namespaceUris: {'p': uriA},
            nest: () {
              builder.attribute('a', null, namespacePrefix: 'p');
              builder.attribute('a', null, namespaceUri: uriA);
            },
          );
        }),
      ).equals('<el xmlns:p="$uriA"/>');

      // Removing unbound-prefix attribute by qualified name (without & with
      // expanded-name index).
      check(
        _buildString((builder) {
          builder.element(
            'el',
            nest: () {
              builder.attribute('unknown:a', '1');
              builder.attribute('unknown:a', null);
            },
          );
        }),
      ).equals('<el/>');

      check(
        _buildString((builder) {
          builder.element(
            'el',
            namespaceUris: {'p': uriA},
            nest: () {
              builder.attribute('a', '1', namespacePrefix: 'p');
              builder.attribute('b', '2', namespacePrefix: 'p');
              builder.attribute('unknown:c', '3');
              builder.attribute('unknown:c', null);
            },
          );
        }),
      ).equals('<el xmlns:p="$uriA" p:a="1" p:b="2"/>');
    });

    test('multi-prefix same-URI deduplication and removals', () {
      // Deduplicates prefixed attributes by (local, namespaceUri) in place.
      check(
        _buildString((builder) {
          builder.element(
            'root',
            namespaceUris: {'p1': uriA, 'p2': uriA},
            nest: () {
              builder.attribute('a', '1', namespacePrefix: 'p1');
              builder.attribute('b', '2');
              builder.attribute('a', '3', namespacePrefix: 'p2');
            },
          );
        }),
      ).equals('<root xmlns:p1="$uriA" xmlns:p2="$uriA" p2:a="3" b="2"/>');

      // Does not clobber unprefixed default-ns attribute.
      check(
        _buildString((builder) {
          builder.element(
            'root',
            namespaceUris: {null: uriA, 'p': uriA},
            nest: () {
              builder.attribute('a', '1');
              builder.attribute('a', '2', namespacePrefix: 'p');
              builder.attribute('b', '3', namespacePrefix: 'p');
              builder.attribute('b', '4');
            },
          );
        }),
      ).equals(
        '<root xmlns="$uriA" xmlns:p="$uriA" a="1" p:a="2" p:b="3" b="4"/>',
      );

      // Remove by namespaceUri regardless of last prefix.
      check(
        _buildString((builder) {
          builder.element(
            'root',
            namespaceUris: {'p1': uriA, 'p2': uriA},
            nest: () {
              builder.attribute('a', '1', namespacePrefix: 'p1');
              builder.attribute('a', null, namespaceUri: uriA);
            },
          );
        }),
      ).equals('<root xmlns:p1="$uriA" xmlns:p2="$uriA"/>');

      // Default ns bound after p1: removing by namespaceUri removes p1:a
      // without clobbering unprefixed a.
      check(
        _buildString((builder) {
          builder.element(
            'root',
            namespaceUris: {'p1': uriA, null: uriA},
            nest: () {
              builder.attribute('a', '1', namespacePrefix: 'p1');
              builder.attribute('a', '2');
              builder.attribute('a', null, namespaceUri: uriA);
            },
          );
        }),
      ).equals('<root xmlns:p1="$uriA" xmlns="$uriA" a="2"/>');

      // Remove by namespacePrefix p2 removes p1:a (same URI).
      check(
        _buildString((builder) {
          builder.element(
            'root',
            namespaceUris: {'p1': uriA, 'p2': uriA},
            nest: () {
              builder.attribute('a', '1', namespacePrefix: 'p1');
              builder.attribute('a', null, namespacePrefix: 'p2');
            },
          );
        }),
      ).equals('<root xmlns:p1="$uriA" xmlns:p2="$uriA"/>');

      // Remove by inline qualified name p2:a removes p1:a (same URI).
      check(
        _buildString((builder) {
          builder.element(
            'root',
            namespaceUris: {'p1': uriA, 'p2': uriA},
            nest: () {
              builder.attribute('a', '1', namespacePrefix: 'p1');
              builder.attribute('p2:a', null);
            },
          );
        }),
      ).equals('<root xmlns:p1="$uriA" xmlns:p2="$uriA"/>');

      // Remove unprefixed attribute with default ns only.
      check(
        _buildString((builder) {
          builder.element(
            'root',
            namespaceUris: {null: uriA},
            nest: () {
              builder.attribute('a', '1', namespaceUri: uriA);
              builder.attribute('a', null, namespaceUri: uriA);
            },
          );
        }),
      ).equals('<root xmlns="$uriA"/>');

      // Remove unprefixed default-ns attribute regardless of prefix order.
      check(
        _buildString((builder) {
          builder.element(
            'root',
            namespaceUris: {null: uriA, 'p': uriA},
            nest: () {
              builder.attribute('a', '1');
              builder.attribute('a', null, namespaceUri: uriA);
            },
          );
        }),
      ).equals('<root xmlns="$uriA" xmlns:p="$uriA"/>');

      // Pending attribute removed by namespaceUri before default ns declared.
      check(
        _buildString((builder) {
          builder.element(
            'root',
            attributes: {'a': '1'},
            nest: () {
              builder.attribute('a', null, namespaceUri: uriA);
              builder.namespaceUri(null, uriA);
            },
          );
        }),
      ).equals('<root xmlns="$uriA"/>');

      // Does not remove unprefixed attribute belonging to different default ns.
      check(
        _buildString((builder) {
          builder.element(
            'root',
            namespaceUris: {null: uriB},
            nest: () {
              builder.attribute('a', '1');
              builder.attribute('a', null, namespaceUri: uriA);
            },
          );
        }),
      ).equals('<root xmlns="$uriB" a="1"/>');
    });

    test(
      'attributes map resolution, order, overrides, and cross-key dedup',
      () {
        // Without nest, with nest + flush, and empty with nest.
        check(
          _buildString((builder) {
            builder.element(
              'root',
              namespaceUris: {'p1': uriA, 'p2': uriA},
              attributes: {'p1:a': '1', 'p2:a': '2'},
            );
            builder.element(
              'second',
              attributes: {'xmlns:p': uriA, 'p:x': '1', 'y': '2'},
              nest: () {
                builder.attribute('y', null);
                builder.attribute('z', '3', namespacePrefix: 'p');
                builder.text('ok');
              },
            );
            builder.element(
              'empty-with-attrs',
              attributes: {'p:x': '1'},
              nest: () => builder.namespaceUri('p', uriA),
            );
          }),
        ).equals(
          '<root xmlns:p1="$uriA" xmlns:p2="$uriA" p2:a="2"/>'
          '<second xmlns:p="$uriA" p:x="1" p:z="3">ok</second>'
          '<empty-with-attrs xmlns:p="$uriA" p:x="1"/>',
        );

        // Preserves insertion order across updates, removals, and re-additions.
        check(
          _buildString((builder) {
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
          }),
        ).equals('<el a="updated" d="4" c="readded"/>');

        // Multi-prefix overrides & removals in nest (including before decl).
        check(
          _buildString((builder) {
            builder.element(
              'el',
              attributes: {'p1:lang': 'en', 'other': '1'},
              nest: () {
                builder.attribute('p1:lang', null);
                builder.namespaceUri('p1', uriA);
              },
            );
          }),
        ).equals('<el xmlns:p1="$uriA" other="1"/>');

        // Cross-key deduplication: pending p:a vs nest p:a before namespaceUri.
        check(
          _buildString((builder) {
            builder.element(
              'el',
              attributes: {'p:a': '1', 'b': '2'},
              nest: () {
                builder.attribute('p:a', '2');
                builder.namespaceUri('p', uriA);
              },
            );
          }),
        ).equals('<el xmlns:p="$uriA" p:a="2" b="2"/>');

        // Bound attribute replacing earlier unbound attribute with same lexical name.
        check(
          _buildString((builder) {
            builder.element(
              'el',
              nest: () {
                builder.attribute('p:a', '1');
                builder.attribute('b', '2');
                builder.namespaceUri('p', uriA);
                builder.attribute('p:a', '3');
              },
            );
          }),
        ).equals('<el xmlns:p="$uriA" p:a="3" b="2"/>');

        // Multi-prefix bound p1:a + unbound p2:a + bound p2:a replaces both.
        check(
          _buildString((builder) {
            builder.element(
              'el',
              namespaceUris: {'p1': uriA, 'p2': uriA},
              nest: [
                () => builder.attribute('a', '1', namespacePrefix: 'p1'),
                () => builder.attribute('b', '2'),
                XmlAttribute(XmlName('p2:a'), '3'),
                () => builder.attribute('a', '4', namespacePrefix: 'p2'),
              ],
            );
          }),
        ).equals('<el xmlns:p1="$uriA" xmlns:p2="$uriA" b="2" p2:a="4"/>');

        // Overwriting prefixed attribute with unresolved XmlAttribute cleans up
        // expanded-name tracking.
        check(
          _buildString((builder) {
            builder.element(
              'el',
              namespaceUris: {'p': uriA},
              nest: [
                () {
                  builder.attribute('a', '1', namespacePrefix: 'p');
                  builder.attribute('b', '2', namespacePrefix: 'p');
                },
                XmlAttribute(XmlName('p:a'), 'raw'),
                () => builder.attribute('a', null, namespaceUri: uriA),
              ],
            );
          }),
        ).equals('<el xmlns:p="$uriA" p:a="raw" p:b="2"/>');
      },
    );
  });

  group('namespaces', () {
    const uriA = 'http://a.example.com/';
    const uriB = 'http://b.example.com/';
    const xmlUri = 'http://www.w3.org/XML/1998/namespace';
    const xmlnsUri = 'http://www.w3.org/2000/xmlns/';

    test('attaches namespace URIs to start, end, and attribute events', () {
      final events = _buildEvents((builder) {
        builder.element(
          'root',
          namespaceUris: {null: uriA, 'p': uriB},
          nest: () {
            builder.attribute('lang', 'en', namespaceUri: xmlUri);
            builder.element('child', namespacePrefix: 'p', nest: 'hi');
            builder.element('leaf', namespacePrefix: 'p');
            builder.element(
              'empty',
              namespacePrefix: 'p',
              isSelfClosing: false,
            );
          },
        );
      });

      final rootStart = events[0] as XmlStartElementEvent;
      check(rootStart.namespaceUri).equals(uriA);
      check(rootStart.getAttributeNode('xml:lang')?.namespaceUri)
          .equals(xmlUri);
      check(rootStart.getAttributeNode('xmlns')?.namespaceUri).equals(xmlnsUri);
      check(rootStart.getAttributeNode('xmlns:p')?.namespaceUri)
          .equals(xmlnsUri);

      final childStart = events[1] as XmlStartElementEvent;
      check(childStart.qualifiedName).equals('p:child');
      check(childStart.namespaceUri).equals(uriB);

      final childEnd = events[3] as XmlEndElementEvent;
      check(childEnd.qualifiedName).equals('p:child');
      check(childEnd.namespaceUri).equals(uriB);

      final leafStart = events[4] as XmlStartElementEvent;
      check(leafStart.isSelfClosing).isTrue;
      check(leafStart.namespaceUri).equals(uriB);

      final emptyStart = events[5] as XmlStartElementEvent;
      final emptyEnd = events[6] as XmlEndElementEvent;
      check(emptyStart.isSelfClosing).isFalse;
      check(emptyStart.namespaceUri).equals(uriB);
      check(emptyEnd.namespaceUri).equals(uriB);

      final rootEnd = events[7] as XmlEndElementEvent;
      check(rootEnd.namespaceUri).equals(uriA);
    });

    test('namespace binding, default binding, and deprecated variants', () {
      const uri = 'http://www.w3.org/2001/XMLSchema';
      check(
        _buildString((builder) {
          builder.element(
            'schema',
            namespaceUri: uri,
            nest: () {
              builder.namespaceUri('xsd', uri);
              builder.attribute('lang', 'en', namespacePrefix: 'xsd');
              builder.attribute('country', 'uk', namespaceUri: uri);
              builder.element('element1', namespacePrefix: 'xsd');
              builder.element('element2', namespaceUri: uri);
            },
          );
        }),
      ).equals(
        '<xsd:schema xmlns:xsd="$uri" xsd:lang="en" xsd:country="uk">'
        '<xsd:element1/>'
        '<xsd:element2/>'
        '</xsd:schema>',
      );

      check(
        _buildString((builder) {
          builder.element(
            'schema',
            // ignore: deprecated_member_use_from_same_package
            namespace: uri,
            nest: () {
              // ignore: deprecated_member_use_from_same_package
              builder.namespace(uri, 'xsd');
              // ignore: deprecated_member_use_from_same_package
              builder.attribute('lang', 'en', namespace: uri);
              // ignore: deprecated_member_use_from_same_package
              builder.element('element', namespace: uri);
            },
          );
        }),
      ).equals(
        '<xsd:schema xmlns:xsd="$uri" xsd:lang="en"><xsd:element/></xsd:schema>',
      );

      check(
        _buildString((builder) {
          builder.element(
            'schema',
            namespaceUri: uri,
            nest: () {
              builder.namespaceUri(null, uri);
              builder.attribute('lang', 'en');
              builder.attribute('country', 'en', namespaceUri: uri);
              builder.element('element1');
              builder.element('element2', namespaceUri: uri);
            },
          );
        }),
      ).equals(
        '<schema xmlns="$uri" lang="en" country="en">'
        '<element1/>'
        '<element2/>'
        '</schema>',
      );

      check(
        _buildString((builder) {
          builder.element(
            'schema',
            // ignore: deprecated_member_use_from_same_package
            namespace: uri,
            nest: () {
              // ignore: deprecated_member_use_from_same_package
              builder.namespace(uri);
              // ignore: deprecated_member_use_from_same_package
              builder.attribute('lang', 'en', namespace: uri);
              // ignore: deprecated_member_use_from_same_package
              builder.element('element', namespace: uri);
            },
          );
        }),
      ).equals('<schema xmlns="$uri" lang="en"><element/></schema>');
    });

    test(
      'prefixed and undeclared elements/attributes with default namespace',
      () {
        const gpxUri = 'http://www.topografix.com/GPX/1/1';
        const garminUri =
            'http://www.garmin.com/xmlschemas/TrackPointExtension/v1';
        final events = _buildEvents((builder) {
          builder.element(
            'gpx',
            namespaceUris: {null: gpxUri, 'gpxtpx': garminUri},
            nest: () {
              builder.attribute('gpxtpx:attr', '1');
              builder.attribute('unknown:attr', '2');
              builder.element('gpxtpx:hr', nest: '142');
              builder.element('unknown:hr');
            },
          );
        });
        final root = events[0] as XmlStartElementEvent;
        check(root.getAttributeNode('gpxtpx:attr')!.namespaceUri)
            .equals(garminUri);
        check(root.getAttributeNode('unknown:attr')!.namespaceUri).isNull;
        final hr = events[1] as XmlStartElementEvent;
        check(hr.qualifiedName).equals('gpxtpx:hr');
        check(hr.namespaceUri).equals(garminUri);
        final unknown = events[4] as XmlStartElementEvent;
        check(unknown.qualifiedName).equals('unknown:hr');
        check(unknown.namespaceUri).isNull;
      },
    );

    test('built-in xml namespace and legal explicit xml declaration', () {
      for (final autoDeclare in [false, true]) {
        final events = _buildEvents((builder) {
          builder.element(
            'root',
            namespaceUris: {null: uriA},
            nest: () {
              builder.attribute('lang', 'en');
              builder.attribute('xml:space', 'preserve');
              builder.attribute('lang', 'und', namespaceUri: xmlUri);
              builder.attribute('id', 'x1', namespacePrefix: 'xml');
              builder.attribute('id', null, namespacePrefix: 'xml');
              builder.element('a', namespaceUri: xmlUri);
              builder.element('b', namespacePrefix: 'xml');
            },
          );
        }, autoDeclareNamespaces: autoDeclare);
        check(XmlEventEncoder().convert(events)).equals(
          '<root xmlns="$uriA" lang="en" xml:space="preserve" xml:lang="und">'
          '<xml:a/><xml:b/>'
          '</root>',
        );
        final root = events[0] as XmlStartElementEvent;
        check(root.getAttributeNode('xml:space')!.namespaceUri).equals(xmlUri);
        check(root.getAttributeNode('xml:lang')!.namespaceUri).equals(xmlUri);
      }

      // Legal explicit xmlns:xml declaration and duplicate rejection.
      check(
        _buildString((builder) {
          builder.element(
            'root',
            nest: () {
              builder.namespaceUri('xml', xmlUri);
              builder.attribute('lang', 'en', namespaceUri: xmlUri);
              check(() => builder.namespaceUri('xml', xmlUri))
                  .throws<ArgumentError>();
            },
          );
        }),
      ).equals('<root xmlns:xml="$xmlUri" xml:lang="en"/>');
    });

    test('empty prefix, empty uri undeclaration, and shadowing', () {
      // Empty prefix normalizes to default namespace; empty namespacePrefix
      // resolves default namespace on lookup and removal.
      check(
        _buildString((builder) {
          builder.element(
            'root',
            namespaceUris: {'': uriA},
            nest: () {
              builder.attribute('a', '1', namespacePrefix: '');
              builder.attribute('b', '2', namespacePrefix: '');
              builder.attribute('b', null, namespacePrefix: '');
              builder.element('child', namespacePrefix: '');
            },
          );
        }),
      ).equals('<root xmlns="$uriA" a="1"><child/></root>');

      // Unbound empty namespacePrefix throws ArgumentError.
      check(
        () => _buildString((builder) {
          builder.element('root', namespacePrefix: '');
        }),
      ).throws<ArgumentError>();

      // Empty uri undeclares default namespace to null.
      final undeclEvents = _buildEvents((builder) {
        builder.element(
          'outer',
          namespaceUris: {null: uriA},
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
      });
      check(
        XmlEventEncoder().convert(undeclEvents),
      ).equals('<outer xmlns="$uriA"><inner xmlns=""><child/></inner></outer>');
      check((undeclEvents[1] as XmlStartElementEvent).namespaceUri).isNull;
      check((undeclEvents[2] as XmlStartElementEvent).namespaceUri).isNull;

      // Undeclared prefix treated as unbound on lookup.
      final undeclPrefixEvents = _buildEvents((builder) {
        builder.element(
          'outer',
          namespaceUris: {'p': uriA},
          nest: () {
            builder.element(
              'inner',
              namespaceUris: {'p': null},
              nest: () {
                check(() => builder.element('child', namespacePrefix: 'p'))
                    .throws<ArgumentError>();
                check(() => builder.element('child', namespaceUri: uriA))
                    .throws<ArgumentError>();
                builder.element('p:inline');
              },
            );
          },
        );
      });
      check(XmlEventEncoder().convert(undeclPrefixEvents)).equals(
        '<outer xmlns:p="$uriA"><inner xmlns:p=""><p:inline/></inner></outer>',
      );
      check((undeclPrefixEvents[2] as XmlStartElementEvent).namespaceUri)
          .isNull;

      // Shadowed default namespace by uri throws when autoDeclare is false.
      check(
        _buildString((builder) {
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
        }),
      ).equals('<outer xmlns="$uriA"><inner xmlns="$uriB"></inner></outer>');

      // Shadowed prefix falls back to active alias by uri.
      check(
        _buildString((builder) {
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
        }),
      ).equals(
        '<outer xmlns:p1="$uriA" xmlns:p2="$uriA">'
        '<inner xmlns:p2="$uriB">'
        '<p1:child/>'
        '</inner>'
        '</outer>',
      );
    });

    test('rejects illegal, undefined, conflicting, and reserved bindings', () {
      // Undefined / empty namespaceUri, undefined prefix, both prefix & uri.
      for (final autoDeclare in [false, true]) {
        check(
          () => _buildString(
            (b) => b.element('root', namespaceUri: ''),
            autoDeclareNamespaces: autoDeclare,
          ),
        ).throws<ArgumentError>();
        check(
          () => _buildString(
            (b) => b.element('root', namespaceUri: xmlnsUri),
            autoDeclareNamespaces: autoDeclare,
          ),
        ).throws<ArgumentError>();
        check(
          () => _buildString(
            (b) => b.element('root', namespacePrefix: 'xmlns'),
            autoDeclareNamespaces: autoDeclare,
          ),
        ).throws<ArgumentError>();
        check(
          _buildString((builder) {
            builder.element(
              'root',
              nest: () {
                check(() => builder.attribute('a', '1', namespaceUri: xmlnsUri))
                    .throws<ArgumentError>();
                check(
                  () => builder.attribute('a', '1', namespacePrefix: 'xmlns'),
                ).throws<ArgumentError>();
              },
            );
          }, autoDeclareNamespaces: autoDeclare),
        ).equals('<root/>');
      }

      check(() => _buildString((b) => b.element('el', namespaceUri: uriA)))
          .throws<ArgumentError>();
      check(() => _buildString((b) => b.element('el', namespacePrefix: 'p')))
          .throws<ArgumentError>();
      check(
        () => _buildString(
          // ignore: deprecated_member_use_from_same_package
          (b) => b.element('el', namespace: uriA),
        ),
      ).throws<ArgumentError>();
      check(
        () => _buildString(
          (b) => b.element('el', namespacePrefix: 'p', namespaceUri: uriA),
        ),
      ).throws<ArgumentError>();

      // Illegal xml and xmlns bindings + conflicting bindings.
      check(
        _buildString((builder) {
          builder.element(
            'root',
            nest: () {
              check(() => builder.namespaceUri('xml', uriA))
                  .throws<ArgumentError>();
              check(() => builder.namespaceUri('xml', null))
                  .throws<ArgumentError>();
              check(() => builder.namespaceUri('xml', ''))
                  .throws<ArgumentError>();
              check(() => builder.namespaceUri('xmlns', uriA))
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
              // ignore: deprecated_member_use_from_same_package
              check(() => builder.namespace(uriA, 'xml'))
                  .throws<ArgumentError>();
              // ignore: deprecated_member_use_from_same_package
              check(() => builder.namespace(uriA, 'xmlns'))
                  .throws<ArgumentError>();
              check(
                () => builder.attribute(
                  'a',
                  '1',
                  namespacePrefix: 'p',
                  namespaceUri: uriA,
                ),
              ).throws<ArgumentError>();
            },
          );
        }),
      ).equals('<root/>');

      // Conflicting namespace on same element (prefixed and default).
      check(
        _buildString((builder) {
          builder.element(
            'root',
            nest: () {
              builder.namespaceUri('foo', uriA);
              check(() => builder.namespaceUri('foo', uriB))
                  .throws<ArgumentError>();
              builder.namespaceUri(null, uriA);
              check(() => builder.namespaceUri(null, ''))
                  .throws<ArgumentError>()
                  .has('toString', (e) => e.toString())
                  .not(Condition.it()..contains('"null"'));
            },
          );
        }),
      ).equals('<root xmlns:foo="$uriA" xmlns="$uriA"/>');

      // Emits xmlns declarations before regular attributes.
      check(
        _buildString((builder) {
          builder.element(
            'root',
            attributes: {'a': '1'},
            nest: () {
              builder.attribute('b', '2');
              builder.namespaceUri('p', uriA);
              builder.attribute('c', '3', namespacePrefix: 'p');
            },
          );
        }),
      ).equals('<root xmlns:p="$uriA" a="1" b="2" p:c="3"/>');

      // Duplicate namespace across ancestor/descendant scopes is kept.
      check(
        _buildString((builder) {
          builder.element(
            'element',
            nest: () {
              builder.namespaceUri('foo', uriA);
              builder.element(
                'inner',
                nest: () {
                  builder.namespaceUri('foo', uriA);
                  builder.attribute('lang', 'en', namespacePrefix: 'foo');
                },
              );
            },
          );
        }),
      ).equals(
        '<element xmlns:foo="$uriA">'
        '<inner xmlns:foo="$uriA" foo:lang="en"/>'
        '</element>',
      );
    });

    test('delegates xmlns attributes and enforces reserved xmlns rules', () {
      // attribute() delegates xmlns and xmlns:*.
      check(
        _buildString((builder) {
          builder.element(
            'root',
            nest: () {
              builder.attribute(
                'xmlns',
                uriA,
                attributeType: XmlAttributeType.SINGLE_QUOTE,
              );
              builder.attribute('a', '1');
              builder.attribute('xmlns:p', uriB);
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
              builder.element('child', namespacePrefix: 'p');
            },
          );
        }),
      ).equals(
        "<root xmlns='$uriA' xmlns:p=\"$uriB\" a=\"1\"><p:child/></root>",
      );

      // Invalid xmlns: in attributes map and nested XmlAttribute.
      check(
        () => _buildString(
          (b) => b.element('root', attributes: {'xmlns:': uriA}),
        ),
      ).throws<ArgumentError>();
      check(
        () => _buildString(
          (b) => b.element('root', nest: XmlAttribute(XmlName('xmlns:'), uriA)),
        ),
      ).throws<ArgumentError>();

      // Rejects resolved regular attributes with reserved xmlns name.
      for (final autoDeclare in [false, true]) {
        check(
          _buildString((builder) {
            builder.element(
              'root',
              namespaceUris: {null: uriA},
              nest: () {
                check(
                  () => builder.attribute('xmlns', uriB, namespacePrefix: ''),
                ).throws<ArgumentError>();
                check(
                  () => builder.attribute('xmlns', uriB, namespaceUri: uriA),
                ).throws<ArgumentError>();
                check(
                  () =>
                      builder.attribute('foo:xmlns', uriB, namespaceUri: uriA),
                ).throws<ArgumentError>();
                check(
                  () =>
                      builder.attribute('foo:xmlns', uriB, namespacePrefix: ''),
                ).throws<ArgumentError>();
                check(
                  () => builder.attribute(
                    'xmlns:xmlns',
                    uriB,
                    namespacePrefix: '',
                  ),
                ).throws<ArgumentError>();
                check(
                  () => builder.attribute(
                    'foo:xmlns:bar',
                    uriB,
                    namespacePrefix: '',
                  ),
                ).throws<ArgumentError>();
                check(
                  () => builder.attribute(
                    'foo:xmlns:bar',
                    uriB,
                    namespaceUri: uriA,
                  ),
                ).throws<ArgumentError>();
              },
            );
          }, autoDeclareNamespaces: autoDeclare),
        ).equals('<root xmlns="$uriA"/>');
      }

      // Rejects removing reserved namespace declarations, allows valid no-op.
      check(
        _buildString((builder) {
          builder.element(
            'root',
            namespaceUris: {null: uriA, 'p': uriB},
            nest: () {
              builder.attribute('foo', '1', namespacePrefix: '');
              builder.attribute('xmlns:foo', null, namespacePrefix: '');
              check(() => builder.attribute('xmlns', null, namespacePrefix: ''))
                  .throws<ArgumentError>();
              check(
                () => builder.attribute('foo:xmlns', null, namespacePrefix: ''),
              ).throws<ArgumentError>();
              check(
                () => builder.attribute(
                  'foo:xmlns:bar',
                  null,
                  namespacePrefix: '',
                ),
              ).throws<ArgumentError>();
              check(
                () => builder.attribute('p', null, namespacePrefix: 'xmlns'),
              ).throws<ArgumentError>();
              check(() => builder.attribute('p', null, namespaceUri: xmlnsUri))
                  .throws<ArgumentError>();
              builder.attribute('xmlns', null, namespaceUri: uriA);
            },
          );
        }),
      ).equals('<root xmlns="$uriA" xmlns:p="$uriB"/>');

      // Allows prefixed regular attributes with local name xmlns.
      const uriC = 'http://c.example.com/';
      const uriD = 'http://d.example.com/';
      const uriE = 'http://e.example.com/';
      check(
        _buildString((builder) {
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
        }, autoDeclareNamespaces: true),
      ).equals(
        '<root xmlns="$uriA" xmlns:p="$uriB" xmlns:q="$uriE" '
        'xmlns:ns0="$uriC" xmlns:ns1="$uriD" '
        'p:xmlns="1" ns0:xmlns="2" ns1:xmlns="3" xml:xmlns="4"/>',
      );
    });
  });

  group('autoDeclareNamespaces', () {
    const uriA = 'http://a.example.com/';
    const uriB = 'http://b.example.com/';
    const uriC = 'http://c.example.com/';

    test('basic auto-declare, parent visibility, and pre-nest eviction', () {
      check(
        _buildString((builder) {
          builder.element(
            'root',
            namespaceUri: uriA,
            nest: () {
              builder.attribute('attr', 'val', namespaceUri: uriC);
              builder.element('p:child', namespaceUri: uriB);
              builder.element('explicit', namespaceUri: uriA);
              builder.element('inherited');
            },
          );
        }, autoDeclareNamespaces: true),
      ).equals(
        '<root xmlns="$uriA" xmlns:ns0="$uriC" ns0:attr="val">'
        '<p:child xmlns:p="$uriB"/>'
        '<explicit/>'
        '<inherited/>'
        '</root>',
      );

      // Prefixed parent visible by prefix to children.
      check(
        _buildString((builder) {
          builder.element(
            'p:root',
            namespaceUri: uriA,
            nest: () {
              builder.element('child', namespacePrefix: 'p');
            },
          );
        }, autoDeclareNamespaces: true),
      ).equals('<p:root xmlns:p="$uriA"><p:child/></p:root>');

      // Explicit prefixed binding for same URI evicts auto-declared default.
      check(
        _buildString((builder) {
          builder.element(
            'outer',
            namespaceUri: uriA,
            nest: () {
              builder.namespaceUri('p', uriA);
              builder.attribute('k', 'v', namespaceUri: uriB);
              builder.element('child', namespaceUri: uriA);
            },
          );
        }, autoDeclareNamespaces: true),
      ).equals(
        '<p:outer xmlns:p="$uriA" xmlns:ns0="$uriB" ns0:k="v">'
        '<p:child/>'
        '</p:outer>',
      );

      // Explicit default for different URI evicts auto-declared default.
      check(
        _buildString((builder) {
          builder.element(
            'schema',
            namespaceUri: uriA,
            nest: () {
              builder.namespaceUri(null, uriB);
              builder.element('child');
            },
          );
        }, autoDeclareNamespaces: true),
      ).equals(
        '<ns0:schema xmlns="$uriB" xmlns:ns0="$uriA"><child/></ns0:schema>',
      );

      // Matching explicit declaration in nest succeeds.
      check(
        _buildString((builder) {
          builder.element(
            'schema',
            namespaceUri: uriA,
            nest: () {
              builder.namespaceUri(null, uriA);
              builder.element('item');
            },
          );
        }, autoDeclareNamespaces: true),
      ).equals('<schema xmlns="$uriA"><item/></schema>');
    });

    test('promoting used auto-declared binding and conflict rejection', () {
      // Attribute uses auto-declared default, then explicit xmlns promotes it
      // preserving attributeType and rejecting further duplicate/conflict.
      check(
        _buildString((builder) {
          builder.element(
            'schema',
            namespaceUri: uriA,
            nest: () {
              builder.attribute('k', 'v', namespaceUri: uriA);
              builder.attribute(
                'xmlns',
                uriA,
                attributeType: XmlAttributeType.SINGLE_QUOTE,
              );
              check(() => builder.namespaceUri(null, uriA))
                  .throws<ArgumentError>();
              check(() => builder.namespaceUri(null, uriB))
                  .throws<ArgumentError>();
            },
          );
        }, autoDeclareNamespaces: true),
      ).equals("<schema xmlns='$uriA' k=\"v\"/>");

      // Conflicting explicit declaration after used auto-declared binding fails.
      check(
        _buildString((builder) {
          builder.element(
            'schema',
            namespaceUri: uriA,
            nest: () {
              builder.attribute('k', 'v', namespaceUri: uriA);
              check(() => builder.namespaceUri(null, uriB))
                  .throws<ArgumentError>();
            },
          );
        }, autoDeclareNamespaces: true),
      ).equals('<schema xmlns="$uriA" k="v"/>');

      // Atomic eviction validates conflict before evicting auto-declared binding.
      check(
        _buildString((builder) {
          builder.element(
            'schema',
            namespaceUri: uriA,
            nest: () {
              builder.namespaceUri('p', uriB);
              check(() => builder.namespaceUri('p', uriA))
                  .throws<ArgumentError>();
            },
          );
        }, autoDeclareNamespaces: true),
      ).equals('<schema xmlns="$uriA" xmlns:p="$uriB"/>');
    });

    test('shadowing, prefix collisions, counters, and post-nest auto-declare', () {
      // Shadowed default namespace auto-declares ns0.
      check(
        _buildString((builder) {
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
        }, autoDeclareNamespaces: true),
      ).equals(
        '<outer xmlns="$uriA">'
        '<inner xmlns="$uriB">'
        '<ns0:child xmlns:ns0="$uriA"/>'
        '</inner>'
        '</outer>',
      );

      // Avoids shadowing outer prefix on inline element or attribute.
      check(
        _buildString((builder) {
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
              builder.element(
                'inner',
                nest: () {
                  builder.attribute('first', '1', namespaceUri: uriA);
                  builder.attribute('p:second', '2', namespaceUri: uriB);
                },
              );
            },
          );
        }, autoDeclareNamespaces: true),
      ).equals(
        '<outer xmlns:p="$uriA">'
        '<ns0:mid xmlns:ns0="$uriB"><p:child/></ns0:mid>'
        '<inner xmlns:ns0="$uriB" p:first="1" ns0:second="2"/>'
        '</outer>',
      );

      // Post-nest auto-declaration never claims default xmlns when outer prefix
      // is shadowed in nest (both flushed on child and empty).
      check(
        _buildString((builder) {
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
        }, autoDeclareNamespaces: true),
      ).equals(
        '<outer xmlns:p="$uriA">'
        '<ns0:inner xmlns:p="$uriB" xmlns:ns0="$uriA">'
        '<child/><p:used/>'
        '</ns0:inner>'
        '</outer>',
      );

      // Never claims default xmlns after namespaceUri(null, '') evicts default.
      check(
        _buildString((builder) {
          builder.element(
            'schema',
            namespaceUri: uriA,
            nest: () {
              builder.namespaceUri(null, '');
              builder.element('child');
            },
          );
        }, autoDeclareNamespaces: true),
      ).equals('<ns0:schema xmlns="" xmlns:ns0="$uriA"><child/></ns0:schema>');

      // Attributes do not block auto-declared default eviction in nest.
      check(
        _buildString((builder) {
          builder.element(
            'schema',
            namespaceUri: uriA,
            attributes: {'lang': 'en'},
            nest: () {
              builder.namespaceUri('xsd', uriA);
            },
          );
        }, autoDeclareNamespaces: true),
      ).equals('<xsd:schema xmlns:xsd="$uriA" lang="en"/>');

      // Attributes see post-nest element auto-declared prefix.
      check(
        _buildString((builder) {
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
        }, autoDeclareNamespaces: true),
      ).equals(
        '<outer xmlns:q="$uriA">'
        '<p:inner xmlns:q="$uriB" xmlns:p="$uriA" p:attr="1"/>'
        '</outer>',
      );

      // Avoids reserved xml/xmlns inline prefix.
      check(
        _buildString((builder) {
          builder.element(
            'root',
            nest: () {
              builder.attribute('xml:foo', '1', namespaceUri: uriA);
              builder.attribute('xmlns:bar', '2', namespaceUri: uriB);
            },
          );
        }, autoDeclareNamespaces: true),
      ).equals(
        '<root xmlns:ns0="$uriA" xmlns:ns1="$uriB" ns0:foo="1" ns1:bar="2"/>',
      );

      // Counter increments when ns0 is taken, reuses across sibling scopes,
      // does not reuse explicitly undeclared prefix on same element.
      check(
        _buildString((builder) {
          builder.element(
            'root',
            nest: () {
              builder.element(
                'first',
                namespaceUris: {'p': null, 'ns0': null},
                nest: () {
                  builder.attribute('p:attr', '1', namespaceUri: uriA);
                },
              );
              builder.element(
                'second',
                nest: () {
                  builder.attribute('attr', '2', namespaceUri: uriB);
                },
              );
            },
          );
        }, autoDeclareNamespaces: true),
      ).equals(
        '<root>'
        '<first xmlns:p="" xmlns:ns0="" xmlns:ns1="$uriA" ns1:attr="1"/>'
        '<second xmlns:ns0="$uriB" ns0:attr="2"/>'
        '</root>',
      );

      // Shadowed prefix count stays accurate across eviction.
      check(
        _buildString((builder) {
          builder.element(
            'outer',
            namespaceUris: {null: uriA},
            nest: () {
              builder.element(
                'undeclared',
                namespaceUris: {null: ''},
                nest: () {
                  builder.element(
                    'inner',
                    namespaceUri: uriA,
                    nest: () {
                      builder.namespaceUri(null, uriB);
                    },
                  );
                  builder.element('after', namespaceUri: uriA);
                },
              );
            },
          );
        }, autoDeclareNamespaces: true),
      ).equals(
        '<outer xmlns="$uriA">'
        '<undeclared xmlns="">'
        '<ns0:inner xmlns="$uriB" xmlns:ns0="$uriA"/>'
        '<after xmlns="$uriA"/>'
        '</undeclared>'
        '</outer>',
      );

      // Explicit default undeclaration in namespaceUris prevents pre-nest
      // auto-declare from claiming default xmlns; xmlns in attributes avoids
      // spurious auto-declare.
      check(
        _buildString((builder) {
          builder.element('el', namespaceUri: uriA, namespaceUris: {null: ''});
          builder.element(
            'p:root',
            namespaceUri: uriA,
            attributes: {'xmlns:p': uriA},
          );
        }, autoDeclareNamespaces: true),
      ).equals(
        '<ns0:el xmlns="" xmlns:ns0="$uriA"/>'
        '<p:root xmlns:p="$uriA"/>',
      );
    });
  });

  group('nesting XmlNode and raw xml', () {
    test('streams raw xml fragments, strips leading BOM, empty is no-op', () {
      check(
        _buildString((builder) {
          builder.xml('\uFEFF<?xml version="1.0"?><!DOCTYPE root><root/>');
        }),
      ).equals('<?xml version="1.0"?><!DOCTYPE root><root/>');

      check(
        _buildString((builder) {
          builder.element(
            'bookshelf',
            nest: () {
              builder.xml('');
              builder.xml('\uFEFF');
              // Empty and BOM-only xml() must not flush parent start tag.
              builder.attribute('count', '2');
              builder.xml(
                '\uFEFF<book lang="en"><title>XML &amp; Dart</title></book>',
              );
              builder.xml('<book><title>Second</title></book>');
            },
          );
        }),
      ).equals(
        '<bookshelf count="2">'
        '<book lang="en"><title>XML &amp; Dart</title></book>'
        '<book><title>Second</title></book>'
        '</bookshelf>',
      );

      // Custom entityMapping on xml().
      check(
        _buildString((builder) {
          builder.element(
            'root',
            nest: () {
              builder.xml(
                '<raw>&custom;</raw>',
                entityMapping: const XmlNullEntityMapping(),
              );
            },
          );
        }),
      ).equals('<root><raw>&amp;custom;</raw></root>');
    });

    test('xml rejects syntax errors, unclosed tags, and nested root-only nodes', () {
      final errBuilder = XmlEventBuilder.string(StringBuffer());
      check(() => errBuilder.xml('<a><b/>')).throws<XmlTagException>();
      check(() => errBuilder.xml('<unclosed')).throws<XmlParserException>();
      // Root-level fragments containing declaration/doctype inside an element.
      check(() => errBuilder.xml('<a><?xml version="1.0"?></a>'))
          .throws<StateError>();
      check(() => errBuilder.xml('<a><!DOCTYPE root></a>'))
          .throws<StateError>();
      // Sibling self-closing element followed by declaration at root is valid.
      errBuilder.xml('<a/><?xml version="1.0"?>');
      errBuilder.close();

      // Syntax error mid-fragment inside an open element throws XmlParserException.
      check(
        _buildString((builder) {
          builder.element(
            'root',
            nest: () {
              check(() => builder.xml('<ok/><bad'))
                  .throws<XmlParserException>();
            },
          );
        }),
      ).equals('<root><ok/></root>');

      // Declaration and doctype in xml() inside element throw StateError
      // before flushing parent start tag.
      check(
        _buildString((builder) {
          builder.element(
            'root',
            nest: () {
              check(() => builder.xml('<?xml version="1.0"?>'))
                  .throws<StateError>();
              check(() => builder.xml('<!DOCTYPE root>')).throws<StateError>();
              // Parent is still unflushed, so attribute succeeds.
              builder.attribute('ok', '1');
            },
          );
        }),
      ).equals('<root ok="1"/>');
    });

    test('streams nested XmlNode instances including fragments and attrs', () {
      const uriA = 'http://a.example.com/';
      const uriB = 'http://b.example.com/';
      final parsed = XmlDocument.parse(booksXml);
      final expectedBooks = parsed.rootElement.findElements('book').length;
      final fragment = XmlDocumentFragment([
        XmlText('hello '),
        XmlText('world'),
        XmlComment('note'),
        XmlCDATA('data'),
        XmlProcessing('pi', 'val'),
      ]);
      final output = _buildString((builder) {
        builder.element(
          'copy',
          namespaceUri: uriA,
          attributes: {'attr': 'initial'},
          nest: [
            XmlAttribute(const XmlName.namespace(name: 'q'), uriA),
            XmlAttribute(XmlName('attr'), '1'),
            fragment,
            parsed.rootElement.findElements('book'),
            () => builder.element(
              'p:preserved',
              namespaceUri: uriB,
              nest: [
                XmlAttribute(XmlName('p:a', namespaceUri: uriB), '1'),
                () => builder.namespaceUri('r', uriB),
              ],
            ),
            () => builder.element(
              'removed-raw',
              namespaceUris: {'p': uriA},
              nest: [
                XmlAttribute(XmlName('p:a'), '1'),
                () => builder.attribute('a', null, namespacePrefix: 'p'),
              ],
            ),
          ],
        );
      }, autoDeclareNamespaces: true);

      final result = XmlDocument.parse(output);
      assertDocumentTreeInvariants(result);
      check(result.rootElement.name.namespaceUri).equals(uriA);
      check(result.rootElement.name.prefix).equals('q');
      check(result.rootElement.getAttribute('attr')).equals('1');
      check(result.rootElement.findElements('book')).length
          .equals(expectedBooks);
      final preserved = result.rootElement.getElement(
        'preserved',
        namespaceUri: uriB,
      )!;
      check(preserved.name.prefix).equals('r');
      check(preserved.getAttribute('xmlns:p')).equals(uriB);
      check(preserved.getAttribute('a', namespaceUri: uriB)).equals('1');
      final removedRaw = result.rootElement.getElement('removed-raw')!;
      check(removedRaw.getAttribute('p:a')).isNull;

      // Nested XmlAttribute is snapshotted at insertion time (caller mutation
      // before flush must not alter the emitted attribute).
      final mutableAttr = XmlAttribute(XmlName('k'), 'initial');
      check(
        _buildString((builder) {
          builder.element(
            'snap',
            nest: [mutableAttr, () => mutableAttr.value = 'mutated'],
          );
        }),
      ).equals('<snap k="initial"/>');

      // Nested XmlElement preserves non-self-closing empty descendants,
      // namespace URIs, and repeated insertions.
      final nestedElement = XmlElement(
        XmlName('p:item', namespaceUri: uriA),
        [
          XmlAttribute(const XmlName.namespace(name: 'p'), uriA),
          XmlAttribute(XmlName('p:id', namespaceUri: uriA), '1'),
        ],
        [XmlElement(XmlName('empty'), [], [], false)],
      );
      final repeatedEvents = _buildEvents((builder) {
        builder.element('wrap', nest: [nestedElement, nestedElement]);
      });
      check(XmlEventEncoder().convert(repeatedEvents)).equals(
        '<wrap>'
        '<p:item xmlns:p="$uriA" p:id="1"><empty></empty></p:item>'
        '<p:item xmlns:p="$uriA" p:id="1"><empty></empty></p:item>'
        '</wrap>',
      );
      final firstItemStart = repeatedEvents[1] as XmlStartElementEvent;
      check(firstItemStart.namespaceUri).equals(uriA);
      check(firstItemStart.getAttributeNode('p:id')?.namespaceUri).equals(uriA);
      final firstItemEnd = repeatedEvents[4] as XmlEndElementEvent;
      check(firstItemEnd.namespaceUri).equals(uriA);
    });

    test('rejects invalid nested node types and malformed xmlns attribute', () {
      check(
        _buildString((builder) {
          check(() => builder.element('root', nest: XmlDocument()))
              .throws<ArgumentError>();
          check(() => builder.element('root', nest: XmlDeclaration()))
              .throws<ArgumentError>();
          check(() => builder.element('root', nest: XmlDoctype('root')))
              .throws<ArgumentError>();
          check(
            () => builder.element(
              'root',
              nest: XmlNamespace('p', 'http://a.example.com/'),
            ),
          ).throws<ArgumentError>();
          check(
            () => builder.element(
              'root',
              nest: XmlDocumentFragment([XmlDeclaration()]),
            ),
          ).throws<ArgumentError>();
          builder.element(
            'root',
            nest: () {
              check(
                () => builder.element(
                  'child',
                  nest: XmlAttribute(const XmlName.parts('xmlns:p'), 'uri'),
                ),
              ).throws<ArgumentError>();
            },
          );
        }),
      ).equals('<root></root>');
    });
  });

  group('state errors, validation, and lifecycle', () {
    test(
      'element validates arguments before running nest or flushing parent',
      () {
        var nestCalled = false;
        check(
          _buildString((builder) {
            builder.element(
              'outer',
              nest: () {
                check(
                  () => builder.element(
                    'el',
                    namespacePrefix: 'p',
                    namespaceUri: 'http://example.com/',
                    nest: () => nestCalled = true,
                  ),
                ).throws<ArgumentError>();
                check(
                  () => builder.element(
                    'el',
                    namespaceUri: '',
                    nest: () => nestCalled = true,
                  ),
                ).throws<ArgumentError>();
                check(
                  () => builder.element(
                    'el',
                    namespaceUri: 'http://www.w3.org/2000/xmlns/',
                    nest: () => nestCalled = true,
                  ),
                ).throws<ArgumentError>();
                check(
                  () => builder.element(
                    'el',
                    namespacePrefix: 'xmlns',
                    nest: () => nestCalled = true,
                  ),
                ).throws<ArgumentError>();
                // Parent was never flushed, so attribute still works.
                builder.attribute('clean', 'true');
              },
            );
          }, autoDeclareNamespaces: true),
        ).equals('<outer clean="true"/>');
        check(nestCalled).isFalse;
      },
    );

    test('declaration and doctype inside element throw StateError', () {
      check(
        _buildString((builder) {
          builder.element(
            'data',
            nest: () {
              check(builder.declaration).throws<StateError>();
              check(() => builder.doctype('note')).throws<StateError>();
              // Parent was not flushed before throwing.
              builder.attribute('ok', '1');
            },
          );
        }),
      ).equals('<data ok="1"/>');
    });

    test('rejects attribute and namespace declarations outside of element', () {
      final buffer = StringBuffer();
      final builder = XmlEventBuilder.string(buffer);
      check(() => builder.attribute('a', '1')).throws<StateError>();
      check(() => builder.attribute('a', null)).throws<StateError>();
      check(() => builder.attribute('xmlns:p', 'http://a.example.com/'))
          .throws<StateError>();
      check(() => builder.namespaceUri('p', 'http://a.example.com/'))
          .throws<StateError>();
      check(() => builder.namespaceUri(null, 'http://a.example.com/'))
          .throws<StateError>();
      if (hasAssertionsEnabled()) {
        check(() => builder.namespaceUri('http://foo.com/', 'uri'))
            .throws<AssertionError>();
      }
      builder.element(
        'root',
        nest: () {
          check(builder.close).throws<StateError>();
        },
      );
      builder.close();
      check(buffer.toString()).equals('<root/>');
    });

    test('rejects attributes and namespaces after child nodes are emitted', () {
      final buffer = StringBuffer();
      final builder = XmlEventBuilder.string(buffer);
      builder.element(
        'root',
        nest: () {
          builder.text('child');
          check(() => builder.attribute('a', '1')).throws<StateError>();
          check(() => builder.namespaceUri('p', 'http://a.example.com/'))
              .throws<StateError>();
          builder.element(
            'nested',
            nest: () {
              builder.comment('flushes nested');
              check(() => builder.attribute('b', '2')).throws<StateError>();
            },
          );
          builder.element(
            'nested-cdata',
            nest: () {
              builder.cdata('flushes');
              check(() => builder.attribute('c', '3')).throws<StateError>();
            },
          );
          builder.element(
            'nested-pi',
            nest: () {
              builder.processing('pi', 'flushes');
              check(() => builder.attribute('d', '4')).throws<StateError>();
            },
          );
        },
      );
      builder.close();

      final attrNodeBuffer = StringBuffer();
      final attrNodeBuilder = XmlEventBuilder.string(attrNodeBuffer);
      attrNodeBuilder.element(
        'root',
        nest: [
          XmlElement(XmlName('child')),
          () => check(
            () => attrNodeBuilder.element(
              'bad-ns',
              nest: [
                'text',
                XmlAttribute(const XmlName.namespace(name: 'p'), 'http://a/'),
              ],
            ),
          ).throws<StateError>(),
          () => check(
            () => attrNodeBuilder.element(
              'bad-attr',
              nest: ['text', XmlAttribute(XmlName('a'), '1')],
            ),
          ).throws<StateError>(),
        ],
      );
      attrNodeBuilder.close();
    });

    test('rejects writes after close', () {
      final buffer = StringBuffer();
      final builder = XmlEventBuilder.string(buffer);
      builder.element('root');
      builder.close();

      check(() => builder.text('x')).throws<StateError>();
      check(() => builder.cdata('x')).throws<StateError>();
      check(builder.declaration).throws<StateError>();
      check(() => builder.doctype('root')).throws<StateError>();
      // Closed check must take precedence over argument validation.
      check(() => builder.doctype('root', publicId: '-//Pub//EN'))
          .throws<StateError>();
      check(() => builder.processing('p', 'v')).throws<StateError>();
      check(() => builder.comment('c')).throws<StateError>();
      check(() => builder.element('x')).throws<StateError>();
      check(() => builder.element('x', namespacePrefix: 'p', namespaceUri: 'u'))
          .throws<StateError>();
      check(() => builder.attribute('a', '1')).throws<StateError>();
      check(() => builder.xml('<x/>')).throws<StateError>();
      check(() => builder.namespaceUri('p', 'http://a/')).throws<StateError>();
    });

    test(
      'unwinds element and namespace scope on mid-nest and mid-attr errors',
      () {
        const uriA = 'http://a.example.com/';
        const uriB = 'http://b.example.com/';
        check(
          _buildString((builder) {
            builder.element(
              'outer',
              namespaceUris: {'p': uriA},
              nest: () {
                check(
                  () => builder.element(
                    'bad-attr',
                    attributes: {'xmlns:q': uriB, 'xmlns:': uriA},
                  ),
                ).throws<ArgumentError>();
                check(
                  () => builder.element(
                    'bad-unflushed',
                    namespaceUris: {'p': uriB, 'leaked': uriB},
                    nest: () => throw StateError('boom'),
                  ),
                ).throws<StateError>();
                check(
                  () => builder.element(
                    'bad-flushed',
                    namespaceUris: {'p': uriB},
                    nest: () {
                      builder.text('flushed');
                      throw StateError('boom');
                    },
                  ),
                ).throws<StateError>();
                check(() => builder.element('x', namespacePrefix: 'leaked'))
                    .throws<ArgumentError>();
                builder.element('good', namespacePrefix: 'p');
                builder.element('byUri', namespaceUri: uriA);
              },
            );
          }),
        ).equals(
          '<outer xmlns:p="$uriA">'
          '<bad-flushed xmlns:p="$uriB">flushed'
          '<p:good/><p:byUri/>'
          '</outer>',
        );
      },
    );

    test('preserves flush state when downstream sink.add throws', () {
      // Transient failure while flushing start element, caught inside nest,
      // followed by another child retries the start element with its attributes.
      var failFirstStart = true;
      final retrySink = _ThrowingSink((event) {
        if (failFirstStart && event is XmlStartElementEvent) {
          failFirstStart = false;
          return true;
        }
        return false;
      });
      final retryBuilder = XmlEventBuilder(retrySink);
      retryBuilder.element(
        'root',
        attributes: {'a': '1'},
        nest: () {
          check(() => retryBuilder.text('first')).throws<StateError>();
          retryBuilder.attribute('b', '2');
          retryBuilder.text('second');
        },
      );
      retryBuilder.close();
      check(XmlEventEncoder().convert(retrySink.events))
          .equals('<root a="1" b="2">second</root>');

      // Transient failure while flushing start element, caught inside nest,
      // with no further children emits a balanced self-closing element rather
      // than a stray end tag.
      var failOnce = true;
      final emptySink = _ThrowingSink((event) {
        if (failOnce) {
          failOnce = false;
          return true;
        }
        return false;
      });
      final emptyBuilder = XmlEventBuilder(emptySink);
      emptyBuilder.element(
        'root',
        attributes: {'a': '1'},
        nest: () {
          check(() => emptyBuilder.text('boom')).throws<StateError>();
        },
      );
      emptyBuilder.close();
      check(XmlEventEncoder().convert(emptySink.events))
          .equals('<root a="1"/>');

      // Failure on child event after start element succeeded still closes the
      // already-emitted start element when caught inside nest.
      final childFailSink = _ThrowingSink(
        (event) => event is XmlTextEvent && event.value == 'boom',
      );
      final childFailBuilder = XmlEventBuilder(childFailSink);
      childFailBuilder.element(
        'root',
        attributes: {'a': '1'},
        nest: () {
          check(() => childFailBuilder.text('boom')).throws<StateError>();
          childFailBuilder.text('ok');
        },
      );
      childFailBuilder.close();
      check(XmlEventEncoder().convert(childFailSink.events))
          .equals('<root a="1">ok</root>');

      // Uncaught failure during start-element flush unwinds scope cleanly
      // without emitting a stray end tag.
      var failUncaught = true;
      final uncaughtSink = _ThrowingSink((event) {
        if (failUncaught) {
          failUncaught = false;
          return true;
        }
        return false;
      });
      final uncaughtBuilder = XmlEventBuilder(uncaughtSink);
      check(
        () => uncaughtBuilder.element(
          'failed',
          namespaceUris: {'p': 'http://a.example.com/'},
          nest: () => uncaughtBuilder.text('x'),
        ),
      ).throws<StateError>();
      uncaughtBuilder.element('recovered');
      uncaughtBuilder.close();
      check(XmlEventEncoder().convert(uncaughtSink.events))
          .equals('<recovered/>');
    });
  });
}
