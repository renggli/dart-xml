import 'dart:convert' show ChunkedConversionSink, Converter;

import '../../xml/entities/default_mapping.dart';
import '../../xml/entities/entity_mapping.dart';
import '../../xml/utils/token.dart';
import '../event.dart';
import '../events/cdata.dart';
import '../events/comment.dart';
import '../events/declaration.dart';
import '../events/doctype.dart';
import '../events/end_element.dart';
import '../events/processing.dart';
import '../events/start_element.dart';
import '../events/text.dart';
import '../utils/event_attribute.dart';
import '../visitor.dart';

/// Extension to encode a stream of [XmlEvent] lists into XML strings.
extension XmlEventEncoderExtension on Stream<List<XmlEvent>> {
  /// Converts a sequence of [XmlEvent] objects to a [String].
  Stream<String> toXmlString({XmlEntityMapping? entityMapping}) =>
      transform(XmlEventEncoder(entityMapping: entityMapping));
}

/// A converter that encodes a sequence of [XmlEvent] objects to a [String].
class XmlEventEncoder extends Converter<List<XmlEvent>, String> {
  /// Creates a converter that encodes XML events to a string.
  new({XmlEntityMapping? entityMapping})
    : entityMapping = entityMapping ?? defaultEntityMapping;

  /// The entity mapping used to encode text and attribute values.
  final XmlEntityMapping entityMapping;

  @override
  String convert(List<XmlEvent> input) {
    final buffer = StringBuffer();
    final sink = XmlEventStringSink(buffer, entityMapping: entityMapping);
    for (final event in input) {
      sink.add(event);
    }
    return buffer.toString();
  }

  @override
  ChunkedConversionSink<List<XmlEvent>> startChunkedConversion(
    Sink<String> sink,
  ) => _XmlEventEncoderSink(sink, entityMapping);
}

/// A [Sink] that encodes individual [XmlEvent]s directly to a [StringSink].
///
/// Calling [close] is a no-op and does not close the underlying [StringSink].
class XmlEventStringSink
    with XmlEventVisitor, _XmlEventEncoderMixin
    implements Sink<XmlEvent> {
  /// Creates a sink that encodes XML events directly to [sink].
  new(this.sink, {XmlEntityMapping? entityMapping})
    : entityMapping = entityMapping ?? defaultEntityMapping;

  /// The target string sink.
  final StringSink sink;

  @override
  final XmlEntityMapping entityMapping;

  @override
  void write(String value) => sink.write(value);

  @override
  void add(XmlEvent event) => visit(event);

  @override
  void close() {}
}

class _XmlEventEncoderSink
    with XmlEventVisitor, _XmlEventEncoderMixin
    implements ChunkedConversionSink<List<XmlEvent>> {
  new(this.sink, this.entityMapping);

  final Sink<String> sink;

  @override
  final XmlEntityMapping entityMapping;

  @override
  void write(String value) => sink.add(value);

  @override
  void add(List<XmlEvent> chunk) {
    for (final event in chunk) {
      visit(event);
    }
  }

  @override
  void close() => sink.close();
}

mixin _XmlEventEncoderMixin on XmlEventVisitor {
  XmlEntityMapping get entityMapping;

  void write(String value);

  @override
  void visitCDATAEvent(XmlCDATAEvent event) {
    write(XmlToken.openCDATA);
    write(event.value);
    write(XmlToken.closeCDATA);
  }

  @override
  void visitCommentEvent(XmlCommentEvent event) {
    write(XmlToken.openComment);
    write(event.value);
    write(XmlToken.closeComment);
  }

  @override
  void visitDeclarationEvent(XmlDeclarationEvent event) {
    write(XmlToken.openDeclaration);
    addAttributes(event.attributes);
    write(XmlToken.closeDeclaration);
  }

  @override
  void visitDoctypeEvent(XmlDoctypeEvent event) {
    write(XmlToken.openDoctype);
    write(XmlToken.whitespace);
    write(event.name);
    final externalId = event.externalId;
    if (externalId != null) {
      write(XmlToken.whitespace);
      write(externalId.toString());
    }
    final intSubset = event.internalSubset;
    if (intSubset != null) {
      write(XmlToken.whitespace);
      write(XmlToken.openDoctypeIntSubset);
      write(intSubset);
      write(XmlToken.closeDoctypeIntSubset);
    }
    write(XmlToken.closeDoctype);
  }

  @override
  void visitEndElementEvent(XmlEndElementEvent event) {
    write(XmlToken.openEndElement);
    write(event.name);
    write(XmlToken.closeElement);
  }

  @override
  void visitProcessingEvent(XmlProcessingEvent event) {
    write(XmlToken.openProcessing);
    write(event.target);
    if (event.value.isNotEmpty) {
      write(XmlToken.whitespace);
      write(event.value);
    }
    write(XmlToken.closeProcessing);
  }

  @override
  void visitStartElementEvent(XmlStartElementEvent event) {
    write(XmlToken.openElement);
    write(event.name);
    addAttributes(event.attributes);
    if (event.isSelfClosing) {
      write(XmlToken.closeEndElement);
    } else {
      write(XmlToken.closeElement);
    }
  }

  @override
  void visitTextEvent(XmlTextEvent event) {
    write(entityMapping.encodeText(event.value));
  }

  void addAttributes(List<XmlEventAttribute> attributes) {
    for (final attribute in attributes) {
      write(XmlToken.whitespace);
      write(attribute.name);
      write(XmlToken.equals);
      write(
        entityMapping.encodeAttributeValueWithQuotes(
          attribute.value,
          attribute.attributeType,
        ),
      );
    }
  }
}
