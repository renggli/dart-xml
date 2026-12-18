import '../entities/entity_mapping.dart';
import '../enums/attribute_type.dart';
import '../enums/node_type.dart';
import '../exceptions/type_exception.dart';
import '../nodes/attribute.dart';
import '../nodes/cdata.dart';
import '../nodes/comment.dart';
import '../nodes/data.dart';
import '../nodes/doctype.dart';
import '../nodes/document.dart';
import '../nodes/document_fragment.dart';
import '../nodes/element.dart';
import '../nodes/node.dart';
import '../nodes/processing.dart';
import '../nodes/text.dart';
import 'base_builder.dart';
import 'builder_helpers.dart';
import 'element_state.dart';
import 'namespace_scope.dart';

/// Deprecated alias for [XmlNodeBuilder].
@Deprecated('Use `XmlNodeBuilder` instead')
typedef XmlBuilder = XmlNodeBuilder;

/// A builder that constructs an in-memory [XmlDocument] or
/// [XmlDocumentFragment] tree with code.
///
/// For example, to create a simple XML document:
///
/// ```dart
/// final builder = XmlNodeBuilder();
/// builder.declaration(encoding: 'UTF-8');
/// builder.element('root', nest: () {
///   builder.attribute('lang', 'en');
///   builder.text('Hello World');
/// });
/// final document = builder.buildDocument();
/// ```
class XmlNodeBuilder extends XmlBaseBuilder {
  /// Constructs a new [XmlNodeBuilder].
  ///
  /// For the meaning of the [optimizeNamespaces] parameter, read the
  /// documentation of the [optimizeNamespaces] property.
  ///
  /// If [autoDeclareNamespaces] is `true`, undeclared namespace URIs are
  /// automatically declared on the enclosing element instead of throwing
  /// an [ArgumentError].
  new({this.optimizeNamespaces = false, super.autoDeclareNamespaces = false})
    : _namespaces = NamespaceScope(
        optimizeNamespaces: optimizeNamespaces,
        autoDeclareNamespaces: autoDeclareNamespaces,
      );

  // Top-level children of the document or fragment being built.
  final _rootChildren = <XmlNode>[];

  // Stack of open element states.
  final _elements = <ElementState>[];

  // Lexical namespace scope corresponding to [_elements].
  final NamespaceScope _namespaces;

  /// Whether the builder should perform namespace optimization.
  ///
  /// When `true`:
  /// - Namespaces that are defined in an element but are never used in this
  ///   element or its children will not be included in the document.
  /// - Namespaces that are defined in an element but are already defined in
  ///   one of the ancestors of the element will not be included again.
  final bool optimizeNamespaces;

  // The child list of the active container (current element or document root).
  List<XmlNode> get _children =>
      _elements.isEmpty ? _rootChildren : _elements.last.children;

  // Returns the active element state, or throws [StateError] when called at the
  // document or fragment root where attributes cannot be attached.
  ElementState get _currentElement {
    if (_elements.isEmpty) {
      throw StateError('Cannot add an attribute outside of an element.');
    }
    return _elements.last;
  }

  @override
  void text(Object text) {
    final children = _children;
    if (children.isNotEmpty) {
      final lastChild = children.last;
      if (lastChild is XmlText) {
        // Merge consecutive text nodes into one.
        lastChild.value += text.toString();
        return;
      }
    }
    children.add(XmlText(text.toString()));
  }

  @override
  void cdata(Object text) {
    _children.add(XmlCDATA(text.toString()));
  }

  @override
  void declaration({
    String version = '1.0',
    String? encoding,
    bool? standalone,
    Map<String, String> attributes = const {},
  }) {
    final node = buildDeclarationNode(
      version: version,
      encoding: encoding,
      standalone: standalone,
      attributes: attributes,
    );
    if (_elements.isNotEmpty) {
      XmlNodeTypeException.checkValidType(node, elementChildrenNodeTypes);
    }
    _children.add(node);
  }

  @override
  void doctype(
    String name, {
    String? publicId,
    String? systemId,
    String? internalSubset,
  }) {
    final externalId = buildDtdExternalId(publicId, systemId);
    final node = XmlDoctype(name, externalId, internalSubset);
    if (_elements.isNotEmpty) {
      XmlNodeTypeException.checkValidType(node, elementChildrenNodeTypes);
    }
    _children.add(node);
  }

  @override
  void processing(String target, Object text) {
    _children.add(XmlProcessing(target, text.toString()));
  }

  @override
  void comment(Object text) {
    _children.add(XmlComment(text.toString()));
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
    final effectiveNamespaceUri = namespaceUri ?? namespace;
    validateElementArgs(namespacePrefix, effectiveNamespaceUri);
    _namespaces.push();
    final state = ElementState();
    _elements.add(state);
    final XmlElement built;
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
      // Post-`nest` `buildResolvedName` disables claiming the default `xmlns`
      // so an element cannot retroactively move unprefixed children into a
      // namespace.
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
          optimizeNamespaces: optimizeNamespaces,
        );
      } else if (state.pendingAttributes != null ||
          state.insertedAttributes != null) {
        resolveStateAttributes(
          _namespaces,
          state,
          optimizeNamespaces: optimizeNamespaces,
        );
      }
      built = state.build(
        elementName,
        _namespaces.currentAttributes,
        isSelfClosing: isSelfClosing,
      );
    } finally {
      _namespaces.pop();
      _elements.removeLast();
    }
    _children.add(built);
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
      _currentElement,
      name,
      value,
      namespaceUri: namespaceUri ?? namespace,
      namespacePrefix: namespacePrefix,
      attributeType: attributeType,
    );
  }

  @override
  void xml(String input, {XmlEntityMapping? entityMapping}) {
    final fragment = XmlDocumentFragment.parse(
      input,
      entityMapping: entityMapping,
    );
    if (_elements.isNotEmpty) {
      for (final child in fragment.children) {
        XmlNodeTypeException.checkValidType(child, elementChildrenNodeTypes);
      }
    }
    _children.add(fragment);
  }

  @override
  void namespaceUri(String? prefix, String? uri) =>
      _namespaces.declare(prefix, uri);

  /// Builds and returns the resulting [XmlDocument].
  ///
  /// Resets the builder to its initial empty state.
  ///
  /// For example:
  ///
  /// ```dart
  /// final document = builder.buildDocument();
  /// ```
  XmlDocument buildDocument() => _build(XmlDocument.new);

  /// Builds and returns the resulting [XmlDocumentFragment].
  ///
  /// Resets the builder to its initial empty state.
  ///
  /// For example:
  ///
  /// ```dart
  /// final fragment = builder.buildFragment();
  /// ```
  XmlDocumentFragment buildFragment() => _build(XmlDocumentFragment.new);

  // Finalizes the root node via [callback] and always resets builder state,
  // even if building throws. Throws [StateError] if elements are still open.
  T _build<T extends XmlNode>(T Function(List<XmlNode> children) callback) {
    if (_elements.isNotEmpty) {
      throw StateError('Unable to build an incomplete DOM element.');
    }
    try {
      return callback(_rootChildren);
    } finally {
      _reset();
    }
  }

  // Restores the builder to a clean empty state for reuse.
  void _reset() {
    _rootChildren.clear();
    _elements.clear();
    _namespaces.reset();
  }

  // Inserts nested content into the current container.
  //
  // Callbacks and iterables are expanded recursively. [XmlText] merges into an
  // adjacent text node; [XmlDocumentFragment] unwraps its copied children;
  // [XmlAttribute] nodes require an open element (`_currentElement`), either
  // delegating `isNamespaceDeclaration` entries to `NamespaceScope.declare` or
  // rejecting malformed `xmlns` / `xmlns:*` names and eagerly marking matching
  // auto-declared bindings as used so subsequent `nest` declarations cannot
  // evict them.
  void _insert(Object? value) {
    switch (value) {
      case final void Function() fn:
        fn();
      case final void Function(XmlNodeBuilder) fn:
        fn(this);
      case Iterable():
        for (final item in value) {
          _insert(item);
        }
      case XmlNode():
        switch (value) {
          // Text nodes need to be unwrapped for merging.
          case XmlText():
            text(value.value);
          // Attributes delegate namespace declarations and copy regular ones.
          case XmlAttribute():
            if (value.isNamespaceDeclaration) {
              declareNamespaceAttribute(
                _namespaces,
                value.name.qualified,
                value.value,
                attributeType: value.attributeType,
              );
            } else {
              insertRawAttribute(
                _namespaces,
                _currentElement,
                value,
                trackInserted: optimizeNamespaces,
              );
            }
          // Children nodes must be copied and added to the children list.
          case XmlElement() || XmlData():
            _children.add(value.copy());
          // Document fragments must be copied and unwrapped.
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
