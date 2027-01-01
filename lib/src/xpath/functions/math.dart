import 'dart:math' as math;
import 'dart:typed_data';

import '../../xml/utils/name.dart';
import '../evaluation/context.dart';
import '../xdm/atomic/numeric.dart';
import '../xdm/function_item.dart';
import '../xdm/sequence.dart';

/// https://www.w3.org/TR/xpath-functions-31/#func-math-pi
final mathPi = XPathFunctionItem.fn0(XmlName('math:pi'), _mathPi);

XPathSequence _mathPi(XPathContext context) =>
    const XPathSequence.single(XPathDouble(math.pi));

/// https://www.w3.org/TR/xpath-functions-31/#func-math-exp
final mathExp = XPathFunctionItem.fn1(XmlName('math:exp'), _mathExp);

XPathSequence _mathExp(XPathContext context, XPathSequence arg) {
  final val = arg.firstOrNull;
  if (val == null) return XPathSequence.empty;
  return XPathSequence.single(
    XPathDouble(math.exp((val as XPathNumeric).toDouble())),
  );
}

/// https://www.w3.org/TR/xpath-functions-31/#func-math-exp10
final mathExp10 = XPathFunctionItem.fn1(XmlName('math:exp10'), _mathExp10);

XPathSequence _mathExp10(XPathContext context, XPathSequence arg) {
  final val = arg.firstOrNull;
  if (val == null) return XPathSequence.empty;
  return XPathSequence.single(
    XPathDouble(math.pow(10, (val as XPathNumeric).toDouble()).toDouble()),
  );
}

/// https://www.w3.org/TR/xpath-functions-31/#func-math-log
final mathLog = XPathFunctionItem.fn1(XmlName('math:log'), _mathLog);

XPathSequence _mathLog(XPathContext context, XPathSequence arg) {
  final val = arg.firstOrNull;
  if (val == null) return XPathSequence.empty;
  return XPathSequence.single(
    XPathDouble(math.log((val as XPathNumeric).toDouble())),
  );
}

/// https://www.w3.org/TR/xpath-functions-31/#func-math-log10
final mathLog10 = XPathFunctionItem.fn1(XmlName('math:log10'), _mathLog10);

XPathSequence _mathLog10(XPathContext context, XPathSequence arg) {
  final val = arg.firstOrNull;
  if (val == null) return XPathSequence.empty;
  return XPathSequence.single(
    XPathDouble(_log10((val as XPathNumeric).toDouble())),
  );
}

final _doubleBytes = ByteData(8);
const _smallestNormal = 2.2250738585072014e-308;
const _twoToThe54 = 18014398509481984.0;

// The base-10 logarithm of 2 in two parts. The high part has 40 significant
// bits, so its product with a binary exponent is exact.
const _log10Of2High = 0.30102999566361177;
const _log10Of2Low = 3.694239077158931e-13;

/// Returns the base-10 logarithm of [value].
///
/// `math.log(value) / math.ln10` is off by a bit for most values, e.g. it gives
/// `2.9999999999999996` for `1000`. This splits [value] into a mantissa and a
/// binary exponent and adds the logarithms of the two.
double _log10(double value) {
  if (value.isNaN || value <= 0 || value.isInfinite) return math.log(value);
  var scaled = value;
  var exponent = -1023;
  if (scaled < _smallestNormal) {
    scaled *= _twoToThe54;
    exponent -= 54;
  }
  _doubleBytes.setFloat64(0, scaled);
  final high = _doubleBytes.getUint32(0);
  exponent += high >> 20;
  // A negative exponent goes with a mantissa below 1, so that both logarithms
  // have the same sign.
  final carry = exponent < 0 ? 1 : 0;
  _doubleBytes.setUint32(0, (high & 0xfffff) | ((0x3ff - carry) << 20));
  final mantissa = _doubleBytes.getFloat64(0);
  final power = exponent + carry;
  final low = power * _log10Of2Low + math.log10e * math.log(mantissa);
  return power * _log10Of2High + low;
}

/// https://www.w3.org/TR/xpath-functions-31/#func-math-pow
final mathPow = XPathFunctionItem.fn2(XmlName('math:pow'), _mathPow);

XPathSequence _mathPow(
  XPathContext context,
  XPathSequence arg1,
  XPathSequence arg2,
) {
  final val1 = arg1.firstOrNull;
  if (val1 == null) return XPathSequence.empty;
  final val2 = arg2.first as XPathNumeric;
  return XPathSequence.single(
    XPathDouble(
      math.pow((val1 as XPathNumeric).toDouble(), val2.toDouble()).toDouble(),
    ),
  );
}

/// https://www.w3.org/TR/xpath-functions-31/#func-math-sqrt
final mathSqrt = XPathFunctionItem.fn1(XmlName('math:sqrt'), _mathSqrt);

XPathSequence _mathSqrt(XPathContext context, XPathSequence arg) {
  final val = arg.firstOrNull;
  if (val == null) return XPathSequence.empty;
  return XPathSequence.single(
    XPathDouble(math.sqrt((val as XPathNumeric).toDouble())),
  );
}

/// https://www.w3.org/TR/xpath-functions-31/#func-math-sin
final mathSin = XPathFunctionItem.fn1(XmlName('math:sin'), _mathSin);

XPathSequence _mathSin(XPathContext context, XPathSequence arg) {
  final val = arg.firstOrNull;
  if (val == null) return XPathSequence.empty;
  return XPathSequence.single(
    XPathDouble(math.sin((val as XPathNumeric).toDouble())),
  );
}

/// https://www.w3.org/TR/xpath-functions-31/#func-math-cos
final mathCos = XPathFunctionItem.fn1(XmlName('math:cos'), _mathCos);

XPathSequence _mathCos(XPathContext context, XPathSequence arg) {
  final val = arg.firstOrNull;
  if (val == null) return XPathSequence.empty;
  return XPathSequence.single(
    XPathDouble(math.cos((val as XPathNumeric).toDouble())),
  );
}

/// https://www.w3.org/TR/xpath-functions-31/#func-math-tan
final mathTan = XPathFunctionItem.fn1(XmlName('math:tan'), _mathTan);

XPathSequence _mathTan(XPathContext context, XPathSequence arg) {
  final val = arg.firstOrNull;
  if (val == null) return XPathSequence.empty;
  return XPathSequence.single(
    XPathDouble(math.tan((val as XPathNumeric).toDouble())),
  );
}

/// https://www.w3.org/TR/xpath-functions-31/#func-math-asin
final mathAsin = XPathFunctionItem.fn1(XmlName('math:asin'), _mathAsin);

XPathSequence _mathAsin(XPathContext context, XPathSequence arg) {
  final val = arg.firstOrNull;
  if (val == null) return XPathSequence.empty;
  return XPathSequence.single(
    XPathDouble(math.asin((val as XPathNumeric).toDouble())),
  );
}

/// https://www.w3.org/TR/xpath-functions-31/#func-math-acos
final mathAcos = XPathFunctionItem.fn1(XmlName('math:acos'), _mathAcos);

XPathSequence _mathAcos(XPathContext context, XPathSequence arg) {
  final val = arg.firstOrNull;
  if (val == null) return XPathSequence.empty;
  return XPathSequence.single(
    XPathDouble(math.acos((val as XPathNumeric).toDouble())),
  );
}

/// https://www.w3.org/TR/xpath-functions-31/#func-math-atan
final mathAtan = XPathFunctionItem.fn1(XmlName('math:atan'), _mathAtan);

XPathSequence _mathAtan(XPathContext context, XPathSequence arg) {
  final val = arg.firstOrNull;
  if (val == null) return XPathSequence.empty;
  return XPathSequence.single(
    XPathDouble(math.atan((val as XPathNumeric).toDouble())),
  );
}

/// https://www.w3.org/TR/xpath-functions-31/#func-math-atan2
final mathAtan2 = XPathFunctionItem.fn2(XmlName('math:atan2'), _mathAtan2);

XPathSequence _mathAtan2(
  XPathContext context,
  XPathSequence y,
  XPathSequence x,
) {
  final valY = y.first as XPathNumeric;
  final valX = x.first as XPathNumeric;
  return XPathSequence.single(
    XPathDouble(math.atan2(valY.toDouble(), valX.toDouble())),
  );
}
