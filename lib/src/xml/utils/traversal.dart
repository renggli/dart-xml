import 'package:meta/meta.dart';

import '../nodes/node.dart';

/// Pushes the children and attributes of [node] onto the traversal [stack], so
/// that popping from the end yields attributes before children, both in
/// document order.
///
/// Uses reverse-index loops to avoid allocating reversed-iterable wrappers for
/// every visited node.
@internal
void pushAttributesAndChildren(List<XmlNode> stack, XmlNode node) {
  final children = node.children;
  for (var i = children.length - 1; i >= 0; i--) {
    stack.add(children[i]);
  }
  final attributes = node.attributes;
  for (var i = attributes.length - 1; i >= 0; i--) {
    stack.add(attributes[i]);
  }
}
