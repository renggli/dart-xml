import '../../xml/extensions/parent.dart';
import '../../xml/nodes/attribute.dart';
import '../../xml/nodes/document.dart';
import '../../xml/nodes/document_fragment.dart';
import '../../xml/nodes/element.dart';
import '../../xml/nodes/processing.dart';
import '../../xml/utils/name.dart';
import '../evaluation/context.dart';
import '../exceptions/error_code.dart';
import '../exceptions/evaluation_exception.dart';
import '../xdm/atomic/qname.dart';
import '../xdm/atomic/string.dart';
import '../xdm/function_item.dart';
import '../xdm/item.dart';
import '../xdm/sequence.dart';

XPathItem _requireContextItem(XPathContext context, String fnName) {
  final item = context.item;
  if (item is XPathItem) return item;
  throw XPathEvaluationException(
    XPathErrorCode.XPDY0002,
    'The context item is absent for $fnName',
  );
}

XPathNode? _optionalNodeArg(
  XPathContext context,
  XPathSequence? arg,
  String fnName,
) {
  if (arg == null) {
    final item = _requireContextItem(context, fnName);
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

/// https://www.w3.org/TR/xpath-functions-31/#func-node-name
final fnNodeName = XPathFunctionItem.overloaded(XmlName('fn:node-name'), {
  0: XPathFunctionItem.fn0(
    XmlName('fn:node-name'),
    (context) => _evalNodeName(_optionalNodeArg(context, null, 'fn:node-name')),
  ),
  1: XPathFunctionItem.fn1(
    XmlName('fn:node-name'),
    (context, arg) =>
        _evalNodeName(_optionalNodeArg(context, arg, 'fn:node-name')),
  ),
});

XPathSequence _evalNodeName(XPathNode? nodeItem) {
  if (nodeItem == null) return XPathSequence.empty;
  final node = nodeItem.node;
  if (node is XmlElement) return XPathSequence.single(XPathQName(node.name));
  if (node is XmlAttribute) return XPathSequence.single(XPathQName(node.name));
  if (node is XmlProcessing) {
    return XPathSequence.single(XPathQName(XmlName(node.target)));
  }
  return XPathSequence.empty;
}

/// https://www.w3.org/TR/xpath-functions-31/#func-nilled
final fnNilled = XPathFunctionItem.overloaded(XmlName('fn:nilled'), {
  0: XPathFunctionItem.fn0(
    XmlName('fn:nilled'),
    (context) => _evalNilled(_optionalNodeArg(context, null, 'fn:nilled')),
  ),
  1: XPathFunctionItem.fn1(
    XmlName('fn:nilled'),
    (context, arg) => _evalNilled(_optionalNodeArg(context, arg, 'fn:nilled')),
  ),
});

XPathSequence _evalNilled(XPathNode? nodeItem) {
  if (nodeItem == null) return XPathSequence.empty;
  final node = nodeItem.node;
  if (node is XmlElement) {
    for (final attr in node.attributes) {
      if (attr.name.local == 'nil' &&
          attr.name.namespaceUri ==
              'http://www.w3.org/2001/XMLSchema-instance') {
        final val = attr.value.trim();
        return val == 'true' || val == '1'
            ? XPathSequence.trueSequence
            : XPathSequence.falseSequence;
      }
    }
    return XPathSequence.falseSequence;
  }
  return XPathSequence.empty;
}

/// https://www.w3.org/TR/xpath-functions-31/#func-string
final fnString = XPathFunctionItem.overloaded(XmlName('fn:string'), {
  0: XPathFunctionItem.fn0(XmlName('fn:string'), (context) {
    final item = _requireContextItem(context, 'fn:string');
    return XPathSequence.single(XPathString(item.stringValue));
  }),
  1: XPathFunctionItem.fn1(XmlName('fn:string'), (context, arg) {
    if (arg.isEmpty) return const XPathSequence.single(XPathString.empty);
    if (arg.length > 1) {
      throw XPathEvaluationException(
        XPathErrorCode.XPTY0004,
        'Argument to fn:string must contain at most one item, got ${arg.length}',
      );
    }
    return XPathSequence.single(XPathString(arg.first.stringValue));
  }),
});

/// https://www.w3.org/TR/xpath-functions-31/#func-data
final fnData = XPathFunctionItem.overloaded(XmlName('fn:data'), {
  0: XPathFunctionItem.fn0(
    XmlName('fn:data'),
    (context) => XPathSequence(
      XPathSequence.single(_requireContextItem(context, 'fn:data')).atomize(),
    ),
  ),
  1: XPathFunctionItem.fn1(
    XmlName('fn:data'),
    (context, arg) => XPathSequence(arg.atomize()),
  ),
});

/// https://www.w3.org/TR/xpath-functions-31/#func-base-uri
final fnBaseUri = XPathFunctionItem.overloaded(XmlName('fn:base-uri'), {
  0: XPathFunctionItem.fn0(
    XmlName('fn:base-uri'),
    (context) =>
        _evalBaseUri(context, _optionalNodeArg(context, null, 'fn:base-uri')),
  ),
  1: XPathFunctionItem.fn1(
    XmlName('fn:base-uri'),
    (context, arg) =>
        _evalBaseUri(context, _optionalNodeArg(context, arg, 'fn:base-uri')),
  ),
});

XPathSequence _evalBaseUri(XPathContext context, XPathNode? nodeItem) {
  if (nodeItem == null) return XPathSequence.empty;
  final node = nodeItem.node;
  var current = node is XmlElement ? node : node.parentElement;
  final baseUris = <String>[];
  while (current != null) {
    final xmlBase = current.getAttribute('xml:base');
    if (xmlBase != null) {
      baseUris.add(xmlBase);
    }
    current = current.parentElement;
  }
  final doc = node.root;
  String? docUri;
  for (final entry in context.configuration.documents.entries) {
    if (identical(entry.value, doc)) {
      if (entry.key.contains('://') || entry.key.startsWith('/')) {
        docUri = entry.key;
        break;
      }
    }
  }
  docUri ??= context.configuration.baseUri;

  var resolved = docUri;
  for (final b in baseUris.reversed) {
    if (resolved != null) {
      try {
        resolved = Uri.parse(resolved).resolve(b).toString();
      } catch (_) {
        resolved = b;
      }
    } else {
      resolved = b;
    }
  }
  if (resolved != null) {
    return XPathSequence.single(XPathAnyUri(resolved));
  }
  return XPathSequence.empty;
}

/// https://www.w3.org/TR/xpath-functions-31/#func-document-uri
final fnDocumentUri = XPathFunctionItem.overloaded(XmlName('fn:document-uri'), {
  0: XPathFunctionItem.fn0(
    XmlName('fn:document-uri'),
    (context) => _evalDocumentUri(
      context,
      _optionalNodeArg(context, null, 'fn:document-uri'),
    ),
  ),
  1: XPathFunctionItem.fn1(
    XmlName('fn:document-uri'),
    (context, arg) => _evalDocumentUri(
      context,
      _optionalNodeArg(context, arg, 'fn:document-uri'),
    ),
  ),
});

XPathSequence _evalDocumentUri(XPathContext context, XPathNode? nodeItem) {
  if (nodeItem == null) return XPathSequence.empty;
  final node = nodeItem.node;
  if (node is! XmlDocument) return XPathSequence.empty;
  for (final entry in context.configuration.documents.entries) {
    if (identical(entry.value, node)) {
      if (entry.key.contains('://') || entry.key.startsWith('/')) {
        return XPathSequence.single(XPathAnyUri(entry.key));
      }
    }
  }
  return XPathSequence.empty;
}

/// https://www.w3.org/TR/xpath-functions-31/#func-parse-xml
final fnParseXml = XPathFunctionItem.fn1(XmlName('fn:parse-xml'), (
  context,
  arg,
) {
  final str = arg.firstOrNull;
  if (str == null) return XPathSequence.empty;
  return XPathSequence.single(XPathNode(XmlDocument.parse(str.stringValue)));
});

/// https://www.w3.org/TR/xpath-functions-31/#func-parse-xml-fragment
final fnParseXmlFragment = XPathFunctionItem.fn1(
  XmlName('fn:parse-xml-fragment'),
  (context, arg) {
    final str = arg.firstOrNull;
    if (str == null) return XPathSequence.empty;
    return XPathSequence.single(
      XPathNode(XmlDocumentFragment.parse(str.stringValue)),
    );
  },
);
