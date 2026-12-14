import 'package:meta/meta.dart';

import '../entities/default_mapping.dart';
import '../entities/entity_mapping.dart';
import '../enums/attribute_type.dart';
import '../mixins/has_attributes.dart';
import '../mixins/has_visitor.dart';
import '../nodes/attribute.dart';
import '../nodes/cdata.dart';
import '../nodes/comment.dart';
import '../nodes/declaration.dart';
import '../nodes/doctype.dart';
import '../nodes/document.dart';
import '../nodes/document_fragment.dart';
import '../nodes/element.dart';
import '../nodes/namespace.dart';
import '../nodes/processing.dart';
import '../nodes/text.dart';
import '../utils/name.dart';
import '../utils/namespace.dart' as ns;
import '../utils/token.dart';
import 'visitor.dart';

/// A visitor that writes XML nodes exactly as they were parsed.
class XmlWriter with XmlVisitor {
  /// Creates an [XmlWriter] writing to [buffer].
  ///
  /// If [repairNamespaces] is `true`, in-scope namespaces are tracked, missing
  /// `xmlns` declarations (including `xmlns=""` undeclarations for no-namespace
  /// elements inside a default namespace) are synthesized on elements, and
  /// conflicting or unprefixed namespaced names receive non-conflicting
  /// prefixes during serialization.
  new(
    this.buffer, {
    XmlEntityMapping? entityMapping,
    this.repairNamespaces = false,
  }) : entityMapping = entityMapping ?? defaultEntityMapping;

  /// The sink receiving the serialized XML output.
  final StringSink buffer;

  /// The entity mapping used to encode text and attribute values.
  final XmlEntityMapping entityMapping;

  /// Whether missing `xmlns` declarations, `xmlns=""` undeclarations, and
  /// non-conflicting prefixes are synthesized during serialization.
  final bool repairNamespaces;

  Map<String, String>? _namespaceScope;
  XmlElement? _currentElement;
  XmlName? _currentElementName;
  List<XmlAttribute>? _currentAttributes;
  static const _initialScope = {ns.xml: ns.xmlUri};

  @override
  void visitAttribute(XmlAttribute node) {
    visit(node.name);
    buffer.write(XmlToken.equals);
    buffer.write(
      entityMapping.encodeAttributeValueWithQuotes(
        node.value,
        node.attributeType,
      ),
    );
  }

  @override
  void visitCDATA(XmlCDATA node) {
    buffer.write(XmlToken.openCDATA);
    buffer.write(node.value);
    buffer.write(XmlToken.closeCDATA);
  }

  @override
  void visitComment(XmlComment node) {
    buffer.write(XmlToken.openComment);
    buffer.write(node.value);
    buffer.write(XmlToken.closeComment);
  }

  @override
  void visitDeclaration(XmlDeclaration node) {
    buffer.write(XmlToken.openDeclaration);
    writeAttributes(node);
    buffer.write(XmlToken.closeDeclaration);
  }

  @override
  void visitDoctype(XmlDoctype node) {
    buffer.write(XmlToken.openDoctype);
    buffer.write(XmlToken.whitespace);
    buffer.write(node.name);
    if (node.externalId != null) {
      buffer.write(XmlToken.whitespace);
      buffer.write(node.externalId);
    }
    if (node.internalSubset != null) {
      buffer.write(XmlToken.whitespace);
      buffer.write(XmlToken.openDoctypeIntSubset);
      buffer.write(node.internalSubset);
      buffer.write(XmlToken.closeDoctypeIntSubset);
    }
    buffer.write(XmlToken.closeDoctype);
  }

  @override
  void visitDocument(XmlDocument node) {
    writeIterable(node.children);
  }

  @override
  void visitDocumentFragment(XmlDocumentFragment node) {
    writeIterable(node.children);
  }

  @override
  void visitElement(XmlElement node) {
    withNamespaceScope(node, () {
      final elementName = elementNameFor(node);
      buffer.write(XmlToken.openElement);
      visit(elementName);
      writeAttributes(node);
      if (node.children.isEmpty && node.isSelfClosing) {
        buffer.write(XmlToken.closeEndElement);
      } else {
        buffer.write(XmlToken.closeElement);
        writeIterable(node.children);
        buffer.write(XmlToken.openEndElement);
        visit(elementName);
        buffer.write(XmlToken.closeElement);
      }
    });
  }

  @override
  void visitName(XmlName name) {
    buffer.write(name.qualified);
  }

  @override
  void visitNamespace(XmlNamespace node) {
    buffer.write(ns.xmlns);
    if (node.prefix.isNotEmpty) {
      buffer.write(XmlToken.namespace);
      buffer.write(node.prefix);
    }
    buffer.write(XmlToken.equals);
    buffer.write(
      entityMapping.encodeAttributeValueWithQuotes(
        node.uri,
        XmlAttributeType.DOUBLE_QUOTE,
      ),
    );
  }

  @override
  void visitProcessing(XmlProcessing node) {
    buffer.write(XmlToken.openProcessing);
    buffer.write(node.target);
    if (node.value.isNotEmpty) {
      buffer.write(XmlToken.whitespace);
      buffer.write(node.value);
    }
    buffer.write(XmlToken.closeProcessing);
  }

  @override
  void visitText(XmlText node) {
    buffer.write(entityMapping.encodeText(node.value));
  }

  /// Writes the attributes of [node] to [buffer].
  void writeAttributes(XmlHasAttributes node) {
    final attributes = attributesFor(node);
    if (attributes.isNotEmpty) {
      buffer.write(XmlToken.whitespace);
      writeIterable(attributes, XmlToken.whitespace);
    }
  }

  /// Executes [callback] with [node]'s namespace bindings pushed onto the scope.
  @protected
  void withNamespaceScope(XmlElement node, void Function() callback) {
    if (!repairNamespaces) {
      callback();
      return;
    }
    final previousScope = _namespaceScope;
    final previousElement = _currentElement;
    final previousElementName = _currentElementName;
    final previousAttributes = _currentAttributes;
    _pushNamespaceScope(node);
    try {
      callback();
    } finally {
      _namespaceScope = previousScope;
      _currentElement = previousElement;
      _currentElementName = previousElementName;
      _currentAttributes = previousAttributes;
    }
  }

  /// Returns the effective name of [node], reflecting any repaired prefix.
  @protected
  XmlName elementNameFor(XmlElement node) {
    if (repairNamespaces &&
        identical(node, _currentElement) &&
        _currentElementName != null) {
      return _currentElementName!;
    }
    return node.name;
  }

  /// Returns the attributes of [node], including any repaired `xmlns` declarations.
  List<XmlAttribute> attributesFor(XmlHasAttributes node) {
    if (repairNamespaces &&
        identical(node, _currentElement) &&
        _currentAttributes != null) {
      return _currentAttributes!;
    }
    return node.attributes;
  }

  void _pushNamespaceScope(XmlElement node) {
    final currentScope = Map<String, String>.of(
      _namespaceScope ?? _initialScope,
    );
    final usedPrefixes = <String>{};
    for (final attribute in node.attributes) {
      if (attribute.name.prefix == ns.xmlns) {
        currentScope[attribute.name.local] = attribute.value;
        usedPrefixes.add(attribute.name.local);
      } else if (attribute.name.local == ns.xmlns &&
          attribute.name.prefix == null) {
        currentScope[''] = attribute.value;
        usedPrefixes.add('');
      }
    }

    final repairs = <XmlAttribute>[];
    XmlName? rewrittenElementName;

    final elementUri = node.name.namespaceUri;
    final elementPrefix = node.name.prefix ?? '';
    if (elementPrefix == ns.xml ||
        elementPrefix == ns.xmlns ||
        elementUri == ns.xmlnsUri) {
      // Never synthesize xmlns:xml, xmlns:xmlns, or bindings to the xmlns URI.
    } else if (elementUri == ns.xmlUri) {
      rewrittenElementName = XmlName.parts(
        node.name.local,
        prefix: ns.xml,
        namespaceUri: elementUri,
      );
    } else if (elementUri != null && elementUri.isNotEmpty) {
      if (currentScope[elementPrefix] != elementUri) {
        if (!usedPrefixes.contains(elementPrefix)) {
          currentScope[elementPrefix] = elementUri;
          usedPrefixes.add(elementPrefix);
          repairs.add(
            XmlAttribute(
              elementPrefix.isEmpty
                  ? const XmlName.namespace()
                  : XmlName.namespace(name: elementPrefix),
              elementUri,
            )..attachParent(node),
          );
        } else {
          final resolvedPrefix = _resolvePrefixForUri(
            node,
            currentScope,
            usedPrefixes,
            repairs,
            elementUri,
          );
          rewrittenElementName = XmlName.parts(
            node.name.local,
            prefix: resolvedPrefix,
            namespaceUri: elementUri,
          );
        }
      } else {
        usedPrefixes.add(elementPrefix);
      }
    } else if (elementPrefix.isEmpty &&
        (currentScope['']?.isNotEmpty ?? false)) {
      if (!usedPrefixes.contains('')) {
        currentScope[''] = '';
        usedPrefixes.add('');
        repairs.add(
          XmlAttribute(const XmlName.namespace(), '')..attachParent(node),
        );
      }
    }

    List<XmlAttribute>? rewrittenAttributes;
    for (var i = 0; i < node.attributes.length; i++) {
      final attribute = node.attributes[i];
      if (attribute.isNamespaceDeclaration) continue;
      final attrUri = attribute.name.namespaceUri;
      if (attrUri == null || attrUri.isEmpty || attrUri == ns.xmlnsUri) {
        continue;
      }
      final attrPrefix = attribute.name.prefix;
      if (attrPrefix == ns.xml || attrPrefix == ns.xmlns) continue;
      if (attrUri == ns.xmlUri) {
        rewrittenAttributes ??= List<XmlAttribute>.of(node.attributes);
        rewrittenAttributes[i] = XmlAttribute(
          XmlName.parts(
            attribute.name.local,
            prefix: ns.xml,
            namespaceUri: attrUri,
          ),
          attribute.value,
          attribute.attributeType,
        )..attachParent(node);
      } else if (attrPrefix == null || attrPrefix.isEmpty) {
        if (currentScope[''] == attrUri) continue;
        final resolvedPrefix = _resolvePrefixForUri(
          node,
          currentScope,
          usedPrefixes,
          repairs,
          attrUri,
        );
        rewrittenAttributes ??= List<XmlAttribute>.of(node.attributes);
        rewrittenAttributes[i] = XmlAttribute(
          XmlName.parts(
            attribute.name.local,
            prefix: resolvedPrefix,
            namespaceUri: attrUri,
          ),
          attribute.value,
          attribute.attributeType,
        )..attachParent(node);
      } else if (currentScope[attrPrefix] != attrUri) {
        if (!usedPrefixes.contains(attrPrefix)) {
          currentScope[attrPrefix] = attrUri;
          usedPrefixes.add(attrPrefix);
          repairs.add(
            XmlAttribute(XmlName.namespace(name: attrPrefix), attrUri)
              ..attachParent(node),
          );
        } else {
          final resolvedPrefix = _resolvePrefixForUri(
            node,
            currentScope,
            usedPrefixes,
            repairs,
            attrUri,
          );
          rewrittenAttributes ??= List<XmlAttribute>.of(node.attributes);
          rewrittenAttributes[i] = XmlAttribute(
            XmlName.parts(
              attribute.name.local,
              prefix: resolvedPrefix,
              namespaceUri: attrUri,
            ),
            attribute.value,
            attribute.attributeType,
          )..attachParent(node);
        }
      } else {
        usedPrefixes.add(attrPrefix);
      }
    }

    _namespaceScope = currentScope;
    _currentElement = node;
    _currentElementName = rewrittenElementName;
    if (rewrittenAttributes != null || repairs.isNotEmpty) {
      _currentAttributes = [
        ...(rewrittenAttributes ?? node.attributes),
        ...repairs,
      ];
    } else {
      _currentAttributes = null;
    }
  }

  String _resolvePrefixForUri(
    XmlElement node,
    Map<String, String> scope,
    Set<String> usedPrefixes,
    List<XmlAttribute> repairs,
    String uri,
  ) {
    for (final MapEntry(:key, :value) in scope.entries) {
      if (key.isNotEmpty && value == uri) {
        usedPrefixes.add(key);
        return key;
      }
    }
    var counter = 0;
    while (scope.containsKey('ns$counter')) {
      counter++;
    }
    final prefix = 'ns$counter';
    scope[prefix] = uri;
    usedPrefixes.add(prefix);
    repairs.add(
      XmlAttribute(XmlName.namespace(name: prefix), uri)..attachParent(node),
    );
    return prefix;
  }

  /// Visits each item in [nodes], inserting [separator] between consecutive items.
  void writeIterable(Iterable<XmlHasVisitor> nodes, [String? separator]) {
    final iterator = nodes.iterator;
    if (iterator.moveNext()) {
      if (separator == null || separator.isEmpty) {
        do {
          visit(iterator.current);
        } while (iterator.moveNext());
      } else {
        visit(iterator.current);
        while (iterator.moveNext()) {
          buffer.write(separator);
          visit(iterator.current);
        }
      }
    }
  }
}
