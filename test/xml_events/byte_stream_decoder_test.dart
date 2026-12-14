import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:checks/checks.dart';
import 'package:test/scaffolding.dart';
import 'package:xml/xml.dart';
import 'package:xml/xml_events.dart';

void main() {
  group('XmlByteStreamDecoder', () {
    test('utf-8 without bom', () async {
      const xml = '<root>hello</root>';
      final bytes = Stream.value(utf8.encode(xml));
      final decoded = await bytes.decodeXmlStream().join();
      check(decoded).equals(xml);
    });

    test('utf-8 with bom', () async {
      const xml = '<root>hello</root>';
      final bytes = Stream.value([0xEF, 0xBB, 0xBF, ...utf8.encode(xml)]);
      final decoded = await bytes.decodeXmlStream().join();
      check(decoded).equals(xml);
    });

    test('utf-16 be with bom', () async {
      const xml = '<root>hello</root>';
      final beBytes = <int>[0xFE, 0xFF];
      for (final codeUnit in xml.codeUnits) {
        beBytes.add((codeUnit >> 8) & 0xFF);
        beBytes.add(codeUnit & 0xFF);
      }
      final bytes = Stream.fromIterable(
        beBytes.map((b) => [b]),
      ); // 1 byte per chunk
      final decoded = await bytes.decodeXmlStream().join();
      check(decoded).equals(xml);
    });

    test('utf-16 le with bom', () async {
      const xml = '<root>hello</root>';
      final leBytes = <int>[0xFF, 0xFE];
      for (final codeUnit in xml.codeUnits) {
        leBytes.add(codeUnit & 0xFF);
        leBytes.add((codeUnit >> 8) & 0xFF);
      }
      final bytes = Stream.fromIterable(
        leBytes.map((b) => [b]),
      ); // 1 byte per chunk
      final decoded = await bytes.decodeXmlStream().join();
      check(decoded).equals(xml);
    });

    test('latin-1 with encoding declaration', () async {
      const xml = '<?xml version="1.0" encoding="ISO-8859-1"?><root>©</root>';
      final bytes = Stream.value(latin1.encode(xml));
      final decoded = await bytes.decodeXmlStream().join();
      check(decoded).equals(xml);
    });

    test('latin-1 declaration split across one-byte chunks', () async {
      const xml = '<?xml version="1.0" encoding="ISO-8859-1"?><root>©</root>';
      final bytes = Stream.fromIterable(latin1.encode(xml).map((b) => [b]));
      final decoded = await bytes.decodeXmlStream().join();
      check(decoded).equals(xml);
    });

    test('latin-1 encoding declaration beyond 128 bytes', () async {
      final xml =
          '<?xml version="1.0" ${' ' * 200}encoding="ISO-8859-1"?><root>©</root>';
      final bytes = Stream.fromIterable(latin1.encode(xml).map((b) => [b]));
      final decoded = await bytes.decodeXmlStream().join();
      check(decoded).equals(xml);
    });

    test('large initial chunk with Latin-1 declaration', () async {
      final xml =
          '<?xml version="1.0" encoding="ISO-8859-1"?><root>${'©' * 10000}</root>';
      final decoded = await Stream.value(latin1.encode(xml))
          .decodeXmlStream()
          .join();
      check(decoded).equals(xml);
    });

    test('utf-16 byte order detected without a BOM', () async {
      const xml = '<?xml version="1.0"?><root>hello</root>';
      for (final littleEndian in [true, false]) {
        final bytes = <int>[];
        for (final unit in xml.codeUnits) {
          bytes.add(littleEndian ? unit & 0xFF : unit >> 8);
          bytes.add(littleEndian ? unit >> 8 : unit & 0xFF);
        }
        final decoded = await Stream.fromIterable(bytes.map((byte) => [byte]))
            .decodeXmlStream()
            .join();
        check(decoded).equals(xml);
      }
    });

    test('utf-16 root without a BOM or XML declaration', () async {
      const xml = '<root>שלום</root>';
      for (final littleEndian in [true, false]) {
        final bytes = <int>[];
        for (final unit in xml.codeUnits) {
          bytes.add(littleEndian ? unit & 0xFF : unit >> 8);
          bytes.add(littleEndian ? unit >> 8 : unit & 0xFF);
        }
        final decoded = await Stream.fromIterable(bytes.map((byte) => [byte]))
            .decodeXmlStream()
            .join();
        check(decoded).equals(xml);
      }
    });

    test('large Uint8List chunk with an XML declaration', () async {
      final xml = '<?xml version="1.0"?><root>${'שלום' * 10000}</root>';
      final bytes = Uint8List.fromList(utf8.encode(xml));
      final decoded = await Stream.value(bytes).decodeXmlStream().join();
      check(decoded).equals(xml);
    });

    test('truncated utf-16 code unit raises FormatException', () async {
      var failed = false;
      try {
        await Stream.value([0xFF, 0xFE, 0x3C]).decodeXmlStream().join();
      } on FormatException {
        failed = true;
      }
      check(failed).isTrue;
    });

    test('declaration decoding is independent of chunk boundaries', () async {
      const xml = '<?xml version="1.0" encoding="ISO-8859-1"?><root>é</root>';
      final encoded = latin1.encode(xml);
      for (var split = 0; split <= encoded.length; split++) {
        final decoded = await Stream.fromIterable([
          encoded.sublist(0, split),
          <int>[],
          encoded.sublist(split),
        ]).decodeXmlStream().join();
        check(decoded).equals(xml);
      }
    });

    test('xml-prefixed processing instruction preserves UTF-8', () async {
      const xml = '<?xml-stylesheet href="style.xsl"?><root>שלום</root>';
      final decoded = await Stream.fromIterable(
        utf8.encode(xml).map((byte) => [byte]),
      ).decodeXmlStream().join();
      check(decoded).equals(xml);
    });

    test('UTF-16 supplementary text survives every split', () async {
      const xml = '<root>😀שלום</root>';
      for (final littleEndian in [true, false]) {
        final encoded = <int>[
          if (littleEndian) ...[0xFF, 0xFE] else ...[0xFE, 0xFF],
        ];
        for (final unit in xml.codeUnits) {
          encoded.add(littleEndian ? unit & 0xFF : unit >> 8);
          encoded.add(littleEndian ? unit >> 8 : unit & 0xFF);
        }
        for (var split = 0; split <= encoded.length; split++) {
          final decoded = await Stream.fromIterable([
            encoded.sublist(0, split),
            encoded.sublist(split),
          ]).decodeXmlStream().join();
          check(decoded).equals(xml);
        }
      }
    });

    test('ascii with encoding declaration', () async {
      const xml = '<?xml version="1.0" encoding="us-ascii"?><root>test</root>';
      final bytes = Stream.value(ascii.encode(xml));
      final decoded = await bytes.decodeXmlStream().join();
      check(decoded).equals(xml);
    });

    test('multi-chunk stream after initialization', () async {
      const chunk1 = '<root>';
      const chunk2 = 'content';
      const chunk3 = '</root>';
      final bytes = Stream.fromIterable([
        utf8.encode(chunk1),
        utf8.encode(chunk2),
        utf8.encode(chunk3),
      ]);
      final decoded = await bytes.decodeXmlStream().join();
      check(decoded).equals('$chunk1$chunk2$chunk3');
    });

    test('short stream with fewer than 4 bytes', () async {
      final bytes = Stream.value(utf8.encode('<a'));
      final decoded = await bytes.decodeXmlStream().join();
      check(decoded).equals('<a');
    });

    test('stream toXmlEvents', () async {
      const xml = '<root id="1">text</root>';
      final bytes = Stream.value(utf8.encode(xml));
      final events = await bytes.toXmlEvents().flatten().toList();
      check(events).length.equals(3);
      check(events[0]).isA<XmlStartElementEvent>();
      check(events[1]).isA<XmlTextEvent>();
      check(events[2]).isA<XmlEndElementEvent>();
    });

    test('oversized xml declaration hits prolog buffer cap', () async {
      final xml = '<?xml ${' ' * 4200}?><root/>';
      final decoded = await Stream.fromIterable(
        utf8.encode(xml).map((b) => [b]),
      ).decodeXmlStream().join();
      check(decoded).equals(xml);
    });

    test('xml-like prefix with non-l fifth byte flushes immediately', () async {
      const xml = '<?xmx version="1.0"?><root/>';
      final decoded = await Stream.fromIterable(
        utf8.encode(xml).map((b) => [b]),
      ).decodeXmlStream().join();
      check(decoded).equals(xml);
    });

    test('empty chunk in utf-16 stream after initialization', () async {
      const xml = '<root>hello</root>';
      final beBytes = <int>[0xFE, 0xFF];
      for (final codeUnit in xml.codeUnits) {
        beBytes.add((codeUnit >> 8) & 0xFF);
        beBytes.add(codeUnit & 0xFF);
      }
      final decoded = await Stream.fromIterable([
        beBytes.sublist(0, 8),
        <int>[],
        beBytes.sublist(8),
      ]).decodeXmlStream().join();
      check(decoded).equals(xml);

      final leBytes = <int>[0xFF, 0xFE];
      for (final codeUnit in xml.codeUnits) {
        leBytes.add(codeUnit & 0xFF);
        leBytes.add((codeUnit >> 8) & 0xFF);
      }
      final decodedLe = await Stream.fromIterable([
        leBytes.sublist(0, 8),
        const <int>[],
        leBytes.sublist(8),
      ]).decodeXmlStream().join();
      check(decodedLe).equals(xml);
    });

    test('pause and resume decoded stream subscription', () async {
      const xml = '<root><child>hello</child></root>';
      final chunks = utf8.encode(xml).map((b) => [b]);
      final buffer = StringBuffer();
      final completer = Completer<void>();
      late StreamSubscription<String> subscription;
      subscription = Stream.fromIterable(chunks).decodeXmlStream().listen(
        (chunk) {
          buffer.write(chunk);
          subscription.pause();
          scheduleMicrotask(subscription.resume);
        },
        onDone: completer.complete,
        onError: completer.completeError,
      );
      await completer.future;
      check(buffer.toString()).equals(xml);
    });

    test('invalid utf-8 forwards FormatException to stream', () async {
      await check(
        Stream.value([0x80, 0x80, 0x80, 0x80]).decodeXmlStream().join(),
      ).throws<FormatException>();
    });

    test(
      'truncated utf-8 at eof forwards FormatException and closes',
      () async {
        await check(
          Stream.value([0x3C, 0x61, 0x3E, 0xC3]).decodeXmlStream().join(),
        ).throws<FormatException>();
        await check(Stream.value([0xC3]).decodeXmlStream().join())
            .throws<FormatException>();
      },
    );

    test(
      'invalid non-ascii byte with us-ascii declaration forwards error',
      () async {
        final bytes = [
          ...ascii.encode('<?xml version="1.0" encoding="us-ascii"?>'),
          0x80,
        ];
        await check(Stream.value(bytes).decodeXmlStream().join())
            .throws<FormatException>();
      },
    );

    test('cancelOnError false receives error and completes cleanly', () async {
      final errors = <Object>[];
      final done = Completer<void>();
      Stream.value([0x3C, 0x61, 0x3E, 0xC3]).decodeXmlStream().listen(
        (_) {},
        onError: errors.add,
        onDone: done.complete,
        cancelOnError: false,
      );
      await done.future;
      check(errors).length.equals(1);
      check(errors.first).isA<FormatException>();
    });

    test('explicit utf-8 declaration overrides defaultEncoding', () async {
      for (final declared in ['UTF-8', 'utf-8', 'utf8']) {
        final xml = '<?xml version="1.0" encoding="$declared"?><root>€</root>';
        final decoded = await Stream.value(utf8.encode(xml))
            .decodeXmlStream(defaultEncoding: latin1)
            .join();
        check(decoded).equals(xml);
      }
    });

    test(
      'utf-32 bom and signatures are rejected with FormatException',
      () async {
        final utf32Cases = [
          // UTF-32 LE BOM + "<a/>"
          [
            0xFF,
            0xFE,
            0x00,
            0x00,
            0x3C,
            0x00,
            0x00,
            0x00,
            0x61,
            0x00,
            0x00,
            0x00,
            0x2F,
            0x00,
            0x00,
            0x00,
            0x3E,
            0x00,
            0x00,
            0x00,
          ],
          // UTF-32 BE BOM + "<a/>"
          [
            0x00,
            0x00,
            0xFE,
            0xFF,
            0x00,
            0x00,
            0x00,
            0x3C,
            0x00,
            0x00,
            0x00,
            0x61,
            0x00,
            0x00,
            0x00,
            0x2F,
            0x00,
            0x00,
            0x00,
            0x3E,
          ],
          // UTF-32 LE without BOM ("<a/>")
          [
            0x3C,
            0x00,
            0x00,
            0x00,
            0x61,
            0x00,
            0x00,
            0x00,
            0x2F,
            0x00,
            0x00,
            0x00,
            0x3E,
            0x00,
            0x00,
            0x00,
          ],
          // UTF-32 BE without BOM ("<a/>")
          [
            0x00,
            0x00,
            0x00,
            0x3C,
            0x00,
            0x00,
            0x00,
            0x61,
            0x00,
            0x00,
            0x00,
            0x2F,
            0x00,
            0x00,
            0x00,
            0x3E,
          ],
        ];
        for (final bytes in utf32Cases) {
          await check(Stream.value(bytes).decodeXmlStream().join())
              .throws<FormatException>();
          await check(
            Stream.fromIterable(bytes.map((b) => [b])).decodeXmlStream().join(),
          ).throws<FormatException>();
        }
      },
    );

    test('empty utf-16 bom streams decode to empty string', () async {
      check(await Stream.value([0xFF, 0xFE]).decodeXmlStream().join()).isEmpty;
      check(await Stream.value([0xFE, 0xFF]).decodeXmlStream().join()).isEmpty;
    });

    test('ascii stream declaring utf-16 is not garbled as utf-16', () async {
      for (final declared in ['UTF-16', 'UTF-16BE', 'UTF-16LE']) {
        final xml = '<?xml version="1.0" encoding="$declared"?><root/>';
        final decoded = await Stream.value(utf8.encode(xml))
            .decodeXmlStream()
            .join();
        check(decoded).equals(xml);
      }
    });

    test('sync cancel stops decoding remainder of initial chunk', () async {
      final bytes = [...utf8.encode('<?xml version="1.0"?>'), 0xFF, 0xFF];
      final first = await Stream.value(bytes).decodeXmlStream().first;
      check(first).equals('<?xml version="1.0"?>');
    });

    test(
      'utf-16 surrogate pairs are not split across emitted chunks',
      () async {
        const xml = '<r>😀🎉</r>';
        for (final littleEndian in [true, false]) {
          final encoded = <int>[
            if (littleEndian) ...[0xFF, 0xFE] else ...[0xFE, 0xFF],
            for (final unit in xml.codeUnits)
              ...(littleEndian
                  ? [unit & 0xFF, (unit >> 8) & 0xFF]
                  : [(unit >> 8) & 0xFF, unit & 0xFF]),
          ];
          final chunks = await Stream.fromIterable(encoded.map((b) => [b]))
              .decodeXmlStream()
              .toList();
          check(chunks.join()).equals(xml);
          for (final chunk in chunks) {
            check(chunk).isNotEmpty;
            final last = chunk.codeUnitAt(chunk.length - 1);
            check(last >= 0xD800 && last <= 0xDBFF).isFalse;
            final first = chunk.codeUnitAt(0);
            check(first >= 0xDC00 && first <= 0xDFFF).isFalse;
          }
        }
      },
    );

    test('utf-16 trailing lone high surrogate at eof is flushed', () async {
      final bytes = [0xFF, 0xFE, 0x3D, 0xD8];
      final decoded = await Stream.value(bytes).decodeXmlStream().join();
      check(decoded.codeUnits).deepEquals([0xD83D]);
    });

    test('defaultEncoding Utf8Codec allowMalformed is honored with utf-8 bom and declaration', () async {
      const allowMalformed = Utf8Codec(allowMalformed: true);
      final bomBytes = [
        0xEF,
        0xBB,
        0xBF,
        ...utf8.encode('<a>'),
        0xFF,
        ...utf8.encode('</a>'),
      ];
      final decodedBom = await Stream.value(bomBytes)
          .decodeXmlStream(defaultEncoding: allowMalformed)
          .join();
      check(decodedBom).equals('<a>\uFFFD</a>');

      final declBytes = [
        ...utf8.encode('<?xml version="1.0" encoding="UTF-8"?><a>'),
        0xFF,
        ...utf8.encode('</a>'),
      ];
      final decodedDecl = await Stream.value(declBytes)
          .decodeXmlStream(defaultEncoding: allowMalformed)
          .join();
      check(decodedDecl)
          .equals('<?xml version="1.0" encoding="UTF-8"?><a>\uFFFD</a>');
    });

    test('preserves isBroadcast and supports multiple listeners', () async {
      final source = StreamController<List<int>>.broadcast();
      final decoded = source.stream.decodeXmlStream();
      check(decoded.isBroadcast).isTrue;

      final first = <String>[];
      final second = <String>[];
      final done1 = Completer<void>();
      final done2 = Completer<void>();
      decoded.listen(first.add, onDone: done1.complete);
      decoded.listen(second.add, onDone: done2.complete);

      source.add(utf8.encode('<root>'));
      source.add(utf8.encode('ok</root>'));
      await source.close();
      await Future.wait([done1.future, done2.future]);

      check(first.join()).equals('<root>ok</root>');
      check(second.join()).equals('<root>ok</root>');
    });

    test('broadcast sync cancel and immediate re-listen does not leak chunk remainder', () async {
      final source = StreamController<List<int>>.broadcast();
      final decoded = source.stream.decodeXmlStream();
      final first = <String>[];
      final second = <String>[];
      final relistened = Completer<void>();
      final done = Completer<void>();
      late StreamSubscription<String> s1;
      s1 = decoded.listen((chunk) {
        first.add(chunk);
        s1.cancel();
        decoded.listen(second.add, onDone: done.complete);
        relistened.complete();
      });

      source.add([
        ...utf8.encode('<?xml version="1.0"?>'),
        ...utf8.encode('<leaked/>'),
      ]);
      await relistened.future;
      check(second).isEmpty;
      source.add(utf8.encode('<fresh/>'));
      await source.close();
      await done.future;

      check(first).deepEquals(['<?xml version="1.0"?>']);
      check(second.join()).equals('<fresh/>');
    });

    test('onDone sync cancel after trailing lone high surrogate skips dangling byte error', () async {
      // Single-subscription stream: UTF-16 LE BOM + lone high surrogate + dangling byte.
      final bytes = [0xFF, 0xFE, 0x3D, 0xD8, 0x3C];
      final first = await Stream.value(bytes).decodeXmlStream().first;
      check(first.codeUnits).deepEquals([0xD83D]);

      // Broadcast stream: canceling synchronously on the flushed high surrogate
      // must not emit an unhandled FormatException or leak it to a new listener.
      final uncaught = <Object>[];
      await runZonedGuarded(() async {
        final source = StreamController<List<int>>.broadcast();
        final decoded = source.stream.decodeXmlStream();
        final received = <String>[];
        final errors = <Object>[];
        late StreamSubscription<String> sub;
        sub = decoded.listen((chunk) {
          received.add(chunk);
          sub.cancel();
        }, onError: errors.add);

        source.add(bytes);
        await source.close();
        await Future<void>.delayed(Duration.zero);

        check(received).length.equals(1);
        check(received.single.codeUnits).deepEquals([0xD83D]);
        check(errors).isEmpty;
      }, (error, _) => uncaught.add(error));
      check(uncaught).isEmpty;
    });

    test('forwards upstream errors after decoding starts', () async {
      final source = StreamController<List<int>>();
      final received = <String>[];
      final errors = <Object>[];
      final done = Completer<void>();
      source.stream.decodeXmlStream().listen(
        received.add,
        onError: errors.add,
        onDone: done.complete,
      );
      source.add(utf8.encode('<root>'));
      source.addError(StateError('stream failure'));
      await source.close();
      await done.future;
      check(received.join()).equals('<root>');
      check(errors).length.equals(1);
      check(errors.single).isA<StateError>();
    });
  });

  group('XmlDocument BOM stripping', () {
    test('document parse with bom', () {
      final doc = XmlDocument.parse('\uFEFF<root><child/></root>');
      check(doc.rootElement.name.local).equals('root');
    });

    test('document fragment parse with bom', () {
      final frag = XmlDocumentFragment.parse('\uFEFF<a/><b/>');
      check(frag.children).length.equals(2);
    });
  });
}
