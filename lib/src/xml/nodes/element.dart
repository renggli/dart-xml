import '../enums/node_type.dart';
import '../mixins/has_attributes.dart';
import '../mixins/has_children.dart';
import '../mixins/has_name.dart';
import '../mixins/has_namespaces.dart';
import '../mixins/has_parent.dart';
import '../utils/name.dart';
import '../utils/node_list.dart';
import '../visitors/visitor.dart';
import 'attribute.dart';
import 'node.dart';

/// XML element node.
class XmlElement extends XmlNode
    with
        XmlHasName,
        XmlHasParent<XmlNode>,
        XmlHasNamespaces,
        XmlHasAttributes,
        XmlHasChildren<XmlNode> {
  /// Creates an element node with the provided [name], [attributes], and
  /// [children].
  new(
    this.name, [
    Iterable<XmlAttribute> attributes = const [],
    Iterable<XmlNode> children = const [],
    this.isSelfClosing = true,
  ]) {
    (this.attributes as XmlNodeList<XmlAttribute>).initialize(
      this,
      attributeNodeTypes,
    );
    this.attributes.addAll(attributes);
    (this.children as XmlNodeList<XmlNode>).initialize(
      this,
      elementChildrenNodeTypes,
    );
    this.children.addAll(children);
  }

  /// Creates an element with the qualified [name], and with optional
  /// [attributes] and [children].
  new tag(
    String qualifiedName, {
    String? namespaceUri,
    Iterable<XmlAttribute> attributes = const [],
    Iterable<XmlNode> children = const [],
    bool isSelfClosing = true,
  }) : this(
         XmlName(qualifiedName, namespaceUri: namespaceUri),
         attributes,
         children,
         isSelfClosing,
       );

  /// Whether the element should be self-closing when empty.
  bool isSelfClosing;

  @override
  final XmlName name;

  @override
  XmlNodeType get nodeType => XmlNodeType.ELEMENT;

  @override
  XmlElement copy() => XmlElement(
    name,
    attributes.map((each) => each.copy()),
    children.map((each) => each.copy()),
    isSelfClosing,
  );

  @override
  void accept(XmlVisitor visitor) => visitor.visitElement(this);
}
