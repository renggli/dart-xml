/// Shared tokens for XML reading and writing.
abstract final class XmlToken {
  /// Double quote character (`"`).
  static const doubleQuote = '"';

  /// Single quote character (`'`).
  static const singleQuote = "'";

  /// Attribute assignment operator (`=`).
  static const equals = '=';

  /// Namespace prefix separator (`:`).
  static const namespace = ':';

  /// Single ASCII space character (` `).
  static const whitespace = ' ';

  /// Opening delimiter of an XML comment (`<!--`).
  static const openComment = '<!--';

  /// Closing delimiter of an XML comment (`-->`).
  static const closeComment = '-->';

  /// Opening delimiter of a CDATA section (`<![CDATA[`).
  static const openCDATA = '<![CDATA[';

  /// Closing delimiter of a CDATA section (`]]>`).
  static const closeCDATA = ']]>';

  /// Opening delimiter of a start tag (`<`).
  static const openElement = '<';

  /// Closing delimiter of a start or end tag (`>`).
  static const closeElement = '>';

  /// Opening delimiter of an end tag (`</`).
  static const openEndElement = '</';

  /// Closing delimiter of a self-closing tag (`/>`).
  static const closeEndElement = '/>';

  /// Opening delimiter of an XML declaration (`<?xml`).
  static const openDeclaration = '<?xml';

  /// Closing delimiter of an XML declaration (`?>`).
  static const closeDeclaration = '?>';

  /// Opening delimiter of a DOCTYPE declaration (`<!DOCTYPE`).
  static const openDoctype = '<!DOCTYPE';

  /// Closing delimiter of a DOCTYPE declaration (`>`).
  static const closeDoctype = '>';

  /// Opening delimiter of a DOCTYPE internal subset (`[`).
  static const openDoctypeIntSubset = '[';

  /// Closing delimiter of a DOCTYPE internal subset (`]`).
  static const closeDoctypeIntSubset = ']';

  /// Keyword for a DTD `SYSTEM` external identifier.
  static const doctypeSystemId = 'SYSTEM';

  /// Keyword for a DTD `PUBLIC` external identifier.
  static const doctypePublicId = 'PUBLIC';

  /// Opening delimiter of a DTD element declaration (`<!ELEMENT`).
  static const doctypeElementDecl = '<!ELEMENT';

  /// Opening delimiter of a DTD attribute-list declaration (`<!ATTLIST`).
  static const doctypeAttlistDecl = '<!ATTLIST';

  /// Opening delimiter of a DTD entity declaration (`<!ENTITY`).
  static const doctypeEntityDecl = '<!ENTITY';

  /// Opening delimiter of a DTD notation declaration (`<!NOTATION`).
  static const doctypeNotationDecl = '<!NOTATION';

  /// Closing delimiter of a DTD markup declaration (`>`).
  static const doctypeDeclEnd = '>';

  /// Opening delimiter of a DTD parameter entity reference (`%`).
  static const doctypeReferenceStart = '%';

  /// Closing delimiter of a DTD parameter entity reference (`;`).
  static const doctypeReferenceEnd = ';';

  /// Opening delimiter of a processing instruction (`<?`).
  static const openProcessing = '<?';

  /// Closing delimiter of a processing instruction (`?>`).
  static const closeProcessing = '?>';

  /// Opening delimiter of a character or entity reference (`&`).
  static const entityStart = '&';

  /// Closing delimiter of a character or entity reference (`;`).
  static const entityEnd = ';';

  /// Opening delimiter of an extended qualified name URI (`Q{`).
  static const openQualifiedUrl = 'Q{';

  /// Closing delimiter of an extended qualified name URI (`}`).
  static const closeQualifiedUrl = '}';

  /// Character class of valid XML NameStartChar code points.
  // https://en.wikipedia.org/wiki/QName
  static const nameStartChars =
      ':A-Z_a-z'
      '\u{c0}-\u{d6}'
      '\u{d8}-\u{f6}'
      '\u{f8}-\u{2ff}'
      '\u{370}-\u{37d}'
      '\u{37f}-\u{1fff}'
      '\u{200c}-\u{200d}'
      '\u{2070}-\u{218f}'
      '\u{2c00}-\u{2fef}'
      '\u{3001}-\u{d7ff}'
      '\u{f900}-\u{fdcf}'
      '\u{fdf0}-\u{fffd}'
      '\u{10000}-\u{effff}';

  /// Character class of valid XML NameChar code points.
  static const nameChars =
      '$nameStartChars'
      '.0-9'
      '\u{b7}'
      '\u{300}-\u{36f}'
      '\u{203f}-\u{2040}'
      '-';

  /// Character class of valid XML Char code points.
  static const chars =
      '\u{9}'
      '\u{a}'
      '\u{d}'
      '\u{20}-\u{d7ff}'
      '\u{e000}-\u{fffd}'
      '\u{10000}-\u{10ffff}';
}
