import '../nodes/attribute.dart';

/// Insertion-ordered table of regular (non-`xmlns`) attributes for an element.
///
/// The hot path stores attributes directly by lexical `qualified` name in a
/// single `String`-keyed map with zero wrapper allocations. A secondary
/// expanded-name index `(namespaceUri, local) -> qualified` is allocated
/// lazily only once the table holds multiple attributes involving at least one
/// prefixed namespaced attribute, keeping single-attribute elements fast and
/// multi-prefix deduplication/removal O(1).
class AttributeTable {
  // Primary ordered map storing regular attributes by lexical qualified name.
  final _byQualified = <String, XmlAttribute>{};

  // Lazily allocated index from `(namespaceUri, local)` to the current
  // lexical `qualified` key in `_byQualified` for prefixed namespaced
  // attributes. Unprefixed attributes (even under a default namespace) and
  // attributes with `namespaceUri == null` are omitted so they remain distinct
  // from prefixed attributes, matching XML 1.0 + Namespaces and `XmlAnnotator`.
  Map<(String, String), String>? _byExpanded;

  /// Whether this table currently holds no attributes.
  bool get isEmpty => _byQualified.isEmpty;

  /// The stored attributes in insertion order.
  Iterable<XmlAttribute> get values => _byQualified.values;

  /// Inserts [attribute], replacing any existing attribute with the same
  /// lexical qualified name or matching prefixed `(namespaceUri, local)` in
  /// place.
  void set(XmlAttribute attribute) {
    final name = attribute.name;
    final qualified = name.qualified;
    if (_byQualified.isEmpty) {
      _byQualified[qualified] = attribute;
      return;
    }
    final prefix = name.prefix;
    final uri = name.namespaceUri;
    if (prefix == null || uri == null) {
      final expanded = _byExpanded;
      if (expanded != null) {
        final previous = _byQualified[qualified];
        if (previous != null) {
          _removeExpandedFor(expanded, previous);
        }
      }
      _byQualified[qualified] = attribute;
      return;
    }
    final expanded = _ensureExpanded();
    final expandedKey = (uri, name.local);
    final existingQualified = expanded[expandedKey];
    if (existingQualified == qualified) {
      _byQualified[qualified] = attribute;
      return;
    }
    if (expanded.isNotEmpty) {
      final previous = _byQualified[qualified];
      if (previous != null) {
        _removeExpandedFor(expanded, previous);
      }
    }
    if (existingQualified != null) {
      // Another prefix for the same `(uri, local)` is already present (e.g.,
      // `p1:a` replaced by `p2:a`). Replace in place to preserve insertion
      // order; if `qualified` also existed under an unresolved/other entry,
      // prefer its slot and drop `existingQualified`.
      final targetSlot = _byQualified.containsKey(qualified)
          ? qualified
          : existingQualified;
      final entries = _byQualified.entries.toList();
      _byQualified.clear();
      for (final entry in entries) {
        if (entry.key == targetSlot) {
          _byQualified[qualified] = attribute;
        } else if (entry.key != existingQualified) {
          _byQualified[entry.key] = entry.value;
        }
      }
    } else {
      _byQualified[qualified] = attribute;
    }
    expanded[expandedKey] = qualified;
  }

  /// Whether [attribute] is currently stored in this table by identity.
  bool containsIdentical(XmlAttribute attribute) =>
      identical(_byQualified[attribute.name.qualified], attribute);

  /// Removes an unprefixed attribute by its [localName].
  void removeUnprefixed(String localName) {
    _byQualified.remove(localName);
  }

  /// Removes a prefixed attribute matching [namespaceUri] and [localName],
  /// falling back to an unresolved attribute with [qualifiedName] if provided.
  ///
  /// The fallback handles raw [XmlAttribute] nodes inserted before their prefix
  /// was bound or constructed with `namespaceUri: null`.
  void removePrefixed(
    String namespaceUri,
    String localName, {
    String? qualifiedName,
  }) {
    if (_byQualified.isEmpty) return;
    if (!_removeMatchingPrefixed(namespaceUri, localName) &&
        qualifiedName != null) {
      final existing = _byQualified[qualifiedName];
      if (existing != null && existing.name.namespaceUri == null) {
        _byQualified.remove(qualifiedName);
      }
    }
  }

  /// Removes a prefixed attribute matching [namespaceUri] and [localName], or
  /// falls back to removing an unprefixed [localName] attribute whose
  /// `namespaceUri` equals [namespaceUri].
  ///
  /// Checks the stored unprefixed attribute's resolved `namespaceUri` directly
  /// rather than relying on the builder's active prefix order (which can change
  /// if another prefix for the same URI is bound before or after the default
  /// namespace).
  void removeByNamespaceUri(String namespaceUri, String localName) {
    if (_byQualified.isEmpty) return;
    if (_removeMatchingPrefixed(namespaceUri, localName)) return;
    final unprefixed = _byQualified[localName];
    if (unprefixed != null && unprefixed.name.namespaceUri == namespaceUri) {
      _byQualified.remove(localName);
    }
  }

  /// Removes an attribute by its lexical [qualifiedName] in O(1) time.
  void removeQualified(String qualifiedName) {
    final removed = _byQualified.remove(qualifiedName);
    if (removed != null) {
      final expanded = _byExpanded;
      if (expanded != null) {
        _removeExpandedFor(expanded, removed);
      }
    }
  }

  // Lazily builds `_byExpanded` from existing `_byQualified` entries when a
  // second attribute arrives and involves a prefixed namespaced name.
  Map<(String, String), String> _ensureExpanded() {
    var expanded = _byExpanded;
    if (expanded != null) return expanded;
    expanded = _byExpanded = {};
    for (final existing in _byQualified.values) {
      final name = existing.name;
      final uri = name.namespaceUri;
      if (name.prefix != null && uri != null) {
        expanded[(uri, name.local)] = name.qualified;
      }
    }
    return expanded;
  }

  // Removes a prefixed attribute matching `(namespaceUri, localName)` using
  // `_byExpanded` if built, or scanning `_byQualified` directly when lazy.
  bool _removeMatchingPrefixed(String namespaceUri, String localName) {
    final expanded = _byExpanded;
    if (expanded != null) {
      final existingQualified = expanded.remove((namespaceUri, localName));
      if (existingQualified != null) {
        _byQualified.remove(existingQualified);
        return true;
      }
      return false;
    }
    for (final entry in _byQualified.entries) {
      final name = entry.value.name;
      if (name.prefix != null &&
          name.namespaceUri == namespaceUri &&
          name.local == localName) {
        _byQualified.remove(entry.key);
        return true;
      }
    }
    return false;
  }

  // Removes any expanded-name index entry owned by `attribute`.
  void _removeExpandedFor(
    Map<(String, String), String> expanded,
    XmlAttribute attribute,
  ) {
    final name = attribute.name;
    final uri = name.namespaceUri;
    if (name.prefix != null && uri != null) {
      expanded.remove((uri, name.local));
    }
  }
}
