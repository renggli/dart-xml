import 'package:collection/collection.dart' show mergeSort;

import '../../xml/utils/name.dart';
import '../evaluation/cardinality.dart';
import '../evaluation/context.dart';
import '../evaluation/functions.dart';
import '../exceptions/error_code.dart';
import '../exceptions/evaluation_exception.dart';
import '../xdm/atomic.dart';
import '../xdm/atomic/numeric.dart';
import '../xdm/atomic/qname.dart';
import '../xdm/function_item.dart';
import '../xdm/functions/array.dart';
import '../xdm/item.dart';
import '../xdm/sequence.dart';
import '../xdm/types.dart';

/// https://www.w3.org/TR/xpath-functions-31/#func-for-each
final fnForEach = XPathFunctionItem.fn2(XmlName('fn:for-each'), _fnForEach);

XPathSequence _fnForEach(
  XPathContext context,
  XPathSequence seq,
  XPathSequence actionSeq,
) {
  final action = actionSeq.first as XPathFunctionItem;
  return XPathSequence(_fnForEachSync(context, seq, action));
}

Iterable<XPathItem> _fnForEachSync(
  XPathContext context,
  XPathSequence seq,
  XPathFunctionItem action,
) sync* {
  for (final item in seq) {
    yield* action.call(context, [XPathSequence.single(item)]);
  }
}

/// https://www.w3.org/TR/xpath-functions-31/#func-filter
///
/// Signature: `fn:filter($seq as item()*, $f as function(item()) as xs:boolean)
/// as item()*`
final fnFilter = XPathFunctionItem.fn2(
  XmlName('fn:filter'),
  _fnFilter,
  parameterTypes: const [
    XPathSequenceType(
      itemType: xsItem,
      cardinality: XPathCardinality.zeroOrMore,
    ),
    XPathFunctionType(
      parameterTypes: [
        XPathSequenceType(
          itemType: xsItem,
          cardinality: XPathCardinality.exactlyOne,
        ),
      ],
      returnType: XPathSequenceType(
        itemType: xsBoolean,
        cardinality: XPathCardinality.exactlyOne,
      ),
    ),
  ],
  returnType: const XPathSequenceType(
    itemType: xsItem,
    cardinality: XPathCardinality.zeroOrMore,
  ),
);

XPathSequence _fnFilter(
  XPathContext context,
  XPathSequence seq,
  XPathSequence predicateSeq,
) {
  final predicate = predicateSeq.first as XPathFunctionItem;
  return XPathSequence(_fnFilterSync(context, seq, predicate));
}

Iterable<XPathItem> _fnFilterSync(
  XPathContext context,
  XPathSequence seq,
  XPathFunctionItem predicate,
) sync* {
  for (final item in seq) {
    final result = predicate.call(context, [XPathSequence.single(item)]);
    if (result.effectiveBooleanValue) yield item;
  }
}

/// https://www.w3.org/TR/xpath-functions-31/#func-fold-left
final fnFoldLeft = XPathFunctionItem.fn3(XmlName('fn:fold-left'), _fnFoldLeft);

XPathSequence _fnFoldLeft(
  XPathContext context,
  XPathSequence seq,
  XPathSequence zero,
  XPathSequence actionSeq,
) {
  final action = actionSeq.first as XPathFunctionItem;
  var result = zero;
  for (final item in seq) {
    result = action.call(context, [result, XPathSequence.single(item)]);
  }
  return result;
}

/// https://www.w3.org/TR/xpath-functions-31/#func-fold-right
final fnFoldRight = XPathFunctionItem.fn3(
  XmlName('fn:fold-right'),
  _fnFoldRight,
);

XPathSequence _fnFoldRight(
  XPathContext context,
  XPathSequence seq,
  XPathSequence zero,
  XPathSequence actionSeq,
) {
  final action = actionSeq.first as XPathFunctionItem;
  var result = zero;
  final list = seq.toList();
  for (var i = list.length - 1; i >= 0; i--) {
    result = action.call(context, [XPathSequence.single(list[i]), result]);
  }
  return result;
}

/// https://www.w3.org/TR/xpath-functions-31/#func-for-each-pair
final fnForEachPair = XPathFunctionItem.fn3(
  XmlName('fn:for-each-pair'),
  _fnForEachPair,
);

XPathSequence _fnForEachPair(
  XPathContext context,
  XPathSequence seq1,
  XPathSequence seq2,
  XPathSequence actionSeq,
) {
  final action = actionSeq.first as XPathFunctionItem;
  return XPathSequence(_fnForEachPairSync(context, seq1, seq2, action));
}

Iterable<XPathItem> _fnForEachPairSync(
  XPathContext context,
  XPathSequence seq1,
  XPathSequence seq2,
  XPathFunctionItem action,
) sync* {
  final it1 = seq1.iterator;
  final it2 = seq2.iterator;
  while (it1.moveNext() && it2.moveNext()) {
    yield* action.call(context, [
      XPathSequence.single(it1.current),
      XPathSequence.single(it2.current),
    ]);
  }
}

/// https://www.w3.org/TR/xpath-functions-31/#func-apply
final fnApply = XPathFunctionItem.fn2(XmlName('fn:apply'), _fnApply);

XPathSequence _fnApply(
  XPathContext context,
  XPathSequence functionSeq,
  XPathSequence arraySeq,
) {
  final function = functionSeq.first as XPathFunctionItem;
  final array = arraySeq.first as XPathArray;
  final mismatch = function is XPathOverloadedFunction
      ? function.getForArity(array.length) == null
      : function.isVariadic
      ? array.length < function.arity
      : array.length != function.arity;
  if (mismatch) {
    throw XPathEvaluationException(
      XPathErrorCode.FOAP0001,
      'Function ${function.name.qualified} expects ${function.arity} '
      'arguments, but got ${array.length}',
    );
  }
  return function.call(context, array.members);
}

/// https://www.w3.org/TR/xpath-functions-31/#func-function-name
final fnFunctionName = XPathFunctionItem.fn1(
  XmlName('fn:function-name'),
  _fnFunctionName,
);

XPathSequence _fnFunctionName(XPathContext context, XPathSequence funcSeq) {
  final func = funcSeq.firstOrNull as XPathFunctionItem?;
  if (func == null) return XPathSequence.empty;
  var name = func.name;
  if (name == anonymousFunctionName || name.local.isEmpty) {
    return XPathSequence.empty;
  }
  if (name.namespaceUri == null && name.prefix != null) {
    final uri = context.configuration.namespaceUris[name.prefix];
    if (uri != null) {
      name = name.withNamespaceUri(uri);
    }
  }
  return XPathSequence.single(XPathQName(name));
}

/// https://www.w3.org/TR/xpath-functions-31/#func-function-arity
final fnFunctionArity = XPathFunctionItem.fn1(
  XmlName('fn:function-arity'),
  _fnFunctionArity,
);

XPathSequence _fnFunctionArity(XPathContext context, XPathSequence funcSeq) {
  final func = funcSeq.first as XPathFunctionItem;
  return XPathSequence.single(XPathInteger.fromInt(func.arity));
}

/// https://www.w3.org/TR/xpath-functions-31/#func-sort
final fnSort = XPathFunctionItem.overloaded(XmlName('fn:sort'), {
  1: XPathFunctionItem.fn1(XmlName('fn:sort'), _fnSort1),
  2: XPathFunctionItem.fn2(XmlName('fn:sort'), _fnSort2),
  3: XPathFunctionItem.fn3(XmlName('fn:sort'), _fnSort3),
});

XPathSequence _fnSort1(XPathContext context, XPathSequence seq) =>
    _evalSort(context, seq, null, null);

XPathSequence _fnSort2(
  XPathContext context,
  XPathSequence seq,
  XPathSequence collationSeq,
) => _evalSort(context, seq, collationSeq.firstOrNull, null);

XPathSequence _fnSort3(
  XPathContext context,
  XPathSequence seq,
  XPathSequence collationSeq,
  XPathSequence keySeq,
) => _evalSort(
  context,
  seq,
  collationSeq.firstOrNull,
  keySeq.firstOrNull as XPathFunctionItem?,
);

XPathSequence _evalSort(
  XPathContext context,
  XPathSequence seq,
  XPathItem? collation,
  XPathFunctionItem? key,
) {
  final items = seq.toList();
  final keys = [
    for (final item in items)
      (key != null
              ? _evalSortKey(context, key, item)
              : XPathSequence.single(item))
          .atomize()
          .toList(),
  ];
  // A merge sort, as the sort has to be stable
  final order = List<int>.generate(items.length, (index) => index);
  mergeSort(order, compare: (a, b) => compareSortKeys(keys[a], keys[b]));
  return XPathSequence([for (final index in order) items[index]]);
}

/// Compares two atomized sort keys as `fn:sort` and `array:sort` do.
///
/// The keys are compared item by item: `NaN` is equal to itself and comes
/// before any other value, and a key that is the start of a longer key comes
/// before it.
int compareSortKeys(List<XPathAtomic> a, List<XPathAtomic> b) {
  for (var i = 0; i < a.length && i < b.length; i++) {
    final aIsNaN = _isNaN(a[i]);
    final bIsNaN = _isNaN(b[i]);
    final result = aIsNaN || bIsNaN
        ? (aIsNaN == bIsNaN ? 0 : (aIsNaN ? -1 : 1))
        : a[i].compareTo(b[i]);
    if (result != 0) return result;
  }
  return a.length.compareTo(b.length);
}

bool _isNaN(XPathAtomic value) => value is XPathDouble && value.value.isNaN;

XPathSequence _evalSortKey(
  XPathContext context,
  XPathFunctionItem key,
  XPathItem item,
) => key.call(context, [XPathSequence.single(item)]);

/// https://www.w3.org/TR/xpath-functions-31/#func-function-lookup
final fnFunctionLookup = XPathFunctionItem.fn2(
  XmlName('fn:function-lookup'),
  _fnFunctionLookup,
);

XPathSequence _fnFunctionLookup(
  XPathContext context,
  XPathSequence qnameSeq,
  XPathSequence aritySeq,
) {
  if (qnameSeq.length != 1) {
    throw XPathEvaluationException(
      XPathErrorCode.XPTY0004,
      'Expected single QName for function-lookup',
    );
  }
  final qname = qnameSeq.single;
  if (qname is! XPathQName) {
    throw XPathEvaluationException(
      XPathErrorCode.XPTY0004,
      'Expected xs:QName for function-lookup',
    );
  }
  if (aritySeq.length != 1) {
    throw XPathEvaluationException(
      XPathErrorCode.XPTY0004,
      'Expected single integer for function-lookup',
    );
  }
  final arity = aritySeq.single;
  if (arity is! XPathInteger) {
    throw XPathEvaluationException(
      XPathErrorCode.XPTY0004,
      'Expected xs:integer for function-lookup',
    );
  }
  final arityInt = arity.asInt;
  if (arityInt < 0) {
    return XPathSequence.empty;
  }
  var name = qname.value;
  if (name.namespaceUri == null) {
    final uri = name.prefix != null
        ? context.configuration.namespaceUris[name.prefix]
        : context.configuration.namespaceUri;
    if (uri != null) {
      name = name.withNamespaceUri(uri);
    }
  }
  try {
    final function = context.configuration.getFunction(name, arityInt);
    if (arityInt == 0) {
      final boundItem = context.item;
      return XPathSequence.single(
        XPathFunctionItem.fn0(
          function.name,
          (c) => function.call(c.configuration.context(boundItem), const []),
        ),
      );
    }
    return XPathSequence.single(function);
  } on XPathEvaluationException {
    return XPathSequence.empty;
  }
}

/// https://www.w3.org/TR/xpath-functions-31/#func-load-xquery-module
final fnLoadXqueryModule = XPathFunctionItem.overloaded(
  XmlName('fn:load-xquery-module'),
  {
    1: XPathFunctionItem.fn1(
      XmlName('fn:load-xquery-module'),
      _fnLoadXqueryModule1,
    ),
    2: XPathFunctionItem.fn2(
      XmlName('fn:load-xquery-module'),
      _fnLoadXqueryModule2,
    ),
  },
);

XPathSequence _fnLoadXqueryModule1(XPathContext context, XPathSequence uri) {
  throw UnimplementedError('fn:load-xquery-module');
}

XPathSequence _fnLoadXqueryModule2(
  XPathContext context,
  XPathSequence uri,
  XPathSequence options,
) {
  throw UnimplementedError('fn:load-xquery-module');
}

/// https://www.w3.org/TR/xpath-functions-31/#func-transform
final fnTransform = XPathFunctionItem.fn1(
  XmlName('fn:transform'),
  _fnTransform,
);

XPathSequence _fnTransform(XPathContext context, XPathSequence options) {
  throw UnimplementedError('fn:transform');
}
