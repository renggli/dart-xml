import '../../xml/exceptions/exception.dart';
import 'error_code.dart';

/// Exception thrown when calling an XPath function or evaluating an expression fails.
final class XPathEvaluationException extends XmlException {
  /// Creates an evaluation exception with [errorCode] and optional [details].
  new(this.errorCode, [this.details]) : super(errorCode.format(details));

  /// The XPath error code.
  final XPathErrorCode errorCode;

  /// Optional specific details of the error.
  final String? details;

  @override
  String toString() => 'XPathEvaluationException: $message';
}
