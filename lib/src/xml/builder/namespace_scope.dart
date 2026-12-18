import '../enums/attribute_type.dart';
import '../nodes/attribute.dart';
import '../utils/name.dart';
import '../utils/namespace.dart' as ns;

/// A namespace declaration recorded on a single element scope.
class NamespaceBinding {
  /// Creates a namespace binding for an element scope.
  new({
    required this.prefix,
    required this.uri,
    required this.attributeType,
    this.isAutoDeclared = false,
    this.isRedundant = false,
    this.isBuiltIn = false,
  });

  /// The normalized namespace prefix, or `null` for the default namespace.
  final String? prefix;

  /// The normalized namespace URI, or `null` for an explicit undeclaration
  /// (`xmlns=""` or `xmlns:p=""`).
  final String? uri;

  /// The quote style to use when emitting the `xmlns` attribute.
  ///
  /// Mutable so that promoting a used auto-declared binding preserves the
  /// quote style supplied by the explicit declaration.
  XmlAttributeType attributeType;

  /// Whether this binding was synthesized automatically via
  /// `autoDeclareNamespaces` rather than declared explicitly.
  bool isAutoDeclared;

  /// Whether this binding duplicates the enclosing binding for [prefix] and
  /// should therefore be omitted when `optimizeNamespaces` is enabled.
  ///
  /// Redundant bindings are still recorded in the element's scope map so
  /// duplicate or conflicting declarations on the same element are rejected.
  final bool isRedundant;

  /// Whether this binding represents the immutable built-in `xml` namespace.
  final bool isBuiltIn;

  /// Whether this binding has been referenced by an element or attribute.
  bool isUsed = false;

  /// Marks this binding as referenced unless it is [isBuiltIn].
  void markUsed() {
    if (!isBuiltIn) {
      isUsed = true;
    }
  }

  /// Creates the `xmlns` or `xmlns:*` [XmlAttribute] for this binding.
  XmlAttribute toAttribute() =>
      XmlAttribute(XmlName.namespace(name: prefix), uri ?? '', attributeType);
}

/// Manages lexically scoped XML namespace bindings across a stack of elements.
class NamespaceScope {
  /// Creates an empty lexical namespace scope stack.
  new({required this.optimizeNamespaces, required this.autoDeclareNamespaces});

  /// Whether unused and redundant namespace declarations are omitted.
  final bool optimizeNamespaces;

  /// Whether undeclared namespace URIs may be automatically declared.
  final bool autoDeclareNamespaces;

  // Shared immutable binding for the built-in `xml` namespace.
  static final _xmlBinding = NamespaceBinding(
    prefix: ns.xml,
    uri: ns.xmlUri,
    attributeType: XmlAttributeType.DOUBLE_QUOTE,
    isBuiltIn: true,
  );

  // Per-element scope maps (normalized prefix -> binding) in declaration order.
  // Entries stay `null` until an element actually declares a namespace so
  // namespace-free elements incur zero map allocation.
  //
  // Every declaration on an element is stored here regardless of
  // `isRedundant`, ensuring same-element conflict checks and auto-declare
  // collision guards see even declarations omitted by `optimizeNamespaces`.
  final _scopes = <Map<String?, NamespaceBinding>?>[];

  // Active non-redundant, non-`xml` bindings indexed by normalized prefix.
  // The last element in each list is the currently visible binding.
  final _byPrefix = <String?, List<NamespaceBinding>>{};

  // Active non-redundant, non-`xml` bindings with non-null URIs, indexed by
  // URI in declaration order. Entries may be temporarily shadowed by a newer
  // binding for the same prefix in `_byPrefix`.
  final _byUri = <String, List<NamespaceBinding>>{};

  // Invariant: equals the number of active bindings in `_byPrefix` that shadow
  // an outer binding on the same prefix (`sum(max(0, list.length - 1))`).
  // Allows `lookupUri` to take an O(1) fast path when zero prefixes are
  // shadowed.
  var _shadowedPrefixCount = 0;

  /// Enters a new element namespace scope.
  ///
  /// Must be paired with a matching [pop] call in a `finally` block.
  void push() => _scopes.add(null);

  /// Leaves the current element namespace scope and unwinds its bindings.
  ///
  /// Skips redundant bindings and explicit `xml` declarations because neither
  /// is pushed onto `_byPrefix` or `_byUri`.
  void pop() {
    final scope = _scopes.removeLast();
    if (scope == null) return;
    for (final binding in scope.values) {
      if (!binding.isRedundant && binding.prefix != ns.xml) {
        final prefixList = _byPrefix[binding.prefix]!;
        prefixList.removeLast();
        if (prefixList.isNotEmpty) {
          _shadowedPrefixCount--;
        }
        final uri = binding.uri;
        if (uri != null) {
          _byUri[uri]!.removeLast();
        }
      }
    }
  }

  /// Resets all scope state to empty.
  void reset() {
    _scopes.clear();
    _byPrefix.clear();
    _byUri.clear();
    _shadowedPrefixCount = 0;
  }

  /// Returns the `xmlns` / `xmlns:*` attributes to emit for the current element
  /// scope in declaration order.
  ///
  /// Redundant bindings are always skipped; unused bindings are skipped when
  /// [optimizeNamespaces] is `true`. Returns `const []` when no attributes are
  /// emitted.
  List<XmlAttribute> get currentAttributes {
    final scope = _scopes.last;
    if (scope == null) return const [];
    List<XmlAttribute>? result;
    for (final binding in scope.values) {
      if (!binding.isRedundant && (!optimizeNamespaces || binding.isUsed)) {
        (result ??= []).add(binding.toAttribute());
      }
    }
    return result ?? const [];
  }

  /// Explicitly declares or undeclares a namespace binding on the current
  /// element scope.
  ///
  /// Empty strings for [prefix] or [uri] normalize to `null` (default
  /// namespace and undeclaration, respectively). Enforces W3C Namespaces 1.0
  /// §3 reserved constraints: `xmlns` (prefix or URI) is always rejected,
  /// `xml` may only bind to `http://www.w3.org/XML/1998/namespace`, and that
  /// URI may only bind to `xml`.
  ///
  /// Conflict validation runs atomically before any unused auto-declared
  /// bindings are evicted, so throwing a [StateError] or [ArgumentError]
  /// leaves scope state intact. If a matching auto-declared binding has already
  /// been used, it is promoted to explicit (preserving [attributeType]).
  void declare(
    String? prefix,
    String? uri, {
    XmlAttributeType attributeType = XmlAttributeType.DOUBLE_QUOTE,
  }) {
    final normalizedPrefix = prefix == null || prefix.isEmpty ? null : prefix;
    final normalizedUri = uri == null || uri.isEmpty ? null : uri;
    // Check URL-like prefix arguments before `_scopes.isEmpty` so misused
    // root-level `namespaceUri('http://...', ...)` still surfaces the URL assert.
    assert(
      normalizedPrefix == null || !normalizedPrefix.contains('://'),
      '$normalizedPrefix contains a URL, which is most likely a bug',
    );
    if (_scopes.isEmpty) {
      throw StateError('Cannot declare a namespace outside of an element.');
    }
    if (normalizedPrefix == ns.xmlns) {
      throw ArgumentError('The "${ns.xmlns}" prefix cannot be bound.');
    }
    if (normalizedUri == ns.xmlnsUri) {
      throw ArgumentError(
        'The "${ns.xmlnsUri}" namespace URI cannot be bound.',
      );
    }
    if (normalizedPrefix == ns.xml) {
      if (normalizedUri != ns.xmlUri) {
        throw ArgumentError(
          'The "${ns.xml}" prefix can only be bound to "${ns.xmlUri}".',
        );
      }
    } else if (normalizedUri == ns.xmlUri) {
      throw ArgumentError(
        'The "${ns.xmlUri}" namespace URI can only be bound to the '
        '"${ns.xml}" prefix.',
      );
    }
    final scope = _scopes.last;
    final existing = scope?[normalizedPrefix];
    if (existing != null) {
      if (!existing.isAutoDeclared) {
        throw _alreadyBoundError(normalizedPrefix);
      }
      if (existing.isUsed) {
        if (existing.uri == normalizedUri) {
          // Promote the used auto-declared binding to explicit without
          // re-declaring or altering its stack position.
          existing.isAutoDeclared = false;
          existing.attributeType = attributeType;
          return;
        }
        throw _alreadyBoundError(normalizedPrefix);
      }
    }
    // Validation succeeded; atomically evict unused auto-declared bindings
    // superseded by this explicit declaration (matching either the same
    // prefix or the same non-null URI).
    if (scope != null) {
      List<NamespaceBinding>? toEvict;
      for (final binding in scope.values) {
        if (binding.isAutoDeclared &&
            !binding.isUsed &&
            (binding.prefix == normalizedPrefix ||
                (normalizedUri != null && binding.uri == normalizedUri))) {
          (toEvict ??= []).add(binding);
        }
      }
      if (toEvict != null) {
        for (final binding in toEvict) {
          _evict(scope, binding);
        }
      }
    }
    // For `xml`, the enclosing scope implicitly provides `ns.xmlUri` even when
    // no ancestor emitted `xmlns:xml`, so `optimizeNamespaces` omits it.
    final enclosingUri = normalizedPrefix == ns.xml
        ? ns.xmlUri
        : _byPrefix[normalizedPrefix]?.lastOrNull?.uri;
    final isRedundant = optimizeNamespaces && enclosingUri == normalizedUri;
    final binding = NamespaceBinding(
      prefix: normalizedPrefix,
      uri: normalizedUri,
      attributeType: attributeType,
      isRedundant: isRedundant,
    );
    _addBinding(scope ?? (_scopes.last = {}), binding);
  }

  /// Automatically declares [uri] on the current element scope.
  ///
  /// Prefix selection order:
  /// 1. [namePrefix], if non-null, not reserved (`xml`/`xmlns`), not declared
  ///    in the current scope, and unbound in enclosing scopes.
  /// 2. `null` (default namespace), only when [allowDefault] is `true`,
  ///    [namePrefix] is `null`, and no default namespace is declared on the
  ///    current scope or active in enclosing scopes.
  /// 3. The lowest unused `ns<N>` prefix across both the current scope and
  ///    active bindings in `_byPrefix` (preventing shadowing of outer `ns<N>`
  ///    prefixes or reuse of prefixes undeclared under `optimizeNamespaces`).
  ///
  /// Throws an [ArgumentError] if [uri] is the reserved `xmlns` namespace URI.
  NamespaceBinding autoDeclare(
    String? namePrefix,
    String uri, {
    required bool allowDefault,
  }) {
    if (uri == ns.xmlnsUri) {
      throw ArgumentError(
        'The "${ns.xmlnsUri}" namespace URI cannot be bound.',
      );
    }
    final scope = _scopes.last;
    String? autoPrefix;
    if (namePrefix != null &&
        namePrefix != ns.xml &&
        namePrefix != ns.xmlns &&
        (scope == null || !scope.containsKey(namePrefix)) &&
        _byPrefix[namePrefix]?.lastOrNull?.uri == null) {
      autoPrefix = namePrefix;
    } else if (allowDefault &&
        namePrefix == null &&
        (scope == null || !scope.containsKey(null)) &&
        _byPrefix[null]?.lastOrNull?.uri == null) {
      autoPrefix = null;
    } else {
      var counter = 0;
      while ((scope != null && scope.containsKey('ns$counter')) ||
          (_byPrefix['ns$counter']?.isNotEmpty ?? false)) {
        counter++;
      }
      autoPrefix = 'ns$counter';
    }
    final binding = NamespaceBinding(
      prefix: autoPrefix,
      uri: uri,
      attributeType: XmlAttributeType.DOUBLE_QUOTE,
      isAutoDeclared: true,
    );
    _addBinding(scope ?? (_scopes.last = {}), binding);
    return binding;
  }

  /// Looks up the active namespace binding for [prefix] (`null` for default).
  ///
  /// Returns the immutable built-in `xml` binding for `'xml'` so built-in
  /// `xml:*` attributes never mutate element state or allocate wrapper records.
  NamespaceBinding? lookupPrefix(String? prefix) {
    if (prefix == ns.xml) return _xmlBinding;
    if (_byPrefix.isEmpty) return null;
    return _byPrefix[prefix]?.lastOrNull;
  }

  /// Looks up the most recent unshadowed active binding for [uri].
  ///
  /// Checks the reserved `xml` URI first so user declarations can never shadow
  /// or hijack `http://www.w3.org/XML/1998/namespace`. Returns `null` if all
  /// active declarations for [uri] have been shadowed on an inner element.
  NamespaceBinding? lookupUri(String uri) {
    if (uri == ns.xmlUri) return _xmlBinding;
    if (_byUri.isEmpty) return null;
    final definitions = _byUri[uri];
    if (definitions == null || definitions.isEmpty) return null;
    if (_shadowedPrefixCount == 0) {
      return definitions.last;
    }
    // Walk backwards to skip bindings whose prefix was re-bound in a child
    // scope and pick the newest still-active alias if one exists.
    for (var i = definitions.length - 1; i >= 0; i--) {
      final binding = definitions[i];
      if (identical(_byPrefix[binding.prefix]?.lastOrNull, binding)) {
        return binding;
      }
    }
    return null;
  }

  // Records `binding` in `scope` and pushes non-redundant, non-`xml` bindings
  // onto `_byPrefix` and `_byUri` while maintaining `_shadowedPrefixCount`.
  void _addBinding(
    Map<String?, NamespaceBinding> scope,
    NamespaceBinding binding,
  ) {
    scope[binding.prefix] = binding;
    if (!binding.isRedundant && binding.prefix != ns.xml) {
      final prefixList = _byPrefix.putIfAbsent(binding.prefix, () => []);
      if (prefixList.isNotEmpty) {
        _shadowedPrefixCount++;
      }
      prefixList.add(binding);
      final uri = binding.uri;
      if (uri != null) {
        _byUri.putIfAbsent(uri, () => []).add(binding);
      }
    }
  }

  // Removes an unused auto-declared binding from `scope` and the lookup stacks.
  // Precondition: auto-declared bindings are always non-redundant, have a
  // non-null `uri`, are never `xml`, and live on the top of `_byPrefix[prefix]`.
  void _evict(Map<String?, NamespaceBinding> scope, NamespaceBinding binding) {
    scope.remove(binding.prefix);
    final prefixList = _byPrefix[binding.prefix]!;
    prefixList.removeLast();
    if (prefixList.isNotEmpty) {
      _shadowedPrefixCount--;
    }
    _byUri[binding.uri]!.remove(binding);
  }

  // Builds a clear conflict error without interpolating `null` as `"null"`.
  ArgumentError _alreadyBoundError(String? prefix) => prefix == null
      ? ArgumentError('The default namespace is already bound.')
      : ArgumentError('The namespace prefix "$prefix" is already bound.');
}
