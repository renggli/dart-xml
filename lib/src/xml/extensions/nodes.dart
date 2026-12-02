import '../nodes/node.dart';

/// Extension providing direct child and attribute iteration on [XmlNode].
extension XmlNodesExtension on XmlNode {
  /// A lazy [Iterable] of the direct descendants of this [XmlNode]
  /// (attributes, children) in document order.
  Iterable<XmlNode> get nodes sync* {
    yield* attributes;
    yield* children;
  }
}
