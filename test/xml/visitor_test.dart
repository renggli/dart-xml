import 'package:checks/checks.dart';
import 'package:test/scaffolding.dart';
import 'package:xml/xml.dart';

void main() {
  group('normalizer', () {
    test('remove empty text', () {
      final element = XmlElement.tag(
        'element',
        children: [
          XmlText(''),
          XmlElement(XmlName('element1')),
          XmlText(''),
          XmlElement(XmlName('element2')),
          XmlText(''),
        ],
      );
      element.normalize();
      check(element.children.length).equals(2);
      check(element.toXmlString())
          .equals('<element><element1/><element2/></element>');
    });
    test('join adjacent text', () {
      final element = XmlElement.tag(
        'element',
        children: [XmlText('aaa'), XmlText('bbb'), XmlText('ccc')],
      );
      element.normalize();
      check(element.children.length).equals(1);
      check(element.toXmlString()).equals('<element>aaabbbccc</element>');
    });
    test('trim whitespace', () {
      final element = XmlElement.tag(
        'element',
        children: [XmlText(' a '), XmlText(' b ')],
      );
      element.normalize(trimAllWhitespace: true);
      check(element.children.length).equals(1);
      check(element.toXmlString()).equals('<element>a  b</element>');
    });
    test('selectively trim whitespace', () {
      final element = XmlElement.tag(
        'element',
        children: [
          XmlElement.tag('a', children: [XmlText(' 1 ')]),
          XmlElement.tag('b', children: [XmlText(' 2 ')]),
        ],
      );
      element.normalize(trimWhitespace: (node) => node.value == ' 2 ');
      check(element.toXmlString())
          .equals('<element><a> 1 </a><b>2</b></element>');
    });
    test('collapse whitespace', () {
      final element = XmlElement.tag(
        'element',
        children: [XmlText(' a '), XmlText(' b ')],
      );
      element.normalize(collapseAllWhitespace: true);
      check(element.children.length).equals(1);
      check(element.toXmlString()).equals('<element> a b </element>');
    });
    test('selectively collapse whitespace', () {
      final element = XmlElement.tag(
        'element',
        children: [
          XmlElement.tag('a', children: [XmlText('1  1')]),
          XmlElement.tag('b', children: [XmlText('2  2')]),
        ],
      );
      element.normalize(collapseWhitespace: (node) => node.value == '2  2');
      check(element.toXmlString())
          .equals('<element><a>1  1</a><b>2 2</b></element>');
    });
    test('normalize newlines', () {
      final element = XmlElement.tag(
        'element',
        children: [
          XmlElement.tag('xD', children: [XmlText('\r')]),
          XmlElement.tag('xD-xA', children: [XmlText('\r\n')]),
          XmlElement.tag('xD-x85', children: [XmlText('\r\u0085')]),
          XmlElement.tag('x85', children: [XmlText('\u0085')]),
          XmlElement.tag('x2028', children: [XmlText('\u2028')]),
        ],
      );
      element.normalize(normalizeAllNewline: true);
      check(element.children.map((child) => child.innerText))
          .every(Condition.it()..equals('\n'));
    });
    test('selectively normalize newlines', () {
      final element = XmlElement.tag(
        'element',
        children: [
          XmlElement.tag('xD', children: [XmlText('\r')]),
          XmlElement.tag('xD-xA', children: [XmlText('\r\n')]),
          XmlElement.tag('xD-x85', children: [XmlText('\r\u0085')]),
          XmlElement.tag('x85', children: [XmlText('\u0085')]),
          XmlElement.tag('x2028', children: [XmlText('\u2028')]),
        ],
      );
      element.normalize(normalizeNewline: (node) => node.value.length > 1);
      check(element.children.map((child) => child.innerText))
          .deepEquals(['\r', '\n', '\n', '\u0085', '\u2028']);
    });
    test(
      'preserve non-XML Unicode whitespace when trimming and collapsing',
      () {
        const spaces =
            '\u0085\u00A0\u1680\u2000\u2001\u2002\u2003\u2004'
            '\u2005\u2006\u2007\u2008\u2009\u200A\u2028\u2029'
            '\u202F\u205F\u3000\uFEFF';
        final element = XmlElement.tag(
          'root',
          children: [
            XmlText(' \t\r\n\u00A0hello \t\n\u2003world$spaces \r\n\t '),
          ],
        );
        element.normalize(trimAllWhitespace: true, collapseAllWhitespace: true);
        check(element.toXmlString())
            .equals('<root>\u00A0hello \u2003world$spaces</root>');
      },
    );
    test('document fragment', () {
      final fragment = XmlDocumentFragment([
        XmlText(''),
        XmlText('aaa'),
        XmlText(''),
        XmlElement(XmlName('element1')),
        XmlText(''),
        XmlText('bbb'),
        XmlText(''),
        XmlText('ccc'),
        XmlText(''),
        XmlElement(XmlName('element2')),
        XmlText(''),
        XmlText('ddd'),
        XmlText(''),
      ]);
      fragment.normalize();
      final element = XmlElement(XmlName('element'));
      element.children.add(fragment);
      check(element.children.length).equals(5);
      check(element.toXmlString())
          .equals('<element>aaa<element1/>bbbccc<element2/>ddd</element>');
    });
  });
  group('writer', () {
    final document = XmlDocument.parse(
      '<body>\n'
      '  <a>\tWhat&#xD; the  heck?\n</a>\n'
      '  <b>\tWhat&#xD; the  heck?\n</b>\n'
      '</body>',
    );
    test('default', () {
      final output = document.toXmlString();
      check(output).equals(
        '<body>\n'
        '  <a>\tWhat&#xD; the  heck?\n</a>\n'
        '  <b>\tWhat&#xD; the  heck?\n</b>\n'
        '</body>',
      );
    });
    test('pretty', () {
      final output = document.toXmlString(pretty: true);
      check(output).equals(
        '<body>\n'
        '  <a>What the heck?</a>\n'
        '  <b>What the heck?</b>\n'
        '</body>',
      );
    });
    test('indent', () {
      final output = document.toXmlString(pretty: true, indent: '\t');
      check(output).equals(
        '<body>\n'
        '\t<a>What the heck?</a>\n'
        '\t<b>What the heck?</b>\n'
        '</body>',
      );
    });
    test('newline', () {
      final output = document.toXmlString(pretty: true, newLine: '\r\n');
      check(output).equals(
        '<body>\r\n'
        '  <a>What the heck?</a>\r\n'
        '  <b>What the heck?</b>\r\n'
        '</body>',
      );
    });
    group('whitespace', () {
      test('preserve all', () {
        final output = document.toXmlString(
          pretty: true,
          preserveWhitespace: (node) => true,
        );
        check(output).equals(
          '<body>\n'
          '  <a>\tWhat&#xD; the  heck?\n</a>\n'
          '  <b>\tWhat&#xD; the  heck?\n</b>\n'
          '</body>',
        );
      });
      test('preserve some', () {
        final output = document.toXmlString(
          pretty: true,
          preserveWhitespace: (node) =>
              node is XmlElement && node.localName == 'b',
        );
        check(output).equals(
          '<body>\n'
          '  <a>What the heck?</a>\n'
          '  <b>\tWhat&#xD; the  heck?\n</b>\n'
          '</body>',
        );
      });
      test('preserve nested', () {
        final input = XmlDocument.parse(
          '<html><body>'
          '<p><b>bold</b>, <i>italic</i> and <b><i>both</i></b>.</p>'
          '</body></html>',
        );
        final output = input.toXmlString(
          pretty: true,
          preserveWhitespace: (node) =>
              node is XmlElement && node.localName == 'p',
        );
        check(output).equals(
          '<html>\n'
          '  <body>\n'
          '    <p><b>bold</b>, <i>italic</i> and <b><i>both</i></b>.</p>\n'
          '  </body>\n'
          '</html>',
        );
      });
      test('xml:space="preserve"', () {
        final input = XmlDocument.parse(
          '<html><body>'
          '<pre xml:space="preserve">  line 1\n  line 2\n</pre>'
          '</body></html>',
        );
        final output = input.toXmlString(pretty: true);
        check(output).equals(
          '<html>\n'
          '  <body>\n'
          '    <pre xml:space="preserve">  line 1\n  line 2\n</pre>\n'
          '  </body>\n'
          '</html>',
        );
      });
      test('xml:space="default" nested in preserve', () {
        final input = XmlDocument.parse(
          '<root xml:space="preserve">'
          '<raw>  keep  </raw>'
          '<pretty xml:space="default"><a>1</a><b>2</b></pretty>'
          '</root>',
        );
        final output = input.toXmlString(pretty: true);
        check(output).equals(
          '<root xml:space="preserve">'
          '<raw>  keep  </raw>'
          '<pretty xml:space="default">\n'
          '    <a>1</a>\n'
          '    <b>2</b>\n'
          '  </pretty>'
          '</root>',
        );
      });
      test('xml:space="default" deeply nested in preserve tracks level', () {
        final input = XmlDocument.parse(
          '<doc><root xml:space="preserve">'
          '<wrapper><pretty xml:space="default"><a>1</a><b>2</b></pretty></wrapper>'
          '</root></doc>',
        );
        check(input.toXmlString(pretty: true)).equals(
          '<doc>\n'
          '  <root xml:space="preserve">'
          '<wrapper><pretty xml:space="default">\n'
          '        <a>1</a>\n'
          '        <b>2</b>\n'
          '      </pretty></wrapper>'
          '</root>\n'
          '</doc>',
        );
      });
      test(
        'attributes respect preserveWhitespace and xml:space on same element',
        () {
          final preserved = XmlDocument.parse('<body a="1" b="2">text</body>');
          check(
            preserved.toXmlString(
              pretty: true,
              preserveWhitespace: (_) => true,
              indentAttribute: (_) => true,
            ),
          ).equals('<body a="1" b="2">text</body>');

          final restored = XmlDocument.parse(
            '<root xml:space="preserve">'
            '<pretty xml:space="default" a="1" b="2"><c/></pretty>'
            '</root>',
          );
          check(
            restored.toXmlString(pretty: true, indentAttribute: (_) => true),
          ).equals(
            '<root xml:space="preserve"><pretty\n'
            '    xml:space="default"\n'
            '    a="1"\n'
            '    b="2">\n'
            '    <c/>\n'
            '  </pretty></root>',
          );
        },
      );
      test('xml:space lookup supports xml namespace URI and precedence', () {
        const xmlUri = 'http://www.w3.org/XML/1998/namespace';
        final namespaced = XmlElement(
          XmlName('root'),
          [
            XmlAttribute(
              const XmlName.parts('space', namespaceUri: xmlUri),
              'preserve',
            ),
          ],
          [XmlText('  keep  ')],
        );
        check(namespaced.toXmlString(pretty: true))
            .equals('<root space="preserve">  keep  </root>');

        final withBoth = XmlElement(
          XmlName('root'),
          [
            XmlAttribute(
              const XmlName.parts('space', namespaceUri: xmlUri),
              'default',
            ),
            XmlAttribute(XmlName('xml:space'), 'preserve'),
          ],
          [XmlText('  keep  ')],
        );
        check(
          withBoth.toXmlString(pretty: true),
        ).equals('<root space="default" xml:space="preserve">  keep  </root>');
      });
      test('preserve non-XML Unicode spaces while pretty printing', () {
        const input = '<root>\u00A0שלום\u00A0עולם\u2003שלום\u00A0</root>';
        final document = XmlDocument.parse(input);
        check(document.toXmlString(pretty: true)).equals(input);
      });
      test('normalize XML whitespace without modifying Unicode spaces', () {
        const input = '<root>  שלום\u00A0   עולם\u2003  </root>';
        final document = XmlDocument.parse(input);
        check(document.toXmlString(pretty: true))
            .equals('<root>שלום\u00A0 עולם\u2003</root>');
      });
      test('format element-only trees without text normalization', () {
        final document = XmlDocument.parse(
          '<root><first/><second><third/></second></root>',
        );
        check(document.toXmlString(pretty: true)).equals(
          '<root>\n'
          '  <first/>\n'
          '  <second>\n'
          '    <third/>\n'
          '  </second>\n'
          '</root>',
        );
      });
      test(
        'preserve Unicode spaces across adjacent text and mixed content',
        () {
          final root = XmlElement.tag(
            'root',
            children: [
              XmlElement.tag('first'),
              XmlText(' \t\u00A0'),
              XmlText('\u2003\r\n '),
              XmlElement.tag('second'),
              XmlText(' \t\r\n '),
            ],
          );
          final original = root.toXmlString();
          check(
            root.toXmlString(pretty: true),
          ).equals('<root>\n  <first/>\n  \u00A0\u2003\n  <second/>\n</root>');
          check(root.toXmlString()).equals(original);
        },
      );
      test('retain all non-XML Unicode whitespace', () {
        const spaces =
            '\u0085\u00A0\u1680\u2000\u2001\u2002\u2003\u2004'
            '\u2005\u2006\u2007\u2008\u2009\u200A\u2028\u2029'
            '\u202F\u205F\u3000\uFEFF';
        final root = XmlElement.tag(
          'root',
          children: [XmlText(' \t\r\n$spaces \t\r\n')],
        );
        check(root.toXmlString(pretty: true)).equals('<root>$spaces</root>');
      });
      test('Unicode whitespace respects inherited xml:space and default', () {
        const input =
            '<root xml:space="preserve">'
            '<raw> \t\u00A0\u2003 \n</raw>'
            '<normal xml:space="default"> \t\u00A0\u2003 \n</normal>'
            '</root>';
        check(XmlDocument.parse(input).toXmlString(pretty: true)).equals(
          '<root xml:space="preserve">'
          '<raw> \t\u00A0\u2003 \n</raw>'
          '<normal xml:space="default">\u00A0\u2003</normal>'
          '</root>',
        );
      });
      test('normalize text', () {
        final input = XmlDocument([
          XmlElement.tag(
            'contents',
            children: [
              XmlText(' Hello '),
              XmlText('   '),
              XmlText(' World '),
              XmlText(' '),
            ],
          ),
        ]);
        final output = input.toXmlString(pretty: true);
        check(output).equals('<contents>Hello World</contents>');
      });
      test('normalize adjacent text without spaces', () {
        final input = XmlDocument([
          XmlElement.tag('contents', children: [XmlText('Hel'), XmlText('lo')]),
        ]);
        final output = input.toXmlString(pretty: true);
        check(output).equals('<contents>Hello</contents>');
      });
    });
    group('attributes', () {
      const input =
          '<body>'
          '<a a="1">AAA</a>'
          '<b a="1" b="2">BBB</b>'
          '<c a="1" b="2" c="3">CCC</c>'
          '</body>';
      final document = XmlDocument.parse(input);
      tearDown(
        () => check(
          because: 'Modified the original DOM.',
          document.toXmlString(),
        ).equals(input),
      );
      test('indent none', () {
        final output = document.toXmlString(
          pretty: true,
          indentAttribute: (node) => false,
        );
        check(output).equals(
          '<body>\n'
          '  <a a="1">AAA</a>\n'
          '  <b a="1" b="2">BBB</b>\n'
          '  <c a="1" b="2" c="3">CCC</c>\n'
          '</body>',
        );
      });
      test('indent all', () {
        final output = document.toXmlString(
          pretty: true,
          indentAttribute: (node) => true,
        );
        check(output).equals(
          '<body>\n'
          '  <a\n'
          '    a="1">AAA</a>\n'
          '  <b\n'
          '    a="1"\n'
          '    b="2">BBB</b>\n'
          '  <c\n'
          '    a="1"\n'
          '    b="2"\n'
          '    c="3">CCC</c>\n'
          '</body>',
        );
      });
      test('intend after first', () {
        final output = document.toXmlString(
          pretty: true,
          indentAttribute: (node) => node.parent!.attributes.first != node,
        );
        check(output).equals(
          '<body>\n'
          '  <a a="1">AAA</a>\n'
          '  <b a="1"\n'
          '    b="2">BBB</b>\n'
          '  <c a="1"\n'
          '    b="2"\n'
          '    c="3">CCC</c>\n'
          '</body>',
        );
      });
      test('indent when multiple', () {
        final output = document.toXmlString(
          pretty: true,
          indentAttribute: (node) => node.parent!.attributes.length > 1,
        );
        check(output).equals(
          '<body>\n'
          '  <a a="1">AAA</a>\n'
          '  <b\n'
          '    a="1"\n'
          '    b="2">BBB</b>\n'
          '  <c\n'
          '    a="1"\n'
          '    b="2"\n'
          '    c="3">CCC</c>\n'
          '</body>',
        );
      });
      test('indent every second', () {
        final output = document.toXmlString(
          pretty: true,
          indentAttribute: (node) {
            final index = node.parent!.attributes.indexOf(node);
            return index > 0 && index.isEven;
          },
        );
        check(output).equals(
          '<body>\n'
          '  <a a="1">AAA</a>\n'
          '  <b a="1" b="2">BBB</b>\n'
          '  <c a="1" b="2"\n'
          '    c="3">CCC</c>\n'
          '</body>',
        );
      });
      test('no indent in preserve mode', () {
        final output = document.toXmlString(
          pretty: true,
          preserveWhitespace: (node) => true,
          indentAttribute: (node) => true,
        );
        check(output).equals(
          '<body>'
          '<a a="1">AAA</a>'
          '<b a="1" b="2">BBB</b>'
          '<c a="1" b="2" c="3">CCC</c>'
          '</body>',
        );
      });
      test(
        'normalizeAttributes without sortAttributes returns original list',
        () {
          final buffer = StringBuffer();
          final writer = _TestPrettyWriter(buffer);
          final element = XmlElement(XmlName('foo'), [
            XmlAttribute(XmlName('a'), '1'),
          ]);
          check(
            identical(
              writer.testNormalizeAttributes(element.attributes),
              element.attributes,
            ),
          ).isTrue;
        },
      );
      test('sort reverse', () {
        final output = document.toXmlString(
          pretty: true,
          sortAttributes: (a, b) =>
              b.name.qualified.compareTo(a.name.qualified),
        );
        check(output).equals(
          '<body>\n'
          '  <a a="1">AAA</a>\n'
          '  <b b="2" a="1">BBB</b>\n'
          '  <c c="3" b="2" a="1">CCC</c>\n'
          '</body>',
        );
      });
      test('sort reverse in preserve mode', () {
        final output = document.toXmlString(
          pretty: true,
          preserveWhitespace: (n) => true,
          sortAttributes: (a, b) =>
              b.name.qualified.compareTo(a.name.qualified),
        );
        check(output).equals(
          '<body>'
          '<a a="1">AAA</a>'
          '<b b="2" a="1">BBB</b>'
          '<c c="3" b="2" a="1">CCC</c>'
          '</body>',
        );
      });
      test('insert space before self-closing', () {
        final element = XmlElement.tag(
          'base',
          children: [
            XmlElement(XmlName('simple')),
            XmlElement.tag(
              'with-attributes',
              attributes: [XmlAttribute(XmlName('attr'), 'val')],
            ),
            XmlElement(XmlName('do-not-add')),
          ],
        );

        final output = element.toXmlString(
          pretty: true,
          spaceBeforeSelfClose: (node) =>
              node is XmlElement && node.localName != 'do-not-add',
        );
        check(output).equals(
          '<base>\n'
          '  <simple />\n'
          '  <with-attributes attr="val" />\n'
          '  <do-not-add/>\n'
          '</base>',
        );
      });
    });
    group('namespaces', () {
      test('default', () {
        final namespace = XmlNamespace('prefix', 'http://uri.com');
        check(namespace.toXmlString()).equals('xmlns:prefix="http://uri.com"');
      });
      test('empty prefix', () {
        final namespace = XmlNamespace('', 'http://uri.com');
        check(namespace.toXmlString()).equals('xmlns="http://uri.com"');
      });
      test('namespace prefix', () {
        final namespace = XmlNamespace('xmlns', 'http://uri.com');
        check(namespace.toXmlString()).equals('xmlns:xmlns="http://uri.com"');
      });
      group('repair', () {
        test('element with prefix and namespaceUri', () {
          final element = XmlElement(
            const XmlName.parts(
              'child',
              prefix: 'p',
              namespaceUri: 'http://foo',
            ),
          );
          check(element.toXmlString()).equals('<p:child/>');
          check(element.toXmlString(repairNamespaces: true))
              .equals('<p:child xmlns:p="http://foo"/>');
        });
        test('element with default namespaceUri', () {
          final element = XmlElement(
            const XmlName.parts('child', namespaceUri: 'http://foo'),
          );
          check(element.toXmlString()).equals('<child/>');
          check(element.toXmlString(repairNamespaces: true))
              .equals('<child xmlns="http://foo"/>');
        });
        test('attribute with prefix and namespaceUri', () {
          final element = XmlElement(XmlName('root'), [
            XmlAttribute(
              const XmlName.parts(
                'attr',
                prefix: 'a',
                namespaceUri: 'http://bar',
              ),
              'value',
            ),
          ]);
          check(element.toXmlString(repairNamespaces: true))
              .equals('<root a:attr="value" xmlns:a="http://bar"/>');
        });
        test('nested elements share scope without duplicating declaration', () {
          final child = XmlElement(
            const XmlName.parts(
              'child',
              prefix: 'p',
              namespaceUri: 'http://foo',
            ),
          );
          final root = XmlElement(
            const XmlName.parts(
              'root',
              prefix: 'p',
              namespaceUri: 'http://foo',
            ),
            const [],
            [child],
          );
          check(root.toXmlString(repairNamespaces: true))
              .equals('<p:root xmlns:p="http://foo"><p:child/></p:root>');
        });
        test('nested element with new prefix', () {
          final child = XmlElement(
            const XmlName.parts(
              'child',
              prefix: 'c',
              namespaceUri: 'http://child',
            ),
          );
          final root = XmlElement(
            const XmlName.parts(
              'root',
              prefix: 'p',
              namespaceUri: 'http://root',
            ),
            const [],
            [child],
          );
          check(root.toXmlString(repairNamespaces: true)).equals(
            '<p:root xmlns:p="http://root">'
            '<c:child xmlns:c="http://child"/>'
            '</p:root>',
          );
        });
        test('preserves existing explicit xmlns declarations', () {
          final element = XmlElement(
            const XmlName.parts(
              'root',
              prefix: 'p',
              namespaceUri: 'http://foo',
            ),
            [
              XmlAttribute(
                const XmlName.parts('p', prefix: 'xmlns'),
                'http://foo',
              ),
            ],
          );
          check(element.toXmlString(repairNamespaces: true))
              .equals('<p:root xmlns:p="http://foo"/>');
        });
        test('preserves existing default xmlns declaration on children', () {
          final root = XmlElement(
            const XmlName.parts('root', namespaceUri: 'http://foo'),
            [XmlAttribute(const XmlName.parts('xmlns'), 'http://foo')],
            [
              XmlElement(
                const XmlName.parts('child', namespaceUri: 'http://foo'),
              ),
            ],
          );
          check(root.toXmlString(repairNamespaces: true))
              .equals('<root xmlns="http://foo"><child/></root>');
        });
        test('undeclares default namespace for no-namespace child', () {
          final root = XmlElement(
            const XmlName.parts('root', namespaceUri: 'http://foo'),
            const [],
            [
              XmlElement.tag('child', children: [XmlElement.tag('grandchild')]),
            ],
          );
          check(root.toXmlString(repairNamespaces: true)).equals(
            '<root xmlns="http://foo">'
            '<child xmlns=""><grandchild/></child>'
            '</root>',
          );
        });
        test('xml prefix does not synthesize declaration', () {
          final element = XmlElement(XmlName('root'), [
            XmlAttribute(
              const XmlName.parts(
                'space',
                prefix: 'xml',
                namespaceUri: 'http://www.w3.org/XML/1998/namespace',
              ),
              'preserve',
            ),
          ]);
          check(element.toXmlString(repairNamespaces: true))
              .equals('<root xml:space="preserve"/>');
        });
        test(
          'xml and xmlns element prefixes do not synthesize declarations',
          () {
            final xmlElement = XmlElement(
              const XmlName.parts(
                'foo',
                prefix: 'xml',
                namespaceUri: 'http://wrong',
              ),
            );
            check(xmlElement.toXmlString(repairNamespaces: true))
                .equals('<xml:foo/>');
            final xmlnsElement = XmlElement(
              const XmlName.parts(
                'foo',
                prefix: 'xmlns',
                namespaceUri: 'http://wrong',
              ),
            );
            check(xmlnsElement.toXmlString(repairNamespaces: true))
                .equals('<xmlns:foo/>');
          },
        );
        test('rewrites conflicting attribute prefix against element', () {
          final element = XmlElement(
            const XmlName.parts(
              'root',
              prefix: 'p',
              namespaceUri: 'http://foo',
            ),
            [
              XmlAttribute(
                const XmlName.parts(
                  'attr',
                  prefix: 'p',
                  namespaceUri: 'http://bar',
                ),
                'value',
              ),
            ],
          );
          final xml = element.toXmlString(repairNamespaces: true);
          check(xml).equals(
            '<p:root ns0:attr="value" xmlns:p="http://foo" xmlns:ns0="http://bar"/>',
          );
          final reparsed = XmlDocument.parse(xml).rootElement;
          check(reparsed.name.namespaceUri).equals('http://foo');
          check(reparsed.getAttribute('attr', namespaceUri: 'http://bar'))
              .equals('value');
          // Original DOM is untouched.
          check(element.attributes.single.name.qualified).equals('p:attr');
        });
        test(
          'rewrites conflicting attribute prefix against sibling attribute',
          () {
            final element = XmlElement(XmlName('root'), [
              XmlAttribute(
                const XmlName.parts(
                  'a',
                  prefix: 'p',
                  namespaceUri: 'http://one',
                ),
                '1',
              ),
              XmlAttribute(
                const XmlName.parts(
                  'b',
                  prefix: 'p',
                  namespaceUri: 'http://two',
                ),
                '2',
              ),
            ]);
            final xml = element.toXmlString(repairNamespaces: true);
            check(xml).equals(
              '<root p:a="1" ns0:b="2" xmlns:p="http://one" xmlns:ns0="http://two"/>',
            );
            final reparsed = XmlDocument.parse(xml).rootElement;
            check(reparsed.getAttribute('a', namespaceUri: 'http://one'))
                .equals('1');
            check(reparsed.getAttribute('b', namespaceUri: 'http://two'))
                .equals('2');
          },
        );
        test('rewrites element prefix conflicting with explicit xmlns', () {
          final element = XmlElement(
            const XmlName.parts(
              'root',
              prefix: 'p',
              namespaceUri: 'http://foo',
            ),
            [XmlAttribute(const XmlName.namespace(name: 'p'), 'http://other')],
            [XmlText('hi')],
          );
          check(element.toXmlString(repairNamespaces: true)).equals(
            '<ns0:root xmlns:p="http://other" xmlns:ns0="http://foo">hi</ns0:root>',
          );
          check(element.toXmlString(pretty: true, repairNamespaces: true))
              .equals(
                '<ns0:root xmlns:p="http://other" xmlns:ns0="http://foo">hi</ns0:root>',
              );
        });
        test('synthesizes prefix for unprefixed namespaced attribute', () {
          final element = XmlElement.tag('root')
            ..setAttribute('attr', 'val', namespaceUri: 'http://bar');
          final xml = element.toXmlString(repairNamespaces: true);
          check(xml).equals('<root ns0:attr="val" xmlns:ns0="http://bar"/>');
          final reparsed = XmlDocument.parse(xml).rootElement;
          check(reparsed.getAttribute('attr', namespaceUri: 'http://bar'))
              .equals('val');
        });
        test('preserves unprefixed attribute matching default namespace', () {
          final doc = XmlDocument.parse(
            '<html xmlns="http://www.w3.org/1999/xhtml"><body lang="en"/></html>',
          );
          check(doc.toXmlString(repairNamespaces: true)).equals(
            '<html xmlns="http://www.w3.org/1999/xhtml"><body lang="en"/></html>',
          );
        });
        test('reuses xml prefix for unprefixed attribute in xml namespace', () {
          final element = XmlElement.tag('root')
            ..setAttribute(
              'space',
              'preserve',
              namespaceUri: 'http://www.w3.org/XML/1998/namespace',
            );
          check(element.toXmlString(repairNamespaces: true))
              .equals('<root xml:space="preserve"/>');
        });
        test(
          'rewrites conflicting attribute prefix against inherited element',
          () {
            final root = XmlElement(
              XmlName('outer'),
              [XmlAttribute(const XmlName.namespace(name: 'p'), 'http://a')],
              [
                XmlElement(
                  const XmlName.parts(
                    'child',
                    prefix: 'p',
                    namespaceUri: 'http://a',
                  ),
                  [
                    XmlAttribute(
                      const XmlName.parts(
                        'attr',
                        prefix: 'p',
                        namespaceUri: 'http://b',
                      ),
                      '1',
                    ),
                  ],
                ),
              ],
            );
            final xml = root.toXmlString(repairNamespaces: true);
            check(xml).equals(
              '<outer xmlns:p="http://a">'
              '<p:child ns0:attr="1" xmlns:ns0="http://b"/>'
              '</outer>',
            );
            final reparsed = XmlDocument.parse(xml)
                .rootElement
                .firstElementChild!;
            check(reparsed.name.namespaceUri).equals('http://a');
            check(reparsed.getAttribute('attr', namespaceUri: 'http://b'))
                .equals('1');
          },
        );
        test('rewrites conflicting attribute prefix against inherited sibling attribute', () {
          final root = XmlElement(
            XmlName('outer'),
            [XmlAttribute(const XmlName.namespace(name: 'p'), 'http://a')],
            [
              XmlElement(XmlName('child'), [
                XmlAttribute(
                  const XmlName.parts(
                    'x',
                    prefix: 'p',
                    namespaceUri: 'http://a',
                  ),
                  '1',
                ),
                XmlAttribute(
                  const XmlName.parts(
                    'y',
                    prefix: 'p',
                    namespaceUri: 'http://b',
                  ),
                  '2',
                ),
              ]),
            ],
          );
          final xml = root.toXmlString(repairNamespaces: true);
          check(xml).equals(
            '<outer xmlns:p="http://a">'
            '<child p:x="1" ns0:y="2" xmlns:ns0="http://b"/>'
            '</outer>',
          );
          final reparsed = XmlDocument.parse(xml)
              .rootElement
              .firstElementChild!;
          check(reparsed.getAttribute('x', namespaceUri: 'http://a'))
              .equals('1');
          check(reparsed.getAttribute('y', namespaceUri: 'http://b'))
              .equals('2');
        });
        test('rewrites conflicting attribute prefix against reused inherited prefix', () {
          final root = XmlElement(
            XmlName('outer'),
            [XmlAttribute(const XmlName.namespace(name: 'p'), 'http://a')],
            [
              XmlElement(XmlName('child'), [
                XmlAttribute(
                  const XmlName.parts('x', namespaceUri: 'http://a'),
                  '1',
                ),
                XmlAttribute(
                  const XmlName.parts(
                    'y',
                    prefix: 'p',
                    namespaceUri: 'http://b',
                  ),
                  '2',
                ),
              ]),
            ],
          );
          final xml = root.toXmlString(repairNamespaces: true);
          check(xml).equals(
            '<outer xmlns:p="http://a">'
            '<child p:x="1" ns0:y="2" xmlns:ns0="http://b"/>'
            '</outer>',
          );
          final reparsed = XmlDocument.parse(xml)
              .rootElement
              .firstElementChild!;
          check(reparsed.getAttribute('x', namespaceUri: 'http://a'))
              .equals('1');
          check(reparsed.getAttribute('y', namespaceUri: 'http://b'))
              .equals('2');
        });
        test('guards reserved xml and xmlns namespace URIs', () {
          const xmlUri = 'http://www.w3.org/XML/1998/namespace';
          const xmlnsUri = 'http://www.w3.org/2000/xmlns/';
          final unprefixedXmlElem = XmlElement(
            const XmlName.parts('foo', namespaceUri: xmlUri),
            const [],
            [XmlText('hi')],
          );
          check(unprefixedXmlElem.toXmlString(repairNamespaces: true))
              .equals('<xml:foo>hi</xml:foo>');

          final prefixedXmlElem = XmlElement(
            const XmlName.parts('foo', prefix: 'p', namespaceUri: xmlUri),
          );
          check(prefixedXmlElem.toXmlString(repairNamespaces: true))
              .equals('<xml:foo/>');

          final prefixedXmlnsElem = XmlElement(
            const XmlName.parts('foo', prefix: 'p', namespaceUri: xmlnsUri),
          );
          check(prefixedXmlnsElem.toXmlString(repairNamespaces: true))
              .equals('<p:foo/>');

          final prefixedXmlAttr = XmlElement(XmlName('root'), [
            XmlAttribute(
              const XmlName.parts('space', prefix: 'p', namespaceUri: xmlUri),
              'preserve',
            ),
          ]);
          check(prefixedXmlAttr.toXmlString(repairNamespaces: true))
              .equals('<root xml:space="preserve"/>');
        });
        test('pretty printing with repairNamespaces', () {
          final child = XmlElement(
            const XmlName.parts(
              'child',
              prefix: 'p',
              namespaceUri: 'http://foo',
            ),
          );
          final root = XmlElement(
            const XmlName.parts(
              'root',
              prefix: 'p',
              namespaceUri: 'http://foo',
            ),
            const [],
            [child],
          );
          check(root.toXmlString(pretty: true, repairNamespaces: true)).equals(
            '<p:root xmlns:p="http://foo">\n'
            '  <p:child/>\n'
            '</p:root>',
          );
        });
        test('pretty printing with repairNamespaces and indentAttribute', () {
          final element = XmlElement(
            const XmlName.parts(
              'child',
              prefix: 'p',
              namespaceUri: 'http://foo',
            ),
            [XmlAttribute(XmlName('a'), '1')],
          );
          final xml = element.toXmlString(
            pretty: true,
            repairNamespaces: true,
            indentAttribute: (attr) => attr.parent!.attributes.first != attr,
          );
          check(xml).equals('<p:child a="1"\n  xmlns:p="http://foo"/>');
          // Original DOM is untouched.
          check(element.attributes.length).equals(1);
        });
        test('increments generated prefix when ns0 is already in scope', () {
          final element = XmlElement(
            const XmlName.parts(
              'root',
              prefix: 'ns0',
              namespaceUri: 'http://a',
            ),
            [
              XmlAttribute(
                const XmlName.parts('attr', namespaceUri: 'http://b'),
                '1',
              ),
            ],
          );
          final xml = element.toXmlString(repairNamespaces: true);
          check(xml).equals(
            '<ns0:root ns1:attr="1" xmlns:ns0="http://a" xmlns:ns1="http://b"/>',
          );
        });
      });
    });
    group('document fragment', () {
      test('default', () {
        final fragment = XmlDocumentFragment([
          XmlElement.tag('first'),
          XmlText('text'),
          XmlElement.tag('second'),
        ]);
        check(fragment.toXmlString()).equals('<first/>text<second/>');
      });
      test('pretty', () {
        final fragment = XmlDocumentFragment([
          XmlElement.tag('first'),
          XmlElement.tag('second'),
        ]);
        check(fragment.toXmlString(pretty: true)).equals('<first/>\n<second/>');
      });
      test('empty with positive level emits no leading indent', () {
        check(XmlDocumentFragment([]).toXmlString(pretty: true, level: 2))
            .equals('');
        check(
          XmlDocumentFragment([XmlText('  \n\t ')])
              .toXmlString(pretty: true, level: 2),
        ).equals('');
        check(XmlDocument([]).toXmlString(pretty: true, level: 2)).equals('');
      });
    });
  });
}

class _TestPrettyWriter extends XmlPrettyWriter {
  new(super.buffer);

  List<XmlAttribute> testNormalizeAttributes(List<XmlAttribute> attributes) =>
      normalizeAttributes(attributes);
}
