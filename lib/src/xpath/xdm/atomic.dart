import '../exceptions/error_code.dart';
import '../exceptions/evaluation_exception.dart';
import 'item.dart';

/// Base class for all atomic values in the XDM 3.1 data model.
abstract base class XPathAtomic implements XPathItem, Comparable<XPathAtomic> {
  /// Creates an atomic value.
  const new();

  /// The underlying Dart value representation.
  Object get value;

  /// Whether this atomic value is numeric.
  bool get isNumeric => false;

  @override
  XPathAtomic atomize() => this;

  @override
  Object toValue() => value;

  @override
  int compareTo(XPathAtomic other) => throw XPathEvaluationException(
    XPathErrorCode.XPTY0004,
    'Cannot compare $type with ${other.type}',
  );

  @override
  String toString() => stringValue;
}
