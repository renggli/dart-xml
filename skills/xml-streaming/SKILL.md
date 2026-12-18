---
name: xml-streaming
description: "Stream, SAX/pull-parse, and transform large XML files or network byte streams with chunked BOM and encoding detection, subtree extraction, source line/column locations, and event encoding via package:xml/xml_events.dart (parseEvents, toXmlEvents, XmlByteStreamDecoder, normalizeEvents, selectSubtreeEvents, XmlEventEncoder)."
---

# Event-Driven Streaming & Pull Parsing (`xml_events`)

## Trigger Conditions

- Processing large XML files or network responses without loading a full DOM tree into memory.
- Decoding raw byte streams (`Stream<List<int>>`) that may carry UTF-8/UTF-16 BOMs or `<?xml ... encoding="..."?>` declarations.
- Extracting targeted subtrees (`selectSubtreeEvents`) into small DOM nodes (`toXmlNodes`).
- Tracking character offsets or line/column coordinates for XML tokens (`withLocation: true`).
- Streaming XML output from `XmlEvent` lists without building an intermediate DOM (`XmlEventEncoder`), or building streaming XML directly via `XmlEventBuilder`.

### When NOT to Use

- **Small documents needing random access, mutations, or XPath**: Use `xml-dom` or `xml-xpath`.
- **Generating an in-memory DOM tree**: Use `xml-building` (`XmlNodeBuilder`).

## Pull Parsing (`parseEvents`) vs. Push Streaming (`toXmlEvents`)

Always import `package:xml/xml_events.dart` (import `package:xml/xml.dart` only if materializing subtrees with `.toXmlNodes()` or manipulating DOM nodes).

- **Synchronous pull-parsing**: `parseEvents(String input, ...)` returns a lazy `Iterable<XmlEvent>`. Nothing is parsed until iterated, and iteration can resume past an `XmlParserException` or `XmlTagException` at the next character offset.
- **Asynchronous push-streaming**: `Stream<List<int>>.toXmlEvents(...)` and `Stream<String>.toXmlEvents(...)` decode chunked streams into `Stream<List<XmlEvent>>`.

## Direct Byte-Stream Decoding (BOM & Encoding Sniffing)

Never hardcode `utf8.decoder` before `toXmlEvents()` on files or HTTP streams that might start with a Byte Order Mark (`UTF-8`, `UTF-16 BE`, `UTF-16 LE`), begin with a BOM-less UTF-16 `<` byte signature, or declare an encoding such as `UTF-8` / `ISO-8859-1` / `US-ASCII` in the XML prolog (UTF-32 is rejected with a `FormatException`).

```dart
import 'dart:convert';
import 'dart:io';
import 'package:xml/xml_events.dart';

// Avoid: fails on UTF-16, BOMs, or <?xml encoding="ISO-8859-1"?>
// await file.openRead().transform(utf8.decoder).toXmlEvents()...

// Prefer: strips BOM and sniffs XML encoding across chunk boundaries
await file.openRead()
    .toXmlEvents(withLocation: true)
    .normalizeEvents()
    .flatten()
    .forEach(print);

// Decode bytes to a String stream directly when raw text is needed
final xmlText = await file
    .openRead()
    .decodeXmlStream(defaultEncoding: utf8)
    .join();
```

`XmlByteStreamDecoder` buffers only the prolog bytes needed to detect BOMs or the closing `?>` of an XML declaration (bounded at 4 KB) and handles chunk splits down to 1-byte chunks.

## Canonical Streaming Pipeline & Transformer Ordering

Always place `.normalizeEvents()` **before** inspecting `XmlTextEvent.value` or converting events to DOM nodes:

1. `.toXmlEvents(...)`: Decodes bytes or string chunks into `XmlEvent` batches. Chunk boundaries can split text and character entities into multiple text events.
2. `.normalizeEvents()`: Coalesces adjacent text events and resolves character entities cleanly once chunks align.
3. `.selectSubtreeEvents((event) => ...)`: Buffers only matching subtrees in bounded memory and emits `XmlTagException.missingClosingTag` if the stream closes mid-subtree.
4. `.toXmlNodes().expand((nodes) => nodes)` (to build small DOM subtrees) **or** `.forEachEvent(...)` / `.tapEachEvent(...)` (for callback processing) **or** `.flatten()` (to unwrap `Stream<List<XmlEvent>>` into `Stream<XmlEvent>`).

```dart
import 'dart:io';
import 'package:xml/xml.dart';
import 'package:xml/xml_events.dart';

Future<void> extractSchemaElements(File file) async {
  await file
      .openRead()
      .toXmlEvents(withNamespace: true, withParent: true)
      .normalizeEvents()
      .selectSubtreeEvents(
        (event) =>
            event.localName == 'element' &&
            event.namespaceUri == 'http://www.w3.org/2001/XMLSchema',
      )
      .toXmlNodes()
      .expand((nodes) => nodes)
      .forEach((node) => print(node.toXmlString(pretty: true)));
}
```

Use `XmlStartElementEvent` attribute accessors (`getAttribute`, `getAttributeNode`, `hasAttribute`, supporting `namespaceUri:` and `'*'` wildcards) instead of scanning `event.attributes` manually:

```dart
await stream
    .toXmlEvents(withNamespace: true, withParent: true)
    .normalizeEvents()
    .selectSubtreeEvents(
      (event) => event.hasAttribute('id') || event.parent?.name == 'query',
    )
    .forEachEvent(
      onStartElement: (event) => print(event.getAttribute('id')),
      onText: (event) => print(event.value),
    );
```

## Opt-In Validation & Annotation Flags

All validation and annotation flags default to `false` for maximum throughput. Explicitly enable the flags your consumer depends on:

- `validateNesting: true`: Throws `XmlTagException` on mismatched or unclosed tags.
- `validateDocument: true`: Enforces document structure (optional declaration/doctype, single root element).
- `validateNamespace: true`: Throws `XmlNamespaceException` on undeclared namespace prefixes.
- `validateAttributes: true`: Throws `XmlAttributeException` on duplicate attributes within an element or declaration (detecting namespace-equivalent duplicates also requires `withNamespace: true` or `validateNamespace: true`).
- `withNamespace: true`: Resolves `namespaceUri` on elements and attributes.
- `withParent: true`: Attaches `event.parent` (`XmlStartElementEvent?`).
- `withLocation: true`: Populates `event.start` and `event.stop` offsets.
- `withBuffer: true` (`parseEvents` only): Attaches the full input string to `event.buffer`.

**Memory Trap**: Never retain `XmlEvent` instances created with `withBuffer: true` across large inputs, as every event holds a reference to the entire input buffer.

## Source Position Tracking

Use `withLocation: true` with `locationAt` from `package:petitparser/petitparser.dart` to report exact `line:column` positions:

```dart
import 'package:petitparser/petitparser.dart';
import 'package:xml/xml_events.dart';

void printPositions(String source) {
  final events = parseEvents(source, withLocation: true);
  for (final event in events) {
    final (:line, :column) = source.locationAt(event.start!);
    print('$line:$column ${event.nodeType}');
  }
}
```

## Streaming XML Generation & Encoding

Generate streaming XML directly in `O(depth)` memory without buffering a DOM using `XmlEventBuilder` (`XmlEventBuilder(sink)`, `XmlEventBuilder.chunked(sink)`, or `XmlEventBuilder.string(sink)` — see `xml-building` for the shared `XmlBaseBuilder` API):

```dart
final buffer = StringBuffer();
final builder = XmlEventBuilder.string(buffer);
builder.element('log', nest: () {
  builder.element('entry', attributes: {'level': 'info'}, nest: 'started');
});
builder.close();
```

Or transform modified `Stream<List<XmlEvent>>` pipelines directly back to XML text with `.toXmlString()` or `XmlEventEncoder` / `XmlEventCodec` without creating DOM nodes:

```dart
await stream
    .toXmlEvents()
    .normalizeEvents()
    .tapEachEvent(onStartElement: (e) => print(e.name))
    .toXmlString()
    .forEach(stdout.write);
```
