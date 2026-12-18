import '../nodes/attribute.dart';
import '../nodes/element.dart';
import '../nodes/node.dart';
import '../utils/name.dart';
import 'attribute_table.dart';

/// Mutable state for an [XmlElement] currently being constructed.
class ElementState {
  AttributeTable? _attributes;
  List<XmlNode>? _children;

  /// The regular (non-`xmlns`) attributes of this element, allocated lazily on
  /// first access.
  AttributeTable get attributes => _attributes ??= AttributeTable();

  /// The child nodes collected for this element, allocated lazily on first
  /// access so leaf elements allocate no list.
  List<XmlNode> get children => _children ??= [];

  /// Deferred regular attributes supplied via `element(..., attributes: ...)`.
  ///
  /// Resolution is deferred until after `nest` executes so that:
  /// - attributes resolve against namespaces declared imperatively inside
  ///   `nest` (e.g. `builder.namespaceUri(...)`),
  /// - namespaces referenced only by `attributes:` do not get marked as used
  ///   if `nest` overrides or removes them, and
  /// - pre-declared `autoDeclareNamespaces` bindings are not falsely marked as
  ///   used before `nest` has a chance to evict them.
  List<(String, String)>? pendingAttributes;

  /// Attribute mutations recorded while executing `nest` whenever
  /// [pendingAttributes] is non-empty.
  ///
  /// Replayed after [pendingAttributes] are resolved into [attributes] so that
  /// `attributes:` insertion order is preserved while `nest` calls still
  /// override or remove those entries as expected.
  List<void Function(AttributeTable)>? attributeOps;

  /// Copies of raw regular [XmlAttribute] nodes inserted via `nest`.
  ///
  /// Tracked so that any surviving inserted attributes mark their matching
  /// in-scope namespace bindings as used once all declarations in `nest` have
  /// completed (keeping `optimizeNamespaces` accurate).
  List<XmlAttribute>? insertedAttributes;

  /// Sets [attribute] immediately, or queues it for replay after
  /// [pendingAttributes] are resolved.
  ///
  /// Avoids closure allocation on the fast path when [pendingAttributes] is
  /// `null`.
  void setAttribute(XmlAttribute attribute) {
    if (pendingAttributes != null) {
      (attributeOps ??= []).add((table) => table.set(attribute));
    } else {
      attributes.set(attribute);
    }
  }

  /// Applies an attribute mutation immediately, or queues it for replay after
  /// [pendingAttributes] are resolved.
  ///
  /// Queueing only happens when [pendingAttributes] is non-null, ensuring
  /// `nest` mutations always see and override the deferred initial attributes
  /// in their original map position.
  void applyAttribute(void Function(AttributeTable table) action) {
    if (pendingAttributes != null) {
      (attributeOps ??= []).add(action);
    } else {
      action(attributes);
    }
  }

  /// Releases all attribute tracking structures once a streaming element's
  /// opening tag has been flushed.
  void clearAttributes() {
    _attributes = null;
    pendingAttributes = null;
    attributeOps = null;
    insertedAttributes = null;
  }

  /// Returns all attributes of this element with [namespaceAttributes]
  /// preceding regular [attributes], avoiding a `followedBy` wrapper whenever
  /// either side is empty.
  Iterable<XmlAttribute> allAttributes(List<XmlAttribute> namespaceAttributes) {
    final table = _attributes;
    if (table == null || table.isEmpty) {
      return namespaceAttributes;
    }
    if (namespaceAttributes.isEmpty) {
      return table.values;
    }
    return namespaceAttributes.followedBy(table.values);
  }

  /// Builds the resulting [XmlElement] with [namespaceAttributes] always
  /// emitted before regular [attributes].
  XmlElement build(
    XmlName name,
    List<XmlAttribute> namespaceAttributes, {
    required bool isSelfClosing,
  }) => XmlElement(
    name,
    allAttributes(namespaceAttributes),
    _children ?? const [],
    isSelfClosing,
  );
}
