import 'exception.dart';
import 'format_exception.dart';

/// Exception thrown when parsing of an XML document fails.
final class XmlParserException extends XmlException with XmlFormatException {
  /// Creates a new [XmlParserException].
  new(super.message, {this.buffer, this.position});

  @override
  String? buffer;

  @override
  int? position;

  @override
  String toString() => 'XmlParserException: $message$locationString';
}
