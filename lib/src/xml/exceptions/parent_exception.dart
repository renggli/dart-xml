import '../nodes/node.dart';
import 'exception.dart';

/// Exception thrown when the parent relationship between nodes is invalid.
final class XmlParentException extends XmlException {
  /// Creates a new [XmlParentException].
  new(super.message, {required this.node, this.parent});

  /// Ensures that [node] has a parent and returns that node.
  static XmlNode checkParent(XmlNode node) {
    final parent = node.parent;
    if (parent == null) {
      throw XmlParentException('Node has no parent', node: node);
    }
    return parent;
  }

  /// Ensures that [node] has no parent.
  static void checkNoParent(XmlNode node) {
    if (node.parent != null) {
      throw XmlParentException(
        'Node already has a parent, copy or remove it first',
        node: node,
        parent: node.parent,
      );
    }
  }

  /// Ensures that [node] has a matching parent.
  static void checkMatchingParent(XmlNode node, XmlNode parent) {
    if (node.parent != parent) {
      // If this exception is ever thrown, this is likely a bug in the internal
      // code of the library.
      throw XmlParentException(
        'Node already has a non-matching parent',
        node: node,
        parent: parent,
      );
    }
  }

  /// The node involved in the invalid parent relationship.
  final XmlNode node;

  /// The conflicting or unexpected parent node, or `null`.
  final XmlNode? parent;

  @override
  String toString() => 'XmlParentException: $message';
}
