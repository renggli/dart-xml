import '../enums/node_type.dart';
import '../exceptions/parent_exception.dart';
import '../exceptions/type_exception.dart';
import '../nodes/attribute.dart';
import '../nodes/element.dart';
import '../nodes/node.dart';
import 'sibling.dart';

/// Extension providing structural mutation methods on [XmlNode].
extension XmlMutatorExtension on XmlNode {
  /// Removes this node from its parent.
  ///
  /// Throws an [XmlParentException] if this node has no parent.
  void remove() => siblings.remove(this);

  /// Replaces this node with [other].
  ///
  /// Throws an [XmlParentException] if this node has no parent, or an
  /// [XmlNodeTypeException] if [other] is not a valid sibling.
  void replace(XmlNode other) {
    final siblings = this.siblings;
    if (this is XmlAttribute) {
      XmlNodeTypeException.checkValidType(other, attributeNodeTypes);
    }
    for (var i = 0; i < siblings.length; i++) {
      if (identical(siblings[i], this)) {
        siblings[i] = other;
        break;
      }
    }
  }

  /// Inserts [other] as a sibling directly before this node.
  ///
  /// Throws an [XmlParentException] if this node has no parent, or an
  /// [XmlNodeTypeException] if [other] is not a valid sibling.
  void before(XmlNode other) {
    final siblings = this.siblings;
    if (this is XmlAttribute) {
      XmlNodeTypeException.checkValidType(other, attributeNodeTypes);
    }
    final index = siblings.indexOf(this);
    if (index != -1) {
      siblings.insert(index, other);
    }
  }

  /// Inserts [other] as a sibling directly after this node.
  ///
  /// Throws an [XmlParentException] if this node has no parent, or an
  /// [XmlNodeTypeException] if [other] is not a valid sibling.
  void after(XmlNode other) {
    final siblings = this.siblings;
    if (this is XmlAttribute) {
      XmlNodeTypeException.checkValidType(other, attributeNodeTypes);
    }
    final index = siblings.indexOf(this);
    if (index != -1) {
      siblings.insert(index + 1, other);
    }
  }

  /// Wraps this node with [wrapper], replacing this node in its parent with
  /// [wrapper] and adding this node as a child of [wrapper].
  ///
  /// Throws an [XmlParentException] if this node has no parent or if [wrapper]
  /// is an ancestor of this node, or an [XmlNodeTypeException] if this node
  /// cannot be a child of [wrapper].
  void wrap(XmlElement wrapper) {
    final siblings = this.siblings;
    XmlNodeTypeException.checkValidType(this, elementChildrenNodeTypes);
    final index = siblings.indexOf(this);
    if (index != -1) {
      siblings[index] = wrapper;
      wrapper.children.add(this);
    }
  }

  /// Unwraps this node by replacing it with its children in its parent.
  ///
  /// Throws an [XmlParentException] if this node has no parent.
  void unwrap() {
    final siblings = this.siblings;
    final index = siblings.indexOf(this);
    if (index != -1) {
      if (children.isEmpty) {
        siblings.removeAt(index);
      } else {
        siblings.replaceRange(index, index + 1, children.toList());
      }
    }
  }
}

/// Extension providing element mutation methods on [XmlElement].
extension XmlElementMutatorExtension on XmlElement {
  /// Inserts [node] as the first child of this element.
  void prepend(XmlNode node) => children.insert(0, node);
}
