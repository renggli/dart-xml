import '../dtd/external_id.dart';
import '../enums/attribute_type.dart';
import '../nodes/attribute.dart';
import '../nodes/declaration.dart';
import '../utils/name.dart';
import '../utils/name_parser.dart';
import '../utils/namespace.dart' as ns;
import 'attribute_table.dart';
import 'element_state.dart';
import 'namespace_scope.dart';

/// Validates element namespace parameters up front before pushing scope state
/// or flushing a parent element.
void validateElementArgs(
  String? namespacePrefix,
  String? effectiveNamespaceUri,
) {
  if (namespacePrefix != null && effectiveNamespaceUri != null) {
    throw ArgumentError(
      'Both prefix and uri were specified: '
      '$namespacePrefix and $effectiveNamespaceUri',
    );
  }
  if (namespacePrefix == ns.xmlns) {
    throw ArgumentError('Undefined namespace prefix: $namespacePrefix');
  }
  if (effectiveNamespaceUri != null) {
    if (effectiveNamespaceUri.isEmpty) {
      throw ArgumentError('Undefined namespace URI: $effectiveNamespaceUri');
    }
    if (effectiveNamespaceUri == ns.xmlnsUri) {
      throw ArgumentError(
        'The "${ns.xmlnsUri}" namespace URI cannot be bound.',
      );
    }
  }
}

/// Builds an [XmlDtdExternalId] for `doctype`, enforcing that [publicId] is
/// never supplied without [systemId].
XmlDtdExternalId? buildDtdExternalId(String? publicId, String? systemId) {
  if (publicId != null && systemId == null) {
    throw ArgumentError('A system ID is required, if a public ID is provided');
  }
  if (publicId != null && systemId != null) {
    return XmlDtdExternalId.public(
      publicId,
      XmlAttributeType.DOUBLE_QUOTE,
      systemId,
      XmlAttributeType.DOUBLE_QUOTE,
    );
  }
  if (systemId != null) {
    return XmlDtdExternalId.system(systemId, XmlAttributeType.DOUBLE_QUOTE);
  }
  return null;
}

/// Builds a configured [XmlDeclaration] node from builder arguments.
XmlDeclaration buildDeclarationNode({
  required String version,
  String? encoding,
  bool? standalone,
  required Map<String, String> attributes,
}) {
  final declaration = XmlDeclaration()
    ..version = version
    ..encoding = encoding
    ..standalone = standalone;
  for (final MapEntry(:key, :value) in attributes.entries) {
    declaration.setAttribute(key, value);
  }
  return declaration;
}

/// Checks lexical `xmlns` / `xmlns:*` names (including malformed `xmlns:`).
bool isNamespaceDeclarationName(String name) =>
    name == ns.xmlns || name.startsWith('${ns.xmlns}:');

/// Routes an `xmlns` or `xmlns:*` attribute through [NamespaceScope.declare],
/// rejecting empty prefixes such as `'xmlns:'`.
void declareNamespaceAttribute(
  NamespaceScope namespaces,
  String name,
  String value, {
  XmlAttributeType attributeType = XmlAttributeType.DOUBLE_QUOTE,
}) {
  if (name == ns.xmlns) {
    namespaces.declare(null, value, attributeType: attributeType);
  } else {
    final prefix = name.substring(ns.xmlns.length + 1);
    if (prefix.isEmpty) {
      throw ArgumentError('Invalid namespace declaration name: $name');
    }
    namespaces.declare(prefix, value, attributeType: attributeType);
  }
}

/// Applies initial namespace declarations, `attributes:` partitioning, and
/// pre-`nest` auto-declaration on a newly opened element.
///
/// Returns `true` when [hasNest] is `false` and [attributes] contained at
/// least one regular (non-`xmlns`) entry for direct post-`nest` resolution.
bool initializeElementState(
  NamespaceScope namespaces,
  ElementState state,
  String name, {
  required String? effectiveNamespaceUri,
  required Map<String?, String?> namespaceUris,
  required Map<String, String?>? deprecatedNamespaces,
  required Map<String, String> attributes,
  required bool hasNest,
}) {
  if (namespaceUris.isNotEmpty) {
    for (final MapEntry(:key, :value) in namespaceUris.entries) {
      namespaces.declare(key, value);
    }
  } else if (deprecatedNamespaces != null) {
    for (final MapEntry(:key, :value) in deprecatedNamespaces.entries) {
      namespaces.declare(value, key);
    }
  }
  // Apply `xmlns` declarations from `attributes:` immediately so `nest` sees
  // them; defer regular entries only when `hasNest` is true so they resolve
  // against namespaces declared inside `nest`.
  var hasRegularAttributes = false;
  if (attributes.isNotEmpty) {
    for (final MapEntry(:key, :value) in attributes.entries) {
      if (isNamespaceDeclarationName(key)) {
        declareNamespaceAttribute(namespaces, key, value);
      } else if (hasNest) {
        (state.pendingAttributes ??= []).add((key, value));
      } else {
        hasRegularAttributes = true;
      }
    }
  }
  // Pre-declare the element's own namespace URI before `nest` runs so nested
  // attributes and children inherit it (and `nest` can still evict an unused
  // auto-declared binding with an explicit declaration).
  if (namespaces.autoDeclareNamespaces &&
      effectiveNamespaceUri != null &&
      namespaces.lookupUri(effectiveNamespaceUri) == null) {
    final (prefix: namePrefix, local: _) = splitQualifiedName(name);
    namespaces.autoDeclare(
      namePrefix,
      effectiveNamespaceUri,
      allowDefault: true,
    );
  }
  return hasRegularAttributes;
}

/// Resolves an element or attribute [XmlName] against in-scope namespaces.
///
/// Auto-declaration here passes `allowDefault: false` because:
/// - attributes cannot inherit or claim a default namespace in XML, and
/// - elements reach this after `nest` (their pre-`nest` opportunity to claim
///   the default namespace already ran), so claiming `xmlns` here would
///   silently move unprefixed children into the new namespace.
///
/// For regular attributes (`isAttribute: true`), resolved names matching
/// `xmlns` or `xmlns:*` (for example via `namespacePrefix: ''` or an active
/// default namespace) are rejected before marking any binding as used.
XmlName buildResolvedName(
  NamespaceScope namespaces,
  String name, {
  String? prefix,
  String? uri,
  bool isAttribute = false,
}) {
  final (prefix: namePrefix, local: localName) = splitQualifiedName(name);
  NamespaceBinding? resolved;
  if (prefix != null) {
    final normalizedPrefix = prefix.isEmpty ? null : prefix;
    resolved = namespaces.lookupPrefix(normalizedPrefix);
    if (resolved == null || resolved.uri == null) {
      throw ArgumentError('Undefined namespace prefix: $prefix');
    }
  } else if (uri != null) {
    if (uri.isEmpty) {
      throw ArgumentError('Undefined namespace URI: $uri');
    }
    resolved = namespaces.lookupUri(uri);
    if (resolved == null) {
      if (!namespaces.autoDeclareNamespaces) {
        throw ArgumentError('Undefined namespace URI: $uri');
      }
      resolved = namespaces.autoDeclare(namePrefix, uri, allowDefault: false);
    }
  } else {
    resolved = namespaces.lookupPrefix(namePrefix);
  }
  final xmlName = resolved != null
      ? XmlName.parts(
          localName,
          prefix: resolved.prefix,
          namespaceUri: resolved.uri,
        )
      : XmlName.parts(localName, prefix: namePrefix);
  if (isAttribute && isNamespaceDeclarationName(xmlName.qualified)) {
    throw ArgumentError(
      'Cannot add reserved namespace declaration attribute '
      '"${xmlName.qualified}".',
    );
  }
  resolved?.markUsed();
  return xmlName;
}

/// Applies an `attribute(...)` set, removal, or `xmlns` delegation call on
/// [state].
void applyAttributeCall(
  NamespaceScope namespaces,
  ElementState state,
  String name,
  Object? value, {
  String? namespaceUri,
  String? namespacePrefix,
  XmlAttributeType? attributeType,
}) {
  if (namespacePrefix != null && namespaceUri != null) {
    throw ArgumentError(
      'Both prefix and uri were specified: '
      '$namespacePrefix and $namespaceUri',
    );
  }
  if (namespacePrefix == null &&
      namespaceUri == null &&
      isNamespaceDeclarationName(name)) {
    if (value == null) {
      throw ArgumentError('Cannot remove namespace declaration "$name".');
    }
    declareNamespaceAttribute(
      namespaces,
      name,
      value.toString(),
      attributeType: attributeType ?? XmlAttributeType.DOUBLE_QUOTE,
    );
    return;
  }
  if (value != null) {
    final attributeName = buildResolvedName(
      namespaces,
      name,
      prefix: namespacePrefix,
      uri: namespaceUri,
      isAttribute: true,
    );
    final attr = XmlAttribute(
      attributeName,
      value.toString(),
      attributeType ?? XmlAttributeType.DOUBLE_QUOTE,
    );
    state.setAttribute(attr);
  } else {
    removeAttributeFromState(
      namespaces,
      state,
      name,
      prefix: namespacePrefix,
      uri: namespaceUri,
    );
  }
}

/// Removes an existing regular attribute from [state] without auto-declaring or
/// marking namespaces as used.
///
/// Unbound prefixes or empty/unbound URIs are intentional no-ops, except when
/// the removal explicitly targets a reserved namespace declaration (`xmlns`,
/// `xmlns:*`, or `http://www.w3.org/2000/xmlns/`), which throws [ArgumentError].
void removeAttributeFromState(
  NamespaceScope namespaces,
  ElementState state,
  String name, {
  String? prefix,
  String? uri,
}) {
  final (prefix: namePrefix, local: localName) = splitQualifiedName(name);
  if (prefix != null) {
    if (prefix == ns.xmlns) {
      throw ArgumentError(
        'Cannot remove namespace declaration "${ns.xmlns}:$localName".',
      );
    }
    if (prefix.isEmpty && isNamespaceDeclarationName(localName)) {
      throw ArgumentError('Cannot remove namespace declaration "$localName".');
    }
    final normalizedPrefix = prefix.isEmpty ? null : prefix;
    final resolved = namespaces.lookupPrefix(normalizedPrefix);
    final resolvedUri = resolved?.uri;
    if (resolved == null || resolvedUri == null) return;
    final resolvedPrefix = resolved.prefix;
    if (resolvedPrefix == null) {
      state.applyAttribute((table) => table.removeUnprefixed(localName));
    } else {
      final qualifiedName = XmlName.parts(
        localName,
        prefix: resolvedPrefix,
      ).qualified;
      state.applyAttribute(
        (table) => table.removePrefixed(
          resolvedUri,
          localName,
          qualifiedName: qualifiedName,
        ),
      );
    }
  } else if (uri != null) {
    if (uri == ns.xmlnsUri) {
      throw ArgumentError('Cannot remove namespace declaration "$localName".');
    }
    if (uri.isEmpty) return;
    state.applyAttribute((table) => table.removeByNamespaceUri(uri, localName));
  } else if (namePrefix == null) {
    state.applyAttribute((table) => table.removeUnprefixed(localName));
  } else {
    final resolved = namespaces.lookupPrefix(namePrefix);
    final resolvedUri = resolved?.uri;
    if (resolvedUri != null) {
      state.applyAttribute(
        (table) =>
            table.removePrefixed(resolvedUri, localName, qualifiedName: name),
      );
    } else {
      state.applyAttribute((table) => table.removeQualified(name));
    }
  }
}

/// Inserts a copy of a raw regular (non-`xmlns`) [XmlAttribute] into [state],
/// rejecting malformed reserved namespace declaration names and eagerly
/// marking any matching auto-declared binding as used so subsequent `nest`
/// declarations cannot evict it.
///
/// When [trackInserted] is `true`, records the copied attribute in
/// `state.insertedAttributes` so `optimizeNamespaces` marks surviving bindings
/// as used once all declarations in `nest` have completed.
void insertRawAttribute(
  NamespaceScope namespaces,
  ElementState state,
  XmlAttribute attribute, {
  bool trackInserted = false,
}) {
  if (isNamespaceDeclarationName(attribute.name.qualified)) {
    throw ArgumentError(
      'Cannot add reserved namespace declaration attribute '
      '"${attribute.name.qualified}".',
    );
  }
  final copy = attribute.copy();
  state.setAttribute(copy);
  if (trackInserted) {
    (state.insertedAttributes ??= []).add(copy);
  }
  final binding = resolveRawAttributeBinding(namespaces, copy);
  if (binding != null && binding.isAutoDeclared) {
    binding.isUsed = true;
  }
}

/// Finds the active namespace binding matching a raw inserted [XmlAttribute]
/// when its URI matches the current binding for its prefix, or when it is a
/// prefixed attribute constructed without a `namespaceUri` (`null`).
NamespaceBinding? resolveRawAttributeBinding(
  NamespaceScope namespaces,
  XmlAttribute attribute,
) {
  final resolved = namespaces.lookupPrefix(attribute.name.prefix);
  if (resolved != null &&
      (attribute.name.namespaceUri == resolved.uri ||
          (attribute.name.prefix != null &&
              attribute.name.namespaceUri == null))) {
    return resolved;
  }
  return null;
}

/// Resolves a regular `(name, value)` entry from `attributes:` against the
/// active namespace scope and stores it in [table].
///
/// When [tracking] is `null`, marks any matched binding as used immediately;
/// otherwise appends `(attr, binding)` so [markSurvivingBindings] only marks
/// bindings for attributes that survive deduplication and `nest` mutations.
void insertResolvedAttribute(
  NamespaceScope namespaces,
  AttributeTable table,
  String name,
  String value, [
  List<(XmlAttribute, NamespaceBinding?)>? tracking,
]) {
  final (prefix: namePrefix, local: localName) = splitQualifiedName(name);
  final binding = namespaces.lookupPrefix(namePrefix);
  final xmlName = binding != null
      ? XmlName.parts(
          localName,
          prefix: binding.prefix,
          namespaceUri: binding.uri,
        )
      : XmlName.parts(localName, prefix: namePrefix);
  final attr = XmlAttribute(xmlName, value);
  table.set(attr);
  if (tracking != null) {
    tracking.add((attr, binding));
  } else {
    binding?.markUsed();
  }
}

/// Marks namespace bindings as used only for attributes that survived
/// multi-prefix deduplication and `nest` overrides/removals.
void markSurvivingBindings(
  AttributeTable table,
  List<(XmlAttribute, NamespaceBinding?)> resolved,
) {
  for (final (attr, binding) in resolved) {
    if (binding != null && table.containsIdentical(attr)) {
      binding.markUsed();
    }
  }
}

/// Resolves regular `attributes:` directly when `nest` is `null`, skipping
/// `pendingAttributes` and `resolved` tracking unless [optimizeNamespaces]
/// requires checking surviving multi-attribute entries.
void resolveDirectAttributes(
  NamespaceScope namespaces,
  ElementState state,
  Map<String, String> attributes, {
  required bool optimizeNamespaces,
}) {
  final table = state.attributes;
  if (!optimizeNamespaces || attributes.length == 1) {
    for (final MapEntry(:key, :value) in attributes.entries) {
      if (!isNamespaceDeclarationName(key)) {
        insertResolvedAttribute(namespaces, table, key, value);
      }
    }
  } else {
    final resolved = <(XmlAttribute, NamespaceBinding?)>[];
    for (final MapEntry(:key, :value) in attributes.entries) {
      if (!isNamespaceDeclarationName(key)) {
        insertResolvedAttribute(namespaces, table, key, value, resolved);
      }
    }
    markSurvivingBindings(table, resolved);
  }
}

/// Finalizes deferred `attributes:` entries, replays any queued `nest`
/// attribute mutations in order, and marks surviving referenced bindings as
/// used so `optimizeNamespaces` never strips needed declarations.
void resolveStateAttributes(
  NamespaceScope namespaces,
  ElementState state, {
  required bool optimizeNamespaces,
}) {
  final pending = state.pendingAttributes;
  if (pending != null) {
    final table = state.attributes;
    final ops = state.attributeOps;
    if (ops == null && (!optimizeNamespaces || pending.length == 1)) {
      for (final (attrName, attrValue) in pending) {
        insertResolvedAttribute(namespaces, table, attrName, attrValue);
      }
    } else {
      final resolved = <(XmlAttribute, NamespaceBinding?)>[];
      for (final (attrName, attrValue) in pending) {
        insertResolvedAttribute(
          namespaces,
          table,
          attrName,
          attrValue,
          resolved,
        );
      }
      if (ops != null) {
        for (final op in ops) {
          op(table);
        }
      }
      markSurvivingBindings(table, resolved);
    }
  }
  final inserted = state.insertedAttributes;
  if (inserted != null) {
    for (final attr in inserted) {
      if (state.attributes.containsIdentical(attr)) {
        resolveRawAttributeBinding(namespaces, attr)?.markUsed();
      }
    }
  }
}
