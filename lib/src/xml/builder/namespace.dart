import '../nodes/attribute.dart';

// Internal class to define a namespace.
class NamespaceDefinition {
  new({
    required this.attribute,
    this.prefix,
    this.uri,
    this.isAutoDeclared = false,
  });

  // Attribute with the definition.
  final XmlAttribute attribute;

  // The namespace prefix.
  final String? prefix;

  // The namespace URI.
  final String? uri;

  // Whether the namespace has been used.
  bool isUsed = false;

  // Whether the namespace was automatically declared.
  bool isAutoDeclared;
}
