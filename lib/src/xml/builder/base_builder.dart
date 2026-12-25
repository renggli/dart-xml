import '../entities/entity_mapping.dart';
import '../enums/attribute_type.dart';
import '../exceptions/parser_exception.dart';
import '../exceptions/type_exception.dart';
import '../nodes/attribute.dart';
import '../nodes/cdata.dart';
import '../nodes/comment.dart';
import '../nodes/declaration.dart';
import '../nodes/doctype.dart';
import '../nodes/element.dart';
import '../nodes/node.dart';
import '../nodes/processing.dart';
import '../nodes/text.dart';

/// Abstract interface for builders that construct XML content (either as an
/// in-memory DOM tree or as a stream of XML events).
abstract class XmlBaseBuilder {
  /// Constructs an [XmlBaseBuilder].
  ///
  /// If [autoDeclareNamespaces] is `true`, undeclared namespace URIs are
  /// automatically declared on the enclosing element instead of throwing
  /// an [ArgumentError].
  new({this.autoDeclareNamespaces = false});

  /// Whether undeclared namespace URIs are automatically declared on the
  /// enclosing element.
  final bool autoDeclareNamespaces;

  /// Adds an [XmlText] node with the provided [text].
  ///
  /// For example, to generate the text `Hello World` one would write:
  ///
  /// ```dart
  /// builder.text('Hello World');
  /// ```
  void text(Object text);

  /// Adds an [XmlCDATA] node with the provided [text].
  ///
  /// For example, to generate an XML CDATA element `<![CDATA[Hello World]]>`
  /// one would write:
  ///
  /// ```dart
  /// builder.cdata('Hello World');
  /// ```
  void cdata(Object text);

  /// Adds an [XmlDeclaration] node.
  ///
  /// Declarations are only valid at the document root; calling this inside an
  /// element throws an [XmlNodeTypeException] in DOM builders or a [StateError]
  /// in streaming builders.
  ///
  /// For example, to generate an XML declaration `<?xml version="1.0"
  /// encoding="utf-8"?>` one would write:
  ///
  /// ```dart
  /// builder.declaration(encoding: 'UTF-8');
  /// ```
  void declaration({
    String version = '1.0',
    String? encoding,
    bool? standalone,
    Map<String, String> attributes = const {},
  });

  /// Adds an [XmlDoctype] node.
  ///
  /// Document type declarations are only valid at the document root; calling
  /// this inside an element throws an [XmlNodeTypeException] in DOM builders or
  /// a [StateError] in streaming builders. Throws an [ArgumentError] if
  /// [publicId] is provided without [systemId].
  ///
  /// For example, to generate an XML doctype element `<!DOCTYPE note SYSTEM
  /// "note.dtd">` one would write:
  ///
  /// ```dart
  /// builder.doctype('note', systemId: 'note.dtd');
  /// ```
  void doctype(
    String name, {
    String? publicId,
    String? systemId,
    String? internalSubset,
  });

  /// Adds an [XmlProcessing] node with the provided [target] and [text].
  ///
  /// For example, to generate an XML processing element `<?xml-stylesheet
  /// href="/style.css"?>` one would write:
  ///
  /// ```dart
  /// builder.processing('xml-stylesheet', 'href="/style.css"');
  /// ```
  void processing(String target, Object text);

  /// Adds an [XmlComment] node with the provided [text].
  ///
  /// For example, to generate an XML comment `<!--Hello World-->` one would
  /// write:
  ///
  /// ```dart
  /// builder.comment('Hello World');
  /// ```
  void comment(Object text);

  /// Adds an [XmlElement] node with the provided tag [name].
  ///
  /// For the namespace either a [namespacePrefix] or a [namespaceUri] can be
  /// provided, but not both. If neither is provided and [name] contains an
  /// inline prefix (`prefix:local`), that prefix is resolved against in-scope
  /// bindings (including the built-in `xml` namespace). When
  /// [autoDeclareNamespaces] is `true`, an undeclared [namespaceUri] is
  /// automatically declared on the element.
  ///
  /// If a map of [namespaceUris] is provided the prefix-uri pairs are added to
  /// the element declaration, see [XmlBaseBuilder.namespaceUri] for details.
  ///
  /// If a map of [attributes] is provided the name-value pairs are added to the
  /// element declaration, see [XmlBaseBuilder.attribute] for details. Namespace
  /// declarations (`xmlns` / `xmlns:*`) in [attributes] take effect before
  /// [nest] runs; regular attributes in [attributes] are resolved against all
  /// namespaces declared on the element (including those declared in [nest])
  /// while preserving insertion order and allowing [nest] to override or remove
  /// them. Emitted `xmlns` declarations always precede regular attributes.
  ///
  /// Finally, [nest] is used to further customize the element and to add its
  /// children. Typically this is a [Function] that defines elements using the
  /// builder object. For convenience `nest` can also be a valid [XmlNode],
  /// a string, or another common object that will be converted to a string and
  /// added as a text node.
  ///
  /// For example, to generate an XML element with the tag _message_ and the
  /// contained text _Hello World_ one would write:
  ///
  /// ```dart
  /// builder.element('message', nest: 'Hello World');
  /// ```
  ///
  /// To add multiple child elements one would use:
  ///
  /// ```dart
  /// builder.element('message', nest: () {
  ///   builder..text('Hello World')
  ///          ..element('break');
  /// });
  /// ```
  void element(
    String name, {
    String? namespaceUri,
    String? namespacePrefix,
    Map<String?, String?> namespaceUris = const {},
    Map<String, String> attributes = const {},
    bool isSelfClosing = true,
    Object? nest,
    @Deprecated('Use `namespaceUri` instead') String? namespace,
    @Deprecated('Use `namespaceUris` instead (prefix to uri)')
    Map<String, String?>? namespaces,
  });

  /// Adds an [XmlAttribute] node with the provided [name] and [value].
  ///
  /// Throws a [StateError] if called outside of an element (or, in streaming
  /// builders, after child nodes have already been emitted).
  ///
  /// If [value] is `null`, any existing attribute with the resolved name is
  /// removed without declaring or marking namespaces as used.
  ///
  /// When neither [namespacePrefix] nor [namespaceUri] is provided and [name]
  /// is `xmlns` or `xmlns:*`, the call delegates to [namespaceUri] (and throws
  /// an [ArgumentError] if [value] is `null`). Throws an [ArgumentError] if a
  /// resolved regular attribute would have a reserved namespace declaration
  /// name (`xmlns` or `xmlns:*`) or attempts to remove a namespace declaration.
  ///
  /// For the namespace either a [namespacePrefix] or a [namespaceUri] can be
  /// provided, but not both. If neither is provided and [name] contains an
  /// inline prefix (`prefix:local`), that prefix is resolved against in-scope
  /// bindings (including the built-in `xml` namespace). When
  /// [autoDeclareNamespaces] is `true`, an undeclared [namespaceUri] is
  /// automatically declared on the enclosing element.
  ///
  /// To generate an element with the tag _message_ and the
  /// attribute _lang="en"_ one would write:
  ///
  /// ```dart
  /// builder.element('message', nest: () {
  ///   builder.attribute('lang', 'en');
  /// });
  /// ```
  void attribute(
    String name,
    Object? value, {
    String? namespaceUri,
    String? namespacePrefix,
    XmlAttributeType? attributeType,
    @Deprecated('Use `namespaceUri` instead') String? namespace,
  });

  /// Adds a raw XML string.
  ///
  /// Throws an [XmlParserException] if the input is invalid, and an
  /// [XmlNodeTypeException] (in DOM builders) or [StateError] (in streaming
  /// builders) if the fragment contains a declaration or doctype while inside
  /// an element.
  ///
  /// To generate a bookshelf element with two predefined book elements, one
  /// would write:
  ///
  /// ```dart
  /// builder.element('bookshelf', nest: () {
  ///   builder.xml('<book><title>Growing a Language</title></book>');
  ///   builder.xml('<book><title>Learning XML</title></book>');
  /// });
  /// ```
  void xml(String input, {XmlEntityMapping? entityMapping});

  /// Binds a namespace [prefix] to the provided [uri].
  ///
  /// The [prefix] can be `null` or empty to declare a default namespace. The
  /// [uri] can be `null` or empty to undeclare a namespace. Throws a
  /// [StateError] if called outside of an element (or, in streaming builders,
  /// after child nodes have already been emitted), or an [ArgumentError] if
  /// the [prefix] or [uri] is invalid or conflicts with an existing
  /// declaration on the same element.
  ///
  /// Namespace declarations inside an element's `nest` callback should be
  /// called before adding child elements or attributes that depend on them, as
  /// children and attributes added in `nest` resolve namespaces against the
  /// bindings currently in scope.
  ///
  /// For example, to bind the `xsd` prefix:
  ///
  /// ```dart
  /// builder.element('schema', nest: () {
  ///   builder.namespaceUri('xsd', 'http://www.w3.org/2001/XMLSchema');
  /// });
  /// ```
  void namespaceUri(String? prefix, String? uri);

  /// Binds a namespace [prefix] to the provided [uri].
  ///
  /// The [prefix] can be omitted to declare a default namespace. Throws a
  /// [StateError] if called outside of an element, or an [ArgumentError] if the
  /// [prefix] or [uri] is invalid or conflicts with an existing declaration.
  ///
  /// For example, to bind the `xsd` prefix:
  ///
  /// ```dart
  /// builder.element('schema', nest: () {
  ///   builder.namespace('http://www.w3.org/2001/XMLSchema', 'xsd');
  /// });
  /// ```
  @Deprecated('Use `namespaceUri` instead')
  void namespace(String uri, [String? prefix]) {
    namespaceUri(prefix, uri);
  }
}
