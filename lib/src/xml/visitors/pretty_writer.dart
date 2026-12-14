import 'package:meta/meta.dart';

import '../mixins/has_attributes.dart';
import '../nodes/attribute.dart';
import '../nodes/document.dart';
import '../nodes/document_fragment.dart';
import '../nodes/element.dart';
import '../nodes/node.dart';
import '../nodes/text.dart';
import '../utils/name.dart';
import '../utils/namespace.dart' as ns;
import '../utils/token.dart';
import 'writer.dart';

/// A visitor that writes XML nodes correctly indented and with whitespaces
/// adapted.
///
/// Automatically preserves whitespace inside elements with `xml:space="preserve"`
/// (and restores pretty formatting for `xml:space="default"`).
class XmlPrettyWriter extends XmlWriter {
  /// Creates an [XmlPrettyWriter] writing to [buffer].
  new(
    super.buffer, {
    super.entityMapping,
    super.repairNamespaces,
    int? level,
    String? indent,
    String? newLine,
    this.preserveWhitespace,
    this.indentAttribute,
    this.sortAttributes,
    this.spaceBeforeSelfClose,
  }) : level = level ?? 0,
       indent = indent ?? '  ',
       newLine = newLine ?? '\n';

  /// Current indentation nesting depth.
  int level;

  /// Whether pretty formatting is currently active.
  bool pretty = true;

  /// String inserted per indentation [level].
  final String indent;

  /// Line break sequence inserted between lines.
  final String newLine;

  /// Predicate controlling whether whitespace inside a node is preserved.
  final bool Function(XmlNode)? preserveWhitespace;

  /// Predicate controlling whether an attribute starts on a new indented line.
  final bool Function(XmlAttribute)? indentAttribute;

  /// Comparator used to sort attributes before serialization.
  final Comparator<XmlAttribute>? sortAttributes;

  /// Predicate controlling whether a space precedes `/>` on self-closing tags.
  final bool Function(XmlNode)? spaceBeforeSelfClose;

  @override
  void visitDocument(XmlDocument node) {
    final children = normalizeText(node.children);
    if (children.isNotEmpty) {
      buffer.write(indent * level);
      writeIterable(children, newLine + indent * level);
    }
  }

  @override
  void visitDocumentFragment(XmlDocumentFragment node) {
    final children = normalizeText(node.children);
    if (children.isNotEmpty) {
      buffer.write(indent * level);
      writeIterable(children, newLine + indent * level);
    }
  }

  @override
  void visitElement(XmlElement node) {
    withNamespaceScope(node, () {
      final elementName = elementNameFor(node);
      final xmlSpace = _getXmlSpace(node);
      final shouldPreserve =
          (preserveWhitespace != null && preserveWhitespace!(node)) ||
          xmlSpace == 'preserve';
      final nextPretty = shouldPreserve
          ? false
          : xmlSpace == 'default'
          ? true
          : pretty;
      if (nextPretty != pretty) {
        final wasPretty = pretty;
        pretty = nextPretty;
        try {
          _writeElement(node, elementName);
        } finally {
          pretty = wasPretty;
        }
      } else {
        _writeElement(node, elementName);
      }
    });
  }

  String? _getXmlSpace(XmlElement node) {
    final attributes = node.attributes;
    if (attributes.isEmpty) return null;
    String? fallback;
    for (var i = 0; i < attributes.length; i++) {
      final attribute = attributes[i];
      final name = attribute.name;
      if (name.local == 'space') {
        if (name.prefix == ns.xml) {
          return attribute.value;
        }
        if (fallback == null && name.namespaceUri == ns.xmlUri) {
          fallback = attribute.value;
        }
      }
    }
    return fallback;
  }

  void _writeElement(XmlElement node, XmlName elementName) {
    buffer.write(XmlToken.openElement);
    visit(elementName);
    writeAttributes(node);
    if (node.children.isEmpty && node.isSelfClosing) {
      if (spaceBeforeSelfClose != null && spaceBeforeSelfClose!(node)) {
        buffer.write(' ');
      }
      buffer.write(XmlToken.closeEndElement);
    } else {
      buffer.write(XmlToken.closeElement);
      if (node.children.isNotEmpty) {
        if (pretty) {
          _writePrettyChildren(node);
        } else {
          level++;
          try {
            writeIterable(node.children);
          } finally {
            level--;
          }
        }
      }
      buffer.write(XmlToken.openEndElement);
      visit(elementName);
      buffer.write(XmlToken.closeElement);
    }
  }

  void _writePrettyChildren(XmlElement node) {
    if (node.children.every((each) => each is XmlText)) {
      writeIterable(normalizeText(node.children));
    } else {
      level++;
      try {
        buffer.write(newLine);
        buffer.write(indent * level);
        writeIterable(normalizeText(node.children), newLine + indent * level);
      } finally {
        level--;
      }
      buffer.write(newLine);
      buffer.write(indent * level);
    }
  }

  @override
  void writeAttributes(XmlHasAttributes node) {
    for (final attribute in normalizeAttributes(attributesFor(node))) {
      if (pretty && indentAttribute != null && indentAttribute!(attribute)) {
        buffer.write(newLine);
        buffer.write(indent * (level + 1));
      } else {
        buffer.write(XmlToken.whitespace);
      }
      visit(attribute);
    }
  }

  /// Sorts [attributes] using [sortAttributes] when configured.
  @protected
  List<XmlAttribute> normalizeAttributes(List<XmlAttribute> attributes) {
    if (sortAttributes != null) {
      final result = attributes.toList();
      result.sort(sortAttributes);
      return result;
    }
    return attributes;
  }

  /// Normalizes adjacent [XmlText] nodes and collapses XML whitespace in [nodes].
  @protected
  List<XmlNode> normalizeText(List<XmlNode> nodes) {
    // XML without text nodes is already normalized. Avoid allocating a
    // replacement list and StringBuffer for element-only documents.
    List<XmlNode>? result;
    StringBuffer? textBuffer;
    for (var i = 0; i < nodes.length; i++) {
      final node = nodes[i];
      if (node is XmlText) {
        final normalized = result ??= nodes.sublist(0, i);
        final buffer = textBuffer ??= StringBuffer();
        buffer.write(node.value);
        if (i + 1 < nodes.length && nodes[i + 1] is XmlText) {
          continue;
        }
        final raw = buffer.toString();
        buffer.clear();
        // Unlike generic Unicode whitespace matching, XML only permits
        // ASCII space, tab, carriage return and line feed as whitespace.
        final collapsed = raw.replaceAll(_xmlWhitespace, ' ');
        final start = collapsed.startsWith(' ') ? 1 : 0;
        final end = collapsed.endsWith(' ')
            ? collapsed.length - 1
            : collapsed.length;
        String text;
        if (start == 0 && end == collapsed.length) {
          text = collapsed;
        } else if (start >= end) {
          text = '';
        } else {
          text = collapsed.substring(start, end);
        }
        if (text.isNotEmpty) {
          normalized.add(XmlText(text));
        }
      } else {
        result?.add(node);
      }
    }
    return result ?? nodes;
  }
}

final _xmlWhitespace = RegExp(r'[ \t\r\n]+');
