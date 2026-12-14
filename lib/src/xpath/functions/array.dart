import '../../xml/utils/name.dart';
import '../evaluation/context.dart';
import '../exceptions/error_code.dart';
import '../exceptions/evaluation_exception.dart';
import '../xdm/atomic/numeric.dart';
import '../xdm/atomic/string.dart';
import '../xdm/function_item.dart';
import '../xdm/functions/array.dart';
import '../xdm/item.dart';
import '../xdm/sequence.dart';

XPathArray _requireArray(XPathSequence seq, String fnName) {
  if (seq.length != 1 || seq.first is! XPathArray) {
    throw XPathEvaluationException(
      XPathErrorCode.XPTY0004,
      'Expected a single array(*) for $fnName',
    );
  }
  return seq.first as XPathArray;
}

XPathInteger _coerceIntegerItem(XPathItem item, String fnName) {
  if (item is XPathInteger) return item;
  if (item is XPathUntypedAtomic) {
    final parsed = BigInt.tryParse(item.value.trim(), radix: 10);
    if (parsed != null) return XPathInteger(parsed);
    throw XPathEvaluationException(
      XPathErrorCode.FORG0001,
      'Cannot cast untypedAtomic "${item.value}" to xs:integer',
    );
  }
  throw XPathEvaluationException(
    XPathErrorCode.XPTY0004,
    'Expected xs:integer for $fnName, got ${item.type}',
  );
}

XPathInteger _requireInteger(XPathSequence seq, String fnName) {
  final atoms = seq.atomize();
  if (atoms.length != 1) {
    throw XPathEvaluationException(
      XPathErrorCode.XPTY0004,
      'Expected a single xs:integer for $fnName, got ${atoms.length}',
    );
  }
  return _coerceIntegerItem(atoms.first, fnName);
}

XPathFunctionItem _requireFunction(XPathSequence seq, String fnName) {
  if (seq.length != 1 || seq.first is! XPathFunctionItem) {
    throw XPathEvaluationException(
      XPathErrorCode.XPTY0004,
      'Expected a single function item for $fnName',
    );
  }
  return seq.first as XPathFunctionItem;
}

XPathFunctionItem? _optionalFunction(XPathSequence seq, String fnName) {
  if (seq.isEmpty) return null;
  return _requireFunction(seq, fnName);
}

/// https://www.w3.org/TR/xpath-functions-31/#func-array-size
final fnArraySize = XPathFunctionItem.fn1(XmlName('array:size'), _fnArraySize);

XPathSequence _fnArraySize(XPathContext context, XPathSequence arraySeq) {
  final array = _requireArray(arraySeq, 'array:size');
  return XPathSequence.single(XPathInteger.fromInt(array.length));
}

/// https://www.w3.org/TR/xpath-functions-31/#func-array-get
final fnArrayGet = XPathFunctionItem.fn2(XmlName('array:get'), _fnArrayGet);

XPathSequence _fnArrayGet(
  XPathContext context,
  XPathSequence arraySeq,
  XPathSequence positionSeq,
) {
  final array = _requireArray(arraySeq, 'array:get');
  final position = _requireInteger(positionSeq, 'array:get');
  final posInt = position.intValue;
  if (posInt == null || posInt < 1 || posInt > array.length) {
    throw XPathEvaluationException(
      XPathErrorCode.FOAY0001,
      'Array index out of bounds: ${position.value}',
    );
  }
  return array[posInt - 1];
}

/// https://www.w3.org/TR/xpath-functions-31/#func-array-put
final fnArrayPut = XPathFunctionItem.fn3(XmlName('array:put'), _fnArrayPut);

XPathSequence _fnArrayPut(
  XPathContext context,
  XPathSequence arraySeq,
  XPathSequence positionSeq,
  XPathSequence member,
) {
  final array = _requireArray(arraySeq, 'array:put');
  final position = _requireInteger(positionSeq, 'array:put');
  final posInt = position.intValue;
  if (posInt == null || posInt < 1 || posInt > array.length) {
    throw XPathEvaluationException(
      XPathErrorCode.FOAY0001,
      'Array index out of bounds: ${position.value}',
    );
  }
  final members = List<XPathSequence>.from(array.members);
  members[posInt - 1] = member;
  return XPathSequence.single(XPathArray(members));
}

/// https://www.w3.org/TR/xpath-functions-31/#func-array-append
final fnArrayAppend = XPathFunctionItem.fn2(
  XmlName('array:append'),
  _fnArrayAppend,
);

XPathSequence _fnArrayAppend(
  XPathContext context,
  XPathSequence arraySeq,
  XPathSequence member,
) {
  final array = _requireArray(arraySeq, 'array:append');
  return XPathSequence.single(XPathArray([...array.members, member]));
}

/// https://www.w3.org/TR/xpath-functions-31/#func-array-subarray
final fnArraySubarray = XPathFunctionItem.overloaded(
  XmlName('array:subarray'),
  {
    2: XPathFunctionItem.fn2(XmlName('array:subarray'), _fnArraySubarray2),
    3: XPathFunctionItem.fn3(XmlName('array:subarray'), _fnArraySubarray3),
  },
);

XPathSequence _fnArraySubarray2(
  XPathContext context,
  XPathSequence arraySeq,
  XPathSequence startSeq,
) => _evalSubarray(
  _requireArray(arraySeq, 'array:subarray'),
  _requireInteger(startSeq, 'array:subarray'),
  null,
);

XPathSequence _fnArraySubarray3(
  XPathContext context,
  XPathSequence arraySeq,
  XPathSequence startSeq,
  XPathSequence lengthSeq,
) => _evalSubarray(
  _requireArray(arraySeq, 'array:subarray'),
  _requireInteger(startSeq, 'array:subarray'),
  _requireInteger(lengthSeq, 'array:subarray'),
);

XPathSequence _evalSubarray(
  XPathArray array,
  XPathInteger start,
  XPathInteger? length,
) {
  if (length != null && length.value < BigInt.zero) {
    throw XPathEvaluationException(
      XPathErrorCode.FOAY0002,
      'Negative subarray length: ${length.value}',
    );
  }
  final startInt = start.intValue;
  final lengthInt = length?.intValue;
  if (startInt == null ||
      startInt < 1 ||
      startInt > array.length + 1 ||
      (length != null && lengthInt == null)) {
    throw XPathEvaluationException(
      XPathErrorCode.FOAY0001,
      'Invalid subarray range: ${start.value}, ${length?.value}',
    );
  }
  final s = startInt - 1;
  final l = lengthInt ?? (array.length - s);
  if (l < 0 || l > array.length - s) {
    throw XPathEvaluationException(
      XPathErrorCode.FOAY0001,
      'Invalid subarray range: $startInt, $lengthInt',
    );
  }
  return XPathSequence.single(XPathArray(array.members.sublist(s, s + l)));
}

/// https://www.w3.org/TR/xpath-functions-31/#func-array-remove
final fnArrayRemove = XPathFunctionItem.fn2(
  XmlName('array:remove'),
  _fnArrayRemove,
);

XPathSequence _fnArrayRemove(
  XPathContext context,
  XPathSequence arraySeq,
  XPathSequence positions,
) {
  final array = _requireArray(arraySeq, 'array:remove');
  final indices = <int>{};
  for (final p in positions.atomize()) {
    final pos = _coerceIntegerItem(p, 'array:remove');
    final posInt = pos.intValue;
    if (posInt == null || posInt < 1 || posInt > array.length) {
      throw XPathEvaluationException(
        XPathErrorCode.FOAY0001,
        'Array index out of bounds: ${pos.value}',
      );
    }
    indices.add(posInt - 1);
  }
  final result = <XPathSequence>[];
  for (var i = 0; i < array.length; i++) {
    if (!indices.contains(i)) {
      result.add(array[i]);
    }
  }
  return XPathSequence.single(XPathArray(result));
}

/// https://www.w3.org/TR/xpath-functions-31/#func-array-insert-before
final fnArrayInsertBefore = XPathFunctionItem.fn3(
  XmlName('array:insert-before'),
  _fnArrayInsertBefore,
);

XPathSequence _fnArrayInsertBefore(
  XPathContext context,
  XPathSequence arraySeq,
  XPathSequence positionSeq,
  XPathSequence member,
) {
  final array = _requireArray(arraySeq, 'array:insert-before');
  final position = _requireInteger(positionSeq, 'array:insert-before');
  final posInt = position.intValue;
  if (posInt == null || posInt < 1 || posInt > array.length + 1) {
    throw XPathEvaluationException(
      XPathErrorCode.FOAY0001,
      'Array index out of bounds: ${position.value}',
    );
  }
  final result = List<XPathSequence>.from(array.members);
  result.insert(posInt - 1, member);
  return XPathSequence.single(XPathArray(result));
}

/// https://www.w3.org/TR/xpath-functions-31/#func-array-head
final fnArrayHead = XPathFunctionItem.fn1(XmlName('array:head'), _fnArrayHead);

XPathSequence _fnArrayHead(XPathContext context, XPathSequence arraySeq) {
  final array = _requireArray(arraySeq, 'array:head');
  if (array.isEmpty) {
    throw XPathEvaluationException(XPathErrorCode.FOAY0001, 'Empty array');
  }
  return array.members.first;
}

/// https://www.w3.org/TR/xpath-functions-31/#func-array-tail
final fnArrayTail = XPathFunctionItem.fn1(XmlName('array:tail'), _fnArrayTail);

XPathSequence _fnArrayTail(XPathContext context, XPathSequence arraySeq) {
  final array = _requireArray(arraySeq, 'array:tail');
  if (array.isEmpty) {
    throw XPathEvaluationException(XPathErrorCode.FOAY0001, 'Empty array');
  }
  return XPathSequence.single(XPathArray(array.members.sublist(1)));
}

/// https://www.w3.org/TR/xpath-functions-31/#func-array-reverse
final fnArrayReverse = XPathFunctionItem.fn1(
  XmlName('array:reverse'),
  _fnArrayReverse,
);

XPathSequence _fnArrayReverse(XPathContext context, XPathSequence arraySeq) {
  final array = _requireArray(arraySeq, 'array:reverse');
  return XPathSequence.single(XPathArray(array.members.reversed.toList()));
}

/// https://www.w3.org/TR/xpath-functions-31/#func-array-join
final fnArrayJoin = XPathFunctionItem.fn1(XmlName('array:join'), _fnArrayJoin);

XPathSequence _fnArrayJoin(XPathContext context, XPathSequence arrays) {
  final result = <XPathSequence>[];
  for (final item in arrays) {
    if (item is! XPathArray) {
      throw XPathEvaluationException(
        XPathErrorCode.XPTY0004,
        'Expected array(*) in array:join, got ${item.type}',
      );
    }
    result.addAll(item.members);
  }
  return XPathSequence.single(XPathArray(result));
}

/// https://www.w3.org/TR/xpath-functions-31/#func-array-flatten
final fnArrayFlatten = XPathFunctionItem.fn1(
  XmlName('array:flatten'),
  _fnArrayFlatten,
);

XPathSequence _fnArrayFlatten(XPathContext context, XPathSequence input) =>
    XPathSequence(_fnArrayFlattenSync(context, input));

Iterable<XPathItem> _fnArrayFlattenSync(
  XPathContext context,
  XPathSequence input,
) sync* {
  for (final item in input) {
    if (item is XPathArray) {
      for (final member in item.members) {
        yield* _fnArrayFlattenSync(context, member);
      }
    } else {
      yield item;
    }
  }
}

/// https://www.w3.org/TR/xpath-functions-31/#func-array-for-each
final fnArrayForEach = XPathFunctionItem.fn2(
  XmlName('array:for-each'),
  _fnArrayForEach,
);

XPathSequence _fnArrayForEach(
  XPathContext context,
  XPathSequence arraySeq,
  XPathSequence actionSeq,
) {
  final array = _requireArray(arraySeq, 'array:for-each');
  final action = _requireFunction(actionSeq, 'array:for-each');
  final result = <XPathSequence>[];
  for (final item in array.members) {
    final value = action.call(context, [item]);
    result.add(value);
  }
  return XPathSequence.single(XPathArray(result));
}

/// https://www.w3.org/TR/xpath-functions-31/#func-array-filter
final fnArrayFilter = XPathFunctionItem.fn2(
  XmlName('array:filter'),
  _fnArrayFilter,
);

XPathSequence _fnArrayFilter(
  XPathContext context,
  XPathSequence arraySeq,
  XPathSequence predicateSeq,
) {
  final array = _requireArray(arraySeq, 'array:filter');
  final predicate = _requireFunction(predicateSeq, 'array:filter');
  final result = <XPathSequence>[];
  for (final item in array.members) {
    final value = predicate.call(context, [item]);
    if (value.effectiveBooleanValue) result.add(item);
  }
  return XPathSequence.single(XPathArray(result));
}

/// https://www.w3.org/TR/xpath-functions-31/#func-array-fold-left
final fnArrayFoldLeft = XPathFunctionItem.fn3(
  XmlName('array:fold-left'),
  _fnArrayFoldLeft,
);

XPathSequence _fnArrayFoldLeft(
  XPathContext context,
  XPathSequence arraySeq,
  XPathSequence zero,
  XPathSequence actionSeq,
) {
  final array = _requireArray(arraySeq, 'array:fold-left');
  final action = _requireFunction(actionSeq, 'array:fold-left');
  var result = zero;
  for (final item in array.members) {
    result = action.call(context, [result, item]);
  }
  return result;
}

/// https://www.w3.org/TR/xpath-functions-31/#func-array-fold-right
final fnArrayFoldRight = XPathFunctionItem.fn3(
  XmlName('array:fold-right'),
  _fnArrayFoldRight,
);

XPathSequence _fnArrayFoldRight(
  XPathContext context,
  XPathSequence arraySeq,
  XPathSequence zero,
  XPathSequence actionSeq,
) {
  final array = _requireArray(arraySeq, 'array:fold-right');
  final action = _requireFunction(actionSeq, 'array:fold-right');
  var result = zero;
  for (var i = array.members.length - 1; i >= 0; i--) {
    result = action.call(context, [array.members[i], result]);
  }
  return result;
}

/// https://www.w3.org/TR/xpath-functions-31/#func-array-for-each-pair
final fnArrayForEachPair = XPathFunctionItem.fn3(
  XmlName('array:for-each-pair'),
  _fnArrayForEachPair,
);

XPathSequence _fnArrayForEachPair(
  XPathContext context,
  XPathSequence array1Seq,
  XPathSequence array2Seq,
  XPathSequence actionSeq,
) {
  final array1 = _requireArray(array1Seq, 'array:for-each-pair');
  final array2 = _requireArray(array2Seq, 'array:for-each-pair');
  final action = _requireFunction(actionSeq, 'array:for-each-pair');
  final result = <XPathSequence>[];
  final len = array1.length < array2.length ? array1.length : array2.length;
  for (var i = 0; i < len; i++) {
    final value = action.call(context, [array1[i], array2[i]]);
    result.add(value);
  }
  return XPathSequence.single(XPathArray(result));
}

/// https://www.w3.org/TR/xpath-functions-31/#func-array-sort
final fnArraySort = XPathFunctionItem.overloaded(XmlName('array:sort'), {
  1: XPathFunctionItem.fn1(XmlName('array:sort'), _fnArraySort1),
  2: XPathFunctionItem.fn2(XmlName('array:sort'), _fnArraySort2),
  3: XPathFunctionItem.fn3(XmlName('array:sort'), _fnArraySort3),
});

XPathSequence _fnArraySort1(XPathContext context, XPathSequence arraySeq) =>
    _evalArraySort(context, _requireArray(arraySeq, 'array:sort'), null, null);

XPathSequence _fnArraySort2(
  XPathContext context,
  XPathSequence arraySeq,
  XPathSequence collationSeq,
) => _evalArraySort(
  context,
  _requireArray(arraySeq, 'array:sort'),
  collationSeq.firstOrNull,
  null,
);

XPathSequence _fnArraySort3(
  XPathContext context,
  XPathSequence arraySeq,
  XPathSequence collationSeq,
  XPathSequence keySeq,
) => _evalArraySort(
  context,
  _requireArray(arraySeq, 'array:sort'),
  collationSeq.firstOrNull,
  _optionalFunction(keySeq, 'array:sort'),
);

XPathSequence _evalArraySort(
  XPathContext context,
  XPathArray array,
  XPathItem? collation,
  XPathFunctionItem? key,
) {
  final result = List<XPathSequence>.from(array.members);
  result.sort((a, b) {
    final ka = key != null ? _evalSortKey(context, key, a) : a;
    final kb = key != null ? _evalSortKey(context, key, b) : b;
    final atomA = ka.atomize().firstOrNull;
    final atomB = kb.atomize().firstOrNull;
    if (atomA == null && atomB == null) return 0;
    if (atomA == null) return -1;
    if (atomB == null) return 1;
    return atomA.compareTo(atomB);
  });
  return XPathSequence.single(XPathArray(result));
}

XPathSequence _evalSortKey(
  XPathContext context,
  XPathFunctionItem key,
  XPathSequence item,
) => key.call(context, [item]);
