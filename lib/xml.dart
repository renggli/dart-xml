/// Dart XML is a lightweight library for parsing, traversing, querying and
/// building XML documents.
library;

export 'src/xml/builder/base_builder.dart' show XmlBaseBuilder;
// ignore: deprecated_member_use_from_same_package
export 'src/xml/builder/node_builder.dart' show XmlBuilder, XmlNodeBuilder;
// ignore: deprecated_member_use_from_same_package
export 'src/xml/dtd/external_id.dart' show DtdExternalId, XmlDtdExternalId;
export 'src/xml/entities/default_mapping.dart'
    show XmlDefaultEntityMapping, defaultEntityMapping;
export 'src/xml/entities/entity_mapping.dart' show XmlEntityMapping;
export 'src/xml/entities/null_mapping.dart' show XmlNullEntityMapping;
export 'src/xml/enums/attribute_type.dart' show XmlAttributeType;
export 'src/xml/enums/node_type.dart' show XmlNodeType;
export 'src/xml/exceptions/attribute_exception.dart' show XmlAttributeException;
export 'src/xml/exceptions/exception.dart' show XmlException;
export 'src/xml/exceptions/format_exception.dart' show XmlFormatException;
export 'src/xml/exceptions/namespace_exception.dart' show XmlNamespaceException;
export 'src/xml/exceptions/parent_exception.dart' show XmlParentException;
export 'src/xml/exceptions/parser_exception.dart' show XmlParserException;
export 'src/xml/exceptions/tag_exception.dart' show XmlTagException;
export 'src/xml/exceptions/type_exception.dart' show XmlNodeTypeException;
export 'src/xml/extensions/ancestors.dart' show XmlAncestorsExtension;
export 'src/xml/extensions/comparison.dart'
    show XmlComparisonExtension, XmlDocumentPosition;
export 'src/xml/extensions/descendants.dart' show XmlDescendantsExtension;
export 'src/xml/extensions/find.dart' show XmlFindExtension;
export 'src/xml/extensions/following.dart' show XmlFollowingExtension;
export 'src/xml/extensions/mutator.dart'
    show XmlElementMutatorExtension, XmlMutatorExtension;
export 'src/xml/extensions/nodes.dart' show XmlNodesExtension;
export 'src/xml/extensions/parent.dart' show XmlParentExtension;
export 'src/xml/extensions/preceding.dart' show XmlPrecedingExtension;
export 'src/xml/extensions/sibling.dart' show XmlSiblingExtension;
export 'src/xml/extensions/string.dart' show XmlStringExtension;
export 'src/xml/mixins/has_attributes.dart' show XmlHasAttributes;
export 'src/xml/mixins/has_children.dart' show XmlHasChildren;
export 'src/xml/mixins/has_name.dart' show XmlHasName;
export 'src/xml/mixins/has_namespaces.dart' show XmlHasNamespaces;
export 'src/xml/mixins/has_parent.dart' show XmlHasParent;
export 'src/xml/mixins/has_visitor.dart' show XmlHasVisitor;
export 'src/xml/mixins/has_writer.dart' show XmlHasWriter;
export 'src/xml/nodes/attribute.dart' show XmlAttribute;
export 'src/xml/nodes/cdata.dart' show XmlCDATA;
export 'src/xml/nodes/comment.dart' show XmlComment;
export 'src/xml/nodes/declaration.dart' show XmlDeclaration;
export 'src/xml/nodes/doctype.dart' show XmlDoctype;
export 'src/xml/nodes/document.dart' show XmlDocument;
export 'src/xml/nodes/document_fragment.dart' show XmlDocumentFragment;
export 'src/xml/nodes/element.dart' show XmlElement;
export 'src/xml/nodes/namespace.dart' show XmlNamespace;
export 'src/xml/nodes/node.dart' show XmlNode;
export 'src/xml/nodes/processing.dart' show XmlProcessing;
export 'src/xml/nodes/text.dart' show XmlText;
export 'src/xml/utils/name.dart' show XmlName;
export 'src/xml/utils/token.dart' show XmlToken;
export 'src/xml/visitors/normalizer.dart' show XmlNormalizerExtension;
export 'src/xml/visitors/pretty_writer.dart' show XmlPrettyWriter;
export 'src/xml/visitors/visitor.dart' show XmlVisitor;
export 'src/xml/visitors/writer.dart' show XmlWriter;
