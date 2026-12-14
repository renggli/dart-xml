import '../nodes/document.dart';
import '../nodes/document_fragment.dart';
import '../nodes/element.dart';
import '../nodes/node.dart';
import '../nodes/text.dart';
import '../utils/predicate.dart';
import 'visitor.dart';

/// Extension providing subtree normalization on [XmlNode].
extension XmlNormalizerExtension on XmlNode {
  /// Puts all child nodes into a normalized form.
  ///
  /// Combines adjacent text nodes and removes empty text nodes.
  ///
  /// Optionally, the following (possibly destructive) normalization operations
  /// can be either performed selectively on text nodes satisfying a predicate,
  /// or on all nodes:
  ///
  /// - If the predicate [collapseWhitespace] is `true`, consecutive whitespace
  ///   are replaced with a single space-character.
  /// - If the predicate [normalizeNewline] is `true`, line endings are
  ///   combined according to https://www.w3.org/TR/xml11/#sec-line-ends.
  /// - If the predicate [trimWhitespace] is `true`, leading and trailing
  ///   whitespace are removed.
  void normalize({
    // Collapse whitespace:
    bool Function(XmlText)? collapseWhitespace,
    bool? collapseAllWhitespace,
    // Normalize newline:
    bool Function(XmlText)? normalizeNewline,
    bool? normalizeAllNewline,
    // Trim whitespace:
    bool Function(XmlText)? trimWhitespace,
    bool? trimAllWhitespace,
  }) => XmlNormalizer(
    collapseWhitespace: toPredicate(collapseWhitespace, collapseAllWhitespace),
    normalizeNewline: toPredicate(normalizeNewline, normalizeAllNewline),
    trimWhitespace: toPredicate(trimWhitespace, trimAllWhitespace),
  ).visit(this);
}

/// Normalizes a node tree in-place.
class XmlNormalizer with XmlVisitor {
  /// Creates a new [XmlNormalizer].
  const new({
    required this.collapseWhitespace,
    required this.normalizeNewline,
    required this.trimWhitespace,
  });

  final bool Function(XmlText) collapseWhitespace;
  final bool Function(XmlText) normalizeNewline;
  final bool Function(XmlText) trimWhitespace;

  @override
  void visitDocument(XmlDocument node) => _normalize(node.children);

  @override
  void visitDocumentFragment(XmlDocumentFragment node) =>
      _normalize(node.children);

  @override
  void visitElement(XmlElement node) => _normalize(node.children);

  @override
  void visitText(XmlText node) {
    if (trimWhitespace(node)) {
      node.value = _trimXmlWhitespace(node.value);
    }
    if (collapseWhitespace(node)) {
      node.value = node.value.replaceAll(_whitespace, ' ');
    }
    if (normalizeNewline(node)) {
      node.value = node.value.replaceAll(_newline, '\n');
    }
  }

  void _normalize(List<XmlNode> children) {
    _mergeAdjacent(children);
    children.forEach(visit);
    _removeEmpty(children);
  }

  void _removeEmpty(List<XmlNode> children) {
    for (var i = 0; i < children.length;) {
      final node = children[i];
      if (node is XmlText && node.value.isEmpty) {
        children.removeAt(i);
      } else {
        i++;
      }
    }
  }

  void _mergeAdjacent(List<XmlNode> children) {
    XmlText? previousText;
    for (var i = 0; i < children.length;) {
      final node = children[i];
      if (node is XmlText) {
        if (previousText == null) {
          previousText = node;
          i++;
        } else {
          previousText.value += node.value;
          children.removeAt(i);
        }
      } else {
        previousText = null;
        i++;
      }
    }
  }
}

final _whitespace = RegExp(r'[ \t\r\n]+');
final _newline = RegExp(r'\r\n|\r\u0085|\r|\u0085|\u2028');

String _trimXmlWhitespace(String value) {
  var start = 0;
  var end = value.length;
  while (start < end && _isXmlWhitespace(value.codeUnitAt(start))) {
    start++;
  }
  while (end > start && _isXmlWhitespace(value.codeUnitAt(end - 1))) {
    end--;
  }
  return start == 0 && end == value.length
      ? value
      : value.substring(start, end);
}

bool _isXmlWhitespace(int codeUnit) =>
    codeUnit == 0x20 ||
    codeUnit == 0x09 ||
    codeUnit == 0x0D ||
    codeUnit == 0x0A;
