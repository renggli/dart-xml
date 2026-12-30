import 'dart:math' as math;
import 'dart:typed_data';

import 'package:meta/meta.dart';

import '../../exceptions/error_code.dart';
import '../../exceptions/evaluation_exception.dart';
import '../atomic.dart';
import '../types.dart';

final _float32Holder = Float32List(1);
final _doubleBytes = ByteData(8);
final _ten = BigInt.from(10);
const _maxExactDoubleInt = 9007199254740992; // 2^53
const _maxExactDouble = 9007199254740992.0;

/// Converts a 64-bit Dart [double] to a 32-bit single-precision IEEE 754 float.
double roundToFloat(double value) {
  _float32Holder[0] = value;
  return _float32Holder[0];
}

double _asFloating(double value, XPathType type) =>
    type == xsFloat ? roundToFloat(value) : value;

XPathDouble _floatOrDouble(double result, XPathType type) => type == xsFloat
    ? XPathDouble(roundToFloat(result), xsFloat)
    : XPathDouble(result);

/// Sealed base class for all XDM numeric atomic values.
sealed class XPathNumeric extends XPathAtomic {
  /// Creates a numeric atomic value.
  const new();

  @override
  bool get isNumeric => true;

  /// Converts this value to a Dart [double].
  double toDouble();

  /// Converts this value to a Dart [BigInt].
  BigInt toBigInt();

  /// Converts this value to an [XPathDecimal].
  XPathDecimal toDecimal();

  /// Returns the sum of `this` and [other].
  XPathNumeric operator +(XPathNumeric other);

  /// Returns the difference of `this` and [other].
  XPathNumeric operator -(XPathNumeric other);

  /// Returns the product of `this` and [other].
  XPathNumeric operator *(XPathNumeric other);

  /// Returns the quotient of `this` divided by [other].
  XPathNumeric operator /(XPathNumeric other);

  /// Returns the integer quotient of `this` divided by [other].
  XPathInteger idiv(XPathNumeric other);

  /// Returns the remainder of `this` divided by [other].
  XPathNumeric operator %(XPathNumeric other);

  /// Returns the arithmetic negation of this value.
  XPathNumeric operator -();
}

/// Arbitrary-precision integer (xs:integer and subtypes).
final class XPathInteger extends XPathNumeric {
  /// Creates an `xs:integer` value from a [BigInt] and optional [type].
  new(this.value, [this.type = XPathType.integer])
    : intValue = value.isValidInt ? value.toInt() : null;

  new _raw(this.value, this.type, this.intValue);

  /// Creates an `xs:integer` value from a 64-bit Dart [int] and optional [type].
  factory fromInt(int value, [XPathType type = XPathType.integer]) {
    if (type == xsInteger && value >= 0 && value <= 128) {
      return _smallIntegers[value];
    }
    return XPathInteger._raw(BigInt.from(value), type, value);
  }

  /// Parses [text] into an [XPathInteger] of optional [type].
  factory parse(String text, [XPathType type = XPathType.integer]) {
    final trimmed = text.trim();
    final digits = trimmed.startsWith('-') || trimmed.startsWith('+')
        ? trimmed.length - 1
        : trimmed.length;
    if (digits <= 15) {
      final intVal = int.tryParse(trimmed);
      if (intVal != null) {
        return XPathInteger.fromInt(intVal, type);
      }
    }
    return XPathInteger(BigInt.parse(trimmed), type);
  }

  static final _smallIntegers = List<XPathInteger>.generate(
    129,
    (i) => XPathInteger._raw(BigInt.from(i), xsInteger, i),
  );

  /// The canonical zero integer (`0`).
  static final zero = _smallIntegers[0];

  @override
  final BigInt value;

  @override
  final XPathType type;

  /// Cached 64-bit integer value, or `null` if the value overflows a 64-bit signed int.
  @internal
  final int? intValue;

  @override
  String get stringValue => value.toString();

  @override
  bool get effectiveBooleanValue => value != BigInt.zero;

  @override
  double toDouble() => intValue?.toDouble() ?? value.toDouble();

  @override
  BigInt toBigInt() => value;

  /// The value as a Dart [int].
  @internal
  int get asInt => intValue ?? value.toInt();

  /// Whether this integer equals the 64-bit integer [other] without BigInt allocation.
  @internal
  bool equalsInt(int other) => intValue == other;

  @override
  Object toValue() => intValue ?? value;

  @override
  XPathDecimal toDecimal() => XPathDecimal(value, 0);

  @override
  XPathNumeric operator +(XPathNumeric other) => switch (other) {
    final XPathInteger i => XPathInteger(value + i.value),
    final XPathDecimal d => toDecimal() + d,
    final XPathDouble d => _floatOrDouble(
      _asFloating(toDouble(), d.type) + d.value,
      d.type,
    ),
  };

  @override
  XPathNumeric operator -(XPathNumeric other) => switch (other) {
    final XPathInteger i => XPathInteger(value - i.value),
    final XPathDecimal d => toDecimal() - d,
    final XPathDouble d => _floatOrDouble(
      _asFloating(toDouble(), d.type) - d.value,
      d.type,
    ),
  };

  @override
  XPathNumeric operator *(XPathNumeric other) => switch (other) {
    final XPathInteger i => XPathInteger(value * i.value),
    final XPathDecimal d => toDecimal() * d,
    final XPathDouble d => _floatOrDouble(
      _asFloating(toDouble(), d.type) * d.value,
      d.type,
    ),
  };

  @override
  XPathNumeric operator /(XPathNumeric other) => switch (other) {
    final XPathInteger i => toDecimal() / i.toDecimal(),
    final XPathDecimal d => toDecimal() / d,
    final XPathDouble d => _floatOrDouble(
      _asFloating(toDouble(), d.type) / d.value,
      d.type,
    ),
  };

  @override
  XPathInteger idiv(XPathNumeric other) => switch (other) {
    final XPathInteger i =>
      i.value == BigInt.zero
          ? throw XPathEvaluationException(
              XPathErrorCode.FOAR0001,
              'Division by zero',
            )
          : XPathInteger(value ~/ i.value),
    final XPathDecimal d => toDecimal().idiv(d),
    final XPathDouble d =>
      d.value == 0
          ? throw XPathEvaluationException(
              XPathErrorCode.FOAR0001,
              'Division by zero in idiv',
            )
          : d.value.isNaN
          ? throw XPathEvaluationException(
              XPathErrorCode.FOAR0002,
              'NaN in idiv',
            )
          : d.value.isInfinite
          ? XPathInteger(BigInt.zero)
          : XPathDouble(toDouble()).idiv(d),
  };

  @override
  XPathNumeric operator %(XPathNumeric other) => switch (other) {
    final XPathInteger i =>
      i.value == BigInt.zero
          ? throw XPathEvaluationException(
              XPathErrorCode.FOAR0001,
              'Division by zero in mod',
            )
          : XPathInteger(value.remainder(i.value)),
    final XPathDecimal d => toDecimal() % d,
    final XPathDouble d => _floatOrDouble(
      _asFloating(toDouble(), d.type).remainder(d.value),
      d.type,
    ),
  };

  @override
  XPathInteger operator -() => XPathInteger(-value, type);

  @override
  int compareTo(XPathAtomic other) {
    if (other is XPathInteger) {
      if (intValue != null && other.intValue != null) {
        return intValue!.compareTo(other.intValue!);
      }
      return value.compareTo(other.value);
    }
    if (other is XPathDecimal) return toDecimal().compareTo(other);
    if (other is XPathDouble) {
      if (other.value.isNaN) return -1;
      final d = toDouble();
      if (d == other.value) return 0;
      return d.compareTo(other.value);
    }
    return super.compareTo(other);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is XPathInteger) {
      if (intValue != null && other.intValue != null) {
        return intValue == other.intValue;
      }
      return value == other.value;
    }
    if (other is XPathDecimal) return toDecimal() == other;
    if (other is XPathDouble) {
      return _sameExactNumeric(this, other.value);
    }
    return false;
  }

  @override
  int get hashCode {
    final i = intValue;
    if (i != null && i >= -_maxExactDoubleInt && i <= _maxExactDoubleInt) {
      return i.toDouble().hashCode;
    }
    if (_isExactDouble(value)) {
      final d = value.toDouble();
      return (d == 0.0 ? 0.0 : d).hashCode;
    }
    return value.hashCode;
  }
}

/// Arbitrary-precision decimal (xs:decimal).
final class XPathDecimal extends XPathNumeric {
  /// Creates a normalized `xs:decimal` from [unscaled] and [scale].
  factory(BigInt unscaled, int scale) {
    final (u, s) = _normalize(unscaled, scale);
    return XPathDecimal._raw(u, s);
  }

  const new _raw(this.unscaledValue, this.scale);

  /// Creates an `xs:decimal` from a Dart [int].
  factory fromInt(int value) => XPathDecimal._raw(BigInt.from(value), 0);

  /// Creates an `xs:decimal` from a Dart [BigInt].
  factory fromBigInt(BigInt value) => XPathDecimal._raw(value, 0);

  /// Creates an `xs:decimal` from a Dart [num].
  factory fromNum(num value) {
    if (value is int) return XPathDecimal.fromInt(value);
    final text = value.toString();
    return XPathDecimal.parse(text);
  }

  /// Parses [text] into an [XPathDecimal].
  factory parse(String text) {
    final trimmed = text.trim();
    if (trimmed.contains('e') || trimmed.contains('E')) {
      final parts = trimmed.split(RegExp(r'[eE]'));
      final mantissa = XPathDecimal.parse(parts[0]);
      final exp = int.parse(parts[1]);
      final newScale = mantissa.scale - exp;
      if (newScale >= 0) {
        return XPathDecimal(mantissa.unscaledValue, newScale);
      } else {
        return XPathDecimal(mantissa.unscaledValue * _ten.pow(-newScale), 0);
      }
    }
    final dot = trimmed.indexOf('.');
    if (dot == -1) {
      return XPathDecimal(BigInt.parse(trimmed), 0);
    }
    final scale = trimmed.length - dot - 1;
    final digits = trimmed.replaceFirst('.', '');
    return XPathDecimal(BigInt.parse(digits), scale);
  }

  static (BigInt, int) _normalize(BigInt unscaled, int scale) {
    if (unscaled == BigInt.zero) return (BigInt.zero, 0);
    var u = unscaled;
    var s = scale;
    while (s > 0 && u % _ten == BigInt.zero) {
      u ~/= _ten;
      s--;
    }
    return (u, s);
  }

  /// The canonical zero decimal (`0`).
  static final zero = XPathDecimal(BigInt.zero, 0);

  /// The unscaled integer mantissa.
  final BigInt unscaledValue;

  /// The number of decimal places in [unscaledValue].
  final int scale;

  @override
  Object get value => this;

  @override
  XPathType get type => xsDecimal;

  @override
  String get stringValue {
    if (scale == 0) return unscaledValue.toString();
    final isNegative = unscaledValue < BigInt.zero;
    final absDigits = (isNegative ? -unscaledValue : unscaledValue).toString();
    final String full;
    if (absDigits.length <= scale) {
      final zeros = '0' * (scale - absDigits.length);
      full = '0.$zeros$absDigits';
    } else {
      final dotIndex = absDigits.length - scale;
      full =
          '${absDigits.substring(0, dotIndex)}.${absDigits.substring(dotIndex)}';
    }
    return isNegative ? '-$full' : full;
  }

  @override
  bool get effectiveBooleanValue => unscaledValue != BigInt.zero;

  static const _doublePowersOfTen = <double>[
    1e0,
    1e1,
    1e2,
    1e3,
    1e4,
    1e5,
    1e6,
    1e7,
    1e8,
    1e9,
    1e10,
    1e11,
    1e12,
    1e13,
    1e14,
    1e15,
    1e16,
    1e17,
    1e18,
    1e19,
    1e20,
    1e21,
    1e22,
  ];

  @override
  double toDouble() {
    if (scale == 0) return unscaledValue.toDouble();
    if (scale <= 22 && unscaledValue.bitLength <= 53) {
      return unscaledValue.toDouble() / _doublePowersOfTen[scale];
    }
    return double.parse(stringValue);
  }

  @override
  BigInt toBigInt() {
    if (scale == 0) return unscaledValue;
    return unscaledValue ~/ _ten.pow(scale);
  }

  @override
  Object toValue() => scale == 0 && unscaledValue.isValidInt
      ? unscaledValue.toInt()
      : toDouble();

  @override
  XPathDecimal toDecimal() => this;

  @override
  XPathNumeric operator +(XPathNumeric other) => switch (other) {
    final XPathInteger i => this + i.toDecimal(),
    final XPathDecimal d => _addDecimal(d),
    final XPathDouble d => _floatOrDouble(
      _asFloating(toDouble(), d.type) + d.value,
      d.type,
    ),
  };

  XPathDecimal _addDecimal(XPathDecimal other) {
    if (scale == other.scale) {
      return XPathDecimal(unscaledValue + other.unscaledValue, scale);
    }
    final maxScale = math.max(scale, other.scale);
    final u1 = unscaledValue * _ten.pow(maxScale - scale);
    final u2 = other.unscaledValue * _ten.pow(maxScale - other.scale);
    return XPathDecimal(u1 + u2, maxScale);
  }

  @override
  XPathNumeric operator -(XPathNumeric other) => switch (other) {
    final XPathInteger i => this - i.toDecimal(),
    final XPathDecimal d => _subDecimal(d),
    final XPathDouble d => _floatOrDouble(
      _asFloating(toDouble(), d.type) - d.value,
      d.type,
    ),
  };

  XPathDecimal _subDecimal(XPathDecimal other) {
    if (scale == other.scale) {
      return XPathDecimal(unscaledValue - other.unscaledValue, scale);
    }
    final maxScale = math.max(scale, other.scale);
    final u1 = unscaledValue * _ten.pow(maxScale - scale);
    final u2 = other.unscaledValue * _ten.pow(maxScale - other.scale);
    return XPathDecimal(u1 - u2, maxScale);
  }

  @override
  XPathNumeric operator *(XPathNumeric other) => switch (other) {
    final XPathInteger i => this * i.toDecimal(),
    final XPathDecimal d => XPathDecimal(
      unscaledValue * d.unscaledValue,
      scale + d.scale,
    ),
    final XPathDouble d => _floatOrDouble(
      _asFloating(toDouble(), d.type) * d.value,
      d.type,
    ),
  };

  @override
  XPathNumeric operator /(XPathNumeric other) => switch (other) {
    final XPathInteger i => this / i.toDecimal(),
    final XPathDecimal d => _divDecimal(d),
    final XPathDouble d => _floatOrDouble(
      _asFloating(toDouble(), d.type) / d.value,
      d.type,
    ),
  };

  XPathDecimal _divDecimal(XPathDecimal other) {
    if (other.unscaledValue == BigInt.zero) {
      throw XPathEvaluationException(
        XPathErrorCode.FOAR0001,
        'Division by zero',
      );
    }
    const precision = 20;
    final shift = precision + other.scale - scale;
    final BigInt scaledDividend;
    final int resultScale;
    if (shift >= 0) {
      scaledDividend = unscaledValue * _ten.pow(shift);
      resultScale = precision;
    } else {
      scaledDividend = unscaledValue ~/ _ten.pow(-shift);
      resultScale = 0;
    }
    final quotient = scaledDividend ~/ other.unscaledValue;
    return XPathDecimal(quotient, resultScale);
  }

  @override
  XPathInteger idiv(XPathNumeric other) => switch (other) {
    final XPathInteger i => idiv(i.toDecimal()),
    final XPathDecimal d =>
      d.unscaledValue == BigInt.zero
          ? throw XPathEvaluationException(
              XPathErrorCode.FOAR0001,
              'Division by zero in idiv',
            )
          : () {
              final maxScale = math.max(scale, d.scale);
              final u1 = unscaledValue * _ten.pow(maxScale - scale);
              final u2 = d.unscaledValue * _ten.pow(maxScale - d.scale);
              return XPathInteger(u1 ~/ u2);
            }(),
    final XPathDouble d =>
      d.value == 0
          ? throw XPathEvaluationException(
              XPathErrorCode.FOAR0001,
              'Division by zero in idiv',
            )
          : d.value.isNaN
          ? throw XPathEvaluationException(
              XPathErrorCode.FOAR0002,
              'NaN in idiv',
            )
          : d.value.isInfinite
          ? XPathInteger(BigInt.zero)
          : XPathDouble(toDouble()).idiv(d),
  };

  @override
  XPathNumeric operator %(XPathNumeric other) => switch (other) {
    final XPathInteger i => this % i.toDecimal(),
    final XPathDecimal d => _modDecimal(d),
    final XPathDouble d => _floatOrDouble(
      _asFloating(toDouble(), d.type).remainder(d.value),
      d.type,
    ),
  };

  XPathDecimal _modDecimal(XPathDecimal other) {
    if (other.unscaledValue == BigInt.zero) {
      throw XPathEvaluationException(
        XPathErrorCode.FOAR0001,
        'Division by zero in mod',
      );
    }
    final maxScale = math.max(scale, other.scale);
    final u1 = unscaledValue * _ten.pow(maxScale - scale);
    final u2 = other.unscaledValue * _ten.pow(maxScale - other.scale);
    return XPathDecimal(u1.remainder(u2), maxScale);
  }

  @override
  XPathDecimal operator -() => XPathDecimal(-unscaledValue, scale);

  @override
  int compareTo(XPathAtomic other) {
    if (other is XPathInteger) return compareTo(other.toDecimal());
    if (other is XPathDecimal) {
      final maxScale = math.max(scale, other.scale);
      final u1 = unscaledValue * _ten.pow(maxScale - scale);
      final u2 = other.unscaledValue * _ten.pow(maxScale - other.scale);
      return u1.compareTo(u2);
    }
    if (other is XPathDouble) {
      if (other.value.isNaN) return -1;
      final d = toDouble();
      if (d == other.value) return 0;
      return d.compareTo(other.value);
    }
    return super.compareTo(other);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is XPathInteger) return this == other.toDecimal();
    if (other is XPathDecimal) {
      return unscaledValue == other.unscaledValue && scale == other.scale;
    }
    if (other is XPathDouble) {
      return _sameExactNumeric(this, other.value);
    }
    return false;
  }

  @override
  int get hashCode {
    if (scale == 0) {
      if (_isExactDouble(unscaledValue)) {
        final d = unscaledValue.toDouble();
        return (d == 0.0 ? 0.0 : d).hashCode;
      }
      return unscaledValue.hashCode;
    }
    final d = toDouble();
    if (d.isFinite) {
      return (d == 0.0 ? 0.0 : d).hashCode;
    }
    return Object.hash(unscaledValue, scale);
  }
}

/// 64-bit IEEE 754 float (xs:double and xs:float).
final class XPathDouble extends XPathNumeric {
  /// Creates an `xs:double` (or `xs:float` [type]) value wrapping [value].
  const new(this.value, [this.type = XPathType.double]);

  /// The canonical `NaN` value.
  static const nan = XPathDouble(double.nan);

  /// The canonical positive infinity (`INF`) value.
  static const infinity = XPathDouble(double.infinity);

  /// The canonical negative infinity (`-INF`) value.
  static const negativeInfinity = XPathDouble(double.negativeInfinity);

  /// The canonical positive zero (`0.0`) value.
  static const zero = XPathDouble(0.0);

  /// Parses [text] into an [XPathDouble] of optional [type], throwing a
  /// [FormatException] if invalid.
  factory parse(String text, [XPathType type = XPathType.double]) =>
      tryParse(text, type) ??
      (throw FormatException('Invalid float/double: "$text"'));

  /// Parses [text] into an [XPathDouble] of optional [type], or returns `null`
  /// if invalid.
  static XPathDouble? tryParse(
    String text, [
    XPathType type = XPathType.double,
  ]) {
    final trimmed = text.trim();
    if (trimmed == 'INF' || trimmed == '+INF') {
      return type == xsDouble ? infinity : XPathDouble(double.infinity, type);
    }
    if (trimmed == '-INF') {
      return type == xsDouble
          ? negativeInfinity
          : XPathDouble(double.negativeInfinity, type);
    }
    if (trimmed == 'NaN') {
      return type == xsDouble ? nan : XPathDouble(double.nan, type);
    }
    // `double.tryParse` also accepts "Infinity" and signed "NaN", which are not
    // in the lexical space of xs:double.
    if (trimmed.contains('Infinity') || trimmed.contains('NaN')) return null;
    final value = double.tryParse(trimmed);
    if (value == null) return null;
    return XPathDouble(type == xsFloat ? roundToFloat(value) : value, type);
  }

  @override
  final double value;

  @override
  final XPathType type;

  @override
  String get stringValue {
    if (value.isNaN) return 'NaN';
    if (value == double.infinity) return 'INF';
    if (value == double.negativeInfinity) return '-INF';
    if (value == 0.0) return value.isNegative ? '-0' : '0';
    var d = value;
    if (type == xsFloat) {
      for (var p = 1; p <= 9; p++) {
        final candidate = double.parse(value.toStringAsPrecision(p));
        if (roundToFloat(candidate) == value) {
          d = candidate;
          break;
        }
      }
    }
    final abs = d.abs();
    if (abs >= 1e-6 && abs < 1e6) {
      final s = d.toString();
      return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
    }
    return _toXPathScientific(d);
  }

  @override
  bool get effectiveBooleanValue => !value.isNaN && value != 0.0;

  @override
  double toDouble() => value;

  @override
  BigInt toBigInt() {
    if (value.isNaN || value.isInfinite) {
      throw XPathEvaluationException(
        XPathErrorCode.FOCA0002,
        'Cannot convert $value to xs:integer',
      );
    }
    if (value.abs() > 9223372036854775807.0) {
      throw XPathEvaluationException(
        XPathErrorCode.FOCA0003,
        'Float value too large for integer: $value',
      );
    }
    return BigInt.from(value.toInt());
  }

  @override
  XPathDecimal toDecimal() {
    if (value.isNaN || value.isInfinite) {
      throw XPathEvaluationException(
        XPathErrorCode.FOCA0002,
        'Cannot convert $value to xs:decimal',
      );
    }
    if (value.abs() >= 1e100) {
      throw XPathEvaluationException(
        XPathErrorCode.FOCA0001,
        'Float value too large for decimal: $value',
      );
    }
    return XPathDecimal.parse(value.toString());
  }

  XPathType _resultType(XPathNumeric other) =>
      type == xsFloat && (other is! XPathDouble || other.type == xsFloat)
      ? xsFloat
      : xsDouble;

  @override
  XPathNumeric operator +(XPathNumeric other) {
    final resultType = _resultType(other);
    return _floatOrDouble(
      value + _asFloating(other.toDouble(), resultType),
      resultType,
    );
  }

  @override
  XPathNumeric operator -(XPathNumeric other) {
    final resultType = _resultType(other);
    return _floatOrDouble(
      value - _asFloating(other.toDouble(), resultType),
      resultType,
    );
  }

  @override
  XPathNumeric operator *(XPathNumeric other) {
    final resultType = _resultType(other);
    return _floatOrDouble(
      value * _asFloating(other.toDouble(), resultType),
      resultType,
    );
  }

  @override
  XPathNumeric operator /(XPathNumeric other) {
    final resultType = _resultType(other);
    return _floatOrDouble(
      value / _asFloating(other.toDouble(), resultType),
      resultType,
    );
  }

  @override
  XPathInteger idiv(XPathNumeric other) {
    final otherD = other.toDouble();
    if (otherD == 0.0) {
      throw XPathEvaluationException(
        XPathErrorCode.FOAR0001,
        'Division by zero in idiv',
      );
    }
    if (value.isNaN || otherD.isNaN || value.isInfinite) {
      throw XPathEvaluationException(
        XPathErrorCode.FOAR0002,
        'Invalid operand in idiv',
      );
    }
    if (otherD.isInfinite) {
      return XPathInteger(BigInt.zero);
    }
    final quotient = value / otherD;
    if (quotient.isNaN ||
        quotient.isInfinite ||
        quotient.abs() > 9223372036854775807.0) {
      throw XPathEvaluationException(
        XPathErrorCode.FOAR0002,
        'Overflow in idiv',
      );
    }
    return XPathInteger(BigInt.from(value ~/ otherD));
  }

  @override
  XPathNumeric operator %(XPathNumeric other) {
    final resultType = _resultType(other);
    return _floatOrDouble(
      value.remainder(_asFloating(other.toDouble(), resultType)),
      resultType,
    );
  }

  @override
  XPathDouble operator -() => XPathDouble(-value, type);

  @override
  int compareTo(XPathAtomic other) {
    if (other is XPathNumeric) {
      final otherD = other.toDouble();
      if (value.isNaN || otherD.isNaN) return -1;
      if (value == otherD) return 0;
      return value.compareTo(otherD);
    }
    return super.compareTo(other);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is XPathDouble) {
      return !value.isNaN && !other.value.isNaN && value == other.value;
    }
    if (other is XPathNumeric) {
      return _sameExactNumeric(other, value);
    }
    return false;
  }

  @override
  int get hashCode {
    if (value.isNaN) return 0;
    final d = value == 0.0 ? 0.0 : value;
    return d.hashCode;
  }
}

bool _isExactDouble(BigInt value) {
  final abs = value.abs();
  final shift = abs.bitLength - 53;
  if (shift <= 0) return true;
  if (abs.bitLength > 1024) return false;
  return ((abs >> shift) << shift) == abs;
}

bool _sameExactNumeric(XPathNumeric exact, double d) {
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
  return (dec.unscaledValue << shift) == signedMantissa * _ten.pow(dec.scale);
}

String _toXPathScientific(double value) {
  final s = value.toString();
  if (s.contains('e') || s.contains('E')) {
    final parts = s.split(RegExp(r'[eE]'));
    var mantissa = parts[0];
    final exp = int.parse(parts[1]).toString();
    if (!mantissa.contains('.')) {
      mantissa = '$mantissa.0';
    }
    return '${mantissa}E$exp';
  }
  final sign = s.startsWith('-') ? '-' : '';
  final absStr = sign.isNotEmpty ? s.substring(1) : s;
  final dot = absStr.indexOf('.');
  final intPart = dot == -1 ? absStr : absStr.substring(0, dot);
  final fracPart = dot == -1 ? '' : absStr.substring(dot + 1);

  final exp = intPart.length - 1;
  final firstDigit = intPart[0];
  final rest = (intPart.substring(1) + fracPart).replaceAll(RegExp(r'0+$'), '');
  final mantissa = rest.isEmpty ? '$firstDigit.0' : '$firstDigit.$rest';
  return '$sign${mantissa}E$exp';
}
