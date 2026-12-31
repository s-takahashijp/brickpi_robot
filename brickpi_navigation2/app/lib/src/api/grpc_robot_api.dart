import 'dart:async';

import 'package:grpc/grpc_or_grpcweb.dart' show CallOptions, GrpcError, StatusCode;
import 'package:grpc/service_api.dart' show ClientChannel;

import '../generated/nav.pbgrpc.dart' as pb;
import 'polled_stream.dart';
import 'robot_api.dart';

/// [RobotApi] over gRPC. In the browser [channel] is a gRPC-Web channel
/// (see `channel_factory.dart`).
class GrpcRobotApi implements RobotApi {
  GrpcRobotApi(ClientChannel channel) : _channel = channel, _client = pb.RobotServiceClient(channel);

  final ClientChannel _channel;
  final pb.RobotServiceClient _client;

  /// Ordinary calls answer at once.
  static final _quick = CallOptions(timeout: const Duration(seconds: 10));

  /// Drive commands are only useful when fresh.
  static final _drive = CallOptions(timeout: const Duration(seconds: 1));

  /// A stop that hangs is given up quickly so that it can be sent again.
  static final _stop = CallOptions(timeout: const Duration(seconds: 3));

  /// Calls that may have to wait for programs to start, stop or write files.
  static final _slow = CallOptions(timeout: const Duration(seconds: 60));

  static final _empty = pb.Empty();

  Future<T> _call<T>(Future<T> Function() f) async {
    try {
      return await f();
    } on GrpcError catch (e) {
      throw toApiException(e);
    }
  }

  @override
  Stream<pb.Event> subscribe({double scanRate = 0, double poseRate = 0}) {
    final request = pb.SubscribeRequest(scanRate: scanRate, poseRate: poseRate);
    return polledStream<pb.Event>(
      open: (id) => _client.subscribe(request, options: CallOptions(metadata: {'x-stream-poll': id})),
    ).handleError((Object e) {
      throw e is GrpcError ? toApiException(e) : e;
    });
  }

  @override
  Future<pb.SystemStatus> getStatus() => _call(() => _client.getStatus(_empty, options: _quick));

  @override
  Future<pb.RobotLink> getRobotLink() => _call(() => _client.getRobotLink(_empty, options: _quick));

  @override
  Future<pb.Ack> restartRobot() => _call(() => _client.restartRobot(_empty, options: _slow));

  @override
  Future<pb.DriveReply> drive({required double linear, required double angular, required double speedScale}) => _call(
    () => _client.drive(
      pb.DriveCommand(linear: linear, angular: angular, speedScale: speedScale),
      options: _drive,
    ),
  );

  @override
  Future<pb.Ack> stop() => _call(() => _client.stop(_empty, options: _stop));

  @override
  Future<pb.Ack> startMapping({String recording = '', double replayRate = 0}) => _call(
    () => _client.startMapping(
      pb.StartMappingRequest(recording: recording, replayRate: replayRate),
      options: _slow,
    ),
  );

  @override
  Future<pb.Ack> finishMapping(String mapName) =>
      _call(() => _client.finishMapping(pb.FinishMappingRequest(mapName: mapName), options: _slow));

  @override
  Future<pb.Ack> startNavigation(String mapName) =>
      _call(() => _client.startNavigation(pb.StartNavigationRequest(mapName: mapName), options: _slow));

  @override
  Future<pb.Ack> goIdle() => _call(() => _client.goIdle(_empty, options: _slow));

  @override
  Future<List<pb.MapInfo>> listMaps() async => (await _call(() => _client.listMaps(_empty, options: _quick))).maps;

  @override
  Future<pb.MapImage> getMap(String mapName) =>
      _call(() => _client.getMap(pb.MapRequest(mapName: mapName), options: _quick));

  @override
  Future<pb.Ack> renameMap(String mapName, String newName) => _call(
    () => _client.renameMap(
      pb.RenameMapRequest(mapName: mapName, newName: newName),
      options: _quick,
    ),
  );

  @override
  Future<pb.Ack> deleteMap(String mapName) =>
      _call(() => _client.deleteMap(pb.MapRequest(mapName: mapName), options: _quick));

  @override
  Future<pb.Ack> saveMapImage(String mapName, int width, int height, List<int> grey) => _call(
    () => _client.saveMapImage(
      pb.SaveMapImageRequest(mapName: mapName, width: width, height: height, grey: grey),
      options: _slow,
    ),
  );

  @override
  Future<pb.Ack> restoreMap(String mapName) =>
      _call(() => _client.restoreMap(pb.MapRequest(mapName: mapName), options: _slow));

  @override
  Future<pb.PlaceList> listPlaces(String mapName) =>
      _call(() => _client.listPlaces(pb.MapRequest(mapName: mapName), options: _quick));

  @override
  Future<pb.SavePlaceReply> savePlace(String mapName, pb.Place place) => _call(
    () => _client.savePlace(
      pb.SavePlaceRequest(mapName: mapName, place: place),
      options: _quick,
    ),
  );

  @override
  Future<pb.Ack> deletePlace(String mapName, String placeId) => _call(
    () => _client.deletePlace(
      pb.PlaceRef(mapName: mapName, placeId: placeId),
      options: _quick,
    ),
  );

  @override
  Future<pb.RouteList> listRoutes(String mapName) =>
      _call(() => _client.listRoutes(pb.MapRequest(mapName: mapName), options: _quick));

  @override
  Future<pb.SaveRouteReply> saveRoute(String mapName, pb.Route route) => _call(
    () => _client.saveRoute(
      pb.SaveRouteRequest(mapName: mapName, route: route),
      options: _quick,
    ),
  );

  @override
  Future<pb.Ack> deleteRoute(String mapName, String routeId) => _call(
    () => _client.deleteRoute(
      pb.RouteRef(mapName: mapName, routeId: routeId),
      options: _quick,
    ),
  );

  @override
  Future<pb.Ack> setInitialPose(pb.Pose2D pose) => _call(() => _client.setInitialPose(pose, options: _quick));

  @override
  Future<pb.Ack> goToPlace(String placeId) =>
      _call(() => _client.goTo(pb.GoToRequest(placeId: placeId), options: _quick));

  @override
  Future<pb.Ack> goToPose(pb.Pose2D pose, {bool ignoreYaw = false}) => _call(
    () => _client.goTo(
      pb.GoToRequest(pose: pose, ignoreYaw: ignoreYaw),
      options: _quick,
    ),
  );

  @override
  Future<pb.Ack> followRoute(String routeId, {bool loop = false}) => _call(
    () => _client.followRoute(
      pb.FollowRouteRequest(routeId: routeId, loop: loop),
      options: _quick,
    ),
  );

  @override
  Future<pb.Ack> returnToCharger() => _call(() => _client.returnToCharger(_empty, options: _quick));

  @override
  Future<pb.Ack> cancelNavigation() => _call(() => _client.cancelNavigation(_empty, options: _quick));

  @override
  Future<List<pb.RecordingInfo>> listRecordings() async =>
      (await _call(() => _client.listRecordings(_empty, options: _quick))).recordings;

  @override
  Future<pb.Ack> startRecording({String name = ''}) =>
      _call(() => _client.startRecording(pb.StartRecordingRequest(name: name), options: _quick));

  @override
  Future<pb.Ack> stopRecording() => _call(() => _client.stopRecording(_empty, options: _slow));

  @override
  Future<pb.Ack> deleteRecording(String name) =>
      _call(() => _client.deleteRecording(pb.RecordingRef(name: name), options: _quick));

  @override
  Future<void> close() => _channel.terminate();
}

/// Translates a gRPC error into what the screens show.
ApiException toApiException(GrpcError e) {
  final message = e.message ?? '';
  switch (e.code) {
    case StatusCode.unavailable:
      return ApiException(ApiFailure.unreachable, message);
    case StatusCode.deadlineExceeded:
      return ApiException(ApiFailure.timeout, message);
    case StatusCode.unknown:
      // What the browser reports when the request never reached a server
      // (connection refused, network down, blocked by CORS).
      if (message.contains('without a status') || message.contains('status is unknown')) {
        return ApiException(ApiFailure.unreachable, message);
      }
    // Codes a server chooses on purpose, with a sentence for the user (the
    // navigation server: "this map does not exist", "too many screens").
    case StatusCode.notFound ||
        StatusCode.resourceExhausted ||
        StatusCode.failedPrecondition ||
        StatusCode.invalidArgument ||
        StatusCode.alreadyExists ||
        StatusCode.permissionDenied ||
        StatusCode.aborted ||
        StatusCode.outOfRange:
      if (message.trim().isNotEmpty) return ApiException(ApiFailure.refused, message.trim());
  }
  return ApiException(ApiFailure.server, message.isEmpty ? e.codeName : '${e.codeName}: $message');
}
