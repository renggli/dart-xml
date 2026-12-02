import 'dart:collection';

import '../nodes/element.dart';
import '../nodes/node.dart';

/// Extension providing ancestor traversal on [XmlNode].
extension XmlAncestorsExtension on XmlNode {
  /// A lazy [Iterable] of the ancestors of this node in reverse document order.
  Iterable<XmlNode> get ancestors => XmlAncestorsIterable(this);

  /// A lazy [Iterable] of the ancestor [XmlElement] nodes of this node in
  /// reverse document order.
  Iterable<XmlElement> get ancestorElements =>
      ancestors.whereType<XmlElement>();
}

/// Iterable to walk over the ancestors of a node.
class XmlAncestorsIterable extends IterableBase<XmlNode> {
  new(this._start);

  final XmlNode _start;

  @override
  Iterator<XmlNode> get iterator => XmlAncestorsIterator(_start);
}

/// Iterator to walk over the ancestors of a node.
class XmlAncestorsIterator implements Iterator<XmlNode> {
  new(this._current);

  XmlNode? _current;

  @override
  XmlNode get current => _current!;

  @override
  bool moveNext() {
    if (_current != null) {
      _current = _current!.parent;
    }
    return _current != null;
  }
}
