import 'package:meta/meta.dart';

import '../exceptions/parent_exception.dart';
import '../nodes/node.dart';

/// Parent interface for nodes.
mixin XmlParentBase {
  /// The parent node of this node, or `null` if there is none.
  XmlNode? get parent => null;

  /// Whether the node has a parent.
  bool get hasParent => false;

  /// Internal helper to attach a child to this parent, do not call directly.
  @internal
  void attachParent(covariant XmlNode parent) => _throwNoParent();

  /// Internal helper to detach a child from its parent, do not call directly.
  @internal
  void detachParent(covariant XmlNode parent) => _throwNoParent();

  /// Internal helper to throw an exception.
  void _throwNoParent() =>
      throw UnsupportedError('$this does not have a parent');
}

/// Mixin for nodes with a parent.
mixin XmlHasParent<T extends XmlNode> on XmlNode {
  T? _parent;

  @override
  T? get parent => _parent;

  @override
  bool get hasParent => _parent != null;

  @internal
  @override
  void attachParent(T parent) {
    XmlParentException.checkNoParent(this);
    _parent = parent;
  }

  @internal
  @override
  void detachParent(T parent) {
    XmlParentException.checkMatchingParent(this, parent);
    _parent = null;
  }
}
