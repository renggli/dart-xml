---
name: xml-building
description: "Create, generate, and write XML documents, fragments, feeds, configs, or streaming XML output with namespaces, attributes, declarations, doctypes, CDATA, and comments (XmlBaseBuilder, XmlNodeBuilder, XmlEventBuilder)."
---

# Declarative XML Construction with `XmlNodeBuilder` and `XmlEventBuilder`

## Trigger Conditions

- Generating new `XmlDocument` or `XmlDocumentFragment` instances programmatically (`XmlNodeBuilder`).
- Streaming `XmlEvent`s or serialized XML text directly to a sink in `O(depth)` memory (`XmlEventBuilder`).
- Composing reusable helper functions typed against `XmlBaseBuilder` that target both DOM and streaming builders.
- Declaring, scoping, optimizing, or auto-declaring XML namespaces (`xmlns` and `xmlns:prefix`).
- Generating XML declarations, `DOCTYPE` external/internal subsets, processing instructions, comments, and CDATA sections.

### When NOT to Use

- **Mutating parsed XML trees in place**: Use `xml-dom` (`before`, `after`, `wrap`, `unwrap`, `prepend`, `setAttribute`).
- **Reading or transforming existing large XML byte/event streams**: Use `xml-streaming` (`toXmlEvents`, `selectSubtreeEvents`).

## Quick-Start Factories vs. Reusable `XmlNodeBuilder`

- Use `XmlDocument.build((builder) { ... })` or `XmlDocumentFragment.build((builder) { ... })` for self-contained one-shot DOM construction (the callback receives an `XmlNodeBuilder`).
- Use a standalone `XmlNodeBuilder()` when building multiple outputs or composing helper functions; calling `buildDocument()` or `buildFragment()` resets the builder automatically (even if an error occurs inside a `nest` callback, the element stack stays balanced).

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

## Modular Fragment & Cross-Builder Composition

Type domain helpers against `XmlBaseBuilder` (exported from both `package:xml/xml.dart` and `package:xml/xml_events.dart`) so the same builder code works with both `XmlNodeBuilder` and `XmlEventBuilder`. Inserting an `XmlDocumentFragment` expands its children in-place without a wrapper node.

```dart
void buildFeedItem(XmlBaseBuilder builder, String url) {
  builder.element('url', nest: url);
}

final builder = XmlNodeBuilder();
buildFeedItem(builder, 'https://example.com/rss.xml');
buildFeedItem(builder, 'https://example.com/atom.xml');
existingDocument.rootElement.children.add(builder.buildFragment());
```

## Streaming XML Construction with `XmlEventBuilder`

Use `XmlEventBuilder` from `package:xml/xml_events.dart` to stream XML with `O(depth)` memory and ~2×–3× higher throughput than building a full DOM tree:

- `XmlEventBuilder(Sink<XmlEvent> sink, {autoDeclareNamespaces: false})`: emits individual `XmlEvent`s directly to `sink`.
- `XmlEventBuilder.chunked(Sink<List<XmlEvent>> sink, {autoDeclareNamespaces: false})`: emits single-event chunks to a `StreamController` or `XmlEventEncoder` / `XmlNodeDecoder` sink.
- `XmlEventBuilder.string(StringSink sink, {entityMapping:, autoDeclareNamespaces: false})`: encodes XML text directly into a `StringBuffer`, `IOSink`, or other `StringSink` without allocating per-event wrapper lists.

```dart
import 'package:xml/xml_events.dart';

final buffer = StringBuffer();
final builder = XmlEventBuilder.string(buffer);
builder.declaration(encoding: 'UTF-8');
builder.element('bookshelf', nest: () {
  builder.attribute('version', '1');
  builder.element('book', nest: 'Growing a Language');
});
builder.close();
```

### Streaming Behavioral Differences vs. `XmlNodeBuilder`

- **Flush on first child**: An element's `XmlStartElementEvent` is emitted as soon as its first child node is added. Calling `attribute()`, `namespaceUri()`, or nesting an `XmlAttribute` after a child node has been emitted throws `StateError`.
- **Immediate `text()` events**: Every `text()` call emits an `XmlTextEvent` immediately without merging consecutive calls (pipe through `.normalizeEvents()` if merged text is required).
- **No `optimizeNamespaces`**: Forward streaming cannot retroactively prune unused ancestor `xmlns` declarations, so `optimizeNamespaces` exists only on `XmlNodeBuilder`.
- **Lifecycle (`close()`)**: Call `close()` when finished to ensure all elements are closed (throws `StateError` if an element is still open; idempotent; writes after `close()` throw `StateError`). `XmlEventBuilder.string`'s `close()` flushes the encoder without closing the underlying `StringSink`.

## Element Nesting & Attributes

`XmlBaseBuilder.element` accepts flexible `nest:` values:

- `void Function()` or `void Function(Builder)`: nested child definitions (contravariance allows `void Function(XmlBaseBuilder)` on both `XmlNodeBuilder` and `XmlEventBuilder`).
- `XmlNode` or `XmlDocumentFragment`: attached/streamed directly (copied on `XmlNodeBuilder` and `XmlAttribute` snapshotting; fragments expand in place).
- `Iterable`: each element is recursively inserted.
- Any other non-null `Object` (`String`, `num`, `bool`, etc.): converted via `toString()` into text (`XmlNodeBuilder` merges consecutive `text()` calls; `XmlEventBuilder` emits each immediately).
- `attributes:`: map of attribute names to values; `xmlns` / `xmlns:*` entries take effect before `nest`, while regular entries resolve against namespaces declared on the element (including those declared in `nest`), preserving order and honoring `nest` overrides/removals.
- `isSelfClosing:`: controls `<tag/>` vs `<tag></tag>` when empty.
- `builder.xml(rawFragment, {entityMapping:})`: parses/streams a raw XML fragment (leading UTF-8 BOMs are stripped; nested `<?xml ...?>` or `<!DOCTYPE ...>` inside elements are rejected).
- `builder.attribute(name, value, attributeType: ...)`: passes `null` to remove a matching attribute on the current element without auto-declaring or marking namespaces used; passing `xmlns` / `xmlns:*` delegates to `namespaceUri()` (throwing `ArgumentError` on `null` removal); prefixed attributes resolving to the same `(namespaceUri, local)` deduplicate rather than emitting duplicate attributes.
- **Fail-fast root/prolog validation**: calling `attribute()` or `namespaceUri()` outside an element throws `StateError`; calling `declaration()` or `doctype()` inside an element throws `XmlNodeTypeException` on `XmlNodeBuilder` or `StateError` on `XmlEventBuilder`.

## Namespace Management

Always use prefix-first `namespaceUri` / `namespaceUris` APIs and explicit `namespacePrefix` / `namespaceUri` arguments:

- **Declaration**: `builder.namespaceUri(prefix, uri)` (pass `null` or `''` for `prefix` to declare default `xmlns="..."`, and `null` or `''` for `uri` to undeclare) or `namespaceUris: {'prefix': 'uri'}` on `element()`. Inside `nest`, declare namespaces before adding children or attributes that depend on them; emitted `xmlns` declarations always precede regular attributes.
- **Built-in `xml` & reserved `xmlns`**: `'xml:*'` attributes, `namespacePrefix: 'xml'`, and `namespaceUri: 'http://www.w3.org/XML/1998/namespace'` work automatically without emitting `xmlns:xml`. Explicit `namespaceUri('xml', 'http://www.w3.org/XML/1998/namespace')` is allowed (omitted when `optimizeNamespaces: true`), while any other `xml` or `xmlns` prefix/URI binding throws `ArgumentError`.
- **Reference**: pass `namespacePrefix:` OR `namespaceUri:` on `element()` / `attribute()`, never both on the same call (throws `ArgumentError`). Inline prefixes (`gpxtpx:hr`) resolve against in-scope bindings even when a default namespace is active.
- **Remove unused declarations (`XmlNodeBuilder`)**: construct `XmlNodeBuilder(optimizeNamespaces: true)` to omit `xmlns` bindings that are never referenced or already bound identically on an ancestor.
- **Automatic namespace declaration**: construct `XmlNodeBuilder(autoDeclareNamespaces: true)` or `XmlEventBuilder(..., autoDeclareNamespaces: true)` so passing an undeclared `namespaceUri:` synthesizes an `xmlns` declaration (`xmlns="..."` or a non-colliding prefix) instead of throwing `ArgumentError`.

```dart
// Explicit prefix-uri order with optimizeNamespaces
final builder = XmlNodeBuilder(optimizeNamespaces: true);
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

// Or let XmlNodeBuilder / XmlEventBuilder declare namespaces on demand
final autoBuilder = XmlNodeBuilder(autoDeclareNamespaces: true);
autoBuilder.element(
  'book',
  namespaceUri: 'https://example.com/books',
  nest: 'Title',
);
// <book xmlns="https://example.com/books">Title</book>
```

## Prolog, DTD, Comments, CDATA & Processing Instructions

- `builder.declaration(version: '1.0', encoding: 'UTF-8', standalone: true)`: emits `<?xml ...?>` at document/fragment root.
- `builder.doctype(name, publicId:, systemId:, internalSubset:)`: emits `<!DOCTYPE ...>` at root; `systemId` is required whenever `publicId` is provided (throws `ArgumentError` otherwise).
- `builder.processing(target, text)`: emits `<?target text?>`.
- `builder.comment(text)`: emits `<!--text-->`.
- `builder.cdata(text)`: emits `<![CDATA[text]]>`.

## Entity Mappings & Serialization

`XmlNodeBuilder` stores raw unescaped text in DOM nodes and escapes during serialization, while `XmlEventBuilder.string` escapes immediately via its `entityMapping`:

- Default XML entities: `document.toXmlString()` or `XmlEventBuilder.string(sink)` (uses `XmlDefaultEntityMapping.xml()`).
- HTML5 entities: `document.toXmlString(entityMapping: const XmlDefaultEntityMapping.html5())`.
- Raw / no escaping: `document.toXmlString(entityMapping: const XmlNullEntityMapping())`.
