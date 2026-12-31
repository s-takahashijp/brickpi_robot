import 'package:brickpi_nav_app/src/api/robot_api.dart';
import 'package:brickpi_nav_app/src/generated/nav.pb.dart' as pb;

/// One call the app made.
class ApiCall {
  ApiCall(this.name, [this.args = const []]);

  final String name;
  final List<Object?> args;

  @override
  String toString() => '$name(${args.join(', ')})';
}

/// Passes every call on to [inner] and notes it, so that a test can check
/// what the app asked the server for.
class SpyApi implements RobotApi {
  SpyApi(this.inner);

  final RobotApi inner;
  final List<ApiCall> calls = [];

  /// The calls named [name], in the order they were made.
  List<ApiCall> of(String name) => calls.where((c) => c.name == name).toList();

  /// Everything except the stream of `Drive` commands.
  List<String> get namesWithoutDrive => [
    for (final c in calls)
      if (c.name != 'drive') c.name,
  ];

  T _note<T>(String name, List<Object?> args, T result) {
    calls.add(ApiCall(name, args));
    return result;
  }

  @override
  Stream<pb.Event> subscribe({double scanRate = 0, double poseRate = 0}) =>
      _note('subscribe', const [], inner.subscribe(scanRate: scanRate, poseRate: poseRate));

  @override
  Future<pb.SystemStatus> getStatus() => _note('getStatus', const [], inner.getStatus());

  @override
  Future<pb.RobotLink> getRobotLink() => _note('getRobotLink', const [], inner.getRobotLink());

  @override
  Future<pb.Ack> restartRobot() => _note('restartRobot', const [], inner.restartRobot());

  @override
  Future<pb.DriveReply> drive({required double linear, required double angular, required double speedScale}) => _note(
    'drive',
    [linear, angular, speedScale],
    inner.drive(linear: linear, angular: angular, speedScale: speedScale),
  );

  @override
  Future<pb.Ack> stop() => _note('stop', const [], inner.stop());

  @override
  Future<pb.Ack> startMapping({String recording = '', double replayRate = 0}) =>
      _note('startMapping', [recording], inner.startMapping(recording: recording, replayRate: replayRate));

  @override
  Future<pb.Ack> finishMapping(String mapName) => _note('finishMapping', [mapName], inner.finishMapping(mapName));

  @override
  Future<pb.Ack> startNavigation(String mapName) => _note('startNavigation', [mapName], inner.startNavigation(mapName));

  @override
  Future<pb.Ack> goIdle() => _note('goIdle', const [], inner.goIdle());

  @override
  Future<List<pb.MapInfo>> listMaps() => _note('listMaps', const [], inner.listMaps());

  @override
  Future<pb.MapImage> getMap(String mapName) => _note('getMap', [mapName], inner.getMap(mapName));

  @override
  Future<pb.Ack> renameMap(String mapName, String newName) =>
      _note('renameMap', [mapName, newName], inner.renameMap(mapName, newName));

  @override
  Future<pb.Ack> deleteMap(String mapName) => _note('deleteMap', [mapName], inner.deleteMap(mapName));

  @override
  Future<pb.Ack> saveMapImage(String mapName, int width, int height, List<int> grey) => _note('saveMapImage', [
    mapName,
    width,
    height,
    List<int>.of(grey),
  ], inner.saveMapImage(mapName, width, height, grey));

  @override
  Future<pb.Ack> restoreMap(String mapName) => _note('restoreMap', [mapName], inner.restoreMap(mapName));

  @override
  Future<pb.PlaceList> listPlaces(String mapName) => _note('listPlaces', [mapName], inner.listPlaces(mapName));

  @override
  Future<pb.SavePlaceReply> savePlace(String mapName, pb.Place place) =>
      _note('savePlace', [mapName, place.deepCopy()], inner.savePlace(mapName, place));

  @override
  Future<pb.Ack> deletePlace(String mapName, String placeId) =>
      _note('deletePlace', [mapName, placeId], inner.deletePlace(mapName, placeId));

  @override
  Future<pb.RouteList> listRoutes(String mapName) => _note('listRoutes', [mapName], inner.listRoutes(mapName));

  @override
  Future<pb.SaveRouteReply> saveRoute(String mapName, pb.Route route) =>
      _note('saveRoute', [mapName, route.deepCopy()], inner.saveRoute(mapName, route));

  @override
  Future<pb.Ack> deleteRoute(String mapName, String routeId) =>
      _note('deleteRoute', [mapName, routeId], inner.deleteRoute(mapName, routeId));

  @override
  Future<pb.Ack> setInitialPose(pb.Pose2D pose) =>
      _note('setInitialPose', [pose.deepCopy()], inner.setInitialPose(pose));

  @override
  Future<pb.Ack> goToPlace(String placeId) => _note('goToPlace', [placeId], inner.goToPlace(placeId));

  @override
  Future<pb.Ack> goToPose(pb.Pose2D pose, {bool ignoreYaw = false}) =>
      _note('goToPose', [pose.deepCopy(), ignoreYaw], inner.goToPose(pose, ignoreYaw: ignoreYaw));

  @override
  Future<pb.Ack> followRoute(String routeId, {bool loop = false}) =>
      _note('followRoute', [routeId, loop], inner.followRoute(routeId, loop: loop));

  @override
  Future<pb.Ack> returnToCharger() => _note('returnToCharger', const [], inner.returnToCharger());

  @override
  Future<pb.Ack> cancelNavigation() => _note('cancelNavigation', const [], inner.cancelNavigation());

  @override
  Future<List<pb.RecordingInfo>> listRecordings() => _note('listRecordings', const [], inner.listRecordings());

  @override
  Future<pb.Ack> startRecording({String name = ''}) =>
      _note('startRecording', [name], inner.startRecording(name: name));

  @override
  Future<pb.Ack> stopRecording() => _note('stopRecording', const [], inner.stopRecording());

  @override
  Future<pb.Ack> deleteRecording(String name) => _note('deleteRecording', [name], inner.deleteRecording(name));

  @override
  Future<void> close() => inner.close();
}
