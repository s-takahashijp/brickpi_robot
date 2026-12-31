/// A few strings that stay when the page is reloaded or the browser is
/// closed (`localStorage`). Outside a browser (tests) they live in memory.
library;

import 'local_store_memory.dart' if (dart.library.js_interop) 'local_store_web.dart' as impl;
import 'session_store.dart';

/// Used instead of the platform's store when set (tests: one store for
/// several starts of the app stands for a page that is reloaded).
SessionStore? debugLocalStoreOverride;

/// The lasting store of this platform. It has the same shape as the store
/// of the browser tab ([SessionStore]): read and write strings by key.
SessionStore platformLocalStore() => debugLocalStoreOverride ?? impl.createLocalStore();
