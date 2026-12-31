import '../generated/nav.pb.dart' as pb;

/// Everything the screens ask of the navigation server.
///
/// It mirrors `brickpi.nav.v1.RobotService` (proto/brickpi_nav_api/nav.proto)
/// one to one and uses the generated messages as its data types, so the proto
/// file stays the single description of units, frames and call semantics.
///
/// Two implementations exist:
///  * `GrpcRobotApi` talks to the real server (gRPC-Web in the browser),
///  * `FakeRobotApi` simulates a robot in a small room (demo mode and tests).
///
/// Calls that change something return an [pb.Ack]. `ok == false` is a normal
/// answer and `message` is meant to be shown to the user as it is. A call
/// throws an [ApiException] only when the server could not be reached or
/// answered with a gRPC error.
abstract interface class RobotApi {
  /// The live stream: status, pose, lidar points, map, navigation status,
  /// places, routes and notices. The first events describe the current state.
  /// The stream ends (or fails) when the connection is lost; the caller
  /// subscribes again.
  Stream<pb.Event> subscribe({double scanRate = 0, double poseRate = 0});

  Future<pb.SystemStatus> getStatus();

  // ---- connection to the robot ----
  /// How far the connection from the server to the robot reaches: the
  /// robot's computer, its programs, the sensor data, the devices on it.
  Future<pb.RobotLink> getRobotLink();

  /// Starts the robot's programs, or stops and starts them again. It can take
  /// about 40 seconds until data arrives again.
  Future<pb.Ack> restartRobot();

  // ---- manual driving ----
  Future<pb.DriveReply> drive({required double linear, required double angular, required double speedScale});
  Future<pb.Ack> stop();

  // ---- mode ----
  Future<pb.Ack> startMapping({String recording = '', double replayRate = 0});
  Future<pb.Ack> finishMapping(String mapName);
  Future<pb.Ack> startNavigation(String mapName);
  Future<pb.Ack> goIdle();

  // ---- maps ----
  Future<List<pb.MapInfo>> listMaps();
  Future<pb.MapImage> getMap(String mapName);
  Future<pb.Ack> renameMap(String mapName, String newName);
  Future<pb.Ack> deleteMap(String mapName);

  /// Replaces the picture of a saved map by one cleaned up by hand. [grey]
  /// has one byte per pixel, top row first, with only the values 0 (wall),
  /// 254 (free floor) and 205 (not seen); [width] and [height] must be the
  /// map's own size. Refused while the map is in use for navigation.
  Future<pb.Ack> saveMapImage(String mapName, int width, int height, List<int> grey);

  /// Brings back the picture of a saved map as it was mapped. Refused when
  /// the map was never changed (see `MapInfo.edited`).
  Future<pb.Ack> restoreMap(String mapName);

  // ---- places ----
  Future<pb.PlaceList> listPlaces(String mapName);
  Future<pb.SavePlaceReply> savePlace(String mapName, pb.Place place);
  Future<pb.Ack> deletePlace(String mapName, String placeId);

  // ---- routes ----
  Future<pb.RouteList> listRoutes(String mapName);
  Future<pb.SaveRouteReply> saveRoute(String mapName, pb.Route route);
  Future<pb.Ack> deleteRoute(String mapName, String routeId);

  // ---- autonomous navigation ----
  Future<pb.Ack> setInitialPose(pb.Pose2D pose);
  Future<pb.Ack> goToPlace(String placeId);
  Future<pb.Ack> goToPose(pb.Pose2D pose, {bool ignoreYaw = false});
  Future<pb.Ack> followRoute(String routeId, {bool loop = false});
  Future<pb.Ack> returnToCharger();
  Future<pb.Ack> cancelNavigation();

  // ---- recordings ----
  Future<List<pb.RecordingInfo>> listRecordings();
  Future<pb.Ack> startRecording({String name = ''});
  Future<pb.Ack> stopRecording();
  Future<pb.Ack> deleteRecording(String name);

  /// Releases the connection. No call may be made afterwards.
  Future<void> close();
}

/// Why a call did not get an answer.
enum ApiFailure {
  /// The server could not be reached (network down, server not running).
  unreachable,

  /// The server did not answer in time.
  timeout,

  /// The server answered with an error (a bug on one of the two sides).
  server,

  /// The server answered with a "no" of its own that came as an error and
  /// not inside the reply (for example: the map asked for does not exist,
  /// or too many screens are open). `detail` is the server's sentence.
  refused,
}

/// A call to the server failed without a regular answer.
class ApiException implements Exception {
  const ApiException(this.failure, [this.detail = '']);

  final ApiFailure failure;

  /// For [ApiFailure.refused] the server's own sentence, which is shown as
  /// it is. Otherwise a technical detail, not the main text for the user.
  final String detail;

  /// A sentence for the user.
  String get userMessage => switch (failure) {
    ApiFailure.unreachable => 'サーバーに接続できません',
    ApiFailure.timeout => 'サーバーから返事がありません。少し待ってからもう一度お試しください',
    ApiFailure.server => detail.isEmpty ? 'サーバーでエラーが起きました' : 'サーバーでエラーが起きました($detail)',
    ApiFailure.refused => detail.isEmpty ? 'いまはできません' : detail,
  };

  @override
  String toString() => 'ApiException(${failure.name}, $detail)';
}
