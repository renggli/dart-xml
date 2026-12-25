---
name: xml-xpath
description: "Query, filter, and evaluate XML with XPath 3.1 expressions, predicates, aggregations, regex, JSON conversion, maps, arrays, custom variables/functions, and path generation via package:xml/xpath.dart (xpath, xpathEvaluate, xpathGenerate, XPathConfiguration, XPathType, fn:serialize)."
---

# XPath 3.1 & XDM 3.1 Querying (`package:xml/xpath.dart`)

## Trigger Conditions

- Selecting DOM nodes with complex XPath 3.1 path steps, axes, predicates, or namespaces.
- Evaluating XPath 3.1 expressions returning atomic values, aggregations, maps, arrays, or functions.
- Using W3C Functions and Operators 3.1 (XML Schema regex, JSON parsing/serialization, `fn:serialize`, date/time/duration arithmetic, higher-order functions).
- Supplying custom variables, extension functions, namespace bindings, documents, environment variables, or unparsed text loaders via `XPathConfiguration`.
- Generating canonical W3C `fn:path` expressions (or ID-anchored paths) from `XmlNode`s via `xpathGenerate`.

### When NOT to Use

- **Simple element/attribute lookups**: Use `xml-dom` (`getElement`, `findAllElements`, `getAttribute`, `getElementById`) for lower overhead.
- **Streaming huge documents**: Use `xml-streaming` (`selectSubtreeEvents` + `toXmlNodes`) before querying individual subtrees.

## Choosing `xpath()` vs. `xpathEvaluate()` vs. Standalone Evaluation

Import both `package:xml/xml.dart` and `package:xml/xpath.dart`:

- `node.xpath(expr, configuration:)`: Returns a lazy `Iterable<XmlNode>`. Non-node items in the result sequence are silently filtered out—use only when expecting XML nodes.
- `node.xpathEvaluate(expr, configuration:)`: Returns an `XPathSequence` preserving full XDM 3.1 items (`XPathNode`, `XPathAtomic`, `XPathFunctionItem`, `XPathMap`, `XPathArray`). Extract Dart values with `.toValue()` on items or `.single.toValue()`.
- **Standalone evaluation without a document**: Call `XPathConfiguration.standard().context().evaluate(expr)` (as in `example/xml_xpath.dart`) or pass a custom `XPathConfiguration(...).context()`.

```dart
import 'package:xml/xml.dart';
import 'package:xml/xpath.dart';

final doc = XmlDocument.parse('<books><book><price>29.99</price></book></books>');

// Node selection
final books = doc.xpath('//book[price > 20]');

// Full XDM evaluation
final total = doc.xpathEvaluate('sum(//book/price)').single.toValue();

// Standalone expression without an XML document
final arithmetic = XPathConfiguration.standard().context().evaluate('1 + 2 * 3');
print(arithmetic.single.toValue()); // 7
```

## Configuring Contexts with `XPathConfiguration`

Pass variables, functions, and namespaces via `XPathConfiguration(...)` (the unnamed constructor extending the standard library); note `XPathConfiguration.standard()` takes no parameters.

Keep libraries cross-platform (VM, Flutter, JS, Wasm) by injecting `documents:`, `collections:`, `environment:`, and `unparsedTextLoader:` explicitly instead of relying on `dart:io` inside XPath:

- `variables:` (`Map<String, Object?>`)
- `functions:` (`Map<XmlName, XPathFunctionItem>`) — build custom functions with `XPathFunctionItem.fn0` / `.fn1` / `.fn2` / `.fn3` / `.fnN` / `.variadic` / `.overloaded`
- `namespaceUris:` (`Map<String, String>`) and `namespaceUri:` (default function namespace)
- `documents:` (`Map<String, XmlNode>`) and `collections:` (`Map<String, List<XmlNode>>`) for `fn:doc`, `fn:doc-available`, `fn:collection`, `fn:uri-collection`
- `environment:` (`Map<String, String>`) for `fn:environment-variable` and `fn:available-environment-variables`
- `baseUri:`, `unparsedTextLoader:` for `fn:unparsed-text` / `fn:json-doc`, and `onTraceCallback:` for `fn:trace`

`namespaceUris:` binds prefixes to URIs for resolving prefixed function names (custom functions and the standard `fn:`, `map:`, `array:`, `math:`, `xs:` prefixes). Custom function keys must carry the namespace URI.

```dart
const myNs = 'https://example.com/my';
final doubleName = XmlName('my:double', namespaceUri: myNs);
final config = XPathConfiguration(
  variables: {'taxRate': 0.08},
  namespaceUris: {'my': myNs},
  functions: {
    doubleName: XPathFunctionItem.fn1(
      doubleName,
      (context, arg) => XPathSequence.single(
        XPathDouble(double.parse(arg.single.stringValue) * 2),
      ),
    ),
  },
);

final doubled = doc.xpathEvaluate('my:double(5)', configuration: config);
final taxed = doc.xpathEvaluate(
  'sum(//price) * (1 + \$taxRate)',
  configuration: config,
);
```

## Namespaces & EQNames

- Name tests like `//title` and `//bk:title` compare literally against the node's qualified name as written in the document (prefix included); `namespaceUris` is **not** used to resolve them.
- To match by namespace URI regardless of the prefix (including default `xmlns="..."`), use EQNames: `//Q{https://example.com/books}title`, `//Q{https://example.com/books}*`, or `//Q{}title` for no-namespace elements.
- Use `//*:title` to match a local name in any namespace, and `//bk:*` to match by literal prefix.
- Per XPath 3.1, the attribute axis (`@*`) excludes `xmlns` and `xmlns:*` namespace declarations.

## XPath 3.1 & XDM 3.1 Capabilities

- **Operators & Expressions**: string concatenation (`||`), range (`1 to 5`), `for` / `let` / `some` / `every` / `if`, simple map (`!`), lookup (`?`), arrow (`=>`), node identity & order (`is`, `<<`, `>>`), inline anonymous functions (`function($x) { $x + 1 }`), and partial function application (`fn:substring(?, 2)`).
- **Maps & Arrays (`XPathMap`, `XPathArray`)**: First-class `XPathFunctionItem`s of arity 1 (`$map('key')`, `$arr(1)`), created via `map { ... }`, `[ ... ]`, `array { ... }`, `fn:parse-json`, `fn:json-doc`, and manipulated with `map:*` / `array:*` functions.
- **JSON, Regex & Serialization**:
  - JSON interop: `fn:parse-json`, `fn:json-to-xml`, `fn:xml-to-json`, `fn:json-doc`.
  - XML Schema regular expressions: `fn:matches`, `fn:replace`, `fn:tokenize`, `fn:analyze-string`.
  - Serialization: `fn:serialize($nodes, map { 'method': 'xml', 'indent': true() })` supporting `xml`, `html`, `xhtml`, `text`, `json`, and `adaptive`.
- **Precision & XDM Types**: `XPathInteger` (`BigInt`-backed) and `XPathDecimal` (exact fixed-point) preserve arbitrary precision; `XPathDouble` (used for both `xs:double` and `xs:float`) follows IEEE 754 semantics; `XPathBoolean(bool)` (with `XPathBoolean.trueInstance` / `XPathBoolean.falseInstance`), `XPathString`, `XPathUntypedAtomic`, and `XPathAnyUri` only compare equal to matching XDM atomic values (not raw Dart `bool`/`String` primitives; unwrap with `.value` or `.toValue()`). Use `XPathType` constants (`XPathType.string`, `XPathType.integer`, `XPathType.item`, `XPathType.anyAtomicType`, etc.) or `XPathType.tryParse(name)` for type descriptors, and `XPathSequence.effectiveBooleanValue` for boolean coercion.

## Canonical Reverse XPath Generation (`xpathGenerate`)

- `node.xpathGenerate()` produces canonical W3C `fn:path` strings (`/Q{}bookshelf[1]/Q{}book[1]/Q{}title[1]`, `@lang`, `text()[1]`, `comment()[1]`, `processing-instruction(target)[1]`).
- Pass `byId: 'id'` (or `'xml:id'`) to stop at the nearest ancestor carrying that attribute and emit a quote-safe predicate lookup (`//*[@id="bk101"]/Q{}title[1]`).

```dart
final bookshelf = XmlDocument.parse(
  '<bookshelf><book id="bk101"><title>Growing a Language</title></book></bookshelf>',
);
final title = bookshelf.findAllElements('title').first;
print(title.xpathGenerate()); // /Q{}bookshelf[1]/Q{}book[1]/Q{}title[1]
print(title.xpathGenerate(byId: 'id')); // //*[@id="bk101"]/Q{}title[1]
```

## W3C Semantics, Gotchas & Error Handling

- **1-based indexing**: Positional predicates (`//book[1]`), `fn:substring($s, 1, 3)` (1-based Unicode codepoints), and `XPathArray` indexing are 1-based, not 0-based.
- **Mixed node/non-node paths**: Path steps (`/`) mixing nodes and atomic/function items raise `err:XPTY0018`.
- **XML whitespace only**: `fn:normalize-space`, `fn:tokenize`, and `fn:contains-token` treat only `[ \t\r\n]` as whitespace, preserving non-XML Unicode whitespace like `U+00A0`.
- **Atomization & EBV limits**: Functions and maps cannot be atomized (`err:FOTY0013`), and computing the Effective Boolean Value of maps, arrays, or functions raises `err:FORG0006`.
- **Structured exceptions**: Catch `XPathParserException` for syntax errors and `XPathEvaluationException` to inspect `.errorCode` (`XPathErrorCode`, e.g., `XPathErrorCode.XPTY0004`, `XPathErrorCode.XPTY0018`, `XPathErrorCode.FOAR0001`).

## Performance Guidance

- Prefer direct absolute paths (`/root/item/name`) and `//item[@id="100"]`—these use document-order-preserving and step-collapsed fast paths without redundant sorting or deduplication.
- Prefer simple positional predicates (`[1]`, `[2]`) which short-circuit early.
- Reuse a single `XPathConfiguration` instance across repeated queries rather than rebuilding it on every call.
