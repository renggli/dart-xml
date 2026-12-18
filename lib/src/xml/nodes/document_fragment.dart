import '../../xml_events/converters/node_decoder.dart';
import '../../xml_events/iterable.dart';
import '../builder/node_builder.dart';
import '../entities/entity_mapping.dart';
import '../enums/node_type.dart';
import '../exceptions/attribute_exception.dart';
import '../exceptions/namespace_exception.dart';
import '../exceptions/parser_exception.dart';
import '../exceptions/tag_exception.dart';
import '../mixins/has_children.dart';
import '../utils/node_list.dart';
import '../visitors/visitor.dart';
import 'node.dart';

/// XML document fragment node.
class XmlDocumentFragment extends XmlNode with XmlHasChildren<XmlNode> {
  /// Parses an [XmlDocumentFragment] from the given [input] string.
  ///
  /// Throws an [XmlParserException] or [XmlTagException] if the input is
  /// invalid. Automatically strips a leading UTF-8 byte order mark (BOM) if
  /// present.
  ///
  /// If [validateNamespace] is `true`, validates that namespace prefixes are
  /// declared and throws an [XmlNamespaceException] otherwise. If
  /// [validateAttributes] is `true`, validates that attributes on each element
  /// are unique and throws an [XmlAttributeException] otherwise.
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
      validateNesting: true,
      validateNamespace: validateNamespace,
      validateAttributes: validateAttributes,
      withNamespace: true,
    );
    return XmlDocumentFragment(const XmlNodeDecoder().convertIterable(events));
  }

  /// Builds an [XmlDocumentFragment] using a [callback] with an
  /// [XmlNodeBuilder].
  factory build(void Function(XmlNodeBuilder builder) callback) {
    final builder = XmlNodeBuilder();
    callback(builder);
    return builder.buildFragment();
  }

  /// Creates a document fragment node with [children].
  new([Iterable<XmlNode> children = const []]) {
    (this.children as XmlNodeList<XmlNode>).initialize(
      this,
      documentChildrenNodeTypes,
    );
    this.children.addAll(children);
  }

  @override
  XmlNodeType get nodeType => XmlNodeType.DOCUMENT_FRAGMENT;

  @override
  XmlDocumentFragment copy() =>
      XmlDocumentFragment(children.map((each) => each.copy()));

  @override
  void accept(XmlVisitor visitor) => visitor.visitDocumentFragment(this);
}
