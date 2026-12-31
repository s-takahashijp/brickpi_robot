import 'package:flutter/foundation.dart';

import '../api/robot_api.dart';

/// A list fetched from the server (maps, recordings) that several screens
/// show. [refresh] loads it again; the old content stays visible meanwhile.
class ListStore<T> extends ChangeNotifier {
  ListStore(this._load);

  final Future<List<T>> Function() _load;

  List<T> _items = const [];
  bool _loading = false;
  bool _loaded = false;
  String? _error;
  int _generation = 0;
  bool _disposed = false;

  List<T> get items => _items;

  /// A request is under way.
  bool get loading => _loading;

  /// At least one request has succeeded.
  bool get loaded => _loaded;

  /// Why the last request failed (a sentence for the user), or null.
  String? get error => _error;

  Future<void> refresh() async {
    if (_disposed) return;
    final generation = ++_generation;
    _loading = true;
    notifyListeners();
    try {
      final result = await _load();
      if (_disposed || generation != _generation) return;
      _items = List.unmodifiable(result);
      _loaded = true;
      _error = null;
    } on ApiException catch (e) {
      if (_disposed || generation != _generation) return;
      _error = e.userMessage;
    } finally {
      if (!_disposed && generation == _generation) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
