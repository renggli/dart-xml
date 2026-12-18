import 'package:petitparser/petitparser.dart';

import '../../xml/builder/base_builder.dart';
import '../../xml/builder/node_builder.dart';
import '../../xml/utils/cache.dart';
import '../exceptions/error_code.dart';
import '../exceptions/evaluation_exception.dart';
import '../xdm/item.dart';
import 'regex.dart';

sealed class _ReplacePart {
  const new();
  String evaluate(RegExpMatch match);
}

class _LiteralPart extends _ReplacePart {
  const new(this.value);
  final String value;
  @override
  String evaluate(RegExpMatch match) => value;
}

class _GroupPart extends _ReplacePart {
  const new(this.digits);
  final String digits;

  @override
  String evaluate(RegExpMatch match) {
    var len = digits.length;
    while (len > 0) {
      final sub = digits.substring(0, len);
      final nr = int.parse(sub);
      if (nr <= match.groupCount) {
        final replacement = match.group(nr) ?? '';
        final rest = digits.substring(len);
        return '$replacement$rest';
      }
      len--;
    }
    throw XPathEvaluationException(
      XPathErrorCode.FORX0004,
      'Group index \$$digits exceeds capturing group count ${match.groupCount}',
    );
  }
}

final _replaceTemplateParser = [
  seq2(char(r'\'), anyOf(r'\$')).map2((_, c) => _LiteralPart(c)),
  seq2(
    char(r'$'),
    digit().plusString(),
  ).map2((_, digits) => _GroupPart(digits)),
  anyOf(r'\$').neg().plusString().map(_LiteralPart.new),
].toChoiceParser().star().end();

/// Applies XPath 3.1 fn:replace semantics including replacement template validation and group substitution.
String applyXPathReplace(
  String input,
  RegExp regex,
  String replacement, {
  bool isLiteral = false,
}) {
  if (regex.hasMatch('')) {
    throw XPathEvaluationException(
      XPathErrorCode.FORX0003,
      'Regular expression matches zero-length string',
    );
  }

  if (isLiteral) {
    return input.replaceAll(regex, replacement);
  }

  final parsed = _replaceTemplateParser.parse(replacement);
  if (parsed is Failure) {
    throw XPathEvaluationException(
      XPathErrorCode.FORX0004,
      'Invalid replacement string: ${parsed.message}',
    );
  }
  final parts = parsed.value;

  return input.replaceAllMapped(regex, (match) {
    final regMatch = match as RegExpMatch;
    final buffer = StringBuffer();
    for (final part in parts) {
      buffer.write(part.evaluate(regMatch));
    }
    return buffer.toString();
  });
}

final _xpathRegexGroupsCache =
    XmlCache<({String pattern, bool isFlagX}), XPathRegexGroup>(
      (args) => parseRegexGroups(args.pattern, isFlagX: args.isFlagX),
      50,
    );

/// Evaluates XPath 3.1 `fn:analyze-string` returning an [XPathNode] wrapping the `<fn:analyze-string-result>` element.
XPathNode analyzeXPathString(String text, String pattern, {String? flags}) {
  validateXPathRegexFlags(flags);
  final hasFlags = flags != null;
  final isLiteral = hasFlags && flags.contains('q');
  final isFlagX = hasFlags && flags.contains('x');
  final XPathRegexGroup rootGroup;
  if (isLiteral) {
    rootGroup = XPathRegexGroup(nr: 0, parentNr: -1, children: []);
  } else {
    rootGroup = _xpathRegexGroupsCache[(pattern: pattern, isFlagX: isFlagX)];
  }
  final hasCapturingGroups = rootGroup.children.isNotEmpty;
  final regex = getCachedXPathRegex(pattern, flags);
  if (regex.hasMatch('')) {
    throw XPathEvaluationException(
      XPathErrorCode.FORX0003,
      'Regular expression matches zero-length string',
    );
  }
  final hasAnchors = hasCapturingGroups && _hasUnescapedAnchor(pattern);
  RegExp? offsetRegex;

  final builder = XmlNodeBuilder();
  builder.element(
    'analyze-string-result',
    namespaceUri: 'http://www.w3.org/2005/xpath-functions',
    namespaceUris: {'fn': 'http://www.w3.org/2005/xpath-functions'},
    nest: () {
      if (text.isEmpty) return;
      var lastIndex = 0;
      for (final match in regex.allMatches(text)) {
        if (match.start > lastIndex) {
          builder.element(
            'non-match',
            namespaceUri: 'http://www.w3.org/2005/xpath-functions',
            nest: () {
              builder.text(text.substring(lastIndex, match.start));
            },
          );
        }
        builder.element(
          'match',
          namespaceUri: 'http://www.w3.org/2005/xpath-functions',
          nest: () {
            final matchedText = match[0] ?? '';
            if (!hasCapturingGroups) {
              builder.text(matchedText);
              return;
            }
            var activeCount = 0;
            XPathRegexGroup? singleChild;
            for (final child in rootGroup.children) {
              if (match.group(child.nr) != null) {
                activeCount++;
                singleChild = child;
                if (activeCount > 1) break;
              }
            }
            if (activeCount == 0) {
              builder.text(matchedText);
            } else if (activeCount == 1 &&
                singleChild != null &&
                singleChild.children.isEmpty &&
                match.group(singleChild.nr)?.length ==
                    match.end - match.start) {
              builder.element(
                'group',
                namespaceUri: 'http://www.w3.org/2005/xpath-functions',
                attributes: {'nr': singleChild.nr.toString()},
                nest: () => builder.text(matchedText),
              );
            } else if (!hasAnchors) {
              final re = offsetRegex ??= getCachedXPathRegexWithAnchoredOffsets(
                pattern,
                flags,
              );
              final offsetMatch = re.firstMatch(matchedText);
              if (offsetMatch != null) {
                _buildMatchChildren(
                  builder,
                  matchedText,
                  offsetMatch,
                  rootGroup,
                  0,
                  matchedText.length,
                );
              } else {
                builder.text(matchedText); // coverage:ignore-line
              }
            } else {
              final re = offsetRegex ??= getCachedXPathRegexWithOffsets(
                pattern,
                flags,
              );
              var windowStart = match.start;
              if (windowStart > 0) {
                windowStart--;
                if (windowStart > 0 &&
                    _isLowSurrogate(text.codeUnitAt(windowStart)) &&
                    _isHighSurrogate(text.codeUnitAt(windowStart - 1))) {
                  windowStart--;
                }
              }
              var windowEnd = match.end;
              if (windowEnd < text.length) {
                windowEnd++;
                if (windowEnd < text.length &&
                    _isHighSurrogate(text.codeUnitAt(windowEnd - 1)) &&
                    _isLowSurrogate(text.codeUnitAt(windowEnd))) {
                  windowEnd++;
                }
              }
              final window = text.substring(windowStart, windowEnd);
              final localStart = match.start - windowStart;
              final localEnd = match.end - windowStart;
              final windowMatch = re.matchAsPrefix(window, localStart);
              if (windowMatch is RegExpMatch && windowMatch.end == localEnd) {
                _buildMatchChildren(
                  builder,
                  window,
                  windowMatch,
                  rootGroup,
                  localStart,
                  localEnd,
                );
              } else {
                final fullMatch = re.matchAsPrefix(text, match.start);
                if (fullMatch is RegExpMatch && fullMatch.end == match.end) {
                  _buildMatchChildren(
                    builder,
                    text,
                    fullMatch,
                    rootGroup,
                    match.start,
                    match.end,
                  );
                } else {
                  builder.text(matchedText); // coverage:ignore-line
                }
              }
            }
          },
        );
        lastIndex = match.end;
      }
      if (lastIndex < text.length) {
        builder.element(
          'non-match',
          namespaceUri: 'http://www.w3.org/2005/xpath-functions',
          nest: () {
            builder.text(text.substring(lastIndex));
          },
        );
      }
    },
  );
  return XPathNode(builder.buildDocument().rootElement);
}

bool _hasUnescapedAnchor(String pattern) {
  var classDepth = 0;
  for (var i = 0; i < pattern.length; i++) {
    final c = pattern[i];
    if (c == r'\') {
      i++;
      continue;
    }
    if (classDepth > 0) {
      if (c == '[') {
        classDepth++;
      } else if (c == ']') {
        classDepth--;
      }
      continue;
    }
    if (c == '[') {
      classDepth++;
    } else if (c == '^' || c == r'$') {
      return true;
    }
  }
  return false;
}

bool _isHighSurrogate(int codeUnit) => codeUnit >= 0xD800 && codeUnit <= 0xDBFF;

bool _isLowSurrogate(int codeUnit) => codeUnit >= 0xDC00 && codeUnit <= 0xDFFF;

void _buildMatchChildren(
  XmlBaseBuilder builder,
  String text,
  RegExpMatch match,
  XPathRegexGroup parentGroup,
  int parentStart,
  int parentEnd,
) {
  var cursor = parentStart;
  for (final child in parentGroup.children) {
    final childText = match.group(child.nr * 2 - 1);
    final suffix = match.group(child.nr * 2);
    if (childText == null || suffix == null) continue;
    final childStart = text.length - suffix.length;
    final childEnd = childStart + childText.length;
    if (childStart < cursor || childEnd > parentEnd) continue;
    if (childStart > cursor) {
      builder.text(text.substring(cursor, childStart));
    }
    builder.element(
      'group',
      namespaceUri: 'http://www.w3.org/2005/xpath-functions',
      attributes: {'nr': child.nr.toString()},
      nest: () {
        _buildMatchChildren(builder, text, match, child, childStart, childEnd);
      },
    );
    cursor = childEnd;
  }
  if (cursor < parentEnd) {
    builder.text(text.substring(cursor, parentEnd));
  }
}
