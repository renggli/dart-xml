import '../evaluation/context.dart';
import '../exceptions/error_code.dart';
import '../exceptions/evaluation_exception.dart';
import '../xdm/atomic/string.dart';
import '../xdm/function_item.dart';
import '../xdm/item.dart';
import '../xdm/sequence.dart';

/// Returns the current context item or throws `XPDY0002` if absent.
XPathItem requireContextItem(XPathContext context, String fnName) {
  final item = context.item;
  if (item is XPathItem) return item;
  throw XPathEvaluationException(
    XPathErrorCode.XPDY0002,
    'The context item is absent for $fnName',
  );
}

/// Resolves an optional single-node argument (defaulting to the context item).
XPathNode? optionalNodeArg(
  XPathContext context,
  XPathSequence? arg,
  String fnName,
) {
  if (arg == null) {
    final item = requireContextItem(context, fnName);
    if (item is! XPathNode) {
      throw XPathEvaluationException(
        XPathErrorCode.XPTY0004,
        'Context item for $fnName must be a node, got ${item.type}',
      );
    }
    return item;
  }
  if (arg.isEmpty) return null;
  if (arg.length > 1) {
    throw XPathEvaluationException(
      XPathErrorCode.XPTY0004,
      'Argument to $fnName must contain at most one node, got ${arg.length}',
    );
  }
  final item = arg.first;
  if (item is! XPathNode) {
    throw XPathEvaluationException(
      XPathErrorCode.XPTY0004,
      'Argument to $fnName must be a node, got ${item.type}',
    );
  }
  return item;
}

/// Returns a single [XPathFunctionItem] from [seq], or throws `XPTY0004`.
XPathFunctionItem requireFunction(XPathSequence seq, String fnName) {
  if (seq.length != 1 || seq.first is! XPathFunctionItem) {
    throw XPathEvaluationException(
      XPathErrorCode.XPTY0004,
      'Expected a single function item for $fnName',
    );
  }
  return seq.first as XPathFunctionItem;
}

/// Returns the single `xs:string` value of the [argName] argument for [fnName],
/// accepting `xs:untypedAtomic` as function conversion does, or throws `XPTY0004`.
String requireStringArg(XPathSequence arg, String fnName, String argName) {
  final items = arg.atomize().toList();
  if (items.length == 1) {
    final item = items.first;
    if (item is XPathString || item is XPathUntypedAtomic) {
      return item.stringValue;
    }
  }
  throw XPathEvaluationException(
    XPathErrorCode.XPTY0004,
    'Expected a single xs:string $argName argument for $fnName, got $arg',
  );
}

/// Returns the optional `xs:string` value of the [argName] argument for [fnName],
/// accepting `xs:untypedAtomic` as function conversion does, or `null` when [arg]
/// is `null` or empty. Throws `XPTY0004` on invalid cardinality or type.
String? optionalStringArg(XPathSequence? arg, String fnName, String argName) {
  if (arg == null) return null;
  final items = arg.atomize().toList();
  if (items.isEmpty) return null;
  if (items.length == 1) {
    final item = items.first;
    if (item is XPathString || item is XPathUntypedAtomic) {
      return item.stringValue;
    }
  }
  throw XPathEvaluationException(
    XPathErrorCode.XPTY0004,
    'Expected an optional xs:string $argName argument for $fnName, got $arg',
  );
}
