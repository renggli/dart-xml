import 'dart:async';

import '../event.dart';
import '../events/cdata.dart';
import '../events/comment.dart';
import '../events/declaration.dart';
import '../events/doctype.dart';
import '../events/end_element.dart';
import '../events/processing.dart';
import '../events/start_element.dart';
import '../events/text.dart';
import '../visitor.dart';

/// Extension to run callbacks on a stream of [XmlEvent] objects.
extension XmlEachEventStreamExtension on Stream<XmlEvent> {
  /// Executes the provided callbacks on each event of this stream as a side
  /// effect.
  ///
  /// Returns the unmodified stream of events. Note that this does not start
  /// processing the events unless somebody subscribes to the stream.
  Stream<XmlEvent> tapEachEvent({
    void Function(XmlCDATAEvent event)? onCDATA,
    void Function(XmlCommentEvent event)? onComment,
    void Function(XmlDeclarationEvent event)? onDeclaration,
    void Function(XmlDoctypeEvent event)? onDoctype,
    void Function(XmlEndElementEvent event)? onEndElement,
    void Function(XmlProcessingEvent event)? onProcessing,
    void Function(XmlStartElementEvent event)? onStartElement,
    void Function(XmlTextEvent event)? onText,
  }) {
    final handler = _XmlEventHandler(
      onCDATA: onCDATA,
      onComment: onComment,
      onDeclaration: onDeclaration,
      onDoctype: onDoctype,
      onEndElement: onEndElement,
      onProcessing: onProcessing,
      onStartElement: onStartElement,
      onText: onText,
    );
    return map((event) {
      handler.visit(event);
      return event;
    });
  }

  /// Executes the provided callbacks on each event of this stream.
  ///
  /// Completes the returned [Future] when all events of this stream have been
  /// processed.
  Future<void> forEachEvent({
    void Function(XmlCDATAEvent event)? onCDATA,
    void Function(XmlCommentEvent event)? onComment,
    void Function(XmlDeclarationEvent event)? onDeclaration,
    void Function(XmlDoctypeEvent event)? onDoctype,
    void Function(XmlEndElementEvent event)? onEndElement,
    void Function(XmlProcessingEvent event)? onProcessing,
    void Function(XmlStartElementEvent event)? onStartElement,
    void Function(XmlTextEvent event)? onText,
  }) => tapEachEvent(
    onCDATA: onCDATA,
    onComment: onComment,
    onDeclaration: onDeclaration,
    onDoctype: onDoctype,
    onEndElement: onEndElement,
    onProcessing: onProcessing,
    onStartElement: onStartElement,
    onText: onText,
  ).drain();
}

/// Extension to run callbacks on a stream of [XmlEvent] lists.
extension XmlEachEventStreamListExtension on Stream<List<XmlEvent>> {
  /// Executes the provided callbacks on each event of this stream as a side
  /// effect.
  ///
  /// Returns the unmodified stream of events. Note that this does not start
  /// processing the events unless somebody subscribes to the stream.
  Stream<List<XmlEvent>> tapEachEvent({
    void Function(XmlCDATAEvent event)? onCDATA,
    void Function(XmlCommentEvent event)? onComment,
    void Function(XmlDeclarationEvent event)? onDeclaration,
    void Function(XmlDoctypeEvent event)? onDoctype,
    void Function(XmlEndElementEvent event)? onEndElement,
    void Function(XmlProcessingEvent event)? onProcessing,
    void Function(XmlStartElementEvent event)? onStartElement,
    void Function(XmlTextEvent event)? onText,
  }) {
    final handler = _XmlEventHandler(
      onCDATA: onCDATA,
      onComment: onComment,
      onDeclaration: onDeclaration,
      onDoctype: onDoctype,
      onEndElement: onEndElement,
      onProcessing: onProcessing,
      onStartElement: onStartElement,
      onText: onText,
    );
    return map((eventList) {
      eventList.forEach(handler.visit);
      return eventList;
    });
  }

  /// Executes the provided callbacks on each event of this stream.
  ///
  /// Completes the returned [Future] when all events of this stream have been
  /// processed.
  Future<void> forEachEvent({
    void Function(XmlCDATAEvent event)? onCDATA,
    void Function(XmlCommentEvent event)? onComment,
    void Function(XmlDeclarationEvent event)? onDeclaration,
    void Function(XmlDoctypeEvent event)? onDoctype,
    void Function(XmlEndElementEvent event)? onEndElement,
    void Function(XmlProcessingEvent event)? onProcessing,
    void Function(XmlStartElementEvent event)? onStartElement,
    void Function(XmlTextEvent event)? onText,
  }) => tapEachEvent(
    onCDATA: onCDATA,
    onComment: onComment,
    onDeclaration: onDeclaration,
    onDoctype: onDoctype,
    onEndElement: onEndElement,
    onProcessing: onProcessing,
    onStartElement: onStartElement,
    onText: onText,
  ).drain();
}

class _XmlEventHandler with XmlEventVisitor {
  const new({
    this.onCDATA,
    this.onComment,
    this.onDeclaration,
    this.onDoctype,
    this.onEndElement,
    this.onProcessing,
    this.onStartElement,
    this.onText,
  });

  final void Function(XmlCDATAEvent event)? onCDATA;
  final void Function(XmlCommentEvent event)? onComment;
  final void Function(XmlDeclarationEvent event)? onDeclaration;
  final void Function(XmlDoctypeEvent event)? onDoctype;
  final void Function(XmlEndElementEvent event)? onEndElement;
  final void Function(XmlProcessingEvent event)? onProcessing;
  final void Function(XmlStartElementEvent event)? onStartElement;
  final void Function(XmlTextEvent event)? onText;

  @override
  void visitCDATAEvent(XmlCDATAEvent event) => onCDATA?.call(event);

  @override
  void visitCommentEvent(XmlCommentEvent event) => onComment?.call(event);

  @override
  void visitDeclarationEvent(XmlDeclarationEvent event) =>
      onDeclaration?.call(event);

  @override
  void visitDoctypeEvent(XmlDoctypeEvent event) => onDoctype?.call(event);

  @override
  void visitEndElementEvent(XmlEndElementEvent event) =>
      onEndElement?.call(event);

  @override
  void visitProcessingEvent(XmlProcessingEvent event) =>
      onProcessing?.call(event);

  @override
  void visitStartElementEvent(XmlStartElementEvent event) =>
      onStartElement?.call(event);

  @override
  void visitTextEvent(XmlTextEvent event) => onText?.call(event);
}
