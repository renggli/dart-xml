import 'dart:convert' show Converter, StringConversionSink;

import 'package:petitparser/stream.dart';

import '../../xml/entities/default_mapping.dart';
import '../../xml/entities/entity_mapping.dart';
import '../../xml/exceptions/attribute_exception.dart';
import '../../xml/exceptions/namespace_exception.dart';
import '../../xml/exceptions/parser_exception.dart';
import '../../xml/exceptions/tag_exception.dart';
import '../annotations/annotator.dart';
import '../event.dart';
import '../parser.dart';
import '../utils/conversion_sink.dart';

/// Extension to decode a stream of XML strings into [XmlEvent] lists.
extension XmlEventDecoderExtension on Stream<String> {
  /// Converts a [String] to a sequence of [XmlEvent] objects.
  ///
  /// See [XmlEventDecoder] for information about the parameters.
  Stream<List<XmlEvent>> toXmlEvents({
    XmlEntityMapping? entityMapping,
    bool validateDocument = false,
    bool validateNamespace = false,
    bool validateNesting = false,
    bool validateAttributes = false,
    bool withLocation = false,
    bool withNamespace = false,
    bool withParent = false,
  }) => transform(
    XmlEventDecoder(
      entityMapping: entityMapping,
      validateDocument: validateDocument,
      validateNamespace: validateNamespace,
      validateNesting: validateNesting,
      validateAttributes: validateAttributes,
      withLocation: withLocation,
      withNamespace: withNamespace,
      withParent: withParent,
    ),
  );
}

/// A converter that decodes a [String] stream or chunk to a sequence of [XmlEvent] objects.
///
/// Throws an [XmlParserException] when encountering malformed XML syntax that cannot
/// be parsed.
///
/// When [validateDocument] is `false` (default), arbitrary XML fragments or multiple
/// root elements can be decoded. When `true`, input must follow standard XML document
/// constraints (optional declaration, optional doctype, exactly one root element).
class XmlEventDecoder extends Converter<String, List<XmlEvent>> {
  /// Creates a new [XmlEventDecoder].
  ///
  /// If [validateDocument] is `true`, the parser validates that the root elements
  /// of the input follow the requirements of an XML document. This means the
  /// document consists of an optional declaration, an optional doctype, and a
  /// single root element. When `false` (default), fragments or continuous element
  /// streams are accepted without error.
  ///
  /// If [validateNamespace] is `true`, the parser validates the declaration and
  /// use of namespaces and throws an [XmlNamespaceException] if an undeclared
  /// namespace prefix is used.
  ///
  /// If [validateNesting] is `true`, the parser validates the nesting of tags and
  /// throws an [XmlTagException] if there is a mismatch or tags are not closed.
  /// In case of an error, iteration can be resumed with the next event.
  ///
  /// If [validateAttributes] is `true`, the parser validates that attributes on
  /// elements and declarations are unique and throws an [XmlAttributeException]
  /// if a duplicate attribute is encountered. Detecting namespace-equivalent
  /// duplicates (different prefixes bound to the same namespace URI) requires
  /// [withNamespace] or [validateNamespace] to also be `true`.
  ///
  /// Furthermore, the following annotations can be enabled if needed:
  ///
  /// - If [withLocation] is `true`, each event is annotated with the starting
  ///   and stopping position (exclusive) of the event in the input buffer.
  /// - If [withNamespace] is `true`, the namespace of the element is resolved
  ///   and added to the event.
  /// - If [withParent] is `true`, each event is annotated with its logical
  ///   parent event.
  new({
    XmlEntityMapping? entityMapping,
    this.validateDocument = false,
    this.validateNamespace = false,
    this.validateNesting = false,
    this.validateAttributes = false,
    this.withLocation = false,
    this.withNamespace = false,
    this.withParent = false,
  }) : entityMapping = entityMapping ?? defaultEntityMapping;

  /// The entity mapping used to decode text and attribute values.
  final XmlEntityMapping entityMapping;

  /// Whether root document constraints are validated.
  final bool validateDocument;

  /// Whether namespace declarations and prefixes are validated.
  final bool validateNamespace;

  /// Whether element tag nesting is validated.
  final bool validateNesting;

  /// Whether duplicate attributes are rejected.
  final bool validateAttributes;

  /// Whether events are annotated with start and stop offsets.
  final bool withLocation;

  /// Whether element and attribute namespace URIs are resolved.
  final bool withNamespace;

  /// Whether events are annotated with their enclosing parent event.
  final bool withParent;

  @override
  List<XmlEvent> convert(String input, [int start = 0, int? end]) {
    final list = <XmlEvent>[];
    final sink = ConversionSink<List<XmlEvent>>(list.addAll);
    startChunkedConversion(sink)
        .addSlice(input, start, end ?? input.length, true);
    return list;
  }

  @override
  StringConversionSink startChunkedConversion(Sink<List<XmlEvent>> sink) {
    final annotator = XmlAnnotator(
      validateDocument: validateDocument,
      validateNamespace: validateNamespace,
      validateNesting: validateNesting,
      validateAttributes: validateAttributes,
      withBuffer: false,
      withLocation: withLocation,
      withNamespace: withNamespace,
      withParent: withParent,
    );
    return ParseDecoderSink<XmlEvent>(
      eventParserCache[entityMapping],
      sink,
      onMatch: (event, {required start, required stop, required buffer}) {
        annotator.annotate(event, start: start, stop: stop);
      },
      onError: (failure) {
        throw XmlParserException(failure.message, position: failure.position);
      },
      onClose: ({required position, required buffer}) {
        annotator.close(position: position);
      },
    );
  }
}
