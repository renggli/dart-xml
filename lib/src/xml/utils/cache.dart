/// Simple FIFO cache.
class XmlCache<K, V> {
  new(this._loader, this._maxSize);

  final V Function(K key) _loader;
  final int _maxSize;
  final Map<K, V> _values = {};

  V operator [](K key) {
    if (!_values.containsKey(key)) {
      final loaded = _loader(key);
      _values[key] = loaded;
      while (_values.length > _maxSize) {
        _values.remove(_values.keys.first);
      }
    }
    return _values[key]!;
  }
}
