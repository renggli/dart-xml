import '../entities/entity_mapping.dart';
import '../nodes/attribute.dart';
import '../nodes/node.dart';
import '../visitors/pretty_writer.dart';
import '../visitors/writer.dart';
import 'has_visitor.dart';

/// Mixin to serialize XML to a [StringBuffer].
mixin XmlHasWriter implements XmlHasVisitor {
  /// Returns an XML string of this object.
  ///
  /// If [pretty] is set to `true` the output is nicely reformatted, otherwise
  /// the tree is emitted verbatim.
  ///
  /// The [entityMapping] defines how character entities are encoded into the
  /// resulting output.
  ///
  /// If [repairNamespaces] is `true`, in-scope namespaces are tracked, missing
  /// `xmlns` declarations (including `xmlns=""` undeclarations for no-namespace
  /// elements inside a default namespace) are synthesized on elements, and
  /// conflicting or unprefixed namespaced names receive non-conflicting
  /// prefixes during serialization.
  ///
  /// When [pretty] is `true`, elements with `xml:space="preserve"` automatically
  /// preserve whitespace (and `xml:space="default"` restores pretty formatting).
  ///
  /// The remaining options are used for pretty printing only:
  ///
  /// - The option [indent] defines the indention of nodes, by default nodes
  ///   are indented with 2 spaces.
  /// - The option [newLine] defines the printing of new lines, by default
  ///   the standard new-line `'\n'` character is used.
  /// - The option [level] customizes the initial indention level, by default
  ///   this is `0`.
  /// - If the predicate [preserveWhitespace] returns `true`, the whitespace
  ///   characters within the node and its children are preserved by switching
  ///   to non-pretty mode. By default all non-`xml:space="preserve"` whitespace
  ///   is normalized.
  /// - If the predicate [indentAttribute] returns `true`, the attribute
  ///   will begin on a new line. Has no effect within elements where
  ///   whitespace is preserved.
  /// - If the [sortAttributes] is provided, attributes are on-the-fly sorted
  ///   using the provided [Comparator].
  /// - If the predicate [spaceBeforeSelfClose] returns `true`, self-closing
  ///   elements will be closed with a space before the slash (`<example />`).
  ///
  String toXmlString({
    bool pretty = false,
    XmlEntityMapping? entityMapping,
    int? level,
    String? indent,
    String? newLine,
    bool Function(XmlNode)? preserveWhitespace,
    bool Function(XmlAttribute)? indentAttribute,
    Comparator<XmlAttribute>? sortAttributes,
    bool Function(XmlNode)? spaceBeforeSelfClose,
    bool repairNamespaces = false,
  }) {
    final buffer = StringBuffer();
    final writer = pretty
        ? XmlPrettyWriter(
            buffer,
            entityMapping: entityMapping,
            level: level,
            indent: indent,
            newLine: newLine,
            preserveWhitespace: preserveWhitespace,
            indentAttribute: indentAttribute,
            sortAttributes: sortAttributes,
            spaceBeforeSelfClose: spaceBeforeSelfClose,
            repairNamespaces: repairNamespaces,
          )
        : XmlWriter(
            buffer,
            entityMapping: entityMapping,
            repairNamespaces: repairNamespaces,
          );
    writer.visit(this);
    return buffer.toString();
  }

  @override
  String toString() => toXmlString();
}
