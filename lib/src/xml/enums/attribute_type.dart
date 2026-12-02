// ignore_for_file: constant_identifier_names

/// Enum of the attribute quote types.
enum XmlAttributeType {
  /// Single-quoted attribute value (`'...'`).
  SINGLE_QUOTE("'"),

  /// Double-quoted attribute value (`"..."`).
  DOUBLE_QUOTE('"');

  /// Creates an attribute quote type with its delimiter [token].
  new(this.token);

  /// The quote character token (`'` or `"`).
  final String token;
}
