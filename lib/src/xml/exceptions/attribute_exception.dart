import 'exception.dart';
import 'format_exception.dart';

/// Exception thrown when there is an error with an attribute.
final class XmlAttributeException extends XmlException with XmlFormatException {
  /// Creates a new [XmlAttributeException].
  new(super.message, {this.attributeName, this.buffer, this.position});

  /// Creates a new [XmlAttributeException] for a duplicate attribute
  /// [attributeName].
  factory duplicateAttribute(
    String attributeName, {
    String? buffer,
    int? position,
  }) => XmlAttributeException(
    'Duplicate attribute "$attributeName"',
    attributeName: attributeName,
    buffer: buffer,
    position: position,
  );

  /// The name of the attribute causing the error, or `null`.
  final String? attributeName;

  @override
  String? buffer;

  @override
  int? position;

  @override
  String toString() => 'XmlAttributeException: $message$locationString';
}
