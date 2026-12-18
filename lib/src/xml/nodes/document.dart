import '../../xml_events/converters/node_decoder.dart';
import '../../xml_events/iterable.dart';
import '../builder/node_builder.dart';
import '../entities/entity_mapping.dart';
import '../enums/node_type.dart';
import '../exceptions/attribute_exception.dart';
import '../exceptions/namespace_exception.dart';
import '../exceptions/parser_exception.dart';
import '../exceptions/tag_exception.dart';
import '../extensions/descendants.dart';
import '../mixins/has_children.dart';
import '../utils/node_list.dart';
import '../utils/token.dart';
import '../visitors/visitor.dart';
import 'declaration.dart';
import 'doctype.dart';
import 'element.dart';
import 'node.dart';

/// XML document node.
class XmlDocument extends XmlNode with XmlHasChildren<XmlNode> {
  /// Parses an [XmlDocument] from the given [input] string.
  ///
  /// Throws an [XmlParserException] or [XmlTagException] if the input is
  /// invalid. Automatically strips a leading UTF-8 byte order mark (BOM) if
  /// present.
  ///
  /// If [validateNamespace] is `true`, validates that namespace prefixes are
  /// declared and throws an [XmlNamespaceException] otherwise. If
  /// [validateAttributes] is `true`, validates that attributes on elements and
  /// declarations are unique and throws an [XmlAttributeException] otherwise.
  ///
  /// For example, the following code prints `Hello World`:
  ///
  /// ```dart
  /// final document = XmlDocument.parse('<?xml?><root message="Hello World" />');
  /// print(document.rootElement.getAttribute('message'));
  /// ```
  ///
  /// Note: It is the responsibility of the caller to provide a standard Dart
  /// [String] using the default UTF-16 encoding.
  factory parse(
    String input, {
    XmlEntityMapping? entityMapping,
    bool validateNamespace = false,
    bool validateAttributes = false,
  }) {
    final sanitizedInput = input.startsWith('\uFEFF')
        ? input.substring(1)
        : input;
    final events = XmlEventIterable(
      sanitizedInput,
      entityMapping: entityMapping,
      validateDocument: true,
      validateNesting: true,
      validateNamespace: validateNamespace,
      validateAttributes: validateAttributes,
      withNamespace: true,
    );
    return XmlDocument(const XmlNodeDecoder().convertIterable(events));
  }

  /// Builds an [XmlDocument] using a [callback] with an [XmlNodeBuilder].
  ///
  /// For example, the following code creates a document with a single root element
  /// and textual contents:
  ///
  /// ```dart
  /// final document = XmlDocument.build((builder) {
  ///   builder.declaration();
  ///   builder.element('root', nest: 'Hello World');
  /// });
  /// print(document.toXmlString());
  /// ```
  factory build(void Function(XmlNodeBuilder builder) callback) {
    final builder = XmlNodeBuilder();
    callback(builder);
    return builder.buildDocument();
  }

  /// Creates a document node with [children].
  new([Iterable<XmlNode> children = const []]) {
    (this.children as XmlNodeList<XmlNode>).initialize(
      this,
      documentChildrenNodeTypes,
    );
    this.children.addAll(children);
  }

  /// The [XmlDeclaration] element, or `null` if not defined.
  ///
  /// For example the following code prints `<?xml version="1.0"?>`:
  ///
  /// ```dart
  /// const xml = '<?xml version="1.0"?>'
  ///             '<shelf></shelf>';
  /// print(XmlDocument.parse(xml).declaration);
  /// ```
  XmlDeclaration? get declaration {
    for (final node in children) {
      if (node is XmlDeclaration) {
        return node;
      }
    }
    return null;
  }

  /// The [XmlDoctype] element, or `null` if not defined.
  ///
  /// For example, the following code prints `<!DOCTYPE html>`:
  ///
  /// ```dart
  /// const xml = '<!DOCTYPE html>'
  ///             '<html><body></body></html>';
  /// print(XmlDocument.parse(xml).doctypeElement);
  /// ```
  XmlDoctype? get doctypeElement {
    for (final node in children) {
      if (node is XmlDoctype) {
        return node;
      }
    }
    return null;
  }

  /// The root [XmlElement] of the document.
  ///
  /// Throws a [StateError] if the document has no such element.
  ///
  /// For example, the following code prints `<books />`:
  ///
  /// ```dart
  /// const xml = '<?xml version="1.0"?>'
  ///             '<books />';
  /// print(XmlDocument.parse(xml).rootElement);
  /// ```
  XmlElement get rootElement {
    for (final node in children) {
      if (node is XmlElement) {
        return node;
      }
    }
    throw StateError('Empty XML document');
  }

  /// Returns the first [XmlElement] with an ID matching [id], or `null` if not found.
  ///
  /// Checks attributes named `id`, `xml:id`, or attributes declared with type `ID`
  /// in the document type declaration's internal subset.
  ///
  /// For example:
  ///
  /// ```dart
  /// final document = XmlDocument.parse('<root><item xml:id="x1"/></root>');
  /// print(document.getElementById('x1')); // <item xml:id="x1"/>
  /// ```
  XmlElement? getElementById(String id) {
    final subset = doctypeElement?.internalSubset;
    final dtdIds = subset != null
        ? _parseDtdIdAttributes(subset)
        : const <String, Set<String>>{};
    for (final element in descendantElements) {
      final elementIdAttrs = dtdIds.isEmpty
          ? null
          : dtdIds[element.name.qualified];
      for (final attribute in element.attributes) {
        final qName = attribute.name.qualified;
        if (qName == 'id' ||
            qName == 'xml:id' ||
            (elementIdAttrs?.contains(qName) ?? false)) {
          if (attribute.value == id) {
            return element;
          }
        }
      }
    }
    return null;
  }

  @override
  XmlNodeType get nodeType => XmlNodeType.DOCUMENT;

  @override
  XmlDocument copy() => XmlDocument(children.map((each) => each.copy()));

  @override
  void accept(XmlVisitor visitor) => visitor.visitDocument(this);
}

/// Extracts `ID`-typed attributes declared in `<!ATTLIST>` entries of a DTD
/// internal [subset], mapping qualified element names to qualified attribute
/// names.
Map<String, Set<String>> _parseDtdIdAttributes(String subset) {
  final result = <String, Set<String>>{};
  Map<String, Set<String>>? seen;
  final length = subset.length;
  var index = 0;

  bool isSpace(int codeUnit) =>
      codeUnit == 0x20 ||
      codeUnit == 0x09 ||
      codeUnit == 0x0A ||
      codeUnit == 0x0D;

  void skipSpaces() {
    while (index < length && isSpace(subset.codeUnitAt(index))) {
      index++;
    }
  }

  void skipQuotedString() {
    final quote = subset.codeUnitAt(index);
    index++;
    while (index < length && subset.codeUnitAt(index) != quote) {
      index++;
    }
    if (index < length) index++;
  }

  String readToken() {
    final start = index;
    while (index < length) {
      final char = subset.codeUnitAt(index);
      if (isSpace(char) ||
          char == 0x3E /* > */ ||
          char == 0x28 /* ( */ ||
          char == 0x22 /* " */ ||
          char == 0x27 /* ' */ ) {
        break;
      }
      index++;
    }
    return subset.substring(start, index);
  }

  void skipParenthesized() {
    index++; // skip '('
    while (index < length && subset.codeUnitAt(index) != 0x29 /* ) */ ) {
      index++;
    }
    if (index < length) index++;
  }

  while (index < length) {
    final char = subset.codeUnitAt(index);
    if (char == 0x22 /* " */ || char == 0x27 /* ' */ ) {
      skipQuotedString();
    } else if (char == 0x3C /* < */ ) {
      if (subset.startsWith(XmlToken.openComment, index)) {
        final end = subset.indexOf(
          XmlToken.closeComment,
          index + XmlToken.openComment.length,
        );
        index = end == -1 ? length : end + XmlToken.closeComment.length;
      } else if (subset.startsWith(XmlToken.openProcessing, index)) {
        final end = subset.indexOf(
          XmlToken.closeProcessing,
          index + XmlToken.openProcessing.length,
        );
        index = end == -1 ? length : end + XmlToken.closeProcessing.length;
      } else if (subset.startsWith(XmlToken.doctypeAttlistDecl, index) &&
          index + XmlToken.doctypeAttlistDecl.length < length &&
          isSpace(
            subset.codeUnitAt(index + XmlToken.doctypeAttlistDecl.length),
          )) {
        index += XmlToken.doctypeAttlistDecl.length;
        skipSpaces();
        final elementName = readToken();
        if (elementName.isEmpty) continue;
        final seenAttrs = (seen ??= {}).putIfAbsent(elementName, () => {});
        while (index < length) {
          skipSpaces();
          if (index >= length) break;
          if (subset.codeUnitAt(index) == 0x3E /* > */ ) {
            index++;
            break;
          }
          final attrName = readToken();
          if (attrName.isEmpty) {
            index++;
            continue;
          }
          skipSpaces();
          if (index >= length) break;
          String? attrType;
          if (subset.codeUnitAt(index) == 0x28 /* ( */ ) {
            skipParenthesized();
          } else {
            attrType = readToken();
            if (attrType == 'NOTATION') {
              skipSpaces();
              if (index < length && subset.codeUnitAt(index) == 0x28 /* ( */ ) {
                skipParenthesized();
              }
            }
          }
          skipSpaces();
          if (index < length) {
            final next = subset.codeUnitAt(index);
            if (next == 0x23 /* # */ ) {
              final keyword = readToken();
              if (keyword == '#FIXED') {
                skipSpaces();
                if (index < length &&
                    (subset.codeUnitAt(index) == 0x22 ||
                        subset.codeUnitAt(index) == 0x27)) {
                  skipQuotedString();
                }
              }
            } else if (next == 0x22 /* " */ || next == 0x27 /* ' */ ) {
              skipQuotedString();
            }
          }
          if (seenAttrs.add(attrName) && attrType == 'ID') {
            result.putIfAbsent(elementName, () => {}).add(attrName);
          }
        }
      } else {
        index++;
      }
    } else {
      index++;
    }
  }
  return result;
}
