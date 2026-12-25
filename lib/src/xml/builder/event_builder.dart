import '../../xml_events/converters/event_encoder.dart';
import '../../xml_events/event.dart';
import '../../xml_events/events/cdata.dart';
import '../../xml_events/events/comment.dart';
import '../../xml_events/events/declaration.dart';
import '../../xml_events/events/doctype.dart';
import '../../xml_events/events/end_element.dart';
import '../../xml_events/events/processing.dart';
import '../../xml_events/events/start_element.dart';
import '../../xml_events/events/text.dart';
import '../../xml_events/iterable.dart';
import '../../xml_events/utils/event_attribute.dart';
import '../entities/entity_mapping.dart';
import '../enums/attribute_type.dart';
import '../nodes/attribute.dart';
import '../nodes/cdata.dart';
import '../nodes/comment.dart';
import '../nodes/document_fragment.dart';
import '../nodes/element.dart';
import '../nodes/node.dart';
import '../nodes/processing.dart';
import '../nodes/text.dart';
import '../utils/name.dart';
import 'base_builder.dart';
import 'builder_helpers.dart';
import 'element_state.dart';
import 'namespace_scope.dart';

/// A streaming builder that emits [XmlEvent] instances directly to a [Sink]
/// using `O(depth)` memory.
///
/// Unlike `XmlNodeBuilder`, an element's opening [XmlStartElementEvent] is
/// flushed as soon as its first child node is emitted. Calling [attribute] or
/// [namespaceUri] after a child has been emitted on the current element throws
/// a [StateError].
///
/// Call [close] when finished to verify that all elements have been closed and
/// to close the underlying sink.
///
/// For example, to stream XML directly into a [StringBuffer]:
///
/// ```dart
/// final buffer = StringBuffer();
/// final builder = XmlEventBuilder.string(buffer);
/// builder.declaration(encoding: 'UTF-8');
/// builder.element('root', nest: () {
///   builder.attribute('lang', 'en');
///   builder.text('Hello World');
/// });
/// builder.close();
/// ```
final class XmlEventBuilder extends XmlBaseBuilder {
  /// Constructs an [XmlEventBuilder] that adds emitted [XmlEvent]s to [sink].
  ///
  /// If [autoDeclareNamespaces] is `true`, undeclared namespace URIs are
  /// automatically declared on the enclosing element instead of throwing
  /// an [ArgumentError].
  new(Sink<XmlEvent> sink, {super.autoDeclareNamespaces = false})
    : _sink = sink,
      _namespaces = NamespaceScope(
        optimizeNamespaces: false,
        autoDeclareNamespaces: autoDeclareNamespaces,
      );

  /// Constructs an [XmlEventBuilder] that emits single-event chunks to a
  /// chunked [Sink] of [XmlEvent] lists.
  factory chunked(
    Sink<List<XmlEvent>> sink, {
    bool autoDeclareNamespaces = false,
  }) => XmlEventBuilder(
    _ChunkedEventSink(sink),
    autoDeclareNamespaces: autoDeclareNamespaces,
  );

  /// Constructs an [XmlEventBuilder] that encodes XML directly to a
  /// [StringSink] (such as a [StringBuffer] or `IOSink`).
  ///
  /// Calling [close] flushes and closes the internal event encoder without
  /// closing the underlying [StringSink].
  factory string(
    StringSink sink, {
    XmlEntityMapping? entityMapping,
    bool autoDeclareNamespaces = false,
  }) => XmlEventBuilder(
    XmlEventStringSink(sink, entityMapping: entityMapping),
    autoDeclareNamespaces: autoDeclareNamespaces,
  );

  // Target sink receiving emitted events.
  final Sink<XmlEvent> _sink;

  // Stack of open element states awaiting start-tag flush or closing.
  final _elements = <_EventElementState>[];

  // Lexical namespace scope corresponding to [_elements].
  final NamespaceScope _namespaces;

  // Whether `close()` has been called.
  var _isClosed = false;

  // Ensures the builder has not been closed yet.
  void _ensureOpen() {
    if (_isClosed) {
      throw StateError('Cannot write to a closed XmlEventBuilder.');
    }
  }

  // Returns the current unflushed element state for attribute mutations.
  _EventElementState get _currentOpenElement {
    _ensureOpen();
    if (_elements.isEmpty) {
      throw StateError('Cannot add an attribute outside of an element.');
    }
    final state = _elements.last;
    if (state.isFlushed) {
      throw StateError(
        'Cannot modify attributes after child nodes have been emitted.',
      );
    }
    return state;
  }

  // Flushes any pending parent start element before emitting `event`.
  void _emit(XmlEvent event) {
    _ensureOpen();
    _flushPendingStartElement();
    _sink.add(event);
  }

  @override
  void text(Object text) {
    _emit(XmlTextEvent(text.toString()));
  }

  @override
  void cdata(Object text) {
    _emit(XmlCDATAEvent(text.toString()));
  }

  @override
  void declaration({
    String version = '1.0',
    String? encoding,
    bool? standalone,
    Map<String, String> attributes = const {},
  }) {
    _ensureOpen();
    if (_elements.isNotEmpty) {
      throw StateError('Cannot add a declaration inside of an element.');
    }
    final node = buildDeclarationNode(
      version: version,
      encoding: encoding,
      standalone: standalone,
      attributes: attributes,
    );
    _sink.add(XmlDeclarationEvent(_toEventAttributes(node.attributes)));
  }

  @override
  void doctype(
    String name, {
    String? publicId,
    String? systemId,
    String? internalSubset,
  }) {
    _ensureOpen();
    if (_elements.isNotEmpty) {
      throw StateError('Cannot add a doctype inside of an element.');
    }
    final externalId = buildDtdExternalId(publicId, systemId);
    _sink.add(XmlDoctypeEvent(name, externalId, internalSubset));
  }

  @override
  void processing(String target, Object text) {
    _emit(XmlProcessingEvent(target, text.toString()));
  }

  @override
  void comment(Object text) {
    _emit(XmlCommentEvent(text.toString()));
  }

  @override
  void element(
    String name, {
    String? namespaceUri,
    String? namespacePrefix,
    Map<String?, String?> namespaceUris = const {},
    Map<String, String> attributes = const {},
    bool isSelfClosing = true,
    Object? nest,
    @Deprecated('Use `namespaceUri` instead') String? namespace,
    @Deprecated('Use `namespaceUris` instead (prefix to uri)')
    Map<String, String?>? namespaces,
  }) {
    _ensureOpen();
    final effectiveNamespaceUri = namespaceUri ?? namespace;
    validateElementArgs(namespacePrefix, effectiveNamespaceUri);
    _flushPendingStartElement();
    _namespaces.push();
    final state = _EventElementState(
      name: name,
      prefix: namespacePrefix,
      uri: effectiveNamespaceUri,
    );
    _elements.add(state);
    try {
      final hasRegularAttributes = initializeElementState(
        _namespaces,
        state,
        name,
        effectiveNamespaceUri: effectiveNamespaceUri,
        namespaceUris: namespaceUris,
        deprecatedNamespaces: namespaces,
        attributes: attributes,
        hasNest: nest != null,
      );
      if (nest != null) {
        _insert(nest);
      }
      final flushedName = state.flushedName;
      if (flushedName != null) {
        _sink.add(_createEndEvent(flushedName));
      } else {
        final elementName = buildResolvedName(
          _namespaces,
          name,
          prefix: namespacePrefix,
          uri: effectiveNamespaceUri,
        );
        if (hasRegularAttributes) {
          resolveDirectAttributes(
            _namespaces,
            state,
            attributes,
            optimizeNamespaces: false,
          );
        } else if (state.pendingAttributes != null) {
          resolveStateAttributes(_namespaces, state, optimizeNamespaces: false);
        }
        _sink.add(
          _createStartEvent(elementName, state, isSelfClosing: isSelfClosing),
        );
        if (!isSelfClosing) {
          _sink.add(_createEndEvent(elementName));
        }
      }
    } finally {
      _namespaces.pop();
      _elements.removeLast();
    }
  }

  @override
  void attribute(
    String name,
    Object? value, {
    String? namespaceUri,
    String? namespacePrefix,
    XmlAttributeType? attributeType,
    @Deprecated('Use `namespaceUri` instead') String? namespace,
  }) {
    applyAttributeCall(
      _namespaces,
      _currentOpenElement,
      name,
      value,
      namespaceUri: namespaceUri ?? namespace,
      namespacePrefix: namespacePrefix,
      attributeType: attributeType,
    );
  }

  @override
  void xml(String input, {XmlEntityMapping? entityMapping}) {
    _ensureOpen();
    final sanitizedInput = input.startsWith('\uFEFF')
        ? input.substring(1)
        : input;
    var depth = 0;
    for (final event in XmlEventIterable(
      sanitizedInput,
      entityMapping: entityMapping,
      validateNesting: true,
      withNamespace: true,
    )) {
      if (_elements.isNotEmpty || depth > 0) {
        if (event is XmlDeclarationEvent) {
          throw StateError('Cannot add a declaration inside of an element.');
        }
        if (event is XmlDoctypeEvent) {
          throw StateError('Cannot add a doctype inside of an element.');
        }
      }
      _emit(event);
      if (event is XmlStartElementEvent && !event.isSelfClosing) {
        depth++;
      } else if (event is XmlEndElementEvent) {
        depth--;
      }
    }
  }

  @override
  void namespaceUri(String? prefix, String? uri) {
    _checkNamespaceMutable();
    _namespaces.declare(prefix, uri);
  }

  /// Finalizes building and closes the underlying sink.
  ///
  /// Throws a [StateError] if any element is still open. Calling [close] more
  /// than once is a no-op.
  void close() {
    if (_elements.isNotEmpty) {
      throw StateError('Unable to close an incomplete element.');
    }
    if (_isClosed) return;
    _isClosed = true;
    _namespaces.reset();
    _sink.close();
  }

  // Guards namespace declarations against closed builders and already-flushed
  // elements (while still allowing root-level `assert` / `StateError` ordering
  // in `NamespaceScope.declare`).
  void _checkNamespaceMutable() {
    _ensureOpen();
    if (_elements.isNotEmpty && _elements.last.isFlushed) {
      throw StateError(
        'Cannot declare a namespace after child nodes have been emitted.',
      );
    }
  }

  // Flushes the current element's opening `XmlStartElementEvent` if it has
  // not yet been emitted, then discards buffered attributes.
  void _flushPendingStartElement() {
    if (_elements.isEmpty) return;
    final state = _elements.last;
    if (state.isFlushed) return;
    final elementName = buildResolvedName(
      _namespaces,
      state.name,
      prefix: state.prefix,
      uri: state.uri,
    );
    if (state.pendingAttributes != null) {
      resolveStateAttributes(_namespaces, state, optimizeNamespaces: false);
      state.pendingAttributes = null;
      state.attributeOps = null;
    }
    final event = _createStartEvent(elementName, state, isSelfClosing: false);
    _sink.add(event);
    state.flushedName = elementName;
    state.clearAttributes();
  }

  // Converts element or declaration attributes into `XmlEventAttribute` nodes
  // with resolved namespace annotations attached.
  List<XmlEventAttribute> _toEventAttributes(
    Iterable<XmlAttribute> attributes,
  ) => attributes.isEmpty
      ? const []
      : [for (final attribute in attributes) _toEventAttribute(attribute)];

  XmlEventAttribute _toEventAttribute(XmlAttribute attribute) {
    final eventAttribute = XmlEventAttribute(
      attribute.qualifiedName,
      attribute.value,
      attribute.attributeType,
    );
    final namespaceUri = attribute.namespaceUri;
    if (namespaceUri != null) {
      eventAttribute.attachNamespace(namespaceUri);
    }
    return eventAttribute;
  }

  // Builds a start-element event with resolved namespace annotation attached.
  XmlStartElementEvent _createStartEvent(
    XmlName elementName,
    ElementState state, {
    required bool isSelfClosing,
  }) {
    final event = XmlStartElementEvent(
      elementName.qualified,
      _toEventAttributes(state.allAttributes(_namespaces.currentAttributes)),
      isSelfClosing,
    );
    final namespaceUri = elementName.namespaceUri;
    if (namespaceUri != null) {
      event.attachNamespace(namespaceUri);
    }
    return event;
  }

  // Builds an end-element event with resolved namespace annotation attached.
  XmlEndElementEvent _createEndEvent(XmlName elementName) {
    final event = XmlEndElementEvent(elementName.qualified);
    final namespaceUri = elementName.namespaceUri;
    if (namespaceUri != null) {
      event.attachNamespace(namespaceUri);
    }
    return event;
  }

  // Streams an existing [XmlElement] subtree directly without intermediate
  // encoder sinks or single-event list wrappers.
  void _emitElement(XmlElement node) {
    _flushPendingStartElement();
    final isSelfClosing = node.isSelfClosing && node.children.isEmpty;
    final startEvent = XmlStartElementEvent(
      node.qualifiedName,
      _toEventAttributes(node.attributes),
      isSelfClosing,
    );
    final namespaceUri = node.namespaceUri;
    if (namespaceUri != null) {
      startEvent.attachNamespace(namespaceUri);
    }
    _sink.add(startEvent);
    if (!isSelfClosing) {
      for (final child in node.children) {
        _insert(child);
      }
      _sink.add(_createEndEvent(node.name));
    }
  }

  // Inserts nested content into the stream or current open element.
  void _insert(Object? value) {
    switch (value) {
      case final void Function() fn:
        fn();
      case final void Function(XmlEventBuilder) fn:
        fn(this);
      case Iterable():
        for (final item in value) {
          _insert(item);
        }
      case XmlNode():
        switch (value) {
          case XmlText():
            text(value.value);
          case XmlCDATA():
            cdata(value.value);
          case XmlComment():
            comment(value.value);
          case XmlProcessing():
            processing(value.target, value.value);
          case XmlAttribute():
            if (value.isNamespaceDeclaration) {
              _checkNamespaceMutable();
              declareNamespaceAttribute(
                _namespaces,
                value.name.qualified,
                value.value,
                attributeType: value.attributeType,
              );
            } else {
              insertRawAttribute(_namespaces, _currentOpenElement, value);
            }
          case XmlElement():
            _emitElement(value);
          case XmlDocumentFragment():
            for (final child in value.children) {
              _insert(child);
            }
          default:
            throw ArgumentError(
              'Unable to add element of type ${value.nodeType}',
            );
        }
      default:
        text(value.toString());
    }
  }
}

class _EventElementState extends ElementState {
  new({required this.name, this.prefix, this.uri});

  final String name;
  final String? prefix;
  final String? uri;
  XmlName? flushedName;

  bool get isFlushed => flushedName != null;
}

class _ChunkedEventSink implements Sink<XmlEvent> {
  const new(this._sink);

  final Sink<List<XmlEvent>> _sink;

  @override
  void add(XmlEvent event) => _sink.add([event]);

  @override
  void close() => _sink.close();
}
