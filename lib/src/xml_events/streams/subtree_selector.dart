import 'dart:convert' show ChunkedConversionSink;

import '../../xml/exceptions/tag_exception.dart';
import '../event.dart';
import '../events/end_element.dart';
import '../events/start_element.dart';
import '../utils/list_converter.dart';

/// Extension to select matching XML subtrees from a stream of [XmlEvent] lists.
extension XmlSubtreeSelectorExtension on Stream<List<XmlEvent>> {
  /// Filters the event sequences that form sub-trees for which [predicate]
  /// returns `true`.
  Stream<List<XmlEvent>> selectSubtreeEvents(
    bool Function(XmlStartElementEvent) predicate,
  ) => transform(XmlSubtreeSelector(predicate));
}

/// A converter that selects [XmlEvent] objects that are part of a sub-tree
/// started by an [XmlStartElementEvent] satisfying the provided predicate.
class XmlSubtreeSelector extends XmlListConverter<XmlEvent, XmlEvent> {
  /// Creates a converter that selects sub-tree events matching [predicate].
  const new(this.predicate);

  /// Predicate matching the root start-element event of each selected subtree.
  final bool Function(XmlStartElementEvent) predicate;

  @override
  ChunkedConversionSink<List<XmlEvent>> startChunkedConversion(
    Sink<List<XmlEvent>> sink,
  ) => _XmlSubtreeSelectorSink(sink, predicate);
}

class _XmlSubtreeSelectorSink implements ChunkedConversionSink<List<XmlEvent>> {
  new(this.sink, this.predicate);

  final Sink<List<XmlEvent>> sink;

  /// Predicate matching the root start-element event of each selected subtree.
  final bool Function(XmlStartElementEvent) predicate;
  final List<XmlStartElementEvent> stack = [];

  @override
  void add(List<XmlEvent> chunk) {
    final result = <XmlEvent>[];
    for (final event in chunk) {
      if (stack.isEmpty) {
        if (event is XmlStartElementEvent && predicate(event)) {
          if (!event.isSelfClosing) {
            stack.add(event);
          }
          result.add(event);
        }
      } else {
        if (event is XmlStartElementEvent && !event.isSelfClosing) {
          stack.add(event);
        } else if (event is XmlEndElementEvent) {
          XmlTagException.checkClosingTag(
            stack.last.name,
            event.name,
            buffer: event.buffer,
            position: event.start,
          );
          stack.removeLast();
        }
        result.add(event);
      }
    }
    if (result.isNotEmpty) {
      sink.add(result);
    }
  }

  @override
  void close() {
    if (stack.isNotEmpty) {
      final unclosed = stack.last;
      throw XmlTagException.missingClosingTag(
        unclosed.name,
        buffer: unclosed.buffer,
        position: unclosed.start,
      );
    }
    sink.close();
  }
}
