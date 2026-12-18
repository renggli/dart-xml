---
name: xml-dom
description: "Parse, read, search, traverse, edit, compare, normalize, pretty-print, and serialize in-memory XML trees, elements, attributes, namespaces, and IDs with package:xml/xml.dart (XmlDocument, XmlElement, XmlName, getElementById, XmlWriter, toXmlString)."
---

# XML DOM Parsing, Traversal, Mutation & Serialization

## Trigger Conditions

- Parsing in-memory XML documents or multi-root XML fragments into DOM trees.
- Traversing elements, attributes, text, namespaces, and structural axes.
- Looking up elements by tag name, namespace URI, or ID (`id`, `xml:id`, DTD `ID`).
- Mutating, moving, wrapping, unwrapping, or normalizing DOM nodes in place.
- Comparing DOM nodes for structural equality or W3C document position.
- Serializing, pretty-printing, or writing custom `XmlVisitor` / `XmlWriter` implementations.

### When NOT to Use

- **Large files or asynchronous byte/network streams**: Use `xml-streaming` (`package:xml/xml_events.dart`) to process chunks without buffering the entire tree.
- **Declarative XML construction from scratch**: Use `xml-building` (`XmlNodeBuilder` for DOM trees, `XmlEventBuilder` for streaming).
- **Complex predicates, aggregations, regex, JSON, or XDM evaluation**: Use `xml-xpath` (`package:xml/xpath.dart`).

## Import Discipline

Always import `package:xml/xml.dart` directly without prefixes or restrictive `show` clauses. Most DOM traversal, lookup, mutation, normalization, and serialization APIs are static extension methods (`XmlFindExtension`, `XmlMutatorExtension`, `XmlComparisonExtension`, `XmlNormalizerExtension`, etc.).

```dart
// Avoid: hides extension getters and methods like findAllElements, innerText, toXmlString
import 'package:xml/xml.dart' as xml show XmlDocument;

// Prefer: exposes all DOM types and static extensions
import 'package:xml/xml.dart';
```

## Parsing Documents vs. Fragments

- Use `XmlDocument.parse(input)` for complete XML documents (validates nesting and single-root document structure: optional declaration, optional doctype, single root element). Leading UTF-8 BOMs (`\uFEFF`) are stripped automatically.
- Use `XmlDocumentFragment.parse(input)` for multi-root XML snippets (`<a/><b/>`), mixed text/comments, or XPath/HTML fragments (validates nesting without requiring a single root element)—never wrap multi-root snippets artificially just to satisfy `XmlDocument.parse`.
- Both parsers normalize XML 1.0 §2.11 line endings (`\r\n` and standalone `\r` to `\n`) and XML 1.0 §3.3.3 attribute whitespace (`\t`, `\r`, `\n` to spaces) while preserving numeric character references such as `&#9;` and `&#10;`.
- Both parsers expose opt-in strict validation flags: `validateNamespace: true` (throws `XmlNamespaceException` on undeclared namespace prefixes) and `validateAttributes: true` (throws `XmlAttributeException` on duplicate attributes).

```dart
// Default document and fragment parsing
final document = XmlDocument.parse('<root a="1"/>');
final fragment = XmlDocumentFragment.parse('<a id="1"/><b id="2"/>');

// Strict validation for undeclared namespaces and duplicate attributes
final strictDocument = XmlDocument.parse(
  '<bk:root xmlns:bk="https://example.com" a="1"/>',
  validateNamespace: true,
  validateAttributes: true,
);
final strictFragment = XmlDocumentFragment.parse(
  '<a id="1"/><b id="2"/>',
  validateNamespace: true,
  validateAttributes: true,
);
```

## Constructing and Comparing `XmlName`

- Use `XmlName(qualified, {namespaceUri})` for runtime names (`XmlName('bk:title', namespaceUri: uri)`).
- Use `const XmlName.parts(local, {prefix, namespaceUri})` when a `const` expression is required.
- Use `XmlName.parse(name, {namespaceUri, namespaceUris})` for EQNames (`Q{uri}local`) or prefix-map resolution.
- Use `const XmlName.namespace({name})` for `xmlns` / `xmlns:prefix` declarations.
- `XmlName` equality compares `(local, namespaceUri)` when a `namespaceUri` is present, ignoring prefixes.

```dart
final runtimeName = XmlName('bk:book', namespaceUri: 'https://example.com');
const constName = XmlName.parts('book', prefix: 'bk', namespaceUri: 'https://example.com');
final parsedName = XmlName.parse('Q{https://example.com}book');
```

## Attributes vs. Namespace Declarations

- `node.attributes` includes `xmlns` and `xmlns:*` declarations alongside regular attributes.
- Use `node.elementAttributes` (or filter with `!attr.isNamespaceDeclaration`) to inspect data attributes only. Note that a prefixed attribute named `foo:xmlns` is a regular attribute, not a namespace declaration.
- `getAttribute`, `getAttributeNode`, `setAttribute`, and `removeAttribute` accept optional `namespaceUri:` and `'*'` wildcards on both `name` and `namespaceUri`.

```dart
// Avoid: iterates over xmlns declarations as if they were data attributes
for (final attr in element.attributes) { /* ... */ }

// Prefer: exclude xmlns and xmlns:* declarations
for (final attr in element.elementAttributes) {
  print('${attr.name.local}=${attr.value}');
}

// Wildcard attribute updates and removals
element.setAttribute('lang', 'de', namespaceUri: '*');
element.removeAttribute('*', namespaceUri: 'https://example.com/old');
```

## Namespaces in the DOM

- Namespaces in `XmlDocument.parse` and `XmlDocumentFragment.parse` resolve at parse time and remain constant when moving nodes across parents.
- Use `node.lookupNamespaceUri(prefix)` (pass `null` or `''` for the default namespace) and `node.lookupPrefix(uri)` (returns `''` when matching the default element namespace, or `null` if unbound) instead of manually scanning `node.namespaces`.
- When serializing programmatically constructed or relocated namespaced nodes that lack matching `xmlns` attributes, pass `repairNamespaces: true` to `toXmlString`, `XmlWriter`, or `XmlPrettyWriter` to synthesize missing `xmlns` declarations automatically.

```dart
final ns = element.lookupNamespaceUri('bk');
final prefix = element.lookupPrefix('https://example.com/books');

final detached = XmlElement(
  XmlName('book', namespaceUri: 'https://example.com/books'),
);
print(detached.toXmlString(repairNamespaces: true));
// <book xmlns="https://example.com/books"/>
```

## Traversal, Element Search & ID Lookup

- Direct and recursive element lookup:
  - `getElement(name, {namespaceUri})` returns the first matching direct child or `null`.
  - `findElements(name, {namespaceUri})` returns matching direct child elements.
  - `findAllElements(name, {namespaceUri})` returns all matching descendant elements (`name: '*'` and `namespaceUri: '*'` supported).
- Document ID lookup: `document.getElementById(id)` returns the first element matching `id`, `xml:id`, or an attribute declared `ID` in the DTD internal subset (`<!ATTLIST ... ID>`, enforcing XML first-declaration-wins when multiple `ATTLIST` rules declare the same attribute).
- Lazy axes: `descendants`, `preceding`, `following`, and `nodes` iterate in document order; `ancestors` iterates in reverse document order (parent up to the root). `siblings` returns the parent's mutable `children` or `attributes` list and throws `XmlParentException` if the node has no parent. Element-only getters: `childElements`, `descendantElements`, `ancestorElements`, `siblingElements`, `precedingElements`, `followingElements`.
- Text extraction: use `node.innerText` for combined descendant text, and `node.value` for direct payload on `XmlText`, `XmlAttribute`, `XmlCDATA`, `XmlComment`, and `XmlProcessing`.

```dart
final title = element.getElement('title')?.innerText;
final directText = textNode.value;
final target = document.getElementById('bk101');
```

## DOM Mutation & Tree Safety Invariants

- Assigning or inserting a node into `children` or `attributes` automatically detaches it from its previous parent and moves it into place. Call `.copy()` explicitly when you want a duplicate rather than a move.
- Inserting an `XmlDocumentFragment` expands its children into the target list in-place and leaves the fragment empty.
- Attaching an ancestor into its own descendant throws `XmlParentException` (cycle prevention).
- Prefer structural mutation helpers over manual index arithmetic:
  - `node.remove()`, `node.replace(other)`
  - `node.before(other)`, `node.after(other)`
  - `node.wrap(wrapper)`, `node.unwrap()`
  - `element.prepend(node)`

```dart
final target = document.rootElement.getElement('item')!;
target.before(XmlComment('start'));
target.after(XmlElement(XmlName('next')));
target.wrap(XmlElement(XmlName('group')));
document.rootElement.prepend(XmlElement(XmlName('header')));
```

## Node Comparison & Document Position

- Use `nodeA.isEqualNode(nodeB)` for deep structural comparison (including attribute values, names, and resolved `namespaceUri`).
- Use `nodeA.compareDocumentPosition(nodeB)` for W3C DOM Level 3 / DOM4 bitmask flags (`isSame`, `isDisconnected`, `isPreceding`, `isFollowing`, `isContains`, `isContainedBy`, `isImplementationSpecific`). The flags describe `nodeB` relative to `nodeA`: `isFollowing` means `nodeB` comes after `nodeA`, and `isContainedBy` means `nodeB` is a descendant of `nodeA`.

```dart
final pos = nodeA.compareDocumentPosition(nodeB);
if (pos.isFollowing) {
  print('nodeB follows nodeA');
}
```

## Serialization, Pretty-Printing & Normalization

- `toXmlString(pretty: true, indent: '  ', repairNamespaces: true)` formats XML cleanly:
  - Automatically honors `xml:space="preserve"` and `xml:space="default"` subtrees.
  - Preserves non-XML Unicode whitespace (such as `U+00A0`) during normalization.
  - Serializes `XmlDocumentFragment` children directly.
- Use `node.normalize(trimAllWhitespace: true, collapseAllWhitespace: true, normalizeAllNewline: true)` to merge adjacent `XmlText` nodes, drop empty text nodes, and normalize whitespace in place.
- When subclassing `XmlWriter` or `XmlPrettyWriter` (for custom formatting or syntax highlighting), forward `super.repairNamespaces` in the constructor so namespace repairing remains available.

## Error Handling

Catch specific `XmlException` subtypes rather than generic exceptions:

- `XmlParserException` (`XmlFormatException`): syntax errors with `.line`, `.column`, `.position`, and `.buffer`.
- `XmlTagException` (`XmlFormatException`): mismatched or unclosed tags.
- `XmlAttributeException` (`XmlFormatException`): duplicate attributes (`validateAttributes: true`).
- `XmlNamespaceException` (`XmlFormatException`): invalid or undeclared namespace prefixes.
- `XmlParentException`: parentless sibling/mutation operations or cyclic attachments.
- `XmlNodeTypeException`: invalid child or attribute node types.
