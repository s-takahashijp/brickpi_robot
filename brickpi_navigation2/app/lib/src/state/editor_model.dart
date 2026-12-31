import 'dart:async';

import 'package:flutter/foundation.dart';

import '../api/robot_api.dart';
import '../generated/nav.pb.dart' as pb;
import 'messenger.dart';

/// The places and routes of one saved map while they are being edited.
///
/// Every change is stored on the server at once (`SavePlace`, `SaveRoute`,
/// ...), one call at a time and in order. When the server refuses a change,
/// its sentence is shown and the lists are loaded again, so the screen never
/// shows something the server does not have.
class EditorModel extends ChangeNotifier {
  EditorModel({required this.api, required this.mapName, required this.messenger});

  final RobotApi api;
  final String mapName;
  final Messenger messenger;

  /// The picture of the map; null until loaded.
  final ValueNotifier<pb.MapImage?> mapImage = ValueNotifier(null);

  List<pb.Place> _places = [];
  List<pb.Route> _routes = [];
  bool _loading = false;
  bool _loaded = false;
  String? _loadError;
  String? _selectedPlaceId;

  /// Id of the route being edited; empty for [_draft]; null for none.
  String? _selectedRouteId;
  pb.Route? _draft;
  int _pending = 0;
  int _drags = 0;
  bool _disposed = false;
  Future<void> _queue = Future<void>.value();

  List<pb.Place> get places => _places;
  List<pb.Route> get routes => _routes;
  bool get loading => _loading;
  bool get loaded => _loaded;

  /// Why loading failed (a sentence for the user), or null.
  String? get loadError => _loadError;

  /// Whether a change is on its way to the server.
  bool get saving => _pending > 0;

  String? get selectedPlaceId => _selectedPlaceId;
  pb.Place? get selectedPlace => placeById(_selectedPlaceId);

  pb.Place? placeById(String? id) {
    if (id == null) return null;
    for (final p in _places) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// A new route that is not stored yet (it has no stops).
  pb.Route? get draftRoute => _draft;

  /// The route being edited, or null.
  pb.Route? get selectedRoute {
    final id = _selectedRouteId;
    if (id == null) return null;
    if (id.isEmpty) return _draft;
    for (final r in _routes) {
      if (r.id == id) return r;
    }
    return null;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  // ---- loading --------------------------------------------------------------

  Future<void> load() async {
    if (_loading) return;
    _loading = true;
    _loadError = null;
    _notify();
    try {
      final results = await Future.wait<Object>([
        api.getMap(mapName),
        api.listPlaces(mapName),
        api.listRoutes(mapName),
      ]);
      if (_disposed) return;
      final map = results[0] as pb.MapImage;
      mapImage.value = map.width == 0 || map.height == 0 || map.png.isEmpty ? null : map;
      _places = (results[1] as pb.PlaceList).places.map((p) => p.deepCopy()).toList();
      _routes = (results[2] as pb.RouteList).routes.map((r) => r.deepCopy()).toList();
      _loaded = true;
    } on ApiException catch (e) {
      _loadError = '地図「$mapName」を読み込めませんでした。${e.userMessage}';
    } finally {
      _loading = false;
      _notify();
    }
  }

  Future<void> _reloadPlaces() async {
    try {
      final list = await api.listPlaces(mapName);
      if (_disposed) return;
      _setPlaces(list.places);
    } on ApiException {
      // The message of the failed change is already on screen.
    }
  }

  Future<void> _reloadRoutes() async {
    try {
      final list = await api.listRoutes(mapName);
      if (_disposed) return;
      _setRoutes(list.routes);
    } on ApiException {
      // See above.
    }
  }

  void _setPlaces(Iterable<pb.Place> places) {
    _places = places.map((p) => p.deepCopy()).toList();
    if (placeById(_selectedPlaceId) == null) _selectedPlaceId = null;
    _notify();
  }

  void _setRoutes(Iterable<pb.Route> routes) {
    _routes = routes.map((r) => r.deepCopy()).toList();
    final id = _selectedRouteId;
    if (id != null && id.isNotEmpty && !_routes.any((r) => r.id == id)) _selectedRouteId = null;
    _notify();
  }

  /// The live stream reported the places of a map (when the map is in use
  /// for navigation, also changes made on another device arrive this way).
  void applyServerPlaces(pb.PlaceList? list) {
    if (list == null || list.mapName != mapName || !_loaded || _pending > 0 || _drags > 0) return;
    _setPlaces(list.places);
  }

  void applyServerRoutes(pb.RouteList? list) {
    if (list == null || list.mapName != mapName || !_loaded || _pending > 0) return;
    _setRoutes(list.routes);
  }

  // ---- calls ----------------------------------------------------------------

  /// Runs [call] after all earlier ones have finished.
  Future<T> _inOrder<T>(Future<T> Function() call) {
    final result = _queue.then((_) => call());
    _queue = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  Future<T?> _send<T>(Future<T> Function() call, pb.Ack Function(T reply) ackOf) async {
    _pending++;
    _notify();
    try {
      final reply = await _inOrder(call);
      final ack = ackOf(reply);
      if (!ack.ok) {
        messenger.warning(ack.message.isEmpty ? '保存できませんでした' : ack.message);
        return null;
      }
      return reply;
    } on ApiException catch (e) {
      messenger.error(e.userMessage);
      return null;
    } finally {
      _pending--;
      _notify();
    }
  }

  // ---- places ---------------------------------------------------------------

  void selectPlace(String? id) {
    if (_selectedPlaceId == id) return;
    _selectedPlaceId = id;
    _notify();
  }

  /// A place was changed in place (while it is dragged): repaint.
  void touch() => _notify();

  /// Between these two, lists from the live stream are ignored.
  void beginDrag() => _drags++;
  void endDrag() {
    if (_drags > 0) _drags--;
  }

  /// A name that no place of this map has yet: [base], "base 2", "base 3", ...
  String freePlaceName(String base) {
    final taken = _places.map((p) => p.name).toSet();
    if (!taken.contains(base)) return base;
    for (var i = 2; ; i++) {
      if (!taken.contains('$base $i')) return '$base $i';
    }
  }

  /// Creates [draft] (without id) on the server and selects it.
  Future<pb.Place?> addPlace(pb.Place draft) async {
    final reply = await _send(() => api.savePlace(mapName, draft), (r) => r.ack);
    if (reply == null || _disposed) return null;
    if (!reply.hasPlace() || reply.place.id.isEmpty) {
      await _reloadPlaces();
      return null;
    }
    final stored = reply.place.deepCopy();
    _places = [..._places.where((p) => p.id != stored.id), stored];
    _selectedPlaceId = stored.id;
    _notify();
    return stored;
  }

  /// Stores [place] as it is now. On refusal the places are loaded again.
  Future<bool> commitPlace(pb.Place place) async {
    final sent = place.deepCopy();
    final reply = await _send(() => api.savePlace(mapName, sent), (r) => r.ack);
    if (_disposed) return false;
    if (reply == null) {
      await _reloadPlaces();
      return false;
    }
    if (reply.hasPlace()) {
      // Take what the server stored, unless the user has gone on meanwhile.
      final i = _places.indexWhere((p) => p.id == sent.id);
      if (i >= 0 && _places[i] == sent && _drags == 0) {
        _places[i] = reply.place.deepCopy();
        _notify();
      }
    }
    return true;
  }

  Future<bool> deletePlace(String id) async {
    final reply = await _send(() => api.deletePlace(mapName, id), (ack) => ack);
    if (_disposed) return false;
    if (reply == null) {
      await _reloadPlaces();
      return false;
    }
    _places = _places.where((p) => p.id != id).toList();
    if (_selectedPlaceId == id) _selectedPlaceId = null;
    _draft?.stops.removeWhere((s) => s.placeId == id);
    _notify();
    // Routes that went through the place have changed on the server.
    await _reloadRoutes();
    return true;
  }

  // ---- routes ---------------------------------------------------------------

  /// Chooses the route to edit (null: none). A new route that has not been
  /// stored yet is dropped when another one, or none, is chosen.
  void selectRoute(String? id) {
    if (id == null || id.isNotEmpty) _draft = null;
    _selectedRouteId = id;
    _notify();
  }

  /// Starts a new route. It is stored when its first stop is added.
  void startRoute(String name) {
    _draft = pb.Route(name: name);
    _selectedRouteId = '';
    _notify();
  }

  /// A name that no route of this map has yet.
  String freeRouteName(String base) {
    final taken = _routes.map((r) => r.name).toSet();
    if (!taken.contains(base)) return base;
    for (var i = 2; ; i++) {
      if (!taken.contains('$base $i')) return '$base $i';
    }
  }

  /// Stores the route being edited as it is now.
  Future<bool> _commitRoute() async {
    final route = selectedRoute;
    if (route == null) return false;
    if (route.id.isEmpty && route.stops.isEmpty) {
      _notify(); // a draft without stops stays local
      return true;
    }
    final sent = route.deepCopy();
    _notify();
    final reply = await _send(() => api.saveRoute(mapName, sent), (r) => r.ack);
    if (_disposed) return false;
    if (reply == null) {
      if (sent.id.isNotEmpty) await _reloadRoutes();
      return false;
    }
    if (sent.id.isEmpty) {
      // The draft has become a stored route.
      if (!reply.hasRoute() || reply.route.id.isEmpty) {
        _draft = null;
        _selectedRouteId = null;
        await _reloadRoutes();
        return true;
      }
      final stored = reply.route.deepCopy();
      _routes = [..._routes.where((r) => r.id != stored.id), stored];
      if (identical(_draft, route)) {
        _draft = null;
        _selectedRouteId = stored.id;
      }
      _notify();
    }
    return true;
  }

  Future<bool> addStop(String placeId) {
    final route = selectedRoute;
    if (route == null) return Future.value(false);
    route.stops.add(pb.RouteStop(placeId: placeId));
    return _commitRoute();
  }

  Future<bool> removeStop(int index) {
    final route = selectedRoute;
    if (route == null || index < 0 || index >= route.stops.length) return Future.value(false);
    route.stops.removeAt(index);
    return _commitRoute();
  }

  /// Moves the stop at [index] one step up ([delta] -1) or down (+1).
  Future<bool> moveStop(int index, int delta) {
    final route = selectedRoute;
    final target = index + delta;
    if (route == null || index < 0 || index >= route.stops.length || target < 0 || target >= route.stops.length) {
      return Future.value(false);
    }
    final stop = route.stops.removeAt(index);
    route.stops.insert(target, stop);
    return _commitRoute();
  }

  Future<bool> setWait(int index, double seconds) {
    final route = selectedRoute;
    if (route == null || index < 0 || index >= route.stops.length) return Future.value(false);
    route.stops[index].wait = seconds < 0 ? 0 : seconds;
    return _commitRoute();
  }

  Future<bool> renameRoute(String name) {
    final route = selectedRoute;
    if (route == null) return Future.value(false);
    route.name = name;
    return _commitRoute();
  }

  Future<bool> deleteSelectedRoute() async {
    final route = selectedRoute;
    if (route == null) return false;
    if (route.id.isEmpty) {
      _draft = null;
      _selectedRouteId = null;
      _notify();
      return true;
    }
    final id = route.id;
    final reply = await _send(() => api.deleteRoute(mapName, id), (ack) => ack);
    if (_disposed) return false;
    if (reply == null) {
      await _reloadRoutes();
      return false;
    }
    _routes = _routes.where((r) => r.id != id).toList();
    if (_selectedRouteId == id) _selectedRouteId = null;
    _notify();
    return true;
  }

  @override
  void dispose() {
    _disposed = true;
    mapImage.dispose();
    super.dispose();
  }
}
