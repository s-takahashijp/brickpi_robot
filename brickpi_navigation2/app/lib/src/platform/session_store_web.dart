import 'package:web/web.dart' as web;

import 'session_store.dart';

SessionStore createSessionStore() => _BrowserSessionStore();

class _BrowserSessionStore implements SessionStore {
  // The browser may refuse access to the storage (private mode, blocked
  // cookies); the override then simply lasts until the page is closed.
  final MemorySessionStore _fallback = MemorySessionStore();

  @override
  String? read(String key) {
    try {
      return web.window.sessionStorage.getItem(key) ?? _fallback.read(key);
    } catch (_) {
      return _fallback.read(key);
    }
  }

  @override
  void write(String key, String? value) {
    _fallback.write(key, value);
    try {
      if (value == null) {
        web.window.sessionStorage.removeItem(key);
      } else {
        web.window.sessionStorage.setItem(key, value);
      }
    } catch (_) {
      // Kept in memory only.
    }
  }
}
