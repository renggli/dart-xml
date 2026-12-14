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
import 'namespace.dart';
import 'node.dart';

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
  new({this.optimizeNamespaces = false, this.autoDeclareNamespaces = false}) {
    _reset();
  }

  // The stack of node definitions.
  final _nodes = <NodeDefinition>[];

  // The namespace definitions by prefix.
  final _namespacePrefixes = <String?, List<NamespaceDefinition>>{};

  // The namespace definitions by URI.
  final _namespaceUris = <String?, List<NamespaceDefinition>>{};

  // Number of currently active prefix bindings that shadow an outer binding.
  var _shadowedPrefixCount = 0;

  // Built-in binding for the reserved `xml` namespace.
  static final _xmlDefinition = NamespaceDefinition(
    attribute: XmlAttribute(const XmlName.namespace(name: ns.xml), ns.xmlUri),
    prefix: ns.xml,
    uri: ns.xmlUri,
  );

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

  /// Adds an [XmlText] node with the provided [text].
  ///
  /// For example, to generate the text `Hello World` one would write:
  ///
  /// ```dart
  /// builder.text('Hello World');
  /// ```
  void text(Object text) {
    final children = _nodes.last.children;
    if (children.isNotEmpty) {
      final lastChild = children.last;
      if (lastChild is XmlText) {
        // Merge consecutive text nodes into one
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
    _nodes.last.children.add(XmlCDATA(text.toString()));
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
    _nodes.last.children.add(declaration);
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
    _nodes.last.children.add(XmlDoctype(name, externalId, internalSubset));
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
    _nodes.last.children.add(XmlProcessing(target, text.toString()));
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
    _nodes.last.children.add(XmlComment(text.toString()));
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
  /// element declaration, see [XmlBuilder.attribute] for details.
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
    final nodeDefinition = NodeDefinition();
    _nodes.add(nodeDefinition);
    try {
      namespaceUris.forEach(this.namespaceUri);
      if (namespaceUris.isEmpty && namespaces != null) {
        // ignore: deprecated_member_use_from_same_package
        namespaces.forEach(this.namespace);
      }
      if (autoDeclareNamespaces &&
          namespacePrefix == null &&
          effectiveNamespaceUri != null &&
          effectiveNamespaceUri.isNotEmpty &&
          _lookupNamespaceUri(effectiveNamespaceUri) == null) {
        final (prefix: namePrefix, local: _) = splitQualifiedName(name);
        _autoDeclareNamespace(
          namePrefix,
          effectiveNamespaceUri,
          isAttribute: false,
        );
      }
      attributes.forEach(attribute);
      if (nest != null) {
        _insert(nest);
      }
      nodeDefinition.name = _buildName(
        name,
        prefix: namespacePrefix,
        uri: effectiveNamespaceUri,
      );
      nodeDefinition.isSelfClosing = isSelfClosing;
      if (optimizeNamespaces) {
        for (final namespaceDefinition in nodeDefinition.namespaceDefinitions) {
          // Remove unused namespace definitions.
          if (!namespaceDefinition.isUsed) {
            nodeDefinition.attributes.remove(
              namespaceDefinition.attribute.name.qualified,
            );
          }
        }
      }
    } finally {
      // Cleanup the namespace lookup caches.
      for (final namespaceDefinition in nodeDefinition.namespaceDefinitions) {
        final prefixList = _namespacePrefixes[namespaceDefinition.prefix];
        if (prefixList != null) {
          prefixList.removeLast();
          if (prefixList.isNotEmpty) {
            _shadowedPrefixCount--;
          }
        }
        _namespaceUris[namespaceDefinition.uri]?.removeLast();
      }
      _nodes.removeLast();
    }
    _nodes.last.children.add(nodeDefinition.buildElement());
  }

  /// Adds an [XmlAttribute] node with the provided [name] and [value].
  ///
  /// If [value] is `null`, any existing attribute with the resolved name is
  /// removed without declaring or marking namespaces as used.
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
    final effectiveNamespaceUri = namespaceUri ?? namespace;
    final attributes = _nodes.last.attributes;
    if (value != null) {
      final attributeName = _buildName(
        name,
        prefix: namespacePrefix,
        uri: effectiveNamespaceUri,
        isAttribute: true,
      );
      attributes[attributeName.qualified] = XmlAttribute(
        attributeName,
        value.toString(),
        attributeType ?? XmlAttributeType.DOUBLE_QUOTE,
      );
    } else {
      final qualifiedName = _lookupQualifiedName(
        name,
        prefix: namespacePrefix,
        uri: effectiveNamespaceUri,
      );
      if (qualifiedName != null) {
        attributes.remove(qualifiedName);
      }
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
    _nodes.last.children.add(fragment);
  }

  /// Binds a namespace [prefix] to the provided [uri].
  ///
  /// The [prefix] can be `null` or empty to declare a default namespace. The
  /// [uri] can be `null` or empty to undeclare a namespace. Throws an
  /// [ArgumentError] if the [prefix] is invalid or conflicts with an existing
  /// declaration.
  ///
  /// For example, to bind the `xsd` prefix:
  ///
  /// ```dart
  /// builder.element('schema', nest: () {
  ///   builder.namespaceUri('xsd', 'http://www.w3.org/2001/XMLSchema');
  /// });
  /// ```
  void namespaceUri(String? prefix, String? uri) =>
      _namespaceUri(prefix, uri, isAutoDeclared: false);

  void _namespaceUri(
    String? prefix,
    String? uri, {
    required bool isAutoDeclared,
  }) {
    final normalizedPrefix = prefix == null || prefix.isEmpty ? null : prefix;
    final normalizedUri = uri == null || uri.isEmpty ? null : uri;
    assert(
      normalizedPrefix == null || !normalizedPrefix.contains('://'),
      '$normalizedPrefix contains a URL, which is most likely a bug',
    );
    if (normalizedPrefix == ns.xmlns || normalizedPrefix == ns.xml) {
      throw ArgumentError('The "$normalizedPrefix" prefix cannot be bound.');
    }
    final nodeDefinition = _nodes.last;
    if (!isAutoDeclared) {
      for (
        var i = nodeDefinition.namespaceDefinitions.length - 1;
        i >= 0;
        i--
      ) {
        final existing = nodeDefinition.namespaceDefinitions[i];
        if (existing.isAutoDeclared &&
            !existing.isUsed &&
            (existing.prefix == normalizedPrefix ||
                existing.uri == normalizedUri)) {
          _evictNamespaceDefinition(nodeDefinition, existing);
        }
      }
    }
    if (optimizeNamespaces &&
        _namespacePrefixes[normalizedPrefix]?.lastOrNull?.uri ==
            normalizedUri) {
      return;
    }
    final attribute = XmlAttribute(
      XmlName.namespace(name: normalizedPrefix),
      normalizedUri ?? '',
    );
    if (nodeDefinition.attributes.containsKey(attribute.qualifiedName)) {
      if (!isAutoDeclared) {
        for (final existing in nodeDefinition.namespaceDefinitions) {
          if (existing.isAutoDeclared &&
              existing.prefix == normalizedPrefix &&
              existing.uri == normalizedUri) {
            existing.isAutoDeclared = false;
            return;
          }
        }
      }
      throw ArgumentError(
        'The namespace "${normalizedPrefix ?? normalizedUri}" is already bound.',
      );
    }
    nodeDefinition.attributes[attribute.qualifiedName] = attribute;
    final definition = NamespaceDefinition(
      attribute: attribute,
      prefix: normalizedPrefix,
      uri: normalizedUri,
      isAutoDeclared: isAutoDeclared,
    );
    nodeDefinition.namespaceDefinitions.add(definition);
    final prefixList = _namespacePrefixes.putIfAbsent(
      normalizedPrefix,
      () => [],
    );
    if (prefixList.isNotEmpty) {
      _shadowedPrefixCount++;
    }
    prefixList.add(definition);
    _namespaceUris.putIfAbsent(normalizedUri, () => []).add(definition);
  }

  void _evictNamespaceDefinition(
    NodeDefinition nodeDefinition,
    NamespaceDefinition definition,
  ) {
    nodeDefinition.attributes.remove(definition.attribute.name.qualified);
    nodeDefinition.namespaceDefinitions.remove(definition);
    final prefixList = _namespacePrefixes[definition.prefix];
    if (prefixList != null && prefixList.remove(definition)) {
      if (prefixList.isNotEmpty) {
        _shadowedPrefixCount--;
      }
    }
    _namespaceUris[definition.uri]?.remove(definition);
  }

  /// Binds a namespace [prefix] to the provided [uri].
  ///
  /// The [prefix] can be omitted to declare a default namespace. Throws an
  /// [ArgumentError] if the [prefix] is invalid or conflicts with an existing
  /// declaration.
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
  XmlDocument buildDocument() => _build((builder) => builder.buildDocument());

  /// Builds and returns the resulting [XmlDocumentFragment].
  ///
  /// Resets the builder to its initial empty state.
  ///
  /// For example:
  ///
  /// ```dart
  /// final fragment = builder.buildFragment();
  /// ```
  XmlDocumentFragment buildFragment() =>
      _build((builder) => builder.buildFragment());

  // Internal method to build the final result and reset the builder.
  T _build<T extends XmlNode>(T Function(NodeDefinition definition) callback) {
    if (_nodes.length != 1) {
      throw StateError('Unable to build an incomplete DOM element.');
    }
    try {
      return callback(_nodes.last);
    } finally {
      _reset();
    }
  }

  // Internal method to reset the node stack.
  void _reset() {
    _nodes.clear();
    _namespacePrefixes.clear();
    _namespaceUris.clear();
    _shadowedPrefixCount = 0;
    _nodes.add(NodeDefinition());
  }

  // Internal method to build a name.
  XmlName _buildName(
    String name, {
    String? prefix,
    String? uri,
    bool isAttribute = false,
  }) {
    if (prefix != null && uri != null) {
      throw ArgumentError(
        'Both prefix and uri were specified: $prefix and $uri',
      );
    }
    NamespaceDefinition? definition;
    final (prefix: namePrefix, local: localName) = splitQualifiedName(name);
    if (prefix != null) {
      final normalizedPrefix = prefix.isEmpty ? null : prefix;
      definition = _lookupNamespacePrefix(normalizedPrefix);
      if (definition == null || definition.uri == null) {
        throw ArgumentError('Undefined namespace prefix: $prefix');
      }
    } else if (uri != null) {
      if (uri.isEmpty) {
        throw ArgumentError('Undefined namespace URI: $uri');
      }
      definition = _lookupNamespaceUri(uri);
      if (definition == null) {
        if (!autoDeclareNamespaces) {
          throw ArgumentError('Undefined namespace URI: $uri');
        }
        definition = _autoDeclareNamespace(
          namePrefix,
          uri,
          isAttribute: isAttribute,
        );
      }
    } else {
      definition = _lookupNamespacePrefix(namePrefix);
    }
    if (definition != null) {
      definition.isUsed = true;
      return XmlName.parts(
        localName,
        prefix: definition.prefix,
        namespaceUri: definition.uri,
      );
    }
    return XmlName(name);
  }

  NamespaceDefinition? _autoDeclareNamespace(
    String? namePrefix,
    String uri, {
    required bool isAttribute,
  }) {
    String? autoPrefix;
    if (namePrefix != null &&
        namePrefix != ns.xml &&
        namePrefix != ns.xmlns &&
        _namespacePrefixes[namePrefix]?.lastOrNull?.uri == null &&
        !_nodes.last.attributes.containsKey('${ns.xmlns}:$namePrefix')) {
      autoPrefix = namePrefix;
    } else if (namePrefix != null ||
        isAttribute ||
        _namespacePrefixes[null]?.lastOrNull?.uri != null ||
        _nodes.last.attributes.containsKey(ns.xmlns)) {
      var counter = 0;
      while ((_namespacePrefixes['ns$counter']?.isNotEmpty ?? false) ||
          _nodes.last.attributes.containsKey('${ns.xmlns}:ns$counter')) {
        counter++;
      }
      autoPrefix = 'ns$counter';
    } else {
      autoPrefix = null;
    }
    _namespaceUri(autoPrefix, uri, isAutoDeclared: true);
    return _namespaceUris[uri]?.lastOrNull;
  }

  // Internal method to resolve an existing qualified name without
  // auto-declaring or marking namespace definitions as used.
  String? _lookupQualifiedName(String name, {String? prefix, String? uri}) {
    if (prefix != null && uri != null) {
      throw ArgumentError(
        'Both prefix and uri were specified: $prefix and $uri',
      );
    }
    final (prefix: _, local: localName) = splitQualifiedName(name);
    NamespaceDefinition? definition;
    if (prefix != null) {
      final normalizedPrefix = prefix.isEmpty ? null : prefix;
      definition = _lookupNamespacePrefix(normalizedPrefix);
      if (definition == null || definition.uri == null) return null;
    } else if (uri != null) {
      definition = _lookupNamespaceUri(uri);
      if (definition == null) return null;
    } else {
      return name;
    }
    return XmlName.parts(localName, prefix: definition.prefix).qualified;
  }

  // Internal method to look up a namespace binding by prefix.
  NamespaceDefinition? _lookupNamespacePrefix(String? prefix) =>
      prefix == ns.xml
      ? _xmlDefinition
      : _namespacePrefixes[prefix]?.lastOrNull;

  // Internal method to look up an unshadowed namespace binding by URI.
  NamespaceDefinition? _lookupNamespaceUri(String uri) {
    final definitions = _namespaceUris[uri];
    if (definitions != null && definitions.isNotEmpty) {
      if (_shadowedPrefixCount == 0) {
        return definitions.last;
      }
      for (var i = definitions.length - 1; i >= 0; i--) {
        final definition = definitions[i];
        if (identical(
          _namespacePrefixes[definition.prefix]?.lastOrNull,
          definition,
        )) {
          return definition;
        }
      }
    }
    return uri == ns.xmlUri ? _xmlDefinition : null;
  }

  // Internal method to add children to the current element.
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
          // Attributes must be copied and added to the attributes list.
          case XmlAttribute():
            _nodes.last.attributes[value.qualifiedName] = value.copy();
          // Children nodes must be copied and added to the children list.
          case XmlElement() || XmlData() || XmlDeclaration():
            _nodes.last.children.add(value.copy());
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

/// Callback function without arguments.
@Deprecated('Use `void Function()` instead')
typedef Callback = void Function();

/// Callback function with an [XmlBuilder] argument.
@Deprecated('Use `void Function(XmlBuilder builder)` instead')
typedef CallbackWithBuilder = void Function(XmlBuilder builder);
