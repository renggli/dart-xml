import 'dart:collection';

import '../nodes/element.dart';
import '../nodes/node.dart';
import 'parent.dart';

/// Extension providing preceding-node traversal on [XmlNode].
extension XmlPrecedingExtension on XmlNode {
  /// A lazy [Iterable] of the nodes preceding this node in document order.
  Iterable<XmlNode> get preceding => XmlPrecedingIterable(this);

  /// A lazy [Iterable] of the [XmlElement] nodes preceding this node in
  /// document order.
  Iterable<XmlElement> get precedingElements =>
      preceding.whereType<XmlElement>();
}

/// Iterable to walk over the precedents of a node.
class XmlPrecedingIterable extends IterableBase<XmlNode> {
  new(this._start);

  final XmlNode _start;

  @override
  Iterator<XmlNode> get iterator => XmlPrecedingIterator(_start);
}

/// Iterator to walk over the precedents of a node.
class XmlPrecedingIterator implements Iterator<XmlNode> {
  new(this._start) {
    _todo.add(_start.root);
  }

  final XmlNode _start;
  final List<XmlNode> _todo = [];
  XmlNode? _current;

  @override
  XmlNode get current => _current!;

  @override
  bool moveNext() {
    if (_todo.isEmpty) {
      _current = null;
      return false;
    } else {
      _current = _todo.removeLast();
      if (identical(_current, _start)) {
        _current = null;
        _todo.clear();
        return false;
      }
      final children = _current!.children;
      for (var i = children.length - 1; i >= 0; i--) {
        _todo.add(children[i]);
      }
      final attributes = _current!.attributes;
      for (var i = attributes.length - 1; i >= 0; i--) {
        _todo.add(attributes[i]);
      }
      return true;
    }
  }
}
