import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import '../../xml/entities/entity_mapping.dart';
import '../converters/event_decoder.dart';
import '../event.dart';

/// Extension for byte stream decoding.
extension XmlByteStreamDecoderExtension on Stream<List<int>> {
  /// Decodes a byte stream into a string stream, automatically detecting and
  /// stripping byte order marks (BOM) and resolving encoding declarations.
  ///
  /// For example:
  ///
  /// ```dart
  /// final text = await File('books.xml').openRead().decodeXmlStream().join();
  /// ```
  Stream<String> decodeXmlStream({Encoding? defaultEncoding}) =>
      cast<List<int>>().transform(
        XmlByteStreamDecoder(defaultEncoding: defaultEncoding),
      );

  /// Converts a byte stream into a sequence of [XmlEvent] objects.
  ///
  /// Automatically detects and strips Byte Order Marks (BOM) and resolves XML
  /// encoding declarations before parsing events. See [XmlByteStreamDecoder]
  /// for information about [defaultEncoding] and supported encodings, and
  /// [XmlEventDecoder] for information about the remaining parameters.
  ///
  /// For example:
  ///
  /// ```dart
  /// await File('books.xml')
  ///     .openRead()
  ///     .toXmlEvents()
  ///     .normalizeEvents()
  ///     .forEach(print);
  /// ```
  Stream<List<XmlEvent>> toXmlEvents({
    Encoding? defaultEncoding,
    XmlEntityMapping? entityMapping,
    bool validateDocument = false,
    bool validateNamespace = false,
    bool validateNesting = false,
    bool validateAttributes = false,
    bool withLocation = false,
    bool withNamespace = false,
    bool withParent = false,
  }) => decodeXmlStream(defaultEncoding: defaultEncoding).toXmlEvents(
    entityMapping: entityMapping,
    validateDocument: validateDocument,
    validateNamespace: validateNamespace,
    validateNesting: validateNesting,
    validateAttributes: validateAttributes,
    withLocation: withLocation,
    withNamespace: withNamespace,
    withParent: withParent,
  );
}

/// A [StreamTransformer] that decodes a byte stream to a string stream,
/// detecting and stripping Byte Order Marks (BOM) and sniffing XML encoding.
///
/// Supports UTF-8, UTF-16 BE, and UTF-16 LE BOMs, BOM-less UTF-16 BE/LE
/// documents starting with `<`, and XML `encoding` declarations for UTF-8,
/// ISO-8859-1 / Latin-1, US-ASCII, and other encodings registered with
/// [Encoding.getByName]. UTF-32 BOMs and signatures are rejected with a
/// [FormatException].
///
/// Up to 4 KB (4096 bytes) of the initial XML declaration prolog are buffered
/// while sniffing the encoding declaration before falling back to
/// [defaultEncoding] (or [utf8]).
class XmlByteStreamDecoder extends StreamTransformerBase<List<int>, String> {
  /// Creates a byte stream decoder with an optional [defaultEncoding] fallback
  /// (defaults to UTF-8 when no BOM or XML encoding declaration is found).
  const new({this.defaultEncoding});

  /// Fallback encoding when no BOM or declaration encoding is found.
  final Encoding? defaultEncoding;

  // A declaration can span multiple byte chunks. Bound the amount buffered
  // before falling back to the default encoding.
  static const _maxPrologBytes = 4096;
  static final _encodingPattern = RegExp(
    r'''<\?xml[^>]+encoding\s*=\s*["']([^"']+)["']''',
    caseSensitive: false,
  );

  static Encoding? _resolveEncoding(String? name) {
    if (name == null) return null;
    final lower = name.toLowerCase();
    return switch (lower) {
      'utf-8' || 'utf8' => utf8,
      'iso-8859-1' || 'latin1' || 'latin-1' => latin1,
      'us-ascii' || 'ascii' => ascii,
      _ => Encoding.getByName(lower),
    };
  }

  static bool _readyToDecode(List<int> bytes) {
    if (bytes.length < 4) return false;
    if (bytes.length >= _maxPrologBytes) return true;

    // An XML declaration is the only reason to delay decoding. Wait for its
    // closing ?> even when it is divided into single-byte stream chunks.
    if (bytes[0] != 0x3C ||
        bytes[1] != 0x3F ||
        bytes[2] != 0x78 ||
        bytes[3] != 0x6D) {
      return true;
    }
    if (bytes.length < 5) return false;
    if (bytes[4] != 0x6C) return true;
    if (bytes.length < 6) return false;
    final firstAfterName = bytes[5];
    if (firstAfterName != 0x20 &&
        firstAfterName != 0x09 &&
        firstAfterName != 0x0A &&
        firstAfterName != 0x0D) {
      return true;
    }
    // This is called after *each* appended byte: checking only the tail
    // avoids a quadratic rescan of a long XML declaration.
    return bytes.length >= 8 &&
        bytes[bytes.length - 2] == 0x3F &&
        bytes.last == 0x3E;
  }

  @override
  Stream<String> bind(Stream<List<int>> stream) {
    final controller = stream.isBroadcast
        ? StreamController<String>.broadcast(sync: true)
        : StreamController<String>(sync: true);
    StreamSubscription<List<int>>? subscription;
    void Function()? cancelSession;

    Future<void>? cancelCurrentSession() {
      cancelSession?.call();
      cancelSession = null;
      final sub = subscription;
      subscription = null;
      return sub?.cancel();
    }

    controller.onListen = () {
      // A sync broadcast stream can fire onListen for a new listener before
      // onCancel runs if the previous sole listener canceled and re-listened
      // inside onData. Cancel any active session so it cannot leak events.
      cancelCurrentSession();
      var sessionCanceled = false;
      cancelSession = () => sessionCanceled = true;
      var initialized = false;
      final initialBuffer = <int>[];
      Sink<List<int>>? standardSink;
      var isUtf16Le = false;
      var isUtf16Be = false;
      int? pendingByte;
      int? pendingHighSurrogate;

      void processUtf16(List<int> bytes) {
        if (bytes.isEmpty) return;
        if (pendingByte == null && bytes.length == 1) {
          pendingByte = bytes[0];
          return;
        }
        var offset = 0;
        final codeUnits = <int>[];
        if (pendingHighSurrogate case final highSurrogate?) {
          codeUnits.add(highSurrogate);
          pendingHighSurrogate = null;
        }
        if (pendingByte case final b0?) {
          final b1 = bytes[0];
          pendingByte = null;
          offset = 1;
          codeUnits.add(isUtf16Le ? (b1 << 8) | b0 : (b0 << 8) | b1);
        }
        final remaining = bytes.length - offset;
        final pairs = remaining ~/ 2;
        for (var i = 0; i < pairs; i++) {
          final b0 = bytes[offset++];
          final b1 = bytes[offset++];
          codeUnits.add(isUtf16Le ? (b1 << 8) | b0 : (b0 << 8) | b1);
        }
        if (offset < bytes.length) {
          pendingByte = bytes[offset];
        }
        if (codeUnits.isNotEmpty) {
          final last = codeUnits.last;
          if (last >= 0xD800 && last <= 0xDBFF) {
            pendingHighSurrogate = codeUnits.removeLast();
          }
        }
        if (codeUnits.isNotEmpty) {
          controller.add(String.fromCharCodes(codeUnits));
        }
      }

      void processBytes(List<int> bytes, [int offset = 0]) {
        if (offset >= bytes.length) return;
        var data = bytes;
        if (offset != 0) {
          // A large Uint8List first chunk should not be copied just to skip
          // the XML declaration.
          if (bytes is Uint8List) {
            data = Uint8List.sublistView(bytes, offset);
          } else {
            data = bytes.sublist(offset);
          }
        }
        if (isUtf16Be || isUtf16Le) {
          processUtf16(data);
        } else {
          standardSink?.add(data);
        }
      }

      void initializeDecoder(List<int> bytes) {
        final utf8Encoding = switch (defaultEncoding) {
          final Utf8Codec codec => codec,
          _ => utf8,
        };
        var sliceOffset = 0;
        if (bytes.length >= 3 &&
            bytes[0] == 0xEF &&
            bytes[1] == 0xBB &&
            bytes[2] == 0xBF) {
          // UTF-8 BOM
          sliceOffset = 3;
          standardSink = utf8Encoding.decoder.startChunkedConversion(
            StringConversionSink.from(controller),
          );
        } else if (bytes.length >= 4 &&
            ((bytes[0] == 0xFF &&
                    bytes[1] == 0xFE &&
                    bytes[2] == 0x00 &&
                    bytes[3] == 0x00) ||
                (bytes[0] == 0x00 &&
                    bytes[1] == 0x00 &&
                    bytes[2] == 0xFE &&
                    bytes[3] == 0xFF) ||
                (bytes[0] == 0x00 &&
                    bytes[1] == 0x00 &&
                    bytes[2] == 0x00 &&
                    bytes[3] == 0x3C) ||
                (bytes[0] == 0x3C &&
                    bytes[1] == 0x00 &&
                    bytes[2] == 0x00 &&
                    bytes[3] == 0x00))) {
          // UTF-32 BOM or signature.
          initialized = true;
          throw const FormatException('Unsupported UTF-32 encoding');
        } else if (bytes.length >= 2 && bytes[0] == 0xFE && bytes[1] == 0xFF) {
          // UTF-16 BE BOM
          sliceOffset = 2;
          isUtf16Be = true;
        } else if (bytes.length >= 2 && bytes[0] == 0xFF && bytes[1] == 0xFE) {
          // UTF-16 LE BOM
          sliceOffset = 2;
          isUtf16Le = true;
        } else if (bytes.length >= 4 && bytes[0] == 0x00 && bytes[1] == 0x3C) {
          // UTF-16 BE starts with '<' even without an XML declaration.
          isUtf16Be = true;
        } else if (bytes.length >= 4 && bytes[0] == 0x3C && bytes[1] == 0x00) {
          // UTF-16 LE starts with '<' (UTF-32 LE already handled above).
          isUtf16Le = true;
        } else {
          // The ASCII XML prolog may be longer than one byte-stream chunk.
          final header = ascii.decode(
            bytes.take(_maxPrologBytes).toList(),
            allowInvalid: true,
          );
          final encodingMatch = _encodingPattern.firstMatch(header);
          final resolved = _resolveEncoding(encodingMatch?.group(1));
          final encoding = resolved == utf8
              ? utf8Encoding
              : (resolved ?? defaultEncoding ?? utf8);
          standardSink = encoding.decoder.startChunkedConversion(
            StringConversionSink.from(controller),
          );
        }

        initialized = true;
        processBytes(bytes, sliceOffset);
      }

      subscription = stream.listen(
        (data) {
          try {
            if (sessionCanceled) return;
            if (initialized) {
              processBytes(data);
              return;
            }
            // Copy only as many bytes as are needed to recognize the prolog,
            // not the entire first chunk (which may be several megabytes).
            var index = 0;
            while (!initialized && !sessionCanceled && index < data.length) {
              initialBuffer.add(data[index++]);
              if (_readyToDecode(initialBuffer)) {
                initializeDecoder(initialBuffer);
              }
            }
            if (initialized && !sessionCanceled) processBytes(data, index);
          } on Object catch (error, stackTrace) {
            if (!sessionCanceled) {
              controller.addError(error, stackTrace);
            }
          }
        },
        onError: (Object error, StackTrace stackTrace) {
          if (!sessionCanceled) {
            controller.addError(error, stackTrace);
          }
        },
        onDone: () {
          try {
            if (!initialized && !sessionCanceled) {
              initializeDecoder(initialBuffer);
            }
            if (!sessionCanceled) {
              if (pendingHighSurrogate case final highSurrogate?) {
                pendingHighSurrogate = null;
                controller.add(String.fromCharCode(highSurrogate));
              }
              if (!sessionCanceled) {
                if (pendingByte != null) {
                  controller.addError(
                    const FormatException('Incomplete UTF-16 code unit'),
                  );
                }
                if (!sessionCanceled) {
                  standardSink?.close();
                }
              }
            }
          } on Object catch (error, stackTrace) {
            if (!sessionCanceled) {
              controller.addError(error, stackTrace);
            }
          } finally {
            controller.close();
          }
        },
        cancelOnError: false,
      );
    };

    if (!stream.isBroadcast) {
      controller.onPause = () => subscription?.pause();
      controller.onResume = () => subscription?.resume();
    }
    controller.onCancel = cancelCurrentSession;

    return controller.stream;
  }
}
