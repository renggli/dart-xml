import '../dtd/external_id.dart';
import '../entities/entity_mapping.dart';
import '../enums/attribute_type.dart';
import '../exceptions/parser_exception.dart';
import '../nodes/attribute.dart';
import '../nodes/cdata.dart';
import '../nodes/comment.dart';
import '../nodes/data.dart';
import '../nodes/declaration.dart';
import '../nodes/doctype.dart';
import '../nodes/document.dart';
import '../nodes/document_fragment.dart';
import '../nodes/element.dart';
import '../nodes/node.dart';
import '../nodes/processing.dart';
import '../nodes/text.dart';
import '../utils/name.dart';
import '../utils/name_parser.dart';
import '../utils/namespace.dart' as ns;
import 'attribute_table.dart';
import 'element_state.dart';
import 'namespace_scope.dart';

/// A builder to create XML trees with code.
///
/// For example, to create a simple XML document:
///
/// ```dart
/// final builder = XmlBuilder();
/// builder.declaration(encoding: 'UTF-8');
/// builder.element('root', nest: () {
///   builder.attribute('lang', 'en');
///   builder.text('Hello World');
/// });
/// final document = builder.buildDocument();
/// ```
class XmlBuilder {
  /// Constructs a new [XmlBuilder].
  ///
  /// For the meaning of the [optimizeNamespaces] parameter, read the
  /// documentation of the [optimizeNamespaces] property.
  ///
  /// If [autoDeclareNamespaces] is `true`, undeclared namespace URIs are
  /// automatically declared on the enclosing element instead of throwing
  /// an [ArgumentError].
  new({this.optimizeNamespaces = false, this.autoDeclareNamespaces = false})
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

  /// Whether undeclared namespace URIs are automatically declared on the element.
  final bool autoDeclareNamespaces;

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

  /// Adds an [XmlText] node with the provided [text].
  ///
  /// For example, to generate the text `Hello World` one would write:
  ///
  /// ```dart
  /// builder.text('Hello World');
  /// ```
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

  /// Adds an [XmlCDATA] node with the provided [text].
  ///
  /// For example, to generate an XML CDATA element `<![CDATA[Hello World]]>`
  /// one would write:
  ///
  /// ```dart
  /// builder.cdata('Hello World');
  /// ```
  void cdata(Object text) {
    _children.add(XmlCDATA(text.toString()));
  }

  /// Adds an [XmlDeclaration] node.
  ///
  /// For example, to generate an XML declaration `<?xml version="1.0"
  /// encoding="utf-8"?>` one would write:
  ///
  /// ```dart
  /// builder.declaration(encoding: 'UTF-8');
  /// ```
  void declaration({
    String version = '1.0',
    String? encoding,
    bool? standalone,
    Map<String, String> attributes = const {},
  }) {
    final declaration = XmlDeclaration()
      ..version = version
      ..encoding = encoding
      ..standalone = standalone;
    attributes.forEach(declaration.setAttribute);
    _children.add(declaration);
  }

  /// Adds an [XmlDoctype] node.
  ///
  /// For example, to generate an XML doctype element `<!DOCTYPE note SYSTEM
  /// "note.dtd">` one would write:
  ///
  /// ```dart
  /// builder.doctype('note', systemId: 'note.dtd');
  /// ```
  void doctype(
    String name, {
    String? publicId,
    String? systemId,
    String? internalSubset,
  }) {
    if (publicId != null && systemId == null) {
      throw ArgumentError(
        'A system ID is required, if a public ID is provided',
      );
    }
    final externalId = publicId != null && systemId != null
        ? XmlDtdExternalId.public(
            publicId,
            XmlAttributeType.DOUBLE_QUOTE,
            systemId,
            XmlAttributeType.DOUBLE_QUOTE,
          )
        : publicId == null && systemId != null
        ? XmlDtdExternalId.system(systemId, XmlAttributeType.DOUBLE_QUOTE)
        : null;
    _children.add(XmlDoctype(name, externalId, internalSubset));
  }

  /// Adds an [XmlProcessing] node with the provided [target] and [text].
  ///
  /// For example, to generate an XML processing element `<?xml-stylesheet
  /// href="/style.css"?>` one would write:
  ///
  /// ```dart
  /// builder.processing('xml-stylesheet', 'href="/style.css"');
  /// ```
  void processing(String target, Object text) {
    _children.add(XmlProcessing(target, text.toString()));
  }

  /// Adds an [XmlComment] node with the provided [text].
  ///
  /// For example, to generate an XML comment `<!--Hello World-->` one would
  /// write:
  ///
  /// ```dart
  /// builder.comment('Hello World');
  /// ```
  void comment(Object text) {
    _children.add(XmlComment(text.toString()));
  }

  /// Adds an [XmlElement] node with the provided tag [name].
  ///
  /// For the namespace either a [namespacePrefix] or a [namespaceUri] can be
  /// provided, but not both. If neither is provided and [name] contains an
  /// inline prefix (`prefix:local`), that prefix is resolved against in-scope
  /// bindings (including the built-in `xml` namespace). When
  /// [autoDeclareNamespaces] is `true`, an undeclared [namespaceUri] is
  /// automatically declared on the element.
  ///
  /// If a map of [namespaceUris] is provided the prefix-uri pairs are added to
  /// the element declaration, see [XmlBuilder.namespaceUri] for details.
  ///
  /// If a map of [attributes] is provided the name-value pairs are added to the
  /// element declaration, see [XmlBuilder.attribute] for details. Namespace
  /// declarations (`xmlns` / `xmlns:*`) in [attributes] take effect before
  /// [nest] runs; regular attributes in [attributes] are resolved against all
  /// namespaces declared on the element (including those declared in [nest])
  /// while preserving insertion order and allowing [nest] to override or remove
  /// them. Emitted `xmlns` declarations always precede regular attributes.
  ///
  /// Finally, [nest] is used to further customize the element and to add its
  /// children. Typically this is a [Function] that defines elements using the
  /// same builder object. For convenience `nest` can also be a valid [XmlNode],
  /// a string, or another common object that will be converted to a string and
  /// added as a text node.
  ///
  /// For example, to generate an XML element with the tag _message_ and the
  /// contained text _Hello World_ one would write:
  ///
  /// ```dart
  /// builder.element('message', nest: 'Hello World');
  /// ```
  ///
  /// To add multiple child elements one would use:
  ///
  /// ```dart
  /// builder.element('message', nest: () {
  ///   builder..text('Hello World')
  ///          ..element('break');
  /// });
  /// ```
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
    if (namespacePrefix != null && effectiveNamespaceUri != null) {
      throw ArgumentError(
        'Both prefix and uri were specified: '
        '$namespacePrefix and $effectiveNamespaceUri',
      );
    }
    if (namespacePrefix == ns.xmlns) {
      throw ArgumentError('Undefined namespace prefix: $namespacePrefix');
    }
    if (effectiveNamespaceUri != null) {
      if (effectiveNamespaceUri.isEmpty) {
        throw ArgumentError('Undefined namespace URI: $effectiveNamespaceUri');
      }
      if (effectiveNamespaceUri == ns.xmlnsUri) {
        throw ArgumentError(
          'The "${ns.xmlnsUri}" namespace URI cannot be bound.',
        );
      }
    }
    _namespaces.push();
    final state = ElementState();
    _elements.add(state);
    final XmlElement built;
    try {
      namespaceUris.forEach(this.namespaceUri);
      if (namespaceUris.isEmpty && namespaces != null) {
        // ignore: deprecated_member_use_from_same_package
        namespaces.forEach(this.namespace);
      }
      // Apply `xmlns` declarations from `attributes:` immediately so `nest`
      // sees them; defer regular entries only when `nest != null` so they
      // resolve against namespaces declared inside `nest`.
      var hasRegularAttributes = false;
      if (attributes.isNotEmpty) {
        for (final MapEntry(:key, :value) in attributes.entries) {
          if (_isNamespaceDeclarationName(key)) {
            _declareNamespaceAttribute(key, value);
          } else if (nest != null) {
            (state.pendingAttributes ??= []).add((key, value));
          } else {
            hasRegularAttributes = true;
          }
        }
      }
      // Pre-declare the element's own namespace URI before `nest` runs so
      // nested attributes and children inherit it (and `nest` can still evict
      // an unused auto-declared binding with an explicit declaration).
      if (autoDeclareNamespaces &&
          effectiveNamespaceUri != null &&
          _namespaces.lookupUri(effectiveNamespaceUri) == null) {
        final (prefix: namePrefix, local: _) = splitQualifiedName(name);
        _namespaces.autoDeclare(
          namePrefix,
          effectiveNamespaceUri,
          allowDefault: true,
        );
      }
      if (nest != null) {
        _insert(nest);
      }
      // Post-`nest` `_buildName` disables claiming the default `xmlns` so an
      // element cannot retroactively move unprefixed children into a namespace.
      final elementName = _buildName(
        name,
        prefix: namespacePrefix,
        uri: effectiveNamespaceUri,
      );
      if (hasRegularAttributes) {
        final table = state.attributes;
        if (!optimizeNamespaces || attributes.length == 1) {
          for (final MapEntry(:key, :value) in attributes.entries) {
            if (!_isNamespaceDeclarationName(key)) {
              _insertResolvedAttribute(table, key, value);
            }
          }
        } else {
          final resolved = <(XmlAttribute, NamespaceBinding?)>[];
          for (final MapEntry(:key, :value) in attributes.entries) {
            if (!_isNamespaceDeclarationName(key)) {
              _insertResolvedAttribute(table, key, value, resolved);
            }
          }
          _markSurvivingBindings(table, resolved);
        }
      } else if (state.pendingAttributes != null ||
          state.insertedAttributes != null) {
        _resolveAttributes(state);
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

  /// Adds an [XmlAttribute] node with the provided [name] and [value].
  ///
  /// Throws a [StateError] if called outside of an element.
  ///
  /// If [value] is `null`, any existing attribute with the resolved name is
  /// removed without declaring or marking namespaces as used.
  ///
  /// When neither [namespacePrefix] nor [namespaceUri] is provided and [name]
  /// is `xmlns` or `xmlns:*`, the call delegates to [namespaceUri] (and throws
  /// an [ArgumentError] if [value] is `null`). Throws an [ArgumentError] if a
  /// resolved regular attribute would have a reserved namespace declaration
  /// name (`xmlns` or `xmlns:*`) or attempts to remove a namespace declaration.
  ///
  /// For the namespace either a [namespacePrefix] or a [namespaceUri] can be
  /// provided, but not both. If neither is provided and [name] contains an
  /// inline prefix (`prefix:local`), that prefix is resolved against in-scope
  /// bindings (including the built-in `xml` namespace). When
  /// [autoDeclareNamespaces] is `true`, an undeclared [namespaceUri] is
  /// automatically declared on the enclosing element.
  ///
  /// To generate an element with the tag _message_ and the
  /// attribute _lang="en"_ one would write:
  ///
  /// ```dart
  /// builder.element('message', nest: () {
  ///    builder.attribute('lang', 'en');
  /// });
  /// ```
  void attribute(
    String name,
    Object? value, {
    String? namespaceUri,
    String? namespacePrefix,
    XmlAttributeType? attributeType,
    @Deprecated('Use `namespaceUri` instead') String? namespace,
  }) {
    final state = _currentElement;
    final effectiveNamespaceUri = namespaceUri ?? namespace;
    if (namespacePrefix != null && effectiveNamespaceUri != null) {
      throw ArgumentError(
        'Both prefix and uri were specified: '
        '$namespacePrefix and $effectiveNamespaceUri',
      );
    }
    if (namespacePrefix == null &&
        effectiveNamespaceUri == null &&
        _isNamespaceDeclarationName(name)) {
      if (value == null) {
        throw ArgumentError('Cannot remove namespace declaration "$name".');
      }
      _declareNamespaceAttribute(
        name,
        value.toString(),
        attributeType: attributeType ?? XmlAttributeType.DOUBLE_QUOTE,
      );
      return;
    }
    if (value != null) {
      final attributeName = _buildName(
        name,
        prefix: namespacePrefix,
        uri: effectiveNamespaceUri,
        isAttribute: true,
      );
      final attr = XmlAttribute(
        attributeName,
        value.toString(),
        attributeType ?? XmlAttributeType.DOUBLE_QUOTE,
      );
      state.setAttribute(attr);
    } else {
      _removeAttribute(
        state,
        name,
        prefix: namespacePrefix,
        uri: effectiveNamespaceUri,
      );
    }
  }

  /// Adds a raw XML string.
  ///
  /// The string is parsed as an [XmlDocumentFragment].
  ///
  /// Throws an [XmlParserException] if the input is invalid.
  ///
  /// To generate a bookshelf element with two predefined book elements, one
  /// would write:
  ///
  /// ```dart
  /// builder.element('bookshelf', nest: () {
  ///   builder.xml('<book><title>Growing a Language</title></book>');
  ///   builder.xml('<book><title>Learning XML</title></book>');
  /// });
  /// ```
  void xml(String input, {XmlEntityMapping? entityMapping}) {
    final fragment = XmlDocumentFragment.parse(
      input,
      entityMapping: entityMapping,
    );
    _children.add(fragment);
  }

  /// Binds a namespace [prefix] to the provided [uri].
  ///
  /// The [prefix] can be `null` or empty to declare a default namespace. The
  /// [uri] can be `null` or empty to undeclare a namespace. Throws a
  /// [StateError] if called outside of an element, or an [ArgumentError] if the
  /// [prefix] or [uri] is invalid or conflicts with an existing declaration on
  /// the same element.
  ///
  /// Namespace declarations inside an element's `nest` callback should be
  /// called before adding child elements or attributes that depend on them, as
  /// children and attributes added in `nest` resolve namespaces against the
  /// bindings currently in scope.
  ///
  /// For example, to bind the `xsd` prefix:
  ///
  /// ```dart
  /// builder.element('schema', nest: () {
  ///   builder.namespaceUri('xsd', 'http://www.w3.org/2001/XMLSchema');
  /// });
  /// ```
  void namespaceUri(String? prefix, String? uri) =>
      _namespaces.declare(prefix, uri);

  /// Binds a namespace [prefix] to the provided [uri].
  ///
  /// The [prefix] can be omitted to declare a default namespace. Throws a
  /// [StateError] if called outside of an element, or an [ArgumentError] if the
  /// [prefix] or [uri] is invalid or conflicts with an existing declaration.
  ///
  /// For example, to bind the `xsd` prefix:
  ///
  /// ```dart
  /// builder.element('schema', nest: () {
  ///   builder.namespace('http://www.w3.org/2001/XMLSchema', 'xsd');
  /// });
  /// ```
  @Deprecated('Use `namespaceUri` instead')
  void namespace(String uri, [String? prefix]) {
    namespaceUri(prefix, uri);
  }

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

  // Checks lexical `xmlns` / `xmlns:*` names (including malformed `xmlns:`).
  bool _isNamespaceDeclarationName(String name) =>
      name == ns.xmlns || name.startsWith('${ns.xmlns}:');

  // Routes a `xmlns` or `xmlns:*` attribute through `NamespaceScope.declare`.
  // Rejects empty prefixes such as `'xmlns:'`.
  void _declareNamespaceAttribute(
    String name,
    String value, {
    XmlAttributeType attributeType = XmlAttributeType.DOUBLE_QUOTE,
  }) {
    if (name == ns.xmlns) {
      _namespaces.declare(null, value, attributeType: attributeType);
    } else {
      final prefix = name.substring(ns.xmlns.length + 1);
      if (prefix.isEmpty) {
        throw ArgumentError('Invalid namespace declaration name: $name');
      }
      _namespaces.declare(prefix, value, attributeType: attributeType);
    }
  }

  // Resolves an element or attribute [XmlName] against in-scope namespaces.
  //
  // Auto-declaration here passes `allowDefault: false` because:
  // - attributes cannot inherit or claim a default namespace in XML, and
  // - elements reach this after `nest` (their pre-`nest` opportunity to claim
  //   the default namespace already ran), so claiming `xmlns` here would
  //   silently move unprefixed children into the new namespace.
  //
  // For regular attributes (`isAttribute: true`), resolved names matching
  // `xmlns` or `xmlns:*` (for example via `namespacePrefix: ''` or an active
  // default namespace) are rejected before marking any binding as used.
  XmlName _buildName(
    String name, {
    String? prefix,
    String? uri,
    bool isAttribute = false,
  }) {
    final (prefix: namePrefix, local: localName) = splitQualifiedName(name);
    NamespaceBinding? resolved;
    if (prefix != null) {
      final normalizedPrefix = prefix.isEmpty ? null : prefix;
      resolved = _namespaces.lookupPrefix(normalizedPrefix);
      if (resolved == null || resolved.uri == null) {
        throw ArgumentError('Undefined namespace prefix: $prefix');
      }
    } else if (uri != null) {
      if (uri.isEmpty) {
        throw ArgumentError('Undefined namespace URI: $uri');
      }
      resolved = _namespaces.lookupUri(uri);
      if (resolved == null) {
        if (!autoDeclareNamespaces) {
          throw ArgumentError('Undefined namespace URI: $uri');
        }
        resolved = _namespaces.autoDeclare(
          namePrefix,
          uri,
          allowDefault: false,
        );
      }
    } else {
      resolved = _namespaces.lookupPrefix(namePrefix);
    }
    final xmlName = resolved != null
        ? XmlName.parts(
            localName,
            prefix: resolved.prefix,
            namespaceUri: resolved.uri,
          )
        : XmlName.parts(localName, prefix: namePrefix);
    if (isAttribute && _isNamespaceDeclarationName(xmlName.qualified)) {
      throw ArgumentError(
        'Cannot add reserved namespace declaration attribute '
        '"${xmlName.qualified}".',
      );
    }
    resolved?.markUsed();
    return xmlName;
  }

  // Removes an existing regular attribute without auto-declaring or marking
  // namespaces as used.
  //
  // Unbound prefixes or empty/unbound URIs are intentional no-ops, except when
  // the removal explicitly targets a reserved namespace declaration (`xmlns`,
  // `xmlns:*`, or `http://www.w3.org/2000/xmlns/`), which throws `ArgumentError`.
  void _removeAttribute(
    ElementState state,
    String name, {
    String? prefix,
    String? uri,
  }) {
    final (prefix: namePrefix, local: localName) = splitQualifiedName(name);
    if (prefix != null) {
      if (prefix == ns.xmlns) {
        throw ArgumentError(
          'Cannot remove namespace declaration "${ns.xmlns}:$localName".',
        );
      }
      if (prefix.isEmpty && _isNamespaceDeclarationName(localName)) {
        throw ArgumentError(
          'Cannot remove namespace declaration "$localName".',
        );
      }
      final normalizedPrefix = prefix.isEmpty ? null : prefix;
      final resolved = _namespaces.lookupPrefix(normalizedPrefix);
      final resolvedUri = resolved?.uri;
      if (resolved == null || resolvedUri == null) return;
      final resolvedPrefix = resolved.prefix;
      if (resolvedPrefix == null) {
        state.applyAttribute((table) => table.removeUnprefixed(localName));
      } else {
        final qualifiedName = XmlName.parts(
          localName,
          prefix: resolvedPrefix,
        ).qualified;
        state.applyAttribute(
          (table) => table.removePrefixed(
            resolvedUri,
            localName,
            qualifiedName: qualifiedName,
          ),
        );
      }
    } else if (uri != null) {
      if (uri == ns.xmlnsUri) {
        throw ArgumentError(
          'Cannot remove namespace declaration "$localName".',
        );
      }
      if (uri.isEmpty) return;
      state.applyAttribute(
        (table) => table.removeByNamespaceUri(uri, localName),
      );
    } else if (namePrefix == null) {
      state.applyAttribute((table) => table.removeUnprefixed(localName));
    } else {
      final resolved = _namespaces.lookupPrefix(namePrefix);
      final resolvedUri = resolved?.uri;
      if (resolvedUri != null) {
        state.applyAttribute(
          (table) =>
              table.removePrefixed(resolvedUri, localName, qualifiedName: name),
        );
      } else {
        state.applyAttribute((table) => table.removeQualified(name));
      }
    }
  }

  // Finds the active namespace binding matching a raw inserted [XmlAttribute]
  // when its URI matches the current binding for its prefix, or when it is a
  // prefixed attribute constructed without a `namespaceUri` (`null`).
  NamespaceBinding? _resolveRawAttributeBinding(XmlAttribute attribute) {
    final resolved = _namespaces.lookupPrefix(attribute.name.prefix);
    if (resolved != null &&
        (attribute.name.namespaceUri == resolved.uri ||
            (attribute.name.prefix != null &&
                attribute.name.namespaceUri == null))) {
      return resolved;
    }
    return null;
  }

  // Resolves a regular `(name, value)` entry from `attributes:` against the
  // active namespace scope and stores it in `table`. When `tracking` is null,
  // marks the binding used immediately; otherwise appends `(attr, binding)` so
  // `_resolveAttributes` only marks bindings that survive `attributeOps`.
  void _insertResolvedAttribute(
    AttributeTable table,
    String name,
    String value, [
    List<(XmlAttribute, NamespaceBinding?)>? tracking,
  ]) {
    final (prefix: namePrefix, local: localName) = splitQualifiedName(name);
    final binding = _namespaces.lookupPrefix(namePrefix);
    final xmlName = binding != null
        ? XmlName.parts(
            localName,
            prefix: binding.prefix,
            namespaceUri: binding.uri,
          )
        : XmlName.parts(localName, prefix: namePrefix);
    final attr = XmlAttribute(xmlName, value);
    table.set(attr);
    if (tracking != null) {
      tracking.add((attr, binding));
    } else {
      binding?.markUsed();
    }
  }

  // Finalizes deferred `attributes:` entries, replays any queued `nest`
  // attribute mutations in order, and marks surviving referenced bindings as
  // used so `optimizeNamespaces` never strips needed declarations.
  void _resolveAttributes(ElementState state) {
    final pending = state.pendingAttributes;
    if (pending != null) {
      final table = state.attributes;
      final ops = state.attributeOps;
      if (ops == null && (!optimizeNamespaces || pending.length == 1)) {
        for (final (attrName, attrValue) in pending) {
          _insertResolvedAttribute(table, attrName, attrValue);
        }
      } else {
        final resolved = <(XmlAttribute, NamespaceBinding?)>[];
        for (final (attrName, attrValue) in pending) {
          _insertResolvedAttribute(table, attrName, attrValue, resolved);
        }
        if (ops != null) {
          for (final op in ops) {
            op(table);
          }
        }
        _markSurvivingBindings(table, resolved);
      }
    }
    final inserted = state.insertedAttributes;
    if (inserted != null) {
      for (final attr in inserted) {
        if (state.attributes.containsIdentical(attr)) {
          _resolveRawAttributeBinding(attr)?.markUsed();
        }
      }
    }
  }

  // Marks namespace bindings as used only for attributes that survived
  // multi-prefix deduplication and `nest` overrides/removals.
  void _markSurvivingBindings(
    AttributeTable table,
    List<(XmlAttribute, NamespaceBinding?)> resolved,
  ) {
    for (final (attr, binding) in resolved) {
      if (binding != null && table.containsIdentical(attr)) {
        binding.markUsed();
      }
    }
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
      case final void Function(XmlBuilder) fn:
        fn(this);
      case Iterable():
        value.forEach(_insert);
      case XmlNode():
        switch (value) {
          // Text nodes need to be unwrapped for merging.
          case XmlText():
            text(value.value);
          // Attributes delegate namespace declarations and copy regular ones.
          case XmlAttribute():
            if (value.isNamespaceDeclaration) {
              _declareNamespaceAttribute(
                value.name.qualified,
                value.value,
                attributeType: value.attributeType,
              );
            } else {
              final state = _currentElement;
              if (_isNamespaceDeclarationName(value.name.qualified)) {
                throw ArgumentError(
                  'Cannot add reserved namespace declaration attribute '
                  '"${value.name.qualified}".',
                );
              }
              final copy = value.copy();
              state.setAttribute(copy);
              (state.insertedAttributes ??= []).add(copy);
              final binding = _resolveRawAttributeBinding(copy);
              if (binding != null && binding.isAutoDeclared) {
                binding.isUsed = true;
              }
            }
          // Children nodes must be copied and added to the children list.
          case XmlElement() || XmlData() || XmlDeclaration():
            _children.add(value.copy());
          // Document fragments must be copied and unwrapped.
          case XmlDocumentFragment():
            value.children.map((element) => element.copy()).forEach(_insert);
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
