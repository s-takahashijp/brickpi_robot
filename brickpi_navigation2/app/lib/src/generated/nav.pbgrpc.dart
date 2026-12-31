// This is a generated file - do not edit.
//
// Generated from nav.proto.

// @dart = 3.3

// ignore_for_file: annotate_overrides, camel_case_types, comment_references
// ignore_for_file: constant_identifier_names
// ignore_for_file: curly_braces_in_flow_control_structures
// ignore_for_file: deprecated_member_use_from_same_package, library_prefixes
// ignore_for_file: non_constant_identifier_names, prefer_relative_imports

import 'dart:async' as $async;
import 'dart:core' as $core;

import 'package:grpc/service_api.dart' as $grpc;
import 'package:protobuf/protobuf.dart' as $pb;

import 'nav.pb.dart' as $0;

export 'nav.pb.dart';

@$pb.GrpcServiceName('brickpi.nav.v1.RobotService')
class RobotServiceClient extends $grpc.Client {
  /// The hostname for this service.
  static const $core.String defaultHost = '';

  /// OAuth scopes needed for the client.
  static const $core.List<$core.String> oauthScopes = [
    '',
  ];

  RobotServiceClient(super.channel, {super.options, super.interceptors});

  /// ---- live view -------------------------------------------------------------------------------
  /// One stream carries everything a screen shows. The first messages are the current status, map,
  /// places and routes; after that only changes are sent. Reconnect when it ends.
  $grpc.ResponseStream<$0.Event> subscribe(
    $0.SubscribeRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createStreamingCall(
        _$subscribe, $async.Stream.fromIterable([request]),
        options: options);
  }

  $grpc.ResponseFuture<$0.SystemStatus> getStatus(
    $0.Empty request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$getStatus, request, options: options);
  }

  /// The connection to the robot's computer and the programs on it.
  $grpc.ResponseFuture<$0.RobotLink> getRobotLink(
    $0.Empty request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$getRobotLink, request, options: options);
  }

  $grpc.ResponseFuture<$0.Ack> restartRobot(
    $0.Empty request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$restartRobot, request, options: options);
  }

  /// ---- manual driving --------------------------------------------------------------------------
  /// Send about 10 times a second while the stick is held. The robot stops by itself 0.4 s after the
  /// last call. A Drive call during autonomous navigation cancels the navigation first.
  $grpc.ResponseFuture<$0.DriveReply> drive(
    $0.DriveCommand request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$drive, request, options: options);
  }

  /// Stop now: zero speed and cancel any navigation. Always allowed.
  $grpc.ResponseFuture<$0.Ack> stop(
    $0.Empty request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$stop, request, options: options);
  }

  /// ---- mode ------------------------------------------------------------------------------------
  /// Switching takes several seconds; progress is reported in SystemStatus (mode, mode_ready).
  $grpc.ResponseFuture<$0.Ack> startMapping(
    $0.StartMappingRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$startMapping, request, options: options);
  }

  $grpc.ResponseFuture<$0.Ack> finishMapping(
    $0.FinishMappingRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$finishMapping, request, options: options);
  }

  $grpc.ResponseFuture<$0.Ack> startNavigation(
    $0.StartNavigationRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$startNavigation, request, options: options);
  }

  $grpc.ResponseFuture<$0.Ack> goIdle(
    $0.Empty request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$goIdle, request, options: options);
  }

  /// ---- maps ------------------------------------------------------------------------------------
  $grpc.ResponseFuture<$0.MapList> listMaps(
    $0.Empty request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$listMaps, request, options: options);
  }

  $grpc.ResponseFuture<$0.MapImage> getMap(
    $0.MapRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$getMap, request, options: options);
  }

  $grpc.ResponseFuture<$0.Ack> renameMap(
    $0.RenameMapRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$renameMap, request, options: options);
  }

  $grpc.ResponseFuture<$0.Ack> deleteMap(
    $0.MapRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$deleteMap, request, options: options);
  }

  $grpc.ResponseFuture<$0.Ack> saveMapImage(
    $0.SaveMapImageRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$saveMapImage, request, options: options);
  }

  $grpc.ResponseFuture<$0.Ack> restoreMap(
    $0.MapRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$restoreMap, request, options: options);
  }

  /// ---- places: furniture, waypoints, charger, no-go areas (stored per map) ---------------------
  $grpc.ResponseFuture<$0.PlaceList> listPlaces(
    $0.MapRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$listPlaces, request, options: options);
  }

  $grpc.ResponseFuture<$0.SavePlaceReply> savePlace(
    $0.SavePlaceRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$savePlace, request, options: options);
  }

  $grpc.ResponseFuture<$0.Ack> deletePlace(
    $0.PlaceRef request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$deletePlace, request, options: options);
  }

  /// ---- routes: ordered waypoints (stored per map) ----------------------------------------------
  $grpc.ResponseFuture<$0.RouteList> listRoutes(
    $0.MapRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$listRoutes, request, options: options);
  }

  $grpc.ResponseFuture<$0.SaveRouteReply> saveRoute(
    $0.SaveRouteRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$saveRoute, request, options: options);
  }

  $grpc.ResponseFuture<$0.Ack> deleteRoute(
    $0.RouteRef request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$deleteRoute, request, options: options);
  }

  /// ---- autonomous navigation (MODE_NAVIGATION only) --------------------------------------------
  $grpc.ResponseFuture<$0.Ack> setInitialPose(
    $0.Pose2D request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$setInitialPose, request, options: options);
  }

  $grpc.ResponseFuture<$0.Ack> goTo(
    $0.GoToRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$goTo, request, options: options);
  }

  $grpc.ResponseFuture<$0.Ack> followRoute(
    $0.FollowRouteRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$followRoute, request, options: options);
  }

  $grpc.ResponseFuture<$0.Ack> returnToCharger(
    $0.Empty request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$returnToCharger, request, options: options);
  }

  $grpc.ResponseFuture<$0.Ack> cancelNavigation(
    $0.Empty request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$cancelNavigation, request, options: options);
  }

  /// ---- recordings (rosbag) ---------------------------------------------------------------------
  $grpc.ResponseFuture<$0.RecordingList> listRecordings(
    $0.Empty request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$listRecordings, request, options: options);
  }

  $grpc.ResponseFuture<$0.Ack> startRecording(
    $0.StartRecordingRequest request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$startRecording, request, options: options);
  }

  $grpc.ResponseFuture<$0.Ack> stopRecording(
    $0.Empty request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$stopRecording, request, options: options);
  }

  $grpc.ResponseFuture<$0.Ack> deleteRecording(
    $0.RecordingRef request, {
    $grpc.CallOptions? options,
  }) {
    return $createUnaryCall(_$deleteRecording, request, options: options);
  }

  // method descriptors

  static final _$subscribe = $grpc.ClientMethod<$0.SubscribeRequest, $0.Event>(
      '/brickpi.nav.v1.RobotService/Subscribe',
      ($0.SubscribeRequest value) => value.writeToBuffer(),
      $0.Event.fromBuffer);
  static final _$getStatus = $grpc.ClientMethod<$0.Empty, $0.SystemStatus>(
      '/brickpi.nav.v1.RobotService/GetStatus',
      ($0.Empty value) => value.writeToBuffer(),
      $0.SystemStatus.fromBuffer);
  static final _$getRobotLink = $grpc.ClientMethod<$0.Empty, $0.RobotLink>(
      '/brickpi.nav.v1.RobotService/GetRobotLink',
      ($0.Empty value) => value.writeToBuffer(),
      $0.RobotLink.fromBuffer);
  static final _$restartRobot = $grpc.ClientMethod<$0.Empty, $0.Ack>(
      '/brickpi.nav.v1.RobotService/RestartRobot',
      ($0.Empty value) => value.writeToBuffer(),
      $0.Ack.fromBuffer);
  static final _$drive = $grpc.ClientMethod<$0.DriveCommand, $0.DriveReply>(
      '/brickpi.nav.v1.RobotService/Drive',
      ($0.DriveCommand value) => value.writeToBuffer(),
      $0.DriveReply.fromBuffer);
  static final _$stop = $grpc.ClientMethod<$0.Empty, $0.Ack>(
      '/brickpi.nav.v1.RobotService/Stop',
      ($0.Empty value) => value.writeToBuffer(),
      $0.Ack.fromBuffer);
  static final _$startMapping =
      $grpc.ClientMethod<$0.StartMappingRequest, $0.Ack>(
          '/brickpi.nav.v1.RobotService/StartMapping',
          ($0.StartMappingRequest value) => value.writeToBuffer(),
          $0.Ack.fromBuffer);
  static final _$finishMapping =
      $grpc.ClientMethod<$0.FinishMappingRequest, $0.Ack>(
          '/brickpi.nav.v1.RobotService/FinishMapping',
          ($0.FinishMappingRequest value) => value.writeToBuffer(),
          $0.Ack.fromBuffer);
  static final _$startNavigation =
      $grpc.ClientMethod<$0.StartNavigationRequest, $0.Ack>(
          '/brickpi.nav.v1.RobotService/StartNavigation',
          ($0.StartNavigationRequest value) => value.writeToBuffer(),
          $0.Ack.fromBuffer);
  static final _$goIdle = $grpc.ClientMethod<$0.Empty, $0.Ack>(
      '/brickpi.nav.v1.RobotService/GoIdle',
      ($0.Empty value) => value.writeToBuffer(),
      $0.Ack.fromBuffer);
  static final _$listMaps = $grpc.ClientMethod<$0.Empty, $0.MapList>(
      '/brickpi.nav.v1.RobotService/ListMaps',
      ($0.Empty value) => value.writeToBuffer(),
      $0.MapList.fromBuffer);
  static final _$getMap = $grpc.ClientMethod<$0.MapRequest, $0.MapImage>(
      '/brickpi.nav.v1.RobotService/GetMap',
      ($0.MapRequest value) => value.writeToBuffer(),
      $0.MapImage.fromBuffer);
  static final _$renameMap = $grpc.ClientMethod<$0.RenameMapRequest, $0.Ack>(
      '/brickpi.nav.v1.RobotService/RenameMap',
      ($0.RenameMapRequest value) => value.writeToBuffer(),
      $0.Ack.fromBuffer);
  static final _$deleteMap = $grpc.ClientMethod<$0.MapRequest, $0.Ack>(
      '/brickpi.nav.v1.RobotService/DeleteMap',
      ($0.MapRequest value) => value.writeToBuffer(),
      $0.Ack.fromBuffer);
  static final _$saveMapImage =
      $grpc.ClientMethod<$0.SaveMapImageRequest, $0.Ack>(
          '/brickpi.nav.v1.RobotService/SaveMapImage',
          ($0.SaveMapImageRequest value) => value.writeToBuffer(),
          $0.Ack.fromBuffer);
  static final _$restoreMap = $grpc.ClientMethod<$0.MapRequest, $0.Ack>(
      '/brickpi.nav.v1.RobotService/RestoreMap',
      ($0.MapRequest value) => value.writeToBuffer(),
      $0.Ack.fromBuffer);
  static final _$listPlaces = $grpc.ClientMethod<$0.MapRequest, $0.PlaceList>(
      '/brickpi.nav.v1.RobotService/ListPlaces',
      ($0.MapRequest value) => value.writeToBuffer(),
      $0.PlaceList.fromBuffer);
  static final _$savePlace =
      $grpc.ClientMethod<$0.SavePlaceRequest, $0.SavePlaceReply>(
          '/brickpi.nav.v1.RobotService/SavePlace',
          ($0.SavePlaceRequest value) => value.writeToBuffer(),
          $0.SavePlaceReply.fromBuffer);
  static final _$deletePlace = $grpc.ClientMethod<$0.PlaceRef, $0.Ack>(
      '/brickpi.nav.v1.RobotService/DeletePlace',
      ($0.PlaceRef value) => value.writeToBuffer(),
      $0.Ack.fromBuffer);
  static final _$listRoutes = $grpc.ClientMethod<$0.MapRequest, $0.RouteList>(
      '/brickpi.nav.v1.RobotService/ListRoutes',
      ($0.MapRequest value) => value.writeToBuffer(),
      $0.RouteList.fromBuffer);
  static final _$saveRoute =
      $grpc.ClientMethod<$0.SaveRouteRequest, $0.SaveRouteReply>(
          '/brickpi.nav.v1.RobotService/SaveRoute',
          ($0.SaveRouteRequest value) => value.writeToBuffer(),
          $0.SaveRouteReply.fromBuffer);
  static final _$deleteRoute = $grpc.ClientMethod<$0.RouteRef, $0.Ack>(
      '/brickpi.nav.v1.RobotService/DeleteRoute',
      ($0.RouteRef value) => value.writeToBuffer(),
      $0.Ack.fromBuffer);
  static final _$setInitialPose = $grpc.ClientMethod<$0.Pose2D, $0.Ack>(
      '/brickpi.nav.v1.RobotService/SetInitialPose',
      ($0.Pose2D value) => value.writeToBuffer(),
      $0.Ack.fromBuffer);
  static final _$goTo = $grpc.ClientMethod<$0.GoToRequest, $0.Ack>(
      '/brickpi.nav.v1.RobotService/GoTo',
      ($0.GoToRequest value) => value.writeToBuffer(),
      $0.Ack.fromBuffer);
  static final _$followRoute =
      $grpc.ClientMethod<$0.FollowRouteRequest, $0.Ack>(
          '/brickpi.nav.v1.RobotService/FollowRoute',
          ($0.FollowRouteRequest value) => value.writeToBuffer(),
          $0.Ack.fromBuffer);
  static final _$returnToCharger = $grpc.ClientMethod<$0.Empty, $0.Ack>(
      '/brickpi.nav.v1.RobotService/ReturnToCharger',
      ($0.Empty value) => value.writeToBuffer(),
      $0.Ack.fromBuffer);
  static final _$cancelNavigation = $grpc.ClientMethod<$0.Empty, $0.Ack>(
      '/brickpi.nav.v1.RobotService/CancelNavigation',
      ($0.Empty value) => value.writeToBuffer(),
      $0.Ack.fromBuffer);
  static final _$listRecordings =
      $grpc.ClientMethod<$0.Empty, $0.RecordingList>(
          '/brickpi.nav.v1.RobotService/ListRecordings',
          ($0.Empty value) => value.writeToBuffer(),
          $0.RecordingList.fromBuffer);
  static final _$startRecording =
      $grpc.ClientMethod<$0.StartRecordingRequest, $0.Ack>(
          '/brickpi.nav.v1.RobotService/StartRecording',
          ($0.StartRecordingRequest value) => value.writeToBuffer(),
          $0.Ack.fromBuffer);
  static final _$stopRecording = $grpc.ClientMethod<$0.Empty, $0.Ack>(
      '/brickpi.nav.v1.RobotService/StopRecording',
      ($0.Empty value) => value.writeToBuffer(),
      $0.Ack.fromBuffer);
  static final _$deleteRecording = $grpc.ClientMethod<$0.RecordingRef, $0.Ack>(
      '/brickpi.nav.v1.RobotService/DeleteRecording',
      ($0.RecordingRef value) => value.writeToBuffer(),
      $0.Ack.fromBuffer);
}

@$pb.GrpcServiceName('brickpi.nav.v1.RobotService')
abstract class RobotServiceBase extends $grpc.Service {
  $core.String get $name => 'brickpi.nav.v1.RobotService';

  RobotServiceBase() {
    $addMethod($grpc.ServiceMethod<$0.SubscribeRequest, $0.Event>(
        'Subscribe',
        subscribe_Pre,
        false,
        true,
        ($core.List<$core.int> value) => $0.SubscribeRequest.fromBuffer(value),
        ($0.Event value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.Empty, $0.SystemStatus>(
        'GetStatus',
        getStatus_Pre,
        false,
        false,
        ($core.List<$core.int> value) => $0.Empty.fromBuffer(value),
        ($0.SystemStatus value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.Empty, $0.RobotLink>(
        'GetRobotLink',
        getRobotLink_Pre,
        false,
        false,
        ($core.List<$core.int> value) => $0.Empty.fromBuffer(value),
        ($0.RobotLink value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.Empty, $0.Ack>(
        'RestartRobot',
        restartRobot_Pre,
        false,
        false,
        ($core.List<$core.int> value) => $0.Empty.fromBuffer(value),
        ($0.Ack value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.DriveCommand, $0.DriveReply>(
        'Drive',
        drive_Pre,
        false,
        false,
        ($core.List<$core.int> value) => $0.DriveCommand.fromBuffer(value),
        ($0.DriveReply value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.Empty, $0.Ack>(
        'Stop',
        stop_Pre,
        false,
        false,
        ($core.List<$core.int> value) => $0.Empty.fromBuffer(value),
        ($0.Ack value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.StartMappingRequest, $0.Ack>(
        'StartMapping',
        startMapping_Pre,
        false,
        false,
        ($core.List<$core.int> value) =>
            $0.StartMappingRequest.fromBuffer(value),
        ($0.Ack value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.FinishMappingRequest, $0.Ack>(
        'FinishMapping',
        finishMapping_Pre,
        false,
        false,
        ($core.List<$core.int> value) =>
            $0.FinishMappingRequest.fromBuffer(value),
        ($0.Ack value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.StartNavigationRequest, $0.Ack>(
        'StartNavigation',
        startNavigation_Pre,
        false,
        false,
        ($core.List<$core.int> value) =>
            $0.StartNavigationRequest.fromBuffer(value),
        ($0.Ack value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.Empty, $0.Ack>(
        'GoIdle',
        goIdle_Pre,
        false,
        false,
        ($core.List<$core.int> value) => $0.Empty.fromBuffer(value),
        ($0.Ack value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.Empty, $0.MapList>(
        'ListMaps',
        listMaps_Pre,
        false,
        false,
        ($core.List<$core.int> value) => $0.Empty.fromBuffer(value),
        ($0.MapList value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.MapRequest, $0.MapImage>(
        'GetMap',
        getMap_Pre,
        false,
        false,
        ($core.List<$core.int> value) => $0.MapRequest.fromBuffer(value),
        ($0.MapImage value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.RenameMapRequest, $0.Ack>(
        'RenameMap',
        renameMap_Pre,
        false,
        false,
        ($core.List<$core.int> value) => $0.RenameMapRequest.fromBuffer(value),
        ($0.Ack value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.MapRequest, $0.Ack>(
        'DeleteMap',
        deleteMap_Pre,
        false,
        false,
        ($core.List<$core.int> value) => $0.MapRequest.fromBuffer(value),
        ($0.Ack value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.SaveMapImageRequest, $0.Ack>(
        'SaveMapImage',
        saveMapImage_Pre,
        false,
        false,
        ($core.List<$core.int> value) =>
            $0.SaveMapImageRequest.fromBuffer(value),
        ($0.Ack value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.MapRequest, $0.Ack>(
        'RestoreMap',
        restoreMap_Pre,
        false,
        false,
        ($core.List<$core.int> value) => $0.MapRequest.fromBuffer(value),
        ($0.Ack value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.MapRequest, $0.PlaceList>(
        'ListPlaces',
        listPlaces_Pre,
        false,
        false,
        ($core.List<$core.int> value) => $0.MapRequest.fromBuffer(value),
        ($0.PlaceList value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.SavePlaceRequest, $0.SavePlaceReply>(
        'SavePlace',
        savePlace_Pre,
        false,
        false,
        ($core.List<$core.int> value) => $0.SavePlaceRequest.fromBuffer(value),
        ($0.SavePlaceReply value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.PlaceRef, $0.Ack>(
        'DeletePlace',
        deletePlace_Pre,
        false,
        false,
        ($core.List<$core.int> value) => $0.PlaceRef.fromBuffer(value),
        ($0.Ack value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.MapRequest, $0.RouteList>(
        'ListRoutes',
        listRoutes_Pre,
        false,
        false,
        ($core.List<$core.int> value) => $0.MapRequest.fromBuffer(value),
        ($0.RouteList value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.SaveRouteRequest, $0.SaveRouteReply>(
        'SaveRoute',
        saveRoute_Pre,
        false,
        false,
        ($core.List<$core.int> value) => $0.SaveRouteRequest.fromBuffer(value),
        ($0.SaveRouteReply value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.RouteRef, $0.Ack>(
        'DeleteRoute',
        deleteRoute_Pre,
        false,
        false,
        ($core.List<$core.int> value) => $0.RouteRef.fromBuffer(value),
        ($0.Ack value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.Pose2D, $0.Ack>(
        'SetInitialPose',
        setInitialPose_Pre,
        false,
        false,
        ($core.List<$core.int> value) => $0.Pose2D.fromBuffer(value),
        ($0.Ack value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.GoToRequest, $0.Ack>(
        'GoTo',
        goTo_Pre,
        false,
        false,
        ($core.List<$core.int> value) => $0.GoToRequest.fromBuffer(value),
        ($0.Ack value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.FollowRouteRequest, $0.Ack>(
        'FollowRoute',
        followRoute_Pre,
        false,
        false,
        ($core.List<$core.int> value) =>
            $0.FollowRouteRequest.fromBuffer(value),
        ($0.Ack value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.Empty, $0.Ack>(
        'ReturnToCharger',
        returnToCharger_Pre,
        false,
        false,
        ($core.List<$core.int> value) => $0.Empty.fromBuffer(value),
        ($0.Ack value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.Empty, $0.Ack>(
        'CancelNavigation',
        cancelNavigation_Pre,
        false,
        false,
        ($core.List<$core.int> value) => $0.Empty.fromBuffer(value),
        ($0.Ack value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.Empty, $0.RecordingList>(
        'ListRecordings',
        listRecordings_Pre,
        false,
        false,
        ($core.List<$core.int> value) => $0.Empty.fromBuffer(value),
        ($0.RecordingList value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.StartRecordingRequest, $0.Ack>(
        'StartRecording',
        startRecording_Pre,
        false,
        false,
        ($core.List<$core.int> value) =>
            $0.StartRecordingRequest.fromBuffer(value),
        ($0.Ack value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.Empty, $0.Ack>(
        'StopRecording',
        stopRecording_Pre,
        false,
        false,
        ($core.List<$core.int> value) => $0.Empty.fromBuffer(value),
        ($0.Ack value) => value.writeToBuffer()));
    $addMethod($grpc.ServiceMethod<$0.RecordingRef, $0.Ack>(
        'DeleteRecording',
        deleteRecording_Pre,
        false,
        false,
        ($core.List<$core.int> value) => $0.RecordingRef.fromBuffer(value),
        ($0.Ack value) => value.writeToBuffer()));
  }

  $async.Stream<$0.Event> subscribe_Pre($grpc.ServiceCall $call,
      $async.Future<$0.SubscribeRequest> $request) async* {
    yield* subscribe($call, await $request);
  }

  $async.Stream<$0.Event> subscribe(
      $grpc.ServiceCall call, $0.SubscribeRequest request);

  $async.Future<$0.SystemStatus> getStatus_Pre(
      $grpc.ServiceCall $call, $async.Future<$0.Empty> $request) async {
    return getStatus($call, await $request);
  }

  $async.Future<$0.SystemStatus> getStatus(
      $grpc.ServiceCall call, $0.Empty request);

  $async.Future<$0.RobotLink> getRobotLink_Pre(
      $grpc.ServiceCall $call, $async.Future<$0.Empty> $request) async {
    return getRobotLink($call, await $request);
  }

  $async.Future<$0.RobotLink> getRobotLink(
      $grpc.ServiceCall call, $0.Empty request);

  $async.Future<$0.Ack> restartRobot_Pre(
      $grpc.ServiceCall $call, $async.Future<$0.Empty> $request) async {
    return restartRobot($call, await $request);
  }

  $async.Future<$0.Ack> restartRobot($grpc.ServiceCall call, $0.Empty request);

  $async.Future<$0.DriveReply> drive_Pre(
      $grpc.ServiceCall $call, $async.Future<$0.DriveCommand> $request) async {
    return drive($call, await $request);
  }

  $async.Future<$0.DriveReply> drive(
      $grpc.ServiceCall call, $0.DriveCommand request);

  $async.Future<$0.Ack> stop_Pre(
      $grpc.ServiceCall $call, $async.Future<$0.Empty> $request) async {
    return stop($call, await $request);
  }

  $async.Future<$0.Ack> stop($grpc.ServiceCall call, $0.Empty request);

  $async.Future<$0.Ack> startMapping_Pre($grpc.ServiceCall $call,
      $async.Future<$0.StartMappingRequest> $request) async {
    return startMapping($call, await $request);
  }

  $async.Future<$0.Ack> startMapping(
      $grpc.ServiceCall call, $0.StartMappingRequest request);

  $async.Future<$0.Ack> finishMapping_Pre($grpc.ServiceCall $call,
      $async.Future<$0.FinishMappingRequest> $request) async {
    return finishMapping($call, await $request);
  }

  $async.Future<$0.Ack> finishMapping(
      $grpc.ServiceCall call, $0.FinishMappingRequest request);

  $async.Future<$0.Ack> startNavigation_Pre($grpc.ServiceCall $call,
      $async.Future<$0.StartNavigationRequest> $request) async {
    return startNavigation($call, await $request);
  }

  $async.Future<$0.Ack> startNavigation(
      $grpc.ServiceCall call, $0.StartNavigationRequest request);

  $async.Future<$0.Ack> goIdle_Pre(
      $grpc.ServiceCall $call, $async.Future<$0.Empty> $request) async {
    return goIdle($call, await $request);
  }

  $async.Future<$0.Ack> goIdle($grpc.ServiceCall call, $0.Empty request);

  $async.Future<$0.MapList> listMaps_Pre(
      $grpc.ServiceCall $call, $async.Future<$0.Empty> $request) async {
    return listMaps($call, await $request);
  }

  $async.Future<$0.MapList> listMaps($grpc.ServiceCall call, $0.Empty request);

  $async.Future<$0.MapImage> getMap_Pre(
      $grpc.ServiceCall $call, $async.Future<$0.MapRequest> $request) async {
    return getMap($call, await $request);
  }

  $async.Future<$0.MapImage> getMap(
      $grpc.ServiceCall call, $0.MapRequest request);

  $async.Future<$0.Ack> renameMap_Pre($grpc.ServiceCall $call,
      $async.Future<$0.RenameMapRequest> $request) async {
    return renameMap($call, await $request);
  }

  $async.Future<$0.Ack> renameMap(
      $grpc.ServiceCall call, $0.RenameMapRequest request);

  $async.Future<$0.Ack> deleteMap_Pre(
      $grpc.ServiceCall $call, $async.Future<$0.MapRequest> $request) async {
    return deleteMap($call, await $request);
  }

  $async.Future<$0.Ack> deleteMap(
      $grpc.ServiceCall call, $0.MapRequest request);

  $async.Future<$0.Ack> saveMapImage_Pre($grpc.ServiceCall $call,
      $async.Future<$0.SaveMapImageRequest> $request) async {
    return saveMapImage($call, await $request);
  }

  $async.Future<$0.Ack> saveMapImage(
      $grpc.ServiceCall call, $0.SaveMapImageRequest request);

  $async.Future<$0.Ack> restoreMap_Pre(
      $grpc.ServiceCall $call, $async.Future<$0.MapRequest> $request) async {
    return restoreMap($call, await $request);
  }

  $async.Future<$0.Ack> restoreMap(
      $grpc.ServiceCall call, $0.MapRequest request);

  $async.Future<$0.PlaceList> listPlaces_Pre(
      $grpc.ServiceCall $call, $async.Future<$0.MapRequest> $request) async {
    return listPlaces($call, await $request);
  }

  $async.Future<$0.PlaceList> listPlaces(
      $grpc.ServiceCall call, $0.MapRequest request);

  $async.Future<$0.SavePlaceReply> savePlace_Pre($grpc.ServiceCall $call,
      $async.Future<$0.SavePlaceRequest> $request) async {
    return savePlace($call, await $request);
  }

  $async.Future<$0.SavePlaceReply> savePlace(
      $grpc.ServiceCall call, $0.SavePlaceRequest request);

  $async.Future<$0.Ack> deletePlace_Pre(
      $grpc.ServiceCall $call, $async.Future<$0.PlaceRef> $request) async {
    return deletePlace($call, await $request);
  }

  $async.Future<$0.Ack> deletePlace(
      $grpc.ServiceCall call, $0.PlaceRef request);

  $async.Future<$0.RouteList> listRoutes_Pre(
      $grpc.ServiceCall $call, $async.Future<$0.MapRequest> $request) async {
    return listRoutes($call, await $request);
  }

  $async.Future<$0.RouteList> listRoutes(
      $grpc.ServiceCall call, $0.MapRequest request);

  $async.Future<$0.SaveRouteReply> saveRoute_Pre($grpc.ServiceCall $call,
      $async.Future<$0.SaveRouteRequest> $request) async {
    return saveRoute($call, await $request);
  }

  $async.Future<$0.SaveRouteReply> saveRoute(
      $grpc.ServiceCall call, $0.SaveRouteRequest request);

  $async.Future<$0.Ack> deleteRoute_Pre(
      $grpc.ServiceCall $call, $async.Future<$0.RouteRef> $request) async {
    return deleteRoute($call, await $request);
  }

  $async.Future<$0.Ack> deleteRoute(
      $grpc.ServiceCall call, $0.RouteRef request);

  $async.Future<$0.Ack> setInitialPose_Pre(
      $grpc.ServiceCall $call, $async.Future<$0.Pose2D> $request) async {
    return setInitialPose($call, await $request);
  }

  $async.Future<$0.Ack> setInitialPose(
      $grpc.ServiceCall call, $0.Pose2D request);

  $async.Future<$0.Ack> goTo_Pre(
      $grpc.ServiceCall $call, $async.Future<$0.GoToRequest> $request) async {
    return goTo($call, await $request);
  }

  $async.Future<$0.Ack> goTo($grpc.ServiceCall call, $0.GoToRequest request);

  $async.Future<$0.Ack> followRoute_Pre($grpc.ServiceCall $call,
      $async.Future<$0.FollowRouteRequest> $request) async {
    return followRoute($call, await $request);
  }

  $async.Future<$0.Ack> followRoute(
      $grpc.ServiceCall call, $0.FollowRouteRequest request);

  $async.Future<$0.Ack> returnToCharger_Pre(
      $grpc.ServiceCall $call, $async.Future<$0.Empty> $request) async {
    return returnToCharger($call, await $request);
  }

  $async.Future<$0.Ack> returnToCharger(
      $grpc.ServiceCall call, $0.Empty request);

  $async.Future<$0.Ack> cancelNavigation_Pre(
      $grpc.ServiceCall $call, $async.Future<$0.Empty> $request) async {
    return cancelNavigation($call, await $request);
  }

  $async.Future<$0.Ack> cancelNavigation(
      $grpc.ServiceCall call, $0.Empty request);

  $async.Future<$0.RecordingList> listRecordings_Pre(
      $grpc.ServiceCall $call, $async.Future<$0.Empty> $request) async {
    return listRecordings($call, await $request);
  }

  $async.Future<$0.RecordingList> listRecordings(
      $grpc.ServiceCall call, $0.Empty request);

  $async.Future<$0.Ack> startRecording_Pre($grpc.ServiceCall $call,
      $async.Future<$0.StartRecordingRequest> $request) async {
    return startRecording($call, await $request);
  }

  $async.Future<$0.Ack> startRecording(
      $grpc.ServiceCall call, $0.StartRecordingRequest request);

  $async.Future<$0.Ack> stopRecording_Pre(
      $grpc.ServiceCall $call, $async.Future<$0.Empty> $request) async {
    return stopRecording($call, await $request);
  }

  $async.Future<$0.Ack> stopRecording($grpc.ServiceCall call, $0.Empty request);

  $async.Future<$0.Ack> deleteRecording_Pre(
      $grpc.ServiceCall $call, $async.Future<$0.RecordingRef> $request) async {
    return deleteRecording($call, await $request);
  }

  $async.Future<$0.Ack> deleteRecording(
      $grpc.ServiceCall call, $0.RecordingRef request);
}
