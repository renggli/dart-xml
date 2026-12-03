import '../atomic.dart';
import '../types.dart';

/// Represents an xs:string (or derived subtype) atomic value.
final class XPathString extends XPathAtomic {
  /// Creates an `xs:string` (or derived [type]) value wrapping [value].
  const new(this.value, [this.type = xsString]);

  /// Canonical empty string.
  static const empty = XPathString('');

  @override
  final String value;

  @override
  final XPathType type;

  @override
  String get stringValue => value;

  @override
  bool get effectiveBooleanValue => value.isNotEmpty;

  @override
  int compareTo(XPathAtomic other) {
    if (other is XPathString) return compareCodepoints(value, other.value);
    if (other is XPathUntypedAtomic) {
      return compareCodepoints(value, other.value);
    }
    if (other is XPathAnyUri) return compareCodepoints(value, other.value);
    return super.compareTo(other);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is XPathString) return value == other.value;
    if (other is XPathUntypedAtomic) return value == other.value;
    if (other is XPathAnyUri) return value == other.value;
    if (other is String) return value == other;
    return false;
  }

  @override
  int get hashCode => value.hashCode;
}

/// Represents an xs:untypedAtomic value.
final class XPathUntypedAtomic extends XPathAtomic {
  /// Creates an `xs:untypedAtomic` value wrapping [value].
  const new(this.value);

  @override
  final String value;

  @override
  XPathType get type => xsUntypedAtomic;

  @override
  String get stringValue => value;

  @override
  bool get effectiveBooleanValue => value.isNotEmpty;

  @override
  int compareTo(XPathAtomic other) {
    if (other is XPathUntypedAtomic) {
      return compareCodepoints(value, other.value);
    }
    if (other is XPathString) return compareCodepoints(value, other.value);
    if (other is XPathAnyUri) return compareCodepoints(value, other.value);
    return super.compareTo(other);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is XPathUntypedAtomic) return value == other.value;
    if (other is XPathString) return value == other.value;
    if (other is XPathAnyUri) return value == other.value;
    if (other is String) return value == other;
    return false;
  }

  @override
  int get hashCode => value.hashCode;
}

/// Represents an xs:anyURI atomic value.
final class XPathAnyUri extends XPathAtomic {
  /// Creates an `xs:anyURI` value wrapping [value].
  const new(this.value);

  @override
  final String value;

  @override
  XPathType get type => xsAnyURI;

  @override
  String get stringValue => value;

  @override
  bool get effectiveBooleanValue => value.isNotEmpty;

  @override
  int compareTo(XPathAtomic other) {
    if (other is XPathAnyUri) return compareCodepoints(value, other.value);
    if (other is XPathString) return compareCodepoints(value, other.value);
    if (other is XPathUntypedAtomic) {
      return compareCodepoints(value, other.value);
    }
    return super.compareTo(other);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is XPathAnyUri) return value == other.value;
    if (other is XPathString) return value == other.value;
    if (other is XPathUntypedAtomic) return value == other.value;
    if (other is String) return value == other;
    return false;
  }

  @override
  int get hashCode => value.hashCode;
}

/// Compares two strings using Unicode codepoint order.
int compareCodepoints(String a, String b) {
  if (identical(a, b)) return 0;
  final itA = a.runes.iterator;
  final itB = b.runes.iterator;
  while (itA.moveNext()) {
    if (!itB.moveNext()) return 1;
    final rA = itA.current;
    final rB = itB.current;
    if (rA != rB) return rA < rB ? -1 : 1;
  }
  return itB.moveNext() ? -1 : 0;
}
