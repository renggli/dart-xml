---
name: xml-building
description: "Constructs XML documents, fragments, namespaces, declarations, doctypes, and custom entities declaratively with XmlBuilder from package:xml/xml.dart. Use when generating XML payloads, feeds, configs, or composing modular XML fragments. Don't use for mutating existing DOM trees in place (use xml-dom) or streaming XML output without a DOM (use xml-streaming)."
---

# Declarative XML Construction with `XmlBuilder`

## Trigger Conditions

- Generating new `XmlDocument` or `XmlDocumentFragment` instances programmatically.
- Composing reusable helper functions that emit modular XML elements into a DOM tree.
- Declaring, scoping, optimizing, or auto-declaring XML namespaces (`xmlns` and `xmlns:prefix`).
- Generating XML declarations, `DOCTYPE` external/internal subsets, processing instructions, comments, and CDATA sections.

### When NOT to Use

- **Mutating parsed XML trees in place**: Use `xml-dom` (`before`, `after`, `wrap`, `unwrap`, `prepend`, `setAttribute`).
- **Emitting gigabyte-scale XML without keeping a DOM in memory**: Use `xml-streaming` (`XmlEventEncoder`).

## Quick-Start Factories vs. Reusable `XmlBuilder`

- Use `XmlDocument.build((builder) { ... })` or `XmlDocumentFragment.build((builder) { ... })` for self-contained one-shot construction.
- Use a standalone `XmlBuilder()` when building multiple outputs or composing helper functions; calling `buildDocument()` or `buildFragment()` resets the builder automatically (even if an error occurs inside a `nest` callback, the element stack stays balanced).

```dart
import 'package:xml/xml.dart';

final document = XmlDocument.build((builder) {
  builder.declaration(encoding: 'UTF-8');
  builder.element('bookshelf', nest: () {
    builder.element('book', attributes: {'id': 'bk101'}, nest: () {
      builder.element('title', nest: 'Growing a Language');
      builder.element('price', nest: 29.99);
    });
  });
});
```

## Modular Fragment Composition

Pass `XmlBuilder` to domain helper functions, then call `builder.buildFragment()` and attach it to an existing element. Inserting a fragment expands its children in-place without a wrapper node.

```dart
void buildFeedItem(XmlBuilder builder, String url) {
  builder.element('url', nest: url);
}

final builder = XmlBuilder();
buildFeedItem(builder, 'https://example.com/rss.xml');
buildFeedItem(builder, 'https://example.com/atom.xml');
existingDocument.rootElement.children.add(builder.buildFragment());
```

## Element Nesting & Attributes

`XmlBuilder.element` accepts flexible `nest:` values:

- `void Function()` or `void Function(XmlBuilder)`: nested child definitions.
- `XmlNode` or `XmlDocumentFragment`: attached directly (or expanded if fragment).
- `Iterable`: each element is recursively inserted.
- Any other non-null `Object` (`String`, `num`, `bool`, etc.): converted via `toString()` into an `XmlText` node (consecutive `text()` calls are automatically merged).
- `attributes:`: map of attribute names to values (inline namespace prefixes like `xlink:href` are resolved against in-scope declarations); `isSelfClosing:` controls `<tag/>` vs `<tag></tag>` when empty.
- `builder.xml(rawFragment)`: parses an XML fragment string and inserts its nodes directly.
- `builder.attribute(name, value, attributeType: ...)`: passes `null` value to remove a previously added attribute on the current element; customize quoting with `XmlAttributeType.SINGLE_QUOTE` or `DOUBLE_QUOTE`.

## Namespace Management

Always use prefix-first `namespaceUri` / `namespaceUris` APIs and explicit `namespacePrefix` / `namespaceUri` arguments:

- **Declaration**: `builder.namespaceUri(prefix, uri)` (pass `null` for `prefix` to declare the default `xmlns="..."` namespace) or `namespaceUris: {'prefix': 'uri'}` on `element()`.
- **Reference**: pass `namespacePrefix:` OR `namespaceUri:` on `element()` / `attribute()`, never both on the same call (throws `ArgumentError`).
- **Remove unused declarations**: construct `XmlBuilder(optimizeNamespaces: true)` to omit `xmlns` bindings that are never referenced or already bound identically on an ancestor.
- **Automatic namespace declaration**: construct `XmlBuilder(autoDeclareNamespaces: true)` so passing an undeclared `namespaceUri:` automatically synthesizes an `xmlns` declaration (either default `xmlns="..."` or a prefix) on that element instead of throwing `ArgumentError('Undefined namespace URI: ...')`.

```dart
// Explicit prefix-uri order with optimizeNamespaces
final builder = XmlBuilder(optimizeNamespaces: true);
builder.element(
  'schema',
  namespacePrefix: 'xs',
  namespaceUris: {'xs': 'http://www.w3.org/2001/XMLSchema', 'unused': 'urn:x'},
  nest: () {
    builder.element(
      'element',
      namespaceUri: 'http://www.w3.org/2001/XMLSchema',
      attributes: {'name': 'id', 'type': 'xs:string'},
    );
  },
);

// Or let XmlBuilder declare namespaces on demand
final autoBuilder = XmlBuilder(autoDeclareNamespaces: true);
autoBuilder.element(
  'book',
  namespaceUri: 'https://example.com/books',
  nest: 'Title',
);
// <book xmlns="https://example.com/books">Title</book>
```

## Prolog, DTD, Comments, CDATA & Processing Instructions

- `builder.declaration(version: '1.0', encoding: 'UTF-8', standalone: true)`: emits `<?xml ...?>`.
- `builder.doctype(name, publicId:, systemId:, internalSubset:)`: `systemId` is required whenever `publicId` is provided (throws `ArgumentError` otherwise).
- `builder.processing(target, text)`: emits `<?target text?>`.
- `builder.comment(text)`: emits `<!--text-->`.
- `builder.cdata(text)`: emits `<![CDATA[text]]>`.

## Entity Mappings & Serialization

`XmlBuilder` stores raw unescaped text in DOM nodes; entity escaping happens during serialization:

- Default XML entities: `document.toXmlString()` (uses `XmlDefaultEntityMapping.xml()`).
- HTML5 entities: `document.toXmlString(entityMapping: const XmlDefaultEntityMapping.html5())`.
- Raw / no escaping: `document.toXmlString(entityMapping: const XmlNullEntityMapping())`.
