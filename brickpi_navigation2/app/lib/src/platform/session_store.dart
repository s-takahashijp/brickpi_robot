/// A few strings that live as long as the browser tab (`sessionStorage`).
/// Outside a browser (tests) they live in memory.
library;

import 'session_store_memory.dart' if (dart.library.js_interop) 'session_store_web.dart' as impl;

abstract interface class SessionStore {
  String? read(String key);

  /// Stores [value]; null removes the entry.
  void write(String key, String? value);
}

/// The store of this platform.
SessionStore platformSessionStore() => impl.createSessionStore();

/// A store that forgets everything when it is thrown away.
class MemorySessionStore implements SessionStore {
  final Map<String, String> _values = {};

  @override
  String? read(String key) => _values[key];

  @override
  void write(String key, String? value) {
    if (value == null) {
      _values.remove(key);
    } else {
      _values[key] = value;
    }
  }
}
