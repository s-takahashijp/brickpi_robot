import 'package:flutter/foundation.dart';

import '../api/pb_ext.dart';
import '../generated/nav.pb.dart' as pb;
import 'robot_session.dart';

/// The live map that fits the server's current mode, or null.
///
/// The live stream delivers maps and status separately, so for a moment an
/// old map can still be around after the mode has changed. A map is only
/// shown when its content says it belongs to the mode:
///  * while a map is being made: the growing map (`building`),
///  * in navigation: the saved map named in `active_map`,
///  * otherwise: none.
pb.MapImage? mapForStatus(pb.SystemStatus status, pb.MapImage? map) {
  if (map == null) return null;
  if (status.isMapping) return map.building ? map : null;
  if (status.isNavigation) {
    return !map.building && map.name == status.activeMap ? map : null;
  }
  return null;
}

/// The places of the map in use (navigation only), otherwise none.
List<pb.Place> placesForStatus(pb.SystemStatus status, pb.PlaceList? list) {
  if (list == null || !status.isNavigation || list.mapName != status.activeMap) return const [];
  return list.places;
}

/// The routes of the map in use (navigation only), otherwise none.
List<pb.Route> routesForStatus(pb.SystemStatus status, pb.RouteList? list) {
  if (list == null || !status.isNavigation || list.mapName != status.activeMap) return const [];
  return list.routes;
}

/// [mapForStatus] of a session, as something widgets can listen to.
class ShownMap extends ChangeNotifier implements ValueListenable<pb.MapImage?> {
  ShownMap(this._session) {
    _session.status.addListener(_update);
    _session.mapImage.addListener(_update);
    _value = mapForStatus(_session.status.value, _session.mapImage.value);
  }

  final RobotSession _session;
  pb.MapImage? _value;

  @override
  pb.MapImage? get value => _value;

  void _update() {
    final next = mapForStatus(_session.status.value, _session.mapImage.value);
    if (identical(next, _value)) return;
    _value = next;
    notifyListeners();
  }

  @override
  void dispose() {
    _session.status.removeListener(_update);
    _session.mapImage.removeListener(_update);
    super.dispose();
  }
}
