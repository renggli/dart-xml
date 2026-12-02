/// Dart XPath adds support of XPath 3.1 expressions to the XML library.
library;

import 'src/xml/nodes/node.dart';
import 'src/xml/utils/name.dart';
import 'src/xpath/evaluation/configuration.dart';
import 'src/xpath/xdm/functions/function.dart';
import 'src/xpath/xdm/item.dart';
import 'src/xpath/xdm/sequence.dart';

export 'src/xpath/evaluation/cardinality.dart' show XPathCardinality;
export 'src/xpath/evaluation/configuration.dart'
    show XPathConfiguration, XPathTraceCallback, XPathUnparsedTextLoader;
export 'src/xpath/evaluation/context.dart' show XPathContext;
export 'src/xpath/exceptions/error_code.dart' show XPathErrorCode;
export 'src/xpath/exceptions/evaluation_exception.dart'
    show XPathEvaluationException;
export 'src/xpath/exceptions/parser_exception.dart' show XPathParserException;
export 'src/xpath/generator.dart' show XPathGenerator;
export 'src/xpath/xdm/atomic.dart' show XPathAtomic;
export 'src/xpath/xdm/atomic/binary.dart' show XPathBinary;
export 'src/xpath/xdm/atomic/boolean.dart' show XPathBoolean;
export 'src/xpath/xdm/atomic/date_time.dart' show XPathDateTime;
export 'src/xpath/xdm/atomic/duration.dart' show XPathDuration;
export 'src/xpath/xdm/atomic/numeric.dart'
    show XPathDecimal, XPathDouble, XPathInteger, XPathNumeric;
export 'src/xpath/xdm/atomic/qname.dart' show XPathQName;
export 'src/xpath/xdm/atomic/string.dart'
    show XPathAnyUri, XPathString, XPathUntypedAtomic;
export 'src/xpath/xdm/function_item.dart'
    show
        XPathFunction0,
        XPathFunction1,
        XPathFunction2,
        XPathFunction3,
        XPathFunctionItem,
        XPathFunctionN;
export 'src/xpath/xdm/functions/array.dart' show XPathArray;
export 'src/xpath/xdm/functions/function.dart'
    show XPathFunction, XPathWrappedFunctionExtension;
export 'src/xpath/xdm/functions/map.dart' show XPathMap;
export 'src/xpath/xdm/item.dart' show XPathItem, XPathNode;
export 'src/xpath/xdm/sequence.dart' show XPathSequence;
export 'src/xpath/xdm/types.dart'
    show
        XPathArrayType,
        XPathFunctionType,
        XPathMapType,
        XPathSequenceType,
        XPathType,
        allStandardTypes,
        standardTypes,
        xsAny,
        xsAnyAtomicType,
        xsAnyURI,
        xsArray,
        xsAttribute,
        xsBase64Binary,
        xsBoolean,
        xsByte,
        xsComment,
        xsDate,
        xsDateTime,
        xsDateTimeStamp,
        xsDayTimeDuration,
        xsDecimal,
        xsDocument,
        xsDouble,
        xsDuration,
        xsENTITIES,
        xsENTITY,
        xsElement,
        xsEmptySequence,
        xsError,
        xsFloat,
        xsFunction,
        xsGDay,
        xsGMonth,
        xsGMonthDay,
        xsGYear,
        xsGYearMonth,
        xsHexBinary,
        xsID,
        xsIDREF,
        xsIDREFS,
        xsInt,
        xsInteger,
        xsItem,
        xsLanguage,
        xsLong,
        xsMap,
        xsNCName,
        xsNMTOKENS,
        xsNMToken,
        xsNOTATION,
        xsName,
        xsNamespace,
        xsNegativeInteger,
        xsNode,
        xsNonNegativeInteger,
        xsNonPositiveInteger,
        xsNormalizedString,
        xsNumeric,
        xsPositiveInteger,
        xsProcessingInstruction,
        xsQName,
        xsSequence,
        xsShort,
        xsString,
        xsText,
        xsTime,
        xsToken,
        xsUnsignedByte,
        xsUnsignedInt,
        xsUnsignedLong,
        xsUnsignedShort,
        xsUntypedAtomic,
        xsYearMonthDuration;

/// Extension providing XPath 3.1 evaluation methods on [XmlNode].
extension XPathExtension on XmlNode {
  /// Returns an iterable over the nodes matching the provided XPath
  /// [expression].
  ///
  /// An optional [configuration] can be provided to customize the evaluation
  /// context. The returned nodes are a lazy iterable of [XmlNode] instances.
  ///
  /// ```dart
  /// final document = XmlDocument.parse('<books><book title="Dart"/></books>');
  /// final titles = document.xpath('//book/@title');
  /// ```
  Iterable<XmlNode> xpath(
    String expression, {
    XPathConfiguration? configuration,
    @Deprecated('Specify variables in the configuration instead')
    Map<String, Object>? variables,
    @Deprecated('Specify functions in the configuration instead')
    Map<XmlName, XPathFunction>? functions,
  }) => xpathEvaluate(
    expression,
    configuration: configuration,
    variables: variables, // ignore: deprecated_member_use_from_same_package
    functions: functions, // ignore: deprecated_member_use_from_same_package
  ).whereType<XPathNode>().map((item) => item.node);

  /// Evaluates the given XPath [expression] and returns the resulting sequence.
  ///
  /// An optional [configuration] can be provided to customize the evaluation
  /// context. The returned value is of type [XPathSequence].
  ///
  /// ```dart
  /// final document = XmlDocument.parse('<books><book title="Dart"/></books>');
  /// final count = document.xpathEvaluate('count(//book)');
  /// ```
  XPathSequence xpathEvaluate(
    String expression, {
    XPathConfiguration? configuration,
    @Deprecated('Specify variables in the configuration instead')
    Map<String, Object>? variables,
    @Deprecated('Specify functions in the configuration instead')
    Map<XmlName, XPathFunction>? functions,
  }) {
    var config = configuration ?? XPathConfiguration.standard();
    if (variables != null || functions != null) {
      config = config.copy(variables: variables, functions: functions);
    }
    return config.context(this).evaluate(expression);
  }
}
