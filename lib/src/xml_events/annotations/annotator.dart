import 'package:collection/collection.dart';

import '../../xml/exceptions/attribute_exception.dart';
import '../../xml/exceptions/namespace_exception.dart';
import '../../xml/exceptions/parser_exception.dart';
import '../../xml/exceptions/tag_exception.dart';
import '../../xml/utils/namespace.dart' as ns;
import '../event.dart';
import '../events/declaration.dart';
import '../events/doctype.dart';
import '../events/end_element.dart';
import '../events/start_element.dart';
import '../utils/event_attribute.dart';
import 'has_name.dart';

/// Annotates [XmlEvent] instances with metadata, such as the underlying buffer,
/// the position in said buffer, the parent event, and namespaces. This class
/// also has the ability to validate parents and namespaces.
class XmlAnnotator {
  new({
    required this.validateNesting,
    required this.validateNamespace,
    required this.validateDocument,
    this.validateAttributes = false,
    required this.withBuffer,
    required this.withLocation,
    required this.withNamespace,
    required this.withParent,
  });

  final bool validateNesting;
  final bool validateNamespace;
  final bool validateDocument;
  final bool validateAttributes;
  final bool withBuffer;
  final bool withLocation;
  final bool withNamespace;
  final bool withParent;

  // State to validate parent relationship.
  final List<XmlStartElementEvent> _parents = [];

  // State with the active namespace declarations.
  final Map<String?, List<String?>> _namespaces = {};

  // State to validate document root.
  var _hasDeclaration = false;
  var _hasDoctype = false;
  var _hasElement = false;

  void annotate(XmlEvent event, {String? buffer, int? start, int? stop}) {
    if (withBuffer) {
      event.attachBuffer(buffer);
    }
    if (withLocation) {
      event.attachLocation(start, stop);
    }
    if (withParent && _parents.isNotEmpty) {
      event.attachParent(_parents.last);
    }
    switch (event) {
      case XmlStartElementEvent():
        _handleStartElement(event, buffer, start);
      case XmlEndElementEvent():
        _handleEndElement(event, buffer, start);
      case XmlDeclarationEvent():
        if (validateDocument) {
          _handleDocument(event, buffer, start);
        }
        if (validateAttributes) {
          _handleDeclarationAttributes(event, buffer, start);
        }
      default:
        if (validateDocument) {
          _handleDocument(event, buffer, start);
        }
    }
  }

  void _handleStartElementAttributes(
    XmlStartElementEvent event,
    String? buffer,
    int? start,
  ) {
    if (event.attributes.length < 2) return;
    final names = <String>{};
    final trackNamespaces = withNamespace || validateNamespace;
    String? firstUri;
    String? firstLocal;
    Set<(String, String)>? expandedNames;
    for (final attribute in event.attributes) {
      if (!names.add(attribute.name)) {
        throw XmlAttributeException.duplicateAttribute(
          attribute.name,
          buffer: buffer,
          position: start,
        );
      }
      if (trackNamespaces && attribute.namespacePrefix != null) {
        final namespaceUri = withNamespace
            ? attribute.namespaceUri
            : _resolveNamespaceUri(attribute);
        if (namespaceUri != null) {
          final localName = attribute.localName;
          if (firstUri == null || firstLocal == null) {
            firstUri = namespaceUri;
            firstLocal = localName;
          } else if (expandedNames == null) {
            if (firstUri == namespaceUri && firstLocal == localName) {
              throw XmlAttributeException.duplicateAttribute(
                attribute.name,
                buffer: buffer,
                position: start,
              );
            }
            expandedNames = {(firstUri, firstLocal), (namespaceUri, localName)};
          } else if (!expandedNames.add((namespaceUri, localName))) {
            throw XmlAttributeException.duplicateAttribute(
              attribute.name,
              buffer: buffer,
              position: start,
            );
          }
        }
      }
    }
  }

  void _handleDeclarationAttributes(
    XmlDeclarationEvent event,
    String? buffer,
    int? start,
  ) {
    if (event.attributes.length < 2) return;
    final names = <String>{};
    for (final attribute in event.attributes) {
      if (!names.add(attribute.name)) {
        throw XmlAttributeException.duplicateAttribute(
          attribute.name,
          buffer: buffer,
          position: start,
        );
      }
    }
  }

  void close({String? buffer, int? position}) {
    // Validate the parent relationship.
    if (validateNesting && _parents.isNotEmpty) {
      throw XmlTagException.missingClosingTag(
        _parents.last.name,
        buffer: buffer,
        position: position,
      );
    }
    // Validate the document root events.
    if (validateDocument && !_hasElement) {
      throw XmlParserException(
        'Expected a single root element',
        buffer: buffer,
        position: position,
      );
    }
  }

  void _handleStartElement(
    XmlStartElementEvent event,
    String? buffer,
    int? start,
  ) {
    final trackNamespaces = withNamespace || validateNamespace;
    if (trackNamespaces) {
      for (final attribute in event.attributes) {
        _addNamespace(attribute);
      }
    }
    var keepNamespaces = false;
    try {
      if (trackNamespaces) {
        _annotateNamespaceUri(event, buffer, start);
        for (final attribute in event.attributes) {
          _annotateNamespaceUri(attribute, buffer, start);
        }
      }
      if (validateDocument) {
        _handleDocument(event, buffer, start);
      }
      if (validateAttributes) {
        _handleStartElementAttributes(event, buffer, start);
      }
      if (withParent) {
        for (final attribute in event.attributes) {
          attribute.attachParent(event);
        }
      }
      if (!event.isSelfClosing) {
        _parents.add(event);
        keepNamespaces = true;
      }
    } finally {
      if (trackNamespaces && !keepNamespaces) {
        for (final attribute in event.attributes) {
          _removeNamespace(attribute);
        }
      }
    }
  }

  void _handleEndElement(XmlEndElementEvent event, String? buffer, int? start) {
    if (validateNesting) {
      if (_parents.isEmpty) {
        throw XmlTagException.unexpectedClosingTag(
          event.name,
          buffer: buffer,
          position: start,
        );
      } else if (_parents.last.name != event.name) {
        throw XmlTagException.mismatchClosingTag(
          _parents.last.name,
          event.name,
          buffer: buffer,
          position: start,
        );
      }
    }
    if (withNamespace || validateNamespace) {
      _annotateNamespaceUri(event, buffer, start);
    }
    if (_parents.isNotEmpty) {
      final parent = _parents.removeLast();
      if (withNamespace || validateNamespace) {
        for (final attribute in parent.attributes) {
          _removeNamespace(attribute);
        }
      }
    }
  }

  // Keeps track of a possible namespace declaration.
  void _addNamespace(XmlEventAttribute attribute) {
    if (attribute.name == ns.xmlns) {
      _namespaces
          .putIfAbsent(null, () => [])
          .add(attribute.value.isEmpty ? null : attribute.value);
    } else if (attribute.namespacePrefix == ns.xmlns) {
      _namespaces
          .putIfAbsent(attribute.localName, () => [])
          .add(attribute.value.isEmpty ? null : attribute.value);
    }
  }

  // Removes a possible namespace declaration.
  void _removeNamespace(XmlEventAttribute attribute) {
    if (attribute.name == ns.xmlns) {
      _namespaces[null]!.removeLast();
    } else if (attribute.namespacePrefix == ns.xmlns) {
      _namespaces[attribute.localName]!.removeLast();
    }
  }

  // Resolves the namespace URI of a qualified name in the current scope.
  String? _resolveNamespaceUri(XmlHasName name) {
    final namespacePrefix = name.namespacePrefix;
    return
    // XML namespace.
    namespacePrefix == ns.xml
        ? ns.xmlUri
        // XML namespace declaration.
        : namespacePrefix == ns.xmlns || name.qualifiedName == ns.xmlns
        ? ns.xmlnsUri
        // User defined namespace.
        : _namespaces[namespacePrefix]?.lastOrNull;
  }

  // Attach and validate the namespace.
  void _annotateNamespaceUri(XmlHasName name, String? buffer, int? start) {
    final namespacePrefix = name.namespacePrefix;
    final namespaceUri = _resolveNamespaceUri(name);
    if (withNamespace && namespaceUri != null) {
      name.attachNamespace(namespaceUri);
    }
    if (validateNamespace && namespaceUri == null && namespacePrefix != null) {
      throw XmlNamespaceException.unknownNamespacePrefix(
        namespacePrefix,
        buffer: buffer,
        position: start,
      );
    }
  }

  // Validate the document root events.
  void _handleDocument(XmlEvent event, String? buffer, int? start) {
    if (_parents.isNotEmpty) return;
    switch (event) {
      case XmlDeclarationEvent():
        if (_hasDeclaration) {
          throw XmlParserException(
            'Expected at most one XML declaration',
            buffer: buffer,
            position: start,
          );
        } else if (_hasDoctype || _hasElement) {
          throw XmlParserException(
            'Unexpected XML declaration',
            buffer: buffer,
            position: start,
          );
        }
        _hasDeclaration = true;
      case XmlDoctypeEvent():
        if (_hasDoctype) {
          throw XmlParserException(
            'Expected at most one doctype declaration',
            buffer: buffer,
            position: start,
          );
        } else if (_hasElement) {
          throw XmlParserException(
            'Unexpected doctype declaration',
            buffer: buffer,
            position: start,
          );
        }
        _hasDoctype = true;
      case XmlStartElementEvent():
        if (_hasElement) {
          throw XmlParserException(
            'Unexpected root element',
            buffer: buffer,
            position: start,
          );
        }
        _hasElement = true;
    }
  }
}
