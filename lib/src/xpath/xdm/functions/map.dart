import 'dart:collection';
import 'dart:typed_data';

import '../../evaluation/context.dart';
import '../../exceptions/error_code.dart';
import '../../exceptions/evaluation_exception.dart';
import '../atomic.dart';
import '../atomic/date_time.dart';
import '../atomic/numeric.dart';
import '../atomic/string.dart';
import '../function_item.dart';
import '../sequence.dart';
import '../types.dart';

/// Represents an XDM 3.1 map item (map(*)).
final class XPathMap extends XPathFunctionItem {
  /// Creates a map item with [entries].
  const new([this.entries = const {}]);

  /// The canonical empty map.
  static const empty = XPathMap();

  /// Key-value map entries where values are sequences.
  final Map<XPathAtomic, XPathSequence> entries;

  @override
  XPathType get type => xsMap;

  @override
  int get arity => 1;

  /// The number of entries in the map.
  int get length => entries.length;

  /// Whether this map contains no entries.
  bool get isEmpty => entries.isEmpty;

  /// Whether this map contains at least one entry.
  bool get isNotEmpty => entries.isNotEmpty;

  /// The keys of this map.
  Iterable<XPathAtomic> get keys => entries.keys;

  /// Returns the sequence associated with [key], or `null` if not found.
  XPathSequence? get(XPathAtomic key) {
    final direct = entries[key];
    if (direct != null) return direct;
    if (entries.containsKey(key)) return entries[key];
    for (final entry in entries.entries) {
      if (sameKey(entry.key, key)) return entry.value;
    }
    return null;
  }

  /// Creates a map entry store using [sameKey] and [keyHashCode].
  static Map<XPathAtomic, XPathSequence> createEntries([
    Map<XPathAtomic, XPathSequence>? entries,
  ]) {
    final map = LinkedHashMap<XPathAtomic, XPathSequence>(
      equals: sameKey,
      hashCode: keyHashCode,
    );
    if (entries != null && entries.isNotEmpty) {
      map.addAll(entries);
    }
    return map;
  }

  /// Computes a hash code for [a] consistent with [sameKey].
  static int keyHashCode(XPathAtomic a) {
    if (a is XPathNumeric) {
      final d = a.toDouble();
      if (d.isNaN) return 0;
      return (d == 0.0 ? 0.0 : d).hashCode;
    }
    if (a is XPathDateTime) {
      return Object.hash(a.hashCode, a.timezoneOffsetMinutes != null);
    }
    return a.hashCode;
  }

  @override
  Map<Object, Object?> toValue() => {
    for (final entry in entries.entries)
      entry.key.toValue(): entry.value.toValue(),
  };

  @override
  XPathSequence call(XPathContext context, List<XPathSequence> arguments) {
    if (arguments.length != 1) {
      throw XPathEvaluationException(
        XPathErrorCode.FOAP0001,
        'Maps expect exactly 1 argument, but got ${arguments.length}',
      );
    }
    final keys = arguments.single.atomize();
    if (keys.length != 1) {
      throw XPathEvaluationException(
        XPathErrorCode.XPTY0004,
        'Map key must be a single atomic value, got ${keys.length}',
      );
    }
    final rawKey = keys.first;
    final key = rawKey is XPathUntypedAtomic
        ? XPathString(rawKey.value)
        : rawKey;
    return get(key) ?? XPathSequence.empty;
  }

  /// Determines if two map keys [a] and [b] are identical per the XPath 3.1 map key equality rules.
  static bool sameKey(XPathAtomic a, XPathAtomic b) {
    if (identical(a, b)) return true;
    if (a is XPathNumeric && b is XPathNumeric) {
      if (a is XPathDouble &&
          a.value.isNaN &&
          b is XPathDouble &&
          b.value.isNaN) {
        return true;
      }
      if (a is XPathDouble && b is XPathDouble) {
        return !a.value.isNaN && !b.value.isNaN && a.value == b.value;
      }
      if (a is XPathDouble) {
        return _sameExactNumeric(b, a.value);
      }
      if (b is XPathDouble) {
        return _sameExactNumeric(a, b.value);
      }
      return a == b;
    }
    if (a is XPathDateTime && b is XPathDateTime) {
      if ((a.timezoneOffsetMinutes == null) !=
          (b.timezoneOffsetMinutes == null)) {
        return false;
      }
      return a == b;
    }
    return a == b;
  }

  static final _doubleBytes = ByteData(8);
  static const _maxExactDoubleInt = 9007199254740992; // 2^53
  static const _maxExactDouble = 9007199254740992.0;

  static bool _sameExactNumeric(XPathNumeric exact, double d) {
    if (d.isNaN || d.isInfinite) return false;
    if (exact is XPathInteger) {
      if (d == 0.0) return exact.intValue == 0;
      if (d != d.truncateToDouble()) return false;
      final i = exact.intValue;
      if (i != null && i >= -_maxExactDoubleInt && i <= _maxExactDoubleInt) {
        return i.toDouble() == d;
      }
      if (d >= -_maxExactDouble && d <= _maxExactDouble) {
        return false;
      }
    } else if (d == 0.0) {
      return (exact as XPathDecimal).unscaledValue == BigInt.zero;
    }
    final dec = exact.toDecimal();
    _doubleBytes.setFloat64(0, d);
    final high = _doubleBytes.getUint32(0);
    final low = _doubleBytes.getUint32(4);
    final negative = (high >> 31) != 0;
    final expBits = (high >> 20) & 0x7FF;
    final fracHigh = high & 0xFFFFF;
    final mantissaHigh = expBits == 0 ? fracHigh : (fracHigh | 0x100000);
    final mantissa = (BigInt.from(mantissaHigh) << 32) | BigInt.from(low);
    final signedMantissa = negative ? -mantissa : mantissa;
    final exp = expBits == 0 ? -1074 : expBits - 1075;
    if (exp >= 0) {
      return dec.scale == 0 && dec.unscaledValue == (signedMantissa << exp);
    }
    final shift = -exp;
    if (dec.scale > shift) return false;
    return (dec.unscaledValue << shift) ==
        signedMantissa * BigInt.from(10).pow(dec.scale);
  }

  @override
  String toString() =>
      'map{${entries.entries.map((e) => '${e.key}: ${e.value}').join(', ')}}';

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! XPathMap || other.length != length) return false;
    for (final entry in entries.entries) {
      final otherVal = other.get(entry.key);
      if (otherVal == null || otherVal != entry.value) return false;
    }
    return true;
  }

  @override
  int get hashCode {
    var hash = 0;
    for (final entry in entries.entries) {
      hash =
          (hash + Object.hash(keyHashCode(entry.key), entry.value)) &
          0x3fffffff;
    }
    return hash;
  }
}
