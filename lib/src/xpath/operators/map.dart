import '../xdm/atomic/boolean.dart';
import '../xdm/functions/map.dart';
import '../xdm/sequence.dart';

/// https://www.w3.org/TR/xpath-functions-31/#func-same-key
XPathSequence opSameKey(XPathSequence left, XPathSequence right) {
  final k1 = left.single.atomize();
  final k2 = right.single.atomize();
  return XPathSequence.single(XPathBoolean(XPathMap.sameKey(k1, k2)));
}
