import 'dart:collection';

import '../nodes/element.dart';
import '../nodes/node.dart';
import '../utils/traversal.dart';

/// Extension providing descendant traversal on [XmlNode].
extension XmlDescendantsExtension on XmlNode {
  /// A lazy [Iterable] of the descendants of this node in document order.
  Iterable<XmlNode> get descendants => XmlDescendantsIterable(this);

  /// A lazy [Iterable] of the descendant [XmlElement] nodes of this node in
  /// document order.
  Iterable<XmlElement> get descendantElements =>
      descendants.whereType<XmlElement>();
}

/// Iterable to walk over the descendants of a node.
class XmlDescendantsIterable extends IterableBase<XmlNode> {
  new(this._start);

  final XmlNode _start;

  @override
  Iterator<XmlNode> get iterator => XmlDescendantsIterator(_start);
}

/// Iterator to walk over the descendants of a node.
class XmlDescendantsIterator implements Iterator<XmlNode> {
  new(XmlNode start) {
    pushAttributesAndChildren(_todo, start);
  }

  final List<XmlNode> _todo = [];
  late XmlNode _current;

  @override
  XmlNode get current => _current;

  @override
  bool moveNext() {
    if (_todo.isEmpty) {
      return false;
    } else {
      _current = _todo.removeLast();
      pushAttributesAndChildren(_todo, _current);
      return true;
    }
  }
}
