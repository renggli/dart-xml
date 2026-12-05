import 'package:meta/meta.dart';
import 'package:petitparser/core.dart' show LocationStringExtension;

/// Mixin for exceptions that follow the [FormatException] of Dart.
mixin XmlFormatException implements FormatException {
  /// The input buffer which caused the error, or `null` if not available.
  String? get buffer;

  /// The offset in [buffer] where the error was detected, or `null` if no
  /// location information is available.
  int? get position;

  /// The line number where the parser error was detected, or `0` if no
  /// location information is available.
  late final int line = _lineAndColumn.line;

  /// The column number where the parser error was detected, or `0` if no
  /// location information is available.
  late final int column = _lineAndColumn.column;

  /// Internal cache of line and column of the error.
  late final ({int line, int column}) _lineAndColumn =
      buffer != null && position != null
      ? buffer!.locationAt(position!)
      : const (line: 0, column: 0);

  @internal
  String get locationString =>
      buffer == null || position == null ? '' : ' at $line:$column';

  @override
  String? get source => buffer;

  @override
  int? get offset => position;
}
