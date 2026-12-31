// This is a generated file - do not edit.
//
// Generated from nav.proto.

// @dart = 3.3

// ignore_for_file: annotate_overrides, camel_case_types, comment_references
// ignore_for_file: constant_identifier_names
// ignore_for_file: curly_braces_in_flow_control_structures
// ignore_for_file: deprecated_member_use_from_same_package, library_prefixes
// ignore_for_file: non_constant_identifier_names, prefer_relative_imports

import 'dart:core' as $core;

import 'package:fixnum/fixnum.dart' as $fixnum;
import 'package:protobuf/protobuf.dart' as $pb;

import 'nav.pbenum.dart';

export 'package:protobuf/protobuf.dart' show GeneratedMessageGenericExtensions;

export 'nav.pbenum.dart';

class Empty extends $pb.GeneratedMessage {
  factory Empty() => Empty._();

  Empty._();

  factory Empty.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Empty()..mergeFromBuffer(data, registry);
  factory Empty.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Empty()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Empty',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'brickpi.nav.v1'),
      createEmptyInstance: Empty.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Empty clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Empty copyWith(void Function(Empty) updates) =>
      super.copyWith((message) => updates(message as Empty)) as Empty;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Empty() / Empty.new instead')
  static Empty create() => Empty._();
  static $pb.GeneratedMessage $_createMessage() => Empty._();
  @$core.override
  Empty createEmptyInstance() => Empty._();
  @$core.pragma('dart2js:noInline')
  static Empty getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Empty>(Empty.$_createMessage);
  static Empty? _defaultInstance;
}

class Ack extends $pb.GeneratedMessage {
  factory Ack({
    $core.bool? ok,
    $core.String? message,
  }) {
    final result = Ack._();
    if (ok != null) result.ok = ok;
    if (message != null) result.message = message;
    return result;
  }

  Ack._();

  factory Ack.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Ack()..mergeFromBuffer(data, registry);
  factory Ack.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Ack()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Ack',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'brickpi.nav.v1'),
      createEmptyInstance: Ack.$_createMessage)
    ..aOB(1, _omitFieldNames ? '' : 'ok')
    ..aOS(2, _omitFieldNames ? '' : 'message')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Ack clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Ack copyWith(void Function(Ack) updates) =>
      super.copyWith((message) => updates(message as Ack)) as Ack;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Ack() / Ack.new instead')
  static Ack create() => Ack._();
  static $pb.GeneratedMessage $_createMessage() => Ack._();
  @$core.override
  Ack createEmptyInstance() => Ack._();
  @$core.pragma('dart2js:noInline')
  static Ack getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Ack>(Ack.$_createMessage);
  static Ack? _defaultInstance;

  @$pb.TagNumber(1)
  $core.bool get ok => $_getBF(0);
  @$pb.TagNumber(1)
  set ok($core.bool value) => $_setBool(0, value);
  @$pb.TagNumber(1)
  $core.bool hasOk() => $_has(0);
  @$pb.TagNumber(1)
  void clearOk() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get message => $_getSZ(1);
  @$pb.TagNumber(2)
  set message($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasMessage() => $_has(1);
  @$pb.TagNumber(2)
  void clearMessage() => $_clearField(2);
}

class Pose2D extends $pb.GeneratedMessage {
  factory Pose2D({
    $core.double? x,
    $core.double? y,
    $core.double? yaw,
  }) {
    final result = Pose2D._();
    if (x != null) result.x = x;
    if (y != null) result.y = y;
    if (yaw != null) result.yaw = yaw;
    return result;
  }

  Pose2D._();

  factory Pose2D.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Pose2D()..mergeFromBuffer(data, registry);
  factory Pose2D.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Pose2D()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Pose2D',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'brickpi.nav.v1'),
      createEmptyInstance: Pose2D.$_createMessage)
    ..aD(1, _omitFieldNames ? '' : 'x')
    ..aD(2, _omitFieldNames ? '' : 'y')
    ..aD(3, _omitFieldNames ? '' : 'yaw')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Pose2D clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Pose2D copyWith(void Function(Pose2D) updates) =>
      super.copyWith((message) => updates(message as Pose2D)) as Pose2D;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Pose2D() / Pose2D.new instead')
  static Pose2D create() => Pose2D._();
  static $pb.GeneratedMessage $_createMessage() => Pose2D._();
  @$core.override
  Pose2D createEmptyInstance() => Pose2D._();
  @$core.pragma('dart2js:noInline')
  static Pose2D getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Pose2D>(Pose2D.$_createMessage);
  static Pose2D? _defaultInstance;

  @$pb.TagNumber(1)
  $core.double get x => $_getN(0);
  @$pb.TagNumber(1)
  set x($core.double value) => $_setDouble(0, value);
  @$pb.TagNumber(1)
  $core.bool hasX() => $_has(0);
  @$pb.TagNumber(1)
  void clearX() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.double get y => $_getN(1);
  @$pb.TagNumber(2)
  set y($core.double value) => $_setDouble(1, value);
  @$pb.TagNumber(2)
  $core.bool hasY() => $_has(1);
  @$pb.TagNumber(2)
  void clearY() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.double get yaw => $_getN(2);
  @$pb.TagNumber(3)
  set yaw($core.double value) => $_setDouble(2, value);
  @$pb.TagNumber(3)
  $core.bool hasYaw() => $_has(2);
  @$pb.TagNumber(3)
  void clearYaw() => $_clearField(3);
}

class SystemStatus extends $pb.GeneratedMessage {
  factory SystemStatus({
    Mode? mode,
    $core.bool? modeReady,
    $core.String? modeDetail,
    $core.bool? robotOnline,
    $core.String? activeMap,
    $core.bool? localized,
    RecordingStatus? recording,
    ReplayStatus? replay,
    RobotInfo? robot,
    $core.double? scanRate,
    $core.double? linkDelay,
    $core.Iterable<$core.String>? warnings,
  }) {
    final result = SystemStatus._();
    if (mode != null) result.mode = mode;
    if (modeReady != null) result.modeReady = modeReady;
    if (modeDetail != null) result.modeDetail = modeDetail;
    if (robotOnline != null) result.robotOnline = robotOnline;
    if (activeMap != null) result.activeMap = activeMap;
    if (localized != null) result.localized = localized;
    if (recording != null) result.recording = recording;
    if (replay != null) result.replay = replay;
    if (robot != null) result.robot = robot;
    if (scanRate != null) result.scanRate = scanRate;
    if (linkDelay != null) result.linkDelay = linkDelay;
    if (warnings != null) result.warnings.addAll(warnings);
    return result;
  }

  SystemStatus._();

  factory SystemStatus.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      SystemStatus()..mergeFromBuffer(data, registry);
  factory SystemStatus.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      SystemStatus()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SystemStatus',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'brickpi.nav.v1'),
      createEmptyInstance: SystemStatus.$_createMessage)
    ..aE<Mode>(1, _omitFieldNames ? '' : 'mode', enumValues: Mode.values)
    ..aOB(2, _omitFieldNames ? '' : 'modeReady')
    ..aOS(3, _omitFieldNames ? '' : 'modeDetail')
    ..aOB(4, _omitFieldNames ? '' : 'robotOnline')
    ..aOS(5, _omitFieldNames ? '' : 'activeMap')
    ..aOB(6, _omitFieldNames ? '' : 'localized')
    ..aOM<RecordingStatus>(7, _omitFieldNames ? '' : 'recording',
        subBuilder: RecordingStatus.$_createMessage)
    ..aOM<ReplayStatus>(8, _omitFieldNames ? '' : 'replay',
        subBuilder: ReplayStatus.$_createMessage)
    ..aOM<RobotInfo>(9, _omitFieldNames ? '' : 'robot',
        subBuilder: RobotInfo.$_createMessage)
    ..aD(10, _omitFieldNames ? '' : 'scanRate')
    ..aD(11, _omitFieldNames ? '' : 'linkDelay')
    ..pPS(12, _omitFieldNames ? '' : 'warnings')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SystemStatus clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SystemStatus copyWith(void Function(SystemStatus) updates) =>
      super.copyWith((message) => updates(message as SystemStatus))
          as SystemStatus;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use SystemStatus() / SystemStatus.new instead')
  static SystemStatus create() => SystemStatus._();
  static $pb.GeneratedMessage $_createMessage() => SystemStatus._();
  @$core.override
  SystemStatus createEmptyInstance() => SystemStatus._();
  @$core.pragma('dart2js:noInline')
  static SystemStatus getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<SystemStatus>(
          SystemStatus.$_createMessage);
  static SystemStatus? _defaultInstance;

  @$pb.TagNumber(1)
  Mode get mode => $_getN(0);
  @$pb.TagNumber(1)
  set mode(Mode value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasMode() => $_has(0);
  @$pb.TagNumber(1)
  void clearMode() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.bool get modeReady => $_getBF(1);
  @$pb.TagNumber(2)
  set modeReady($core.bool value) => $_setBool(1, value);
  @$pb.TagNumber(2)
  $core.bool hasModeReady() => $_has(1);
  @$pb.TagNumber(2)
  void clearModeReady() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.String get modeDetail => $_getSZ(2);
  @$pb.TagNumber(3)
  set modeDetail($core.String value) => $_setString(2, value);
  @$pb.TagNumber(3)
  $core.bool hasModeDetail() => $_has(2);
  @$pb.TagNumber(3)
  void clearModeDetail() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.bool get robotOnline => $_getBF(3);
  @$pb.TagNumber(4)
  set robotOnline($core.bool value) => $_setBool(3, value);
  @$pb.TagNumber(4)
  $core.bool hasRobotOnline() => $_has(3);
  @$pb.TagNumber(4)
  void clearRobotOnline() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.String get activeMap => $_getSZ(4);
  @$pb.TagNumber(5)
  set activeMap($core.String value) => $_setString(4, value);
  @$pb.TagNumber(5)
  $core.bool hasActiveMap() => $_has(4);
  @$pb.TagNumber(5)
  void clearActiveMap() => $_clearField(5);

  @$pb.TagNumber(6)
  $core.bool get localized => $_getBF(5);
  @$pb.TagNumber(6)
  set localized($core.bool value) => $_setBool(5, value);
  @$pb.TagNumber(6)
  $core.bool hasLocalized() => $_has(5);
  @$pb.TagNumber(6)
  void clearLocalized() => $_clearField(6);

  @$pb.TagNumber(7)
  RecordingStatus get recording => $_getN(6);
  @$pb.TagNumber(7)
  set recording(RecordingStatus value) => $_setField(7, value);
  @$pb.TagNumber(7)
  $core.bool hasRecording() => $_has(6);
  @$pb.TagNumber(7)
  void clearRecording() => $_clearField(7);
  @$pb.TagNumber(7)
  RecordingStatus ensureRecording() => $_ensure(6);

  @$pb.TagNumber(8)
  ReplayStatus get replay => $_getN(7);
  @$pb.TagNumber(8)
  set replay(ReplayStatus value) => $_setField(8, value);
  @$pb.TagNumber(8)
  $core.bool hasReplay() => $_has(7);
  @$pb.TagNumber(8)
  void clearReplay() => $_clearField(8);
  @$pb.TagNumber(8)
  ReplayStatus ensureReplay() => $_ensure(7);

  @$pb.TagNumber(9)
  RobotInfo get robot => $_getN(8);
  @$pb.TagNumber(9)
  set robot(RobotInfo value) => $_setField(9, value);
  @$pb.TagNumber(9)
  $core.bool hasRobot() => $_has(8);
  @$pb.TagNumber(9)
  void clearRobot() => $_clearField(9);
  @$pb.TagNumber(9)
  RobotInfo ensureRobot() => $_ensure(8);

  @$pb.TagNumber(10)
  $core.double get scanRate => $_getN(9);
  @$pb.TagNumber(10)
  set scanRate($core.double value) => $_setDouble(9, value);
  @$pb.TagNumber(10)
  $core.bool hasScanRate() => $_has(9);
  @$pb.TagNumber(10)
  void clearScanRate() => $_clearField(10);

  @$pb.TagNumber(11)
  $core.double get linkDelay => $_getN(10);
  @$pb.TagNumber(11)
  set linkDelay($core.double value) => $_setDouble(10, value);
  @$pb.TagNumber(11)
  $core.bool hasLinkDelay() => $_has(10);
  @$pb.TagNumber(11)
  void clearLinkDelay() => $_clearField(11);

  /// (0 = as quick as this link gets; the clocks of PC and robot play no part)
  /// What is wrong right now and the user can do something about, one sentence each, e.g. a sensor
  /// that delivers nothing. Empty when all is well. Meant to stay on every screen while it lasts.
  @$pb.TagNumber(12)
  $pb.PbList<$core.String> get warnings => $_getList(11);
}

class RobotInfo extends $pb.GeneratedMessage {
  factory RobotInfo({
    $core.double? length,
    $core.double? width,
    $core.double? originToFront,
    $core.double? maxLinear,
    $core.double? maxAngular,
  }) {
    final result = RobotInfo._();
    if (length != null) result.length = length;
    if (width != null) result.width = width;
    if (originToFront != null) result.originToFront = originToFront;
    if (maxLinear != null) result.maxLinear = maxLinear;
    if (maxAngular != null) result.maxAngular = maxAngular;
    return result;
  }

  RobotInfo._();

  factory RobotInfo.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RobotInfo()..mergeFromBuffer(data, registry);
  factory RobotInfo.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RobotInfo()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RobotInfo',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'brickpi.nav.v1'),
      createEmptyInstance: RobotInfo.$_createMessage)
    ..aD(1, _omitFieldNames ? '' : 'length')
    ..aD(2, _omitFieldNames ? '' : 'width')
    ..aD(3, _omitFieldNames ? '' : 'originToFront')
    ..aD(4, _omitFieldNames ? '' : 'maxLinear')
    ..aD(5, _omitFieldNames ? '' : 'maxAngular')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RobotInfo clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RobotInfo copyWith(void Function(RobotInfo) updates) =>
      super.copyWith((message) => updates(message as RobotInfo)) as RobotInfo;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use RobotInfo() / RobotInfo.new instead')
  static RobotInfo create() => RobotInfo._();
  static $pb.GeneratedMessage $_createMessage() => RobotInfo._();
  @$core.override
  RobotInfo createEmptyInstance() => RobotInfo._();
  @$core.pragma('dart2js:noInline')
  static RobotInfo getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<RobotInfo>(RobotInfo.$_createMessage);
  static RobotInfo? _defaultInstance;

  @$pb.TagNumber(1)
  $core.double get length => $_getN(0);
  @$pb.TagNumber(1)
  set length($core.double value) => $_setDouble(0, value);
  @$pb.TagNumber(1)
  $core.bool hasLength() => $_has(0);
  @$pb.TagNumber(1)
  void clearLength() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.double get width => $_getN(1);
  @$pb.TagNumber(2)
  set width($core.double value) => $_setDouble(1, value);
  @$pb.TagNumber(2)
  $core.bool hasWidth() => $_has(1);
  @$pb.TagNumber(2)
  void clearWidth() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.double get originToFront => $_getN(2);
  @$pb.TagNumber(3)
  set originToFront($core.double value) => $_setDouble(2, value);
  @$pb.TagNumber(3)
  $core.bool hasOriginToFront() => $_has(2);
  @$pb.TagNumber(3)
  void clearOriginToFront() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.double get maxLinear => $_getN(3);
  @$pb.TagNumber(4)
  set maxLinear($core.double value) => $_setDouble(3, value);
  @$pb.TagNumber(4)
  $core.bool hasMaxLinear() => $_has(3);
  @$pb.TagNumber(4)
  void clearMaxLinear() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.double get maxAngular => $_getN(4);
  @$pb.TagNumber(5)
  set maxAngular($core.double value) => $_setDouble(4, value);
  @$pb.TagNumber(5)
  $core.bool hasMaxAngular() => $_has(4);
  @$pb.TagNumber(5)
  void clearMaxAngular() => $_clearField(5);
}

class RecordingStatus extends $pb.GeneratedMessage {
  factory RecordingStatus({
    $core.bool? active,
    $core.String? name,
    $core.double? duration,
    $fixnum.Int64? sizeBytes,
  }) {
    final result = RecordingStatus._();
    if (active != null) result.active = active;
    if (name != null) result.name = name;
    if (duration != null) result.duration = duration;
    if (sizeBytes != null) result.sizeBytes = sizeBytes;
    return result;
  }

  RecordingStatus._();

  factory RecordingStatus.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RecordingStatus()..mergeFromBuffer(data, registry);
  factory RecordingStatus.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RecordingStatus()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RecordingStatus',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'brickpi.nav.v1'),
      createEmptyInstance: RecordingStatus.$_createMessage)
    ..aOB(1, _omitFieldNames ? '' : 'active')
    ..aOS(2, _omitFieldNames ? '' : 'name')
    ..aD(3, _omitFieldNames ? '' : 'duration')
    ..a<$fixnum.Int64>(
        4, _omitFieldNames ? '' : 'sizeBytes', $pb.PbFieldType.OU6,
        defaultOrMaker: $fixnum.Int64.ZERO)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RecordingStatus clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RecordingStatus copyWith(void Function(RecordingStatus) updates) =>
      super.copyWith((message) => updates(message as RecordingStatus))
          as RecordingStatus;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use RecordingStatus() / RecordingStatus.new instead')
  static RecordingStatus create() => RecordingStatus._();
  static $pb.GeneratedMessage $_createMessage() => RecordingStatus._();
  @$core.override
  RecordingStatus createEmptyInstance() => RecordingStatus._();
  @$core.pragma('dart2js:noInline')
  static RecordingStatus getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<RecordingStatus>(
          RecordingStatus.$_createMessage);
  static RecordingStatus? _defaultInstance;

  @$pb.TagNumber(1)
  $core.bool get active => $_getBF(0);
  @$pb.TagNumber(1)
  set active($core.bool value) => $_setBool(0, value);
  @$pb.TagNumber(1)
  $core.bool hasActive() => $_has(0);
  @$pb.TagNumber(1)
  void clearActive() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get name => $_getSZ(1);
  @$pb.TagNumber(2)
  set name($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasName() => $_has(1);
  @$pb.TagNumber(2)
  void clearName() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.double get duration => $_getN(2);
  @$pb.TagNumber(3)
  set duration($core.double value) => $_setDouble(2, value);
  @$pb.TagNumber(3)
  $core.bool hasDuration() => $_has(2);
  @$pb.TagNumber(3)
  void clearDuration() => $_clearField(3);

  @$pb.TagNumber(4)
  $fixnum.Int64 get sizeBytes => $_getI64(3);
  @$pb.TagNumber(4)
  set sizeBytes($fixnum.Int64 value) => $_setInt64(3, value);
  @$pb.TagNumber(4)
  $core.bool hasSizeBytes() => $_has(3);
  @$pb.TagNumber(4)
  void clearSizeBytes() => $_clearField(4);
}

class ReplayStatus extends $pb.GeneratedMessage {
  factory ReplayStatus({
    $core.String? recording,
    $core.double? position,
    $core.double? duration,
    $core.bool? finished,
  }) {
    final result = ReplayStatus._();
    if (recording != null) result.recording = recording;
    if (position != null) result.position = position;
    if (duration != null) result.duration = duration;
    if (finished != null) result.finished = finished;
    return result;
  }

  ReplayStatus._();

  factory ReplayStatus.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      ReplayStatus()..mergeFromBuffer(data, registry);
  factory ReplayStatus.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      ReplayStatus()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ReplayStatus',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'brickpi.nav.v1'),
      createEmptyInstance: ReplayStatus.$_createMessage)
    ..aOS(1, _omitFieldNames ? '' : 'recording')
    ..aD(2, _omitFieldNames ? '' : 'position')
    ..aD(3, _omitFieldNames ? '' : 'duration')
    ..aOB(4, _omitFieldNames ? '' : 'finished')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ReplayStatus clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ReplayStatus copyWith(void Function(ReplayStatus) updates) =>
      super.copyWith((message) => updates(message as ReplayStatus))
          as ReplayStatus;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use ReplayStatus() / ReplayStatus.new instead')
  static ReplayStatus create() => ReplayStatus._();
  static $pb.GeneratedMessage $_createMessage() => ReplayStatus._();
  @$core.override
  ReplayStatus createEmptyInstance() => ReplayStatus._();
  @$core.pragma('dart2js:noInline')
  static ReplayStatus getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<ReplayStatus>(
          ReplayStatus.$_createMessage);
  static ReplayStatus? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get recording => $_getSZ(0);
  @$pb.TagNumber(1)
  set recording($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasRecording() => $_has(0);
  @$pb.TagNumber(1)
  void clearRecording() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.double get position => $_getN(1);
  @$pb.TagNumber(2)
  set position($core.double value) => $_setDouble(1, value);
  @$pb.TagNumber(2)
  $core.bool hasPosition() => $_has(1);
  @$pb.TagNumber(2)
  void clearPosition() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.double get duration => $_getN(2);
  @$pb.TagNumber(3)
  set duration($core.double value) => $_setDouble(2, value);
  @$pb.TagNumber(3)
  $core.bool hasDuration() => $_has(2);
  @$pb.TagNumber(3)
  void clearDuration() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.bool get finished => $_getBF(3);
  @$pb.TagNumber(4)
  set finished($core.bool value) => $_setBool(3, value);
  @$pb.TagNumber(4)
  $core.bool hasFinished() => $_has(3);
  @$pb.TagNumber(4)
  void clearFinished() => $_clearField(4);
}

/// How far the connection to the robot reaches, step by step, for a "connect / reconnect" panel.
class RobotLink extends $pb.GeneratedMessage {
  factory RobotLink({
    $core.String? address,
    $core.bool? reachable,
    RobotLink_Programs? programs,
    $core.bool? dataArriving,
    $core.bool? motorBoard,
    $core.bool? lidarFront,
    $core.bool? lidarRear,
    $core.bool? imu,
    $core.String? advice,
    $core.bool? canRestart,
    $core.String? restartBlocked,
    $core.String? restartPlan,
  }) {
    final result = RobotLink._();
    if (address != null) result.address = address;
    if (reachable != null) result.reachable = reachable;
    if (programs != null) result.programs = programs;
    if (dataArriving != null) result.dataArriving = dataArriving;
    if (motorBoard != null) result.motorBoard = motorBoard;
    if (lidarFront != null) result.lidarFront = lidarFront;
    if (lidarRear != null) result.lidarRear = lidarRear;
    if (imu != null) result.imu = imu;
    if (advice != null) result.advice = advice;
    if (canRestart != null) result.canRestart = canRestart;
    if (restartBlocked != null) result.restartBlocked = restartBlocked;
    if (restartPlan != null) result.restartPlan = restartPlan;
    return result;
  }

  RobotLink._();

  factory RobotLink.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RobotLink()..mergeFromBuffer(data, registry);
  factory RobotLink.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RobotLink()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RobotLink',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'brickpi.nav.v1'),
      createEmptyInstance: RobotLink.$_createMessage)
    ..aOS(1, _omitFieldNames ? '' : 'address')
    ..aOB(2, _omitFieldNames ? '' : 'reachable')
    ..aE<RobotLink_Programs>(3, _omitFieldNames ? '' : 'programs',
        enumValues: RobotLink_Programs.values)
    ..aOB(4, _omitFieldNames ? '' : 'dataArriving')
    ..aOB(5, _omitFieldNames ? '' : 'motorBoard')
    ..aOB(6, _omitFieldNames ? '' : 'lidarFront')
    ..aOB(7, _omitFieldNames ? '' : 'lidarRear')
    ..aOB(8, _omitFieldNames ? '' : 'imu')
    ..aOS(9, _omitFieldNames ? '' : 'advice')
    ..aOB(10, _omitFieldNames ? '' : 'canRestart')
    ..aOS(11, _omitFieldNames ? '' : 'restartBlocked')
    ..aOS(12, _omitFieldNames ? '' : 'restartPlan')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RobotLink clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RobotLink copyWith(void Function(RobotLink) updates) =>
      super.copyWith((message) => updates(message as RobotLink)) as RobotLink;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use RobotLink() / RobotLink.new instead')
  static RobotLink create() => RobotLink._();
  static $pb.GeneratedMessage $_createMessage() => RobotLink._();
  @$core.override
  RobotLink createEmptyInstance() => RobotLink._();
  @$core.pragma('dart2js:noInline')
  static RobotLink getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<RobotLink>(RobotLink.$_createMessage);
  static RobotLink? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get address => $_getSZ(0);
  @$pb.TagNumber(1)
  set address($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasAddress() => $_has(0);
  @$pb.TagNumber(1)
  void clearAddress() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.bool get reachable => $_getBF(1);
  @$pb.TagNumber(2)
  set reachable($core.bool value) => $_setBool(1, value);
  @$pb.TagNumber(2)
  $core.bool hasReachable() => $_has(1);
  @$pb.TagNumber(2)
  void clearReachable() => $_clearField(2);

  @$pb.TagNumber(3)
  RobotLink_Programs get programs => $_getN(2);
  @$pb.TagNumber(3)
  set programs(RobotLink_Programs value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasPrograms() => $_has(2);
  @$pb.TagNumber(3)
  void clearPrograms() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.bool get dataArriving => $_getBF(3);
  @$pb.TagNumber(4)
  set dataArriving($core.bool value) => $_setBool(3, value);
  @$pb.TagNumber(4)
  $core.bool hasDataArriving() => $_has(3);
  @$pb.TagNumber(4)
  void clearDataArriving() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.bool get motorBoard => $_getBF(4);
  @$pb.TagNumber(5)
  set motorBoard($core.bool value) => $_setBool(4, value);
  @$pb.TagNumber(5)
  $core.bool hasMotorBoard() => $_has(4);
  @$pb.TagNumber(5)
  void clearMotorBoard() => $_clearField(5);

  @$pb.TagNumber(6)
  $core.bool get lidarFront => $_getBF(5);
  @$pb.TagNumber(6)
  set lidarFront($core.bool value) => $_setBool(5, value);
  @$pb.TagNumber(6)
  $core.bool hasLidarFront() => $_has(5);
  @$pb.TagNumber(6)
  void clearLidarFront() => $_clearField(6);

  @$pb.TagNumber(7)
  $core.bool get lidarRear => $_getBF(6);
  @$pb.TagNumber(7)
  set lidarRear($core.bool value) => $_setBool(6, value);
  @$pb.TagNumber(7)
  $core.bool hasLidarRear() => $_has(6);
  @$pb.TagNumber(7)
  void clearLidarRear() => $_clearField(7);

  @$pb.TagNumber(8)
  $core.bool get imu => $_getBF(7);
  @$pb.TagNumber(8)
  set imu($core.bool value) => $_setBool(7, value);
  @$pb.TagNumber(8)
  $core.bool hasImu() => $_has(7);
  @$pb.TagNumber(8)
  void clearImu() => $_clearField(8);

  /// One or two sentences for the user: what is wrong and what to do (empty when everything works).
  @$pb.TagNumber(9)
  $core.String get advice => $_getSZ(8);
  @$pb.TagNumber(9)
  set advice($core.String value) => $_setString(8, value);
  @$pb.TagNumber(9)
  $core.bool hasAdvice() => $_has(8);
  @$pb.TagNumber(9)
  void clearAdvice() => $_clearField(9);

  @$pb.TagNumber(10)
  $core.bool get canRestart => $_getBF(9);
  @$pb.TagNumber(10)
  set canRestart($core.bool value) => $_setBool(9, value);
  @$pb.TagNumber(10)
  $core.bool hasCanRestart() => $_has(9);
  @$pb.TagNumber(10)
  void clearCanRestart() => $_clearField(10);

  @$pb.TagNumber(11)
  $core.String get restartBlocked => $_getSZ(10);
  @$pb.TagNumber(11)
  set restartBlocked($core.String value) => $_setString(10, value);
  @$pb.TagNumber(11)
  $core.bool hasRestartBlocked() => $_has(10);
  @$pb.TagNumber(11)
  void clearRestartBlocked() => $_clearField(11);

  /// What pressing the button would do now, in words for the user (empty: not known).
  @$pb.TagNumber(12)
  $core.String get restartPlan => $_getSZ(11);
  @$pb.TagNumber(12)
  set restartPlan($core.String value) => $_setString(11, value);
  @$pb.TagNumber(12)
  $core.bool hasRestartPlan() => $_has(11);
  @$pb.TagNumber(12)
  void clearRestartPlan() => $_clearField(12);
}

class SubscribeRequest extends $pb.GeneratedMessage {
  factory SubscribeRequest({
    $core.double? scanRate,
    $core.double? poseRate,
  }) {
    final result = SubscribeRequest._();
    if (scanRate != null) result.scanRate = scanRate;
    if (poseRate != null) result.poseRate = poseRate;
    return result;
  }

  SubscribeRequest._();

  factory SubscribeRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      SubscribeRequest()..mergeFromBuffer(data, registry);
  factory SubscribeRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      SubscribeRequest()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SubscribeRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'brickpi.nav.v1'),
      createEmptyInstance: SubscribeRequest.$_createMessage)
    ..aD(1, _omitFieldNames ? '' : 'scanRate')
    ..aD(2, _omitFieldNames ? '' : 'poseRate')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SubscribeRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SubscribeRequest copyWith(void Function(SubscribeRequest) updates) =>
      super.copyWith((message) => updates(message as SubscribeRequest))
          as SubscribeRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use SubscribeRequest() / SubscribeRequest.new instead')
  static SubscribeRequest create() => SubscribeRequest._();
  static $pb.GeneratedMessage $_createMessage() => SubscribeRequest._();
  @$core.override
  SubscribeRequest createEmptyInstance() => SubscribeRequest._();
  @$core.pragma('dart2js:noInline')
  static SubscribeRequest getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<SubscribeRequest>(
          SubscribeRequest.$_createMessage);
  static SubscribeRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.double get scanRate => $_getN(0);
  @$pb.TagNumber(1)
  set scanRate($core.double value) => $_setDouble(0, value);
  @$pb.TagNumber(1)
  $core.bool hasScanRate() => $_has(0);
  @$pb.TagNumber(1)
  void clearScanRate() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.double get poseRate => $_getN(1);
  @$pb.TagNumber(2)
  set poseRate($core.double value) => $_setDouble(1, value);
  @$pb.TagNumber(2)
  $core.bool hasPoseRate() => $_has(1);
  @$pb.TagNumber(2)
  void clearPoseRate() => $_clearField(2);
}

enum Event_Kind { status, pose, scan, map, nav, places, routes, notice, notSet }

class Event extends $pb.GeneratedMessage {
  factory Event({
    SystemStatus? status,
    RobotPose? pose,
    Scan? scan,
    MapImage? map,
    NavStatus? nav,
    PlaceList? places,
    RouteList? routes,
    Notice? notice,
  }) {
    final result = Event._();
    if (status != null) result.status = status;
    if (pose != null) result.pose = pose;
    if (scan != null) result.scan = scan;
    if (map != null) result.map = map;
    if (nav != null) result.nav = nav;
    if (places != null) result.places = places;
    if (routes != null) result.routes = routes;
    if (notice != null) result.notice = notice;
    return result;
  }

  Event._();

  factory Event.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Event()..mergeFromBuffer(data, registry);
  factory Event.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Event()..mergeFromJson(json, registry);

  static const $core.Map<$core.int, Event_Kind> _Event_KindByTag = {
    1: Event_Kind.status,
    2: Event_Kind.pose,
    3: Event_Kind.scan,
    4: Event_Kind.map,
    5: Event_Kind.nav,
    6: Event_Kind.places,
    7: Event_Kind.routes,
    8: Event_Kind.notice,
    0: Event_Kind.notSet
  };
  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Event',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'brickpi.nav.v1'),
      createEmptyInstance: Event.$_createMessage)
    ..oo(0, [1, 2, 3, 4, 5, 6, 7, 8])
    ..aOM<SystemStatus>(1, _omitFieldNames ? '' : 'status',
        subBuilder: SystemStatus.$_createMessage)
    ..aOM<RobotPose>(2, _omitFieldNames ? '' : 'pose',
        subBuilder: RobotPose.$_createMessage)
    ..aOM<Scan>(3, _omitFieldNames ? '' : 'scan',
        subBuilder: Scan.$_createMessage)
    ..aOM<MapImage>(4, _omitFieldNames ? '' : 'map',
        subBuilder: MapImage.$_createMessage)
    ..aOM<NavStatus>(5, _omitFieldNames ? '' : 'nav',
        subBuilder: NavStatus.$_createMessage)
    ..aOM<PlaceList>(6, _omitFieldNames ? '' : 'places',
        subBuilder: PlaceList.$_createMessage)
    ..aOM<RouteList>(7, _omitFieldNames ? '' : 'routes',
        subBuilder: RouteList.$_createMessage)
    ..aOM<Notice>(8, _omitFieldNames ? '' : 'notice',
        subBuilder: Notice.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Event clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Event copyWith(void Function(Event) updates) =>
      super.copyWith((message) => updates(message as Event)) as Event;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Event() / Event.new instead')
  static Event create() => Event._();
  static $pb.GeneratedMessage $_createMessage() => Event._();
  @$core.override
  Event createEmptyInstance() => Event._();
  @$core.pragma('dart2js:noInline')
  static Event getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Event>(Event.$_createMessage);
  static Event? _defaultInstance;

  @$pb.TagNumber(1)
  @$pb.TagNumber(2)
  @$pb.TagNumber(3)
  @$pb.TagNumber(4)
  @$pb.TagNumber(5)
  @$pb.TagNumber(6)
  @$pb.TagNumber(7)
  @$pb.TagNumber(8)
  Event_Kind whichKind() => _Event_KindByTag[$_whichOneof(0)]!;
  @$pb.TagNumber(1)
  @$pb.TagNumber(2)
  @$pb.TagNumber(3)
  @$pb.TagNumber(4)
  @$pb.TagNumber(5)
  @$pb.TagNumber(6)
  @$pb.TagNumber(7)
  @$pb.TagNumber(8)
  void clearKind() => $_clearField($_whichOneof(0));

  @$pb.TagNumber(1)
  SystemStatus get status => $_getN(0);
  @$pb.TagNumber(1)
  set status(SystemStatus value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasStatus() => $_has(0);
  @$pb.TagNumber(1)
  void clearStatus() => $_clearField(1);
  @$pb.TagNumber(1)
  SystemStatus ensureStatus() => $_ensure(0);

  @$pb.TagNumber(2)
  RobotPose get pose => $_getN(1);
  @$pb.TagNumber(2)
  set pose(RobotPose value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasPose() => $_has(1);
  @$pb.TagNumber(2)
  void clearPose() => $_clearField(2);
  @$pb.TagNumber(2)
  RobotPose ensurePose() => $_ensure(1);

  @$pb.TagNumber(3)
  Scan get scan => $_getN(2);
  @$pb.TagNumber(3)
  set scan(Scan value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasScan() => $_has(2);
  @$pb.TagNumber(3)
  void clearScan() => $_clearField(3);
  @$pb.TagNumber(3)
  Scan ensureScan() => $_ensure(2);

  @$pb.TagNumber(4)
  MapImage get map => $_getN(3);
  @$pb.TagNumber(4)
  set map(MapImage value) => $_setField(4, value);
  @$pb.TagNumber(4)
  $core.bool hasMap() => $_has(3);
  @$pb.TagNumber(4)
  void clearMap() => $_clearField(4);
  @$pb.TagNumber(4)
  MapImage ensureMap() => $_ensure(3);

  @$pb.TagNumber(5)
  NavStatus get nav => $_getN(4);
  @$pb.TagNumber(5)
  set nav(NavStatus value) => $_setField(5, value);
  @$pb.TagNumber(5)
  $core.bool hasNav() => $_has(4);
  @$pb.TagNumber(5)
  void clearNav() => $_clearField(5);
  @$pb.TagNumber(5)
  NavStatus ensureNav() => $_ensure(4);

  @$pb.TagNumber(6)
  PlaceList get places => $_getN(5);
  @$pb.TagNumber(6)
  set places(PlaceList value) => $_setField(6, value);
  @$pb.TagNumber(6)
  $core.bool hasPlaces() => $_has(5);
  @$pb.TagNumber(6)
  void clearPlaces() => $_clearField(6);
  @$pb.TagNumber(6)
  PlaceList ensurePlaces() => $_ensure(5);

  @$pb.TagNumber(7)
  RouteList get routes => $_getN(6);
  @$pb.TagNumber(7)
  set routes(RouteList value) => $_setField(7, value);
  @$pb.TagNumber(7)
  $core.bool hasRoutes() => $_has(6);
  @$pb.TagNumber(7)
  void clearRoutes() => $_clearField(7);
  @$pb.TagNumber(7)
  RouteList ensureRoutes() => $_ensure(6);

  @$pb.TagNumber(8)
  Notice get notice => $_getN(7);
  @$pb.TagNumber(8)
  set notice(Notice value) => $_setField(8, value);
  @$pb.TagNumber(8)
  $core.bool hasNotice() => $_has(7);
  @$pb.TagNumber(8)
  void clearNotice() => $_clearField(8);
  @$pb.TagNumber(8)
  Notice ensureNotice() => $_ensure(7);
}

class RobotPose extends $pb.GeneratedMessage {
  factory RobotPose({
    $core.bool? valid,
    Pose2D? pose,
    $core.double? linear,
    $core.double? angular,
  }) {
    final result = RobotPose._();
    if (valid != null) result.valid = valid;
    if (pose != null) result.pose = pose;
    if (linear != null) result.linear = linear;
    if (angular != null) result.angular = angular;
    return result;
  }

  RobotPose._();

  factory RobotPose.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RobotPose()..mergeFromBuffer(data, registry);
  factory RobotPose.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RobotPose()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RobotPose',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'brickpi.nav.v1'),
      createEmptyInstance: RobotPose.$_createMessage)
    ..aOB(1, _omitFieldNames ? '' : 'valid')
    ..aOM<Pose2D>(2, _omitFieldNames ? '' : 'pose',
        subBuilder: Pose2D.$_createMessage)
    ..aD(3, _omitFieldNames ? '' : 'linear')
    ..aD(4, _omitFieldNames ? '' : 'angular')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RobotPose clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RobotPose copyWith(void Function(RobotPose) updates) =>
      super.copyWith((message) => updates(message as RobotPose)) as RobotPose;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use RobotPose() / RobotPose.new instead')
  static RobotPose create() => RobotPose._();
  static $pb.GeneratedMessage $_createMessage() => RobotPose._();
  @$core.override
  RobotPose createEmptyInstance() => RobotPose._();
  @$core.pragma('dart2js:noInline')
  static RobotPose getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<RobotPose>(RobotPose.$_createMessage);
  static RobotPose? _defaultInstance;

  @$pb.TagNumber(1)
  $core.bool get valid => $_getBF(0);
  @$pb.TagNumber(1)
  set valid($core.bool value) => $_setBool(0, value);
  @$pb.TagNumber(1)
  $core.bool hasValid() => $_has(0);
  @$pb.TagNumber(1)
  void clearValid() => $_clearField(1);

  @$pb.TagNumber(2)
  Pose2D get pose => $_getN(1);
  @$pb.TagNumber(2)
  set pose(Pose2D value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasPose() => $_has(1);
  @$pb.TagNumber(2)
  void clearPose() => $_clearField(2);
  @$pb.TagNumber(2)
  Pose2D ensurePose() => $_ensure(1);

  @$pb.TagNumber(3)
  $core.double get linear => $_getN(2);
  @$pb.TagNumber(3)
  set linear($core.double value) => $_setDouble(2, value);
  @$pb.TagNumber(3)
  $core.bool hasLinear() => $_has(2);
  @$pb.TagNumber(3)
  void clearLinear() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.double get angular => $_getN(3);
  @$pb.TagNumber(4)
  set angular($core.double value) => $_setDouble(3, value);
  @$pb.TagNumber(4)
  $core.bool hasAngular() => $_has(3);
  @$pb.TagNumber(4)
  void clearAngular() => $_clearField(4);
}

class Scan extends $pb.GeneratedMessage {
  factory Scan({
    $core.Iterable<$core.double>? xy,
  }) {
    final result = Scan._();
    if (xy != null) result.xy.addAll(xy);
    return result;
  }

  Scan._();

  factory Scan.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Scan()..mergeFromBuffer(data, registry);
  factory Scan.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Scan()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Scan',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'brickpi.nav.v1'),
      createEmptyInstance: Scan.$_createMessage)
    ..p<$core.double>(1, _omitFieldNames ? '' : 'xy', $pb.PbFieldType.KF)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Scan clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Scan copyWith(void Function(Scan) updates) =>
      super.copyWith((message) => updates(message as Scan)) as Scan;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Scan() / Scan.new instead')
  static Scan create() => Scan._();
  static $pb.GeneratedMessage $_createMessage() => Scan._();
  @$core.override
  Scan createEmptyInstance() => Scan._();
  @$core.pragma('dart2js:noInline')
  static Scan getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Scan>(Scan.$_createMessage);
  static Scan? _defaultInstance;

  /// Lidar points as x0,y0,x1,y1,... in the map frame (same frame as RobotPose), both lidars together,
  /// thinned out. Empty while the position is unknown.
  @$pb.TagNumber(1)
  $pb.PbList<$core.double> get xy => $_getList(0);
}

class MapImage extends $pb.GeneratedMessage {
  factory MapImage({
    $core.String? name,
    $core.int? width,
    $core.int? height,
    $core.double? resolution,
    $core.double? originX,
    $core.double? originY,
    $core.List<$core.int>? png,
    $fixnum.Int64? revision,
    $core.bool? building,
  }) {
    final result = MapImage._();
    if (name != null) result.name = name;
    if (width != null) result.width = width;
    if (height != null) result.height = height;
    if (resolution != null) result.resolution = resolution;
    if (originX != null) result.originX = originX;
    if (originY != null) result.originY = originY;
    if (png != null) result.png = png;
    if (revision != null) result.revision = revision;
    if (building != null) result.building = building;
    return result;
  }

  MapImage._();

  factory MapImage.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      MapImage()..mergeFromBuffer(data, registry);
  factory MapImage.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      MapImage()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'MapImage',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'brickpi.nav.v1'),
      createEmptyInstance: MapImage.$_createMessage)
    ..aOS(1, _omitFieldNames ? '' : 'name')
    ..aI(2, _omitFieldNames ? '' : 'width', fieldType: $pb.PbFieldType.OU3)
    ..aI(3, _omitFieldNames ? '' : 'height', fieldType: $pb.PbFieldType.OU3)
    ..aD(4, _omitFieldNames ? '' : 'resolution')
    ..aD(5, _omitFieldNames ? '' : 'originX')
    ..aD(6, _omitFieldNames ? '' : 'originY')
    ..a<$core.List<$core.int>>(
        7, _omitFieldNames ? '' : 'png', $pb.PbFieldType.OY)
    ..a<$fixnum.Int64>(
        8, _omitFieldNames ? '' : 'revision', $pb.PbFieldType.OU6,
        defaultOrMaker: $fixnum.Int64.ZERO)
    ..aOB(9, _omitFieldNames ? '' : 'building')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MapImage clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MapImage copyWith(void Function(MapImage) updates) =>
      super.copyWith((message) => updates(message as MapImage)) as MapImage;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use MapImage() / MapImage.new instead')
  static MapImage create() => MapImage._();
  static $pb.GeneratedMessage $_createMessage() => MapImage._();
  @$core.override
  MapImage createEmptyInstance() => MapImage._();
  @$core.pragma('dart2js:noInline')
  static MapImage getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<MapImage>(MapImage.$_createMessage);
  static MapImage? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get name => $_getSZ(0);
  @$pb.TagNumber(1)
  set name($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasName() => $_has(0);
  @$pb.TagNumber(1)
  void clearName() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get width => $_getIZ(1);
  @$pb.TagNumber(2)
  set width($core.int value) => $_setUnsignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasWidth() => $_has(1);
  @$pb.TagNumber(2)
  void clearWidth() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get height => $_getIZ(2);
  @$pb.TagNumber(3)
  set height($core.int value) => $_setUnsignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasHeight() => $_has(2);
  @$pb.TagNumber(3)
  void clearHeight() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.double get resolution => $_getN(3);
  @$pb.TagNumber(4)
  set resolution($core.double value) => $_setDouble(3, value);
  @$pb.TagNumber(4)
  $core.bool hasResolution() => $_has(3);
  @$pb.TagNumber(4)
  void clearResolution() => $_clearField(4);

  /// Map coordinates of the lower-left corner of the lower-left pixel. The image is stored top row
  /// first, so pixel (col, row) covers x = origin_x + col*resolution, y = origin_y + (height-1-row)*resolution.
  @$pb.TagNumber(5)
  $core.double get originX => $_getN(4);
  @$pb.TagNumber(5)
  set originX($core.double value) => $_setDouble(4, value);
  @$pb.TagNumber(5)
  $core.bool hasOriginX() => $_has(4);
  @$pb.TagNumber(5)
  void clearOriginX() => $_clearField(5);

  @$pb.TagNumber(6)
  $core.double get originY => $_getN(5);
  @$pb.TagNumber(6)
  set originY($core.double value) => $_setDouble(5, value);
  @$pb.TagNumber(6)
  $core.bool hasOriginY() => $_has(5);
  @$pb.TagNumber(6)
  void clearOriginY() => $_clearField(6);

  /// 8-bit greyscale PNG: 0 = wall/obstacle, 254 = free floor, 205 = not seen yet; values in between
  /// are "probably occupied" (darker = more likely).
  @$pb.TagNumber(7)
  $core.List<$core.int> get png => $_getN(6);
  @$pb.TagNumber(7)
  set png($core.List<$core.int> value) => $_setBytes(6, value);
  @$pb.TagNumber(7)
  $core.bool hasPng() => $_has(6);
  @$pb.TagNumber(7)
  void clearPng() => $_clearField(7);

  @$pb.TagNumber(8)
  $fixnum.Int64 get revision => $_getI64(7);
  @$pb.TagNumber(8)
  set revision($fixnum.Int64 value) => $_setInt64(7, value);
  @$pb.TagNumber(8)
  $core.bool hasRevision() => $_has(7);
  @$pb.TagNumber(8)
  void clearRevision() => $_clearField(8);

  @$pb.TagNumber(9)
  $core.bool get building => $_getBF(8);
  @$pb.TagNumber(9)
  set building($core.bool value) => $_setBool(8, value);
  @$pb.TagNumber(9)
  $core.bool hasBuilding() => $_has(8);
  @$pb.TagNumber(9)
  void clearBuilding() => $_clearField(9);
}

class NavStatus extends $pb.GeneratedMessage {
  factory NavStatus({
    NavState? state,
    $core.String? task,
    Pose2D? goal,
    $core.bool? hasGoal_4,
    $core.Iterable<$core.double>? pathXy,
    $core.double? distanceRemaining,
    $core.int? waypointIndex,
    $core.int? waypointCount,
    $core.String? message,
    $core.String? targetPlaceId,
  }) {
    final result = NavStatus._();
    if (state != null) result.state = state;
    if (task != null) result.task = task;
    if (goal != null) result.goal = goal;
    if (hasGoal_4 != null) result.hasGoal_4 = hasGoal_4;
    if (pathXy != null) result.pathXy.addAll(pathXy);
    if (distanceRemaining != null) result.distanceRemaining = distanceRemaining;
    if (waypointIndex != null) result.waypointIndex = waypointIndex;
    if (waypointCount != null) result.waypointCount = waypointCount;
    if (message != null) result.message = message;
    if (targetPlaceId != null) result.targetPlaceId = targetPlaceId;
    return result;
  }

  NavStatus._();

  factory NavStatus.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      NavStatus()..mergeFromBuffer(data, registry);
  factory NavStatus.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      NavStatus()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'NavStatus',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'brickpi.nav.v1'),
      createEmptyInstance: NavStatus.$_createMessage)
    ..aE<NavState>(1, _omitFieldNames ? '' : 'state',
        enumValues: NavState.values)
    ..aOS(2, _omitFieldNames ? '' : 'task')
    ..aOM<Pose2D>(3, _omitFieldNames ? '' : 'goal',
        subBuilder: Pose2D.$_createMessage)
    ..aOB(4, _omitFieldNames ? '' : 'hasGoal')
    ..p<$core.double>(5, _omitFieldNames ? '' : 'pathXy', $pb.PbFieldType.KF)
    ..aD(6, _omitFieldNames ? '' : 'distanceRemaining')
    ..aI(7, _omitFieldNames ? '' : 'waypointIndex',
        fieldType: $pb.PbFieldType.OU3)
    ..aI(8, _omitFieldNames ? '' : 'waypointCount',
        fieldType: $pb.PbFieldType.OU3)
    ..aOS(9, _omitFieldNames ? '' : 'message')
    ..aOS(10, _omitFieldNames ? '' : 'targetPlaceId')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  NavStatus clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  NavStatus copyWith(void Function(NavStatus) updates) =>
      super.copyWith((message) => updates(message as NavStatus)) as NavStatus;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use NavStatus() / NavStatus.new instead')
  static NavStatus create() => NavStatus._();
  static $pb.GeneratedMessage $_createMessage() => NavStatus._();
  @$core.override
  NavStatus createEmptyInstance() => NavStatus._();
  @$core.pragma('dart2js:noInline')
  static NavStatus getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<NavStatus>(NavStatus.$_createMessage);
  static NavStatus? _defaultInstance;

  @$pb.TagNumber(1)
  NavState get state => $_getN(0);
  @$pb.TagNumber(1)
  set state(NavState value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasState() => $_has(0);
  @$pb.TagNumber(1)
  void clearState() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get task => $_getSZ(1);
  @$pb.TagNumber(2)
  set task($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasTask() => $_has(1);
  @$pb.TagNumber(2)
  void clearTask() => $_clearField(2);

  @$pb.TagNumber(3)
  Pose2D get goal => $_getN(2);
  @$pb.TagNumber(3)
  set goal(Pose2D value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasGoal() => $_has(2);
  @$pb.TagNumber(3)
  void clearGoal() => $_clearField(3);
  @$pb.TagNumber(3)
  Pose2D ensureGoal() => $_ensure(2);

  @$pb.TagNumber(4)
  $core.bool get hasGoal_4 => $_getBF(3);
  @$pb.TagNumber(4)
  set hasGoal_4($core.bool value) => $_setBool(3, value);
  @$pb.TagNumber(4)
  $core.bool hasHasGoal_4() => $_has(3);
  @$pb.TagNumber(4)
  void clearHasGoal_4() => $_clearField(4);

  @$pb.TagNumber(5)
  $pb.PbList<$core.double> get pathXy => $_getList(4);

  @$pb.TagNumber(6)
  $core.double get distanceRemaining => $_getN(5);
  @$pb.TagNumber(6)
  set distanceRemaining($core.double value) => $_setDouble(5, value);
  @$pb.TagNumber(6)
  $core.bool hasDistanceRemaining() => $_has(5);
  @$pb.TagNumber(6)
  void clearDistanceRemaining() => $_clearField(6);

  @$pb.TagNumber(7)
  $core.int get waypointIndex => $_getIZ(6);
  @$pb.TagNumber(7)
  set waypointIndex($core.int value) => $_setUnsignedInt32(6, value);
  @$pb.TagNumber(7)
  $core.bool hasWaypointIndex() => $_has(6);
  @$pb.TagNumber(7)
  void clearWaypointIndex() => $_clearField(7);

  @$pb.TagNumber(8)
  $core.int get waypointCount => $_getIZ(7);
  @$pb.TagNumber(8)
  set waypointCount($core.int value) => $_setUnsignedInt32(7, value);
  @$pb.TagNumber(8)
  $core.bool hasWaypointCount() => $_has(7);
  @$pb.TagNumber(8)
  void clearWaypointCount() => $_clearField(8);

  @$pb.TagNumber(9)
  $core.String get message => $_getSZ(8);
  @$pb.TagNumber(9)
  set message($core.String value) => $_setString(8, value);
  @$pb.TagNumber(9)
  $core.bool hasMessage() => $_has(8);
  @$pb.TagNumber(9)
  void clearMessage() => $_clearField(9);

  @$pb.TagNumber(10)
  $core.String get targetPlaceId => $_getSZ(9);
  @$pb.TagNumber(10)
  set targetPlaceId($core.String value) => $_setString(9, value);
  @$pb.TagNumber(10)
  $core.bool hasTargetPlaceId() => $_has(9);
  @$pb.TagNumber(10)
  void clearTargetPlaceId() => $_clearField(10);
}

class Notice extends $pb.GeneratedMessage {
  factory Notice({
    Notice_Level? level,
    $core.String? text,
  }) {
    final result = Notice._();
    if (level != null) result.level = level;
    if (text != null) result.text = text;
    return result;
  }

  Notice._();

  factory Notice.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Notice()..mergeFromBuffer(data, registry);
  factory Notice.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Notice()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Notice',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'brickpi.nav.v1'),
      createEmptyInstance: Notice.$_createMessage)
    ..aE<Notice_Level>(1, _omitFieldNames ? '' : 'level',
        enumValues: Notice_Level.values)
    ..aOS(2, _omitFieldNames ? '' : 'text')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Notice clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Notice copyWith(void Function(Notice) updates) =>
      super.copyWith((message) => updates(message as Notice)) as Notice;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Notice() / Notice.new instead')
  static Notice create() => Notice._();
  static $pb.GeneratedMessage $_createMessage() => Notice._();
  @$core.override
  Notice createEmptyInstance() => Notice._();
  @$core.pragma('dart2js:noInline')
  static Notice getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Notice>(Notice.$_createMessage);
  static Notice? _defaultInstance;

  @$pb.TagNumber(1)
  Notice_Level get level => $_getN(0);
  @$pb.TagNumber(1)
  set level(Notice_Level value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasLevel() => $_has(0);
  @$pb.TagNumber(1)
  void clearLevel() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get text => $_getSZ(1);
  @$pb.TagNumber(2)
  set text($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasText() => $_has(1);
  @$pb.TagNumber(2)
  void clearText() => $_clearField(2);
}

class DriveCommand extends $pb.GeneratedMessage {
  factory DriveCommand({
    $core.double? linear,
    $core.double? angular,
    $core.double? speedScale,
  }) {
    final result = DriveCommand._();
    if (linear != null) result.linear = linear;
    if (angular != null) result.angular = angular;
    if (speedScale != null) result.speedScale = speedScale;
    return result;
  }

  DriveCommand._();

  factory DriveCommand.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      DriveCommand()..mergeFromBuffer(data, registry);
  factory DriveCommand.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      DriveCommand()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'DriveCommand',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'brickpi.nav.v1'),
      createEmptyInstance: DriveCommand.$_createMessage)
    ..aD(1, _omitFieldNames ? '' : 'linear')
    ..aD(2, _omitFieldNames ? '' : 'angular')
    ..aD(3, _omitFieldNames ? '' : 'speedScale')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  DriveCommand clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  DriveCommand copyWith(void Function(DriveCommand) updates) =>
      super.copyWith((message) => updates(message as DriveCommand))
          as DriveCommand;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use DriveCommand() / DriveCommand.new instead')
  static DriveCommand create() => DriveCommand._();
  static $pb.GeneratedMessage $_createMessage() => DriveCommand._();
  @$core.override
  DriveCommand createEmptyInstance() => DriveCommand._();
  @$core.pragma('dart2js:noInline')
  static DriveCommand getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<DriveCommand>(
          DriveCommand.$_createMessage);
  static DriveCommand? _defaultInstance;

  @$pb.TagNumber(1)
  $core.double get linear => $_getN(0);
  @$pb.TagNumber(1)
  set linear($core.double value) => $_setDouble(0, value);
  @$pb.TagNumber(1)
  $core.bool hasLinear() => $_has(0);
  @$pb.TagNumber(1)
  void clearLinear() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.double get angular => $_getN(1);
  @$pb.TagNumber(2)
  set angular($core.double value) => $_setDouble(1, value);
  @$pb.TagNumber(2)
  $core.bool hasAngular() => $_has(1);
  @$pb.TagNumber(2)
  void clearAngular() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.double get speedScale => $_getN(2);
  @$pb.TagNumber(3)
  set speedScale($core.double value) => $_setDouble(2, value);
  @$pb.TagNumber(3)
  $core.bool hasSpeedScale() => $_has(2);
  @$pb.TagNumber(3)
  void clearSpeedScale() => $_clearField(3);
}

class DriveReply extends $pb.GeneratedMessage {
  factory DriveReply({
    $core.bool? accepted,
    $core.String? message,
    $core.double? linear,
    $core.double? angular,
  }) {
    final result = DriveReply._();
    if (accepted != null) result.accepted = accepted;
    if (message != null) result.message = message;
    if (linear != null) result.linear = linear;
    if (angular != null) result.angular = angular;
    return result;
  }

  DriveReply._();

  factory DriveReply.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      DriveReply()..mergeFromBuffer(data, registry);
  factory DriveReply.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      DriveReply()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'DriveReply',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'brickpi.nav.v1'),
      createEmptyInstance: DriveReply.$_createMessage)
    ..aOB(1, _omitFieldNames ? '' : 'accepted')
    ..aOS(2, _omitFieldNames ? '' : 'message')
    ..aD(3, _omitFieldNames ? '' : 'linear')
    ..aD(4, _omitFieldNames ? '' : 'angular')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  DriveReply clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  DriveReply copyWith(void Function(DriveReply) updates) =>
      super.copyWith((message) => updates(message as DriveReply)) as DriveReply;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use DriveReply() / DriveReply.new instead')
  static DriveReply create() => DriveReply._();
  static $pb.GeneratedMessage $_createMessage() => DriveReply._();
  @$core.override
  DriveReply createEmptyInstance() => DriveReply._();
  @$core.pragma('dart2js:noInline')
  static DriveReply getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<DriveReply>(DriveReply.$_createMessage);
  static DriveReply? _defaultInstance;

  @$pb.TagNumber(1)
  $core.bool get accepted => $_getBF(0);
  @$pb.TagNumber(1)
  set accepted($core.bool value) => $_setBool(0, value);
  @$pb.TagNumber(1)
  $core.bool hasAccepted() => $_has(0);
  @$pb.TagNumber(1)
  void clearAccepted() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get message => $_getSZ(1);
  @$pb.TagNumber(2)
  set message($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasMessage() => $_has(1);
  @$pb.TagNumber(2)
  void clearMessage() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.double get linear => $_getN(2);
  @$pb.TagNumber(3)
  set linear($core.double value) => $_setDouble(2, value);
  @$pb.TagNumber(3)
  $core.bool hasLinear() => $_has(2);
  @$pb.TagNumber(3)
  void clearLinear() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.double get angular => $_getN(3);
  @$pb.TagNumber(4)
  set angular($core.double value) => $_setDouble(3, value);
  @$pb.TagNumber(4)
  $core.bool hasAngular() => $_has(3);
  @$pb.TagNumber(4)
  void clearAngular() => $_clearField(4);
}

class StartMappingRequest extends $pb.GeneratedMessage {
  factory StartMappingRequest({
    $core.String? recording,
    $core.double? replayRate,
  }) {
    final result = StartMappingRequest._();
    if (recording != null) result.recording = recording;
    if (replayRate != null) result.replayRate = replayRate;
    return result;
  }

  StartMappingRequest._();

  factory StartMappingRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      StartMappingRequest()..mergeFromBuffer(data, registry);
  factory StartMappingRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      StartMappingRequest()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'StartMappingRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'brickpi.nav.v1'),
      createEmptyInstance: StartMappingRequest.$_createMessage)
    ..aOS(1, _omitFieldNames ? '' : 'recording')
    ..aD(2, _omitFieldNames ? '' : 'replayRate')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  StartMappingRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  StartMappingRequest copyWith(void Function(StartMappingRequest) updates) =>
      super.copyWith((message) => updates(message as StartMappingRequest))
          as StartMappingRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core
      .Deprecated('Use StartMappingRequest() / StartMappingRequest.new instead')
  static StartMappingRequest create() => StartMappingRequest._();
  static $pb.GeneratedMessage $_createMessage() => StartMappingRequest._();
  @$core.override
  StartMappingRequest createEmptyInstance() => StartMappingRequest._();
  @$core.pragma('dart2js:noInline')
  static StartMappingRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<StartMappingRequest>(
          StartMappingRequest.$_createMessage);
  static StartMappingRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get recording => $_getSZ(0);
  @$pb.TagNumber(1)
  set recording($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasRecording() => $_has(0);
  @$pb.TagNumber(1)
  void clearRecording() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.double get replayRate => $_getN(1);
  @$pb.TagNumber(2)
  set replayRate($core.double value) => $_setDouble(1, value);
  @$pb.TagNumber(2)
  $core.bool hasReplayRate() => $_has(1);
  @$pb.TagNumber(2)
  void clearReplayRate() => $_clearField(2);
}

class FinishMappingRequest extends $pb.GeneratedMessage {
  factory FinishMappingRequest({
    $core.String? mapName,
  }) {
    final result = FinishMappingRequest._();
    if (mapName != null) result.mapName = mapName;
    return result;
  }

  FinishMappingRequest._();

  factory FinishMappingRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      FinishMappingRequest()..mergeFromBuffer(data, registry);
  factory FinishMappingRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      FinishMappingRequest()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'FinishMappingRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'brickpi.nav.v1'),
      createEmptyInstance: FinishMappingRequest.$_createMessage)
    ..aOS(1, _omitFieldNames ? '' : 'mapName')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  FinishMappingRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  FinishMappingRequest copyWith(void Function(FinishMappingRequest) updates) =>
      super.copyWith((message) => updates(message as FinishMappingRequest))
          as FinishMappingRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated(
      'Use FinishMappingRequest() / FinishMappingRequest.new instead')
  static FinishMappingRequest create() => FinishMappingRequest._();
  static $pb.GeneratedMessage $_createMessage() => FinishMappingRequest._();
  @$core.override
  FinishMappingRequest createEmptyInstance() => FinishMappingRequest._();
  @$core.pragma('dart2js:noInline')
  static FinishMappingRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<FinishMappingRequest>(
          FinishMappingRequest.$_createMessage);
  static FinishMappingRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get mapName => $_getSZ(0);
  @$pb.TagNumber(1)
  set mapName($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasMapName() => $_has(0);
  @$pb.TagNumber(1)
  void clearMapName() => $_clearField(1);
}

class StartNavigationRequest extends $pb.GeneratedMessage {
  factory StartNavigationRequest({
    $core.String? mapName,
  }) {
    final result = StartNavigationRequest._();
    if (mapName != null) result.mapName = mapName;
    return result;
  }

  StartNavigationRequest._();

  factory StartNavigationRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      StartNavigationRequest()..mergeFromBuffer(data, registry);
  factory StartNavigationRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      StartNavigationRequest()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'StartNavigationRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'brickpi.nav.v1'),
      createEmptyInstance: StartNavigationRequest.$_createMessage)
    ..aOS(1, _omitFieldNames ? '' : 'mapName')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  StartNavigationRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  StartNavigationRequest copyWith(
          void Function(StartNavigationRequest) updates) =>
      super.copyWith((message) => updates(message as StartNavigationRequest))
          as StartNavigationRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated(
      'Use StartNavigationRequest() / StartNavigationRequest.new instead')
  static StartNavigationRequest create() => StartNavigationRequest._();
  static $pb.GeneratedMessage $_createMessage() => StartNavigationRequest._();
  @$core.override
  StartNavigationRequest createEmptyInstance() => StartNavigationRequest._();
  @$core.pragma('dart2js:noInline')
  static StartNavigationRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<StartNavigationRequest>(
          StartNavigationRequest.$_createMessage);
  static StartNavigationRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get mapName => $_getSZ(0);
  @$pb.TagNumber(1)
  set mapName($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasMapName() => $_has(0);
  @$pb.TagNumber(1)
  void clearMapName() => $_clearField(1);
}

class MapRequest extends $pb.GeneratedMessage {
  factory MapRequest({
    $core.String? mapName,
  }) {
    final result = MapRequest._();
    if (mapName != null) result.mapName = mapName;
    return result;
  }

  MapRequest._();

  factory MapRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      MapRequest()..mergeFromBuffer(data, registry);
  factory MapRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      MapRequest()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'MapRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'brickpi.nav.v1'),
      createEmptyInstance: MapRequest.$_createMessage)
    ..aOS(1, _omitFieldNames ? '' : 'mapName')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MapRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MapRequest copyWith(void Function(MapRequest) updates) =>
      super.copyWith((message) => updates(message as MapRequest)) as MapRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use MapRequest() / MapRequest.new instead')
  static MapRequest create() => MapRequest._();
  static $pb.GeneratedMessage $_createMessage() => MapRequest._();
  @$core.override
  MapRequest createEmptyInstance() => MapRequest._();
  @$core.pragma('dart2js:noInline')
  static MapRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<MapRequest>(MapRequest.$_createMessage);
  static MapRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get mapName => $_getSZ(0);
  @$pb.TagNumber(1)
  set mapName($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasMapName() => $_has(0);
  @$pb.TagNumber(1)
  void clearMapName() => $_clearField(1);
}

class RenameMapRequest extends $pb.GeneratedMessage {
  factory RenameMapRequest({
    $core.String? mapName,
    $core.String? newName,
  }) {
    final result = RenameMapRequest._();
    if (mapName != null) result.mapName = mapName;
    if (newName != null) result.newName = newName;
    return result;
  }

  RenameMapRequest._();

  factory RenameMapRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RenameMapRequest()..mergeFromBuffer(data, registry);
  factory RenameMapRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RenameMapRequest()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RenameMapRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'brickpi.nav.v1'),
      createEmptyInstance: RenameMapRequest.$_createMessage)
    ..aOS(1, _omitFieldNames ? '' : 'mapName')
    ..aOS(2, _omitFieldNames ? '' : 'newName')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RenameMapRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RenameMapRequest copyWith(void Function(RenameMapRequest) updates) =>
      super.copyWith((message) => updates(message as RenameMapRequest))
          as RenameMapRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use RenameMapRequest() / RenameMapRequest.new instead')
  static RenameMapRequest create() => RenameMapRequest._();
  static $pb.GeneratedMessage $_createMessage() => RenameMapRequest._();
  @$core.override
  RenameMapRequest createEmptyInstance() => RenameMapRequest._();
  @$core.pragma('dart2js:noInline')
  static RenameMapRequest getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<RenameMapRequest>(
          RenameMapRequest.$_createMessage);
  static RenameMapRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get mapName => $_getSZ(0);
  @$pb.TagNumber(1)
  set mapName($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasMapName() => $_has(0);
  @$pb.TagNumber(1)
  void clearMapName() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get newName => $_getSZ(1);
  @$pb.TagNumber(2)
  set newName($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasNewName() => $_has(1);
  @$pb.TagNumber(2)
  void clearNewName() => $_clearField(2);
}

class MapInfo extends $pb.GeneratedMessage {
  factory MapInfo({
    $core.String? name,
    $fixnum.Int64? created,
    $core.int? width,
    $core.int? height,
    $core.double? resolution,
    $core.int? placeCount,
    $core.int? routeCount,
    $core.List<$core.int>? thumbnailPng,
    $core.bool? edited,
  }) {
    final result = MapInfo._();
    if (name != null) result.name = name;
    if (created != null) result.created = created;
    if (width != null) result.width = width;
    if (height != null) result.height = height;
    if (resolution != null) result.resolution = resolution;
    if (placeCount != null) result.placeCount = placeCount;
    if (routeCount != null) result.routeCount = routeCount;
    if (thumbnailPng != null) result.thumbnailPng = thumbnailPng;
    if (edited != null) result.edited = edited;
    return result;
  }

  MapInfo._();

  factory MapInfo.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      MapInfo()..mergeFromBuffer(data, registry);
  factory MapInfo.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      MapInfo()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'MapInfo',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'brickpi.nav.v1'),
      createEmptyInstance: MapInfo.$_createMessage)
    ..aOS(1, _omitFieldNames ? '' : 'name')
    ..aInt64(2, _omitFieldNames ? '' : 'created')
    ..aI(3, _omitFieldNames ? '' : 'width', fieldType: $pb.PbFieldType.OU3)
    ..aI(4, _omitFieldNames ? '' : 'height', fieldType: $pb.PbFieldType.OU3)
    ..aD(5, _omitFieldNames ? '' : 'resolution')
    ..aI(6, _omitFieldNames ? '' : 'placeCount', fieldType: $pb.PbFieldType.OU3)
    ..aI(7, _omitFieldNames ? '' : 'routeCount', fieldType: $pb.PbFieldType.OU3)
    ..a<$core.List<$core.int>>(
        8, _omitFieldNames ? '' : 'thumbnailPng', $pb.PbFieldType.OY)
    ..aOB(9, _omitFieldNames ? '' : 'edited')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MapInfo clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MapInfo copyWith(void Function(MapInfo) updates) =>
      super.copyWith((message) => updates(message as MapInfo)) as MapInfo;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use MapInfo() / MapInfo.new instead')
  static MapInfo create() => MapInfo._();
  static $pb.GeneratedMessage $_createMessage() => MapInfo._();
  @$core.override
  MapInfo createEmptyInstance() => MapInfo._();
  @$core.pragma('dart2js:noInline')
  static MapInfo getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<MapInfo>(MapInfo.$_createMessage);
  static MapInfo? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get name => $_getSZ(0);
  @$pb.TagNumber(1)
  set name($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasName() => $_has(0);
  @$pb.TagNumber(1)
  void clearName() => $_clearField(1);

  @$pb.TagNumber(2)
  $fixnum.Int64 get created => $_getI64(1);
  @$pb.TagNumber(2)
  set created($fixnum.Int64 value) => $_setInt64(1, value);
  @$pb.TagNumber(2)
  $core.bool hasCreated() => $_has(1);
  @$pb.TagNumber(2)
  void clearCreated() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get width => $_getIZ(2);
  @$pb.TagNumber(3)
  set width($core.int value) => $_setUnsignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasWidth() => $_has(2);
  @$pb.TagNumber(3)
  void clearWidth() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.int get height => $_getIZ(3);
  @$pb.TagNumber(4)
  set height($core.int value) => $_setUnsignedInt32(3, value);
  @$pb.TagNumber(4)
  $core.bool hasHeight() => $_has(3);
  @$pb.TagNumber(4)
  void clearHeight() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.double get resolution => $_getN(4);
  @$pb.TagNumber(5)
  set resolution($core.double value) => $_setDouble(4, value);
  @$pb.TagNumber(5)
  $core.bool hasResolution() => $_has(4);
  @$pb.TagNumber(5)
  void clearResolution() => $_clearField(5);

  @$pb.TagNumber(6)
  $core.int get placeCount => $_getIZ(5);
  @$pb.TagNumber(6)
  set placeCount($core.int value) => $_setUnsignedInt32(5, value);
  @$pb.TagNumber(6)
  $core.bool hasPlaceCount() => $_has(5);
  @$pb.TagNumber(6)
  void clearPlaceCount() => $_clearField(6);

  @$pb.TagNumber(7)
  $core.int get routeCount => $_getIZ(6);
  @$pb.TagNumber(7)
  set routeCount($core.int value) => $_setUnsignedInt32(6, value);
  @$pb.TagNumber(7)
  $core.bool hasRouteCount() => $_has(6);
  @$pb.TagNumber(7)
  void clearRouteCount() => $_clearField(7);

  @$pb.TagNumber(8)
  $core.List<$core.int> get thumbnailPng => $_getN(7);
  @$pb.TagNumber(8)
  set thumbnailPng($core.List<$core.int> value) => $_setBytes(7, value);
  @$pb.TagNumber(8)
  $core.bool hasThumbnailPng() => $_has(7);
  @$pb.TagNumber(8)
  void clearThumbnailPng() => $_clearField(8);

  @$pb.TagNumber(9)
  $core.bool get edited => $_getBF(8);
  @$pb.TagNumber(9)
  set edited($core.bool value) => $_setBool(8, value);
  @$pb.TagNumber(9)
  $core.bool hasEdited() => $_has(8);
  @$pb.TagNumber(9)
  void clearEdited() => $_clearField(9);
}

/// The picture of a saved map after cleaning it up on the screen (removing specks, drawing walls).
/// Size and placement stay as they are; only the cells change.
class SaveMapImageRequest extends $pb.GeneratedMessage {
  factory SaveMapImageRequest({
    $core.String? mapName,
    $core.int? width,
    $core.int? height,
    $core.List<$core.int>? grey,
  }) {
    final result = SaveMapImageRequest._();
    if (mapName != null) result.mapName = mapName;
    if (width != null) result.width = width;
    if (height != null) result.height = height;
    if (grey != null) result.grey = grey;
    return result;
  }

  SaveMapImageRequest._();

  factory SaveMapImageRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      SaveMapImageRequest()..mergeFromBuffer(data, registry);
  factory SaveMapImageRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      SaveMapImageRequest()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SaveMapImageRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'brickpi.nav.v1'),
      createEmptyInstance: SaveMapImageRequest.$_createMessage)
    ..aOS(1, _omitFieldNames ? '' : 'mapName')
    ..aI(2, _omitFieldNames ? '' : 'width', fieldType: $pb.PbFieldType.OU3)
    ..aI(3, _omitFieldNames ? '' : 'height', fieldType: $pb.PbFieldType.OU3)
    ..a<$core.List<$core.int>>(
        4, _omitFieldNames ? '' : 'grey', $pb.PbFieldType.OY)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SaveMapImageRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SaveMapImageRequest copyWith(void Function(SaveMapImageRequest) updates) =>
      super.copyWith((message) => updates(message as SaveMapImageRequest))
          as SaveMapImageRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core
      .Deprecated('Use SaveMapImageRequest() / SaveMapImageRequest.new instead')
  static SaveMapImageRequest create() => SaveMapImageRequest._();
  static $pb.GeneratedMessage $_createMessage() => SaveMapImageRequest._();
  @$core.override
  SaveMapImageRequest createEmptyInstance() => SaveMapImageRequest._();
  @$core.pragma('dart2js:noInline')
  static SaveMapImageRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<SaveMapImageRequest>(
          SaveMapImageRequest.$_createMessage);
  static SaveMapImageRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get mapName => $_getSZ(0);
  @$pb.TagNumber(1)
  set mapName($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasMapName() => $_has(0);
  @$pb.TagNumber(1)
  void clearMapName() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get width => $_getIZ(1);
  @$pb.TagNumber(2)
  set width($core.int value) => $_setUnsignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasWidth() => $_has(1);
  @$pb.TagNumber(2)
  void clearWidth() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.int get height => $_getIZ(2);
  @$pb.TagNumber(3)
  set height($core.int value) => $_setUnsignedInt32(2, value);
  @$pb.TagNumber(3)
  $core.bool hasHeight() => $_has(2);
  @$pb.TagNumber(3)
  void clearHeight() => $_clearField(3);

  /// One byte per pixel, top row first, with the grey values of MapImage: 0 = wall, 254 = free floor,
  /// 205 = not seen. Other values are refused.
  @$pb.TagNumber(4)
  $core.List<$core.int> get grey => $_getN(3);
  @$pb.TagNumber(4)
  set grey($core.List<$core.int> value) => $_setBytes(3, value);
  @$pb.TagNumber(4)
  $core.bool hasGrey() => $_has(3);
  @$pb.TagNumber(4)
  void clearGrey() => $_clearField(4);
}

class MapList extends $pb.GeneratedMessage {
  factory MapList({
    $core.Iterable<MapInfo>? maps,
  }) {
    final result = MapList._();
    if (maps != null) result.maps.addAll(maps);
    return result;
  }

  MapList._();

  factory MapList.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      MapList()..mergeFromBuffer(data, registry);
  factory MapList.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      MapList()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'MapList',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'brickpi.nav.v1'),
      createEmptyInstance: MapList.$_createMessage)
    ..pPM<MapInfo>(1, _omitFieldNames ? '' : 'maps',
        subBuilder: MapInfo.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MapList clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  MapList copyWith(void Function(MapList) updates) =>
      super.copyWith((message) => updates(message as MapList)) as MapList;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use MapList() / MapList.new instead')
  static MapList create() => MapList._();
  static $pb.GeneratedMessage $_createMessage() => MapList._();
  @$core.override
  MapList createEmptyInstance() => MapList._();
  @$core.pragma('dart2js:noInline')
  static MapList getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<MapList>(MapList.$_createMessage);
  static MapList? _defaultInstance;

  @$pb.TagNumber(1)
  $pb.PbList<MapInfo> get maps => $_getList(0);
}

class Place extends $pb.GeneratedMessage {
  factory Place({
    $core.String? id,
    $core.String? name,
    PlaceKind? kind,
    Pose2D? pose,
    $core.double? sizeX,
    $core.double? sizeY,
    $core.String? icon,
    $core.bool? hasApproach,
    Pose2D? approach_9,
  }) {
    final result = Place._();
    if (id != null) result.id = id;
    if (name != null) result.name = name;
    if (kind != null) result.kind = kind;
    if (pose != null) result.pose = pose;
    if (sizeX != null) result.sizeX = sizeX;
    if (sizeY != null) result.sizeY = sizeY;
    if (icon != null) result.icon = icon;
    if (hasApproach != null) result.hasApproach = hasApproach;
    if (approach_9 != null) result.approach_9 = approach_9;
    return result;
  }

  Place._();

  factory Place.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Place()..mergeFromBuffer(data, registry);
  factory Place.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Place()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Place',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'brickpi.nav.v1'),
      createEmptyInstance: Place.$_createMessage)
    ..aOS(1, _omitFieldNames ? '' : 'id')
    ..aOS(2, _omitFieldNames ? '' : 'name')
    ..aE<PlaceKind>(3, _omitFieldNames ? '' : 'kind',
        enumValues: PlaceKind.values)
    ..aOM<Pose2D>(4, _omitFieldNames ? '' : 'pose',
        subBuilder: Pose2D.$_createMessage)
    ..aD(5, _omitFieldNames ? '' : 'sizeX')
    ..aD(6, _omitFieldNames ? '' : 'sizeY')
    ..aOS(7, _omitFieldNames ? '' : 'icon')
    ..aOB(8, _omitFieldNames ? '' : 'hasApproach')
    ..aOM<Pose2D>(9, _omitFieldNames ? '' : 'approach',
        subBuilder: Pose2D.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Place clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Place copyWith(void Function(Place) updates) =>
      super.copyWith((message) => updates(message as Place)) as Place;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Place() / Place.new instead')
  static Place create() => Place._();
  static $pb.GeneratedMessage $_createMessage() => Place._();
  @$core.override
  Place createEmptyInstance() => Place._();
  @$core.pragma('dart2js:noInline')
  static Place getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Place>(Place.$_createMessage);
  static Place? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get id => $_getSZ(0);
  @$pb.TagNumber(1)
  set id($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasId() => $_has(0);
  @$pb.TagNumber(1)
  void clearId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get name => $_getSZ(1);
  @$pb.TagNumber(2)
  set name($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasName() => $_has(1);
  @$pb.TagNumber(2)
  void clearName() => $_clearField(2);

  @$pb.TagNumber(3)
  PlaceKind get kind => $_getN(2);
  @$pb.TagNumber(3)
  set kind(PlaceKind value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasKind() => $_has(2);
  @$pb.TagNumber(3)
  void clearKind() => $_clearField(3);

  /// WAYPOINT: where the robot stops and which way it faces.
  /// FURNITURE / NO_GO: centre of the rectangle; yaw = direction its front faces.
  /// CHARGER: where the robot stands while charging; yaw = robot heading when docked.
  @$pb.TagNumber(4)
  Pose2D get pose => $_getN(3);
  @$pb.TagNumber(4)
  set pose(Pose2D value) => $_setField(4, value);
  @$pb.TagNumber(4)
  $core.bool hasPose() => $_has(3);
  @$pb.TagNumber(4)
  void clearPose() => $_clearField(4);
  @$pb.TagNumber(4)
  Pose2D ensurePose() => $_ensure(3);

  @$pb.TagNumber(5)
  $core.double get sizeX => $_getN(4);
  @$pb.TagNumber(5)
  set sizeX($core.double value) => $_setDouble(4, value);
  @$pb.TagNumber(5)
  $core.bool hasSizeX() => $_has(4);
  @$pb.TagNumber(5)
  void clearSizeX() => $_clearField(5);

  @$pb.TagNumber(6)
  $core.double get sizeY => $_getN(5);
  @$pb.TagNumber(6)
  set sizeY($core.double value) => $_setDouble(5, value);
  @$pb.TagNumber(6)
  $core.bool hasSizeY() => $_has(5);
  @$pb.TagNumber(6)
  void clearSizeY() => $_clearField(6);

  @$pb.TagNumber(7)
  $core.String get icon => $_getSZ(6);
  @$pb.TagNumber(7)
  set icon($core.String value) => $_setString(6, value);
  @$pb.TagNumber(7)
  $core.bool hasIcon() => $_has(6);
  @$pb.TagNumber(7)
  void clearIcon() => $_clearField(7);

  /// FURNITURE: where the robot stops when sent to it. When has_approach is false the server uses the
  /// point in front of the furniture, facing it.
  @$pb.TagNumber(8)
  $core.bool get hasApproach => $_getBF(7);
  @$pb.TagNumber(8)
  set hasApproach($core.bool value) => $_setBool(7, value);
  @$pb.TagNumber(8)
  $core.bool hasHasApproach() => $_has(7);
  @$pb.TagNumber(8)
  void clearHasApproach() => $_clearField(8);

  @$pb.TagNumber(9)
  Pose2D get approach_9 => $_getN(8);
  @$pb.TagNumber(9)
  set approach_9(Pose2D value) => $_setField(9, value);
  @$pb.TagNumber(9)
  $core.bool hasApproach_9() => $_has(8);
  @$pb.TagNumber(9)
  void clearApproach_9() => $_clearField(9);
  @$pb.TagNumber(9)
  Pose2D ensureApproach_9() => $_ensure(8);
}

class PlaceList extends $pb.GeneratedMessage {
  factory PlaceList({
    $core.String? mapName,
    $core.Iterable<Place>? places,
  }) {
    final result = PlaceList._();
    if (mapName != null) result.mapName = mapName;
    if (places != null) result.places.addAll(places);
    return result;
  }

  PlaceList._();

  factory PlaceList.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      PlaceList()..mergeFromBuffer(data, registry);
  factory PlaceList.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      PlaceList()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'PlaceList',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'brickpi.nav.v1'),
      createEmptyInstance: PlaceList.$_createMessage)
    ..aOS(1, _omitFieldNames ? '' : 'mapName')
    ..pPM<Place>(2, _omitFieldNames ? '' : 'places',
        subBuilder: Place.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PlaceList clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PlaceList copyWith(void Function(PlaceList) updates) =>
      super.copyWith((message) => updates(message as PlaceList)) as PlaceList;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use PlaceList() / PlaceList.new instead')
  static PlaceList create() => PlaceList._();
  static $pb.GeneratedMessage $_createMessage() => PlaceList._();
  @$core.override
  PlaceList createEmptyInstance() => PlaceList._();
  @$core.pragma('dart2js:noInline')
  static PlaceList getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<PlaceList>(PlaceList.$_createMessage);
  static PlaceList? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get mapName => $_getSZ(0);
  @$pb.TagNumber(1)
  set mapName($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasMapName() => $_has(0);
  @$pb.TagNumber(1)
  void clearMapName() => $_clearField(1);

  @$pb.TagNumber(2)
  $pb.PbList<Place> get places => $_getList(1);
}

class SavePlaceRequest extends $pb.GeneratedMessage {
  factory SavePlaceRequest({
    $core.String? mapName,
    Place? place,
  }) {
    final result = SavePlaceRequest._();
    if (mapName != null) result.mapName = mapName;
    if (place != null) result.place = place;
    return result;
  }

  SavePlaceRequest._();

  factory SavePlaceRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      SavePlaceRequest()..mergeFromBuffer(data, registry);
  factory SavePlaceRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      SavePlaceRequest()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SavePlaceRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'brickpi.nav.v1'),
      createEmptyInstance: SavePlaceRequest.$_createMessage)
    ..aOS(1, _omitFieldNames ? '' : 'mapName')
    ..aOM<Place>(2, _omitFieldNames ? '' : 'place',
        subBuilder: Place.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SavePlaceRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SavePlaceRequest copyWith(void Function(SavePlaceRequest) updates) =>
      super.copyWith((message) => updates(message as SavePlaceRequest))
          as SavePlaceRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use SavePlaceRequest() / SavePlaceRequest.new instead')
  static SavePlaceRequest create() => SavePlaceRequest._();
  static $pb.GeneratedMessage $_createMessage() => SavePlaceRequest._();
  @$core.override
  SavePlaceRequest createEmptyInstance() => SavePlaceRequest._();
  @$core.pragma('dart2js:noInline')
  static SavePlaceRequest getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<SavePlaceRequest>(
          SavePlaceRequest.$_createMessage);
  static SavePlaceRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get mapName => $_getSZ(0);
  @$pb.TagNumber(1)
  set mapName($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasMapName() => $_has(0);
  @$pb.TagNumber(1)
  void clearMapName() => $_clearField(1);

  @$pb.TagNumber(2)
  Place get place => $_getN(1);
  @$pb.TagNumber(2)
  set place(Place value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasPlace() => $_has(1);
  @$pb.TagNumber(2)
  void clearPlace() => $_clearField(2);
  @$pb.TagNumber(2)
  Place ensurePlace() => $_ensure(1);
}

class SavePlaceReply extends $pb.GeneratedMessage {
  factory SavePlaceReply({
    Ack? ack,
    Place? place,
  }) {
    final result = SavePlaceReply._();
    if (ack != null) result.ack = ack;
    if (place != null) result.place = place;
    return result;
  }

  SavePlaceReply._();

  factory SavePlaceReply.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      SavePlaceReply()..mergeFromBuffer(data, registry);
  factory SavePlaceReply.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      SavePlaceReply()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SavePlaceReply',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'brickpi.nav.v1'),
      createEmptyInstance: SavePlaceReply.$_createMessage)
    ..aOM<Ack>(1, _omitFieldNames ? '' : 'ack', subBuilder: Ack.$_createMessage)
    ..aOM<Place>(2, _omitFieldNames ? '' : 'place',
        subBuilder: Place.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SavePlaceReply clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SavePlaceReply copyWith(void Function(SavePlaceReply) updates) =>
      super.copyWith((message) => updates(message as SavePlaceReply))
          as SavePlaceReply;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use SavePlaceReply() / SavePlaceReply.new instead')
  static SavePlaceReply create() => SavePlaceReply._();
  static $pb.GeneratedMessage $_createMessage() => SavePlaceReply._();
  @$core.override
  SavePlaceReply createEmptyInstance() => SavePlaceReply._();
  @$core.pragma('dart2js:noInline')
  static SavePlaceReply getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<SavePlaceReply>(
          SavePlaceReply.$_createMessage);
  static SavePlaceReply? _defaultInstance;

  @$pb.TagNumber(1)
  Ack get ack => $_getN(0);
  @$pb.TagNumber(1)
  set ack(Ack value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasAck() => $_has(0);
  @$pb.TagNumber(1)
  void clearAck() => $_clearField(1);
  @$pb.TagNumber(1)
  Ack ensureAck() => $_ensure(0);

  @$pb.TagNumber(2)
  Place get place => $_getN(1);
  @$pb.TagNumber(2)
  set place(Place value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasPlace() => $_has(1);
  @$pb.TagNumber(2)
  void clearPlace() => $_clearField(2);
  @$pb.TagNumber(2)
  Place ensurePlace() => $_ensure(1);
}

class PlaceRef extends $pb.GeneratedMessage {
  factory PlaceRef({
    $core.String? mapName,
    $core.String? placeId,
  }) {
    final result = PlaceRef._();
    if (mapName != null) result.mapName = mapName;
    if (placeId != null) result.placeId = placeId;
    return result;
  }

  PlaceRef._();

  factory PlaceRef.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      PlaceRef()..mergeFromBuffer(data, registry);
  factory PlaceRef.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      PlaceRef()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'PlaceRef',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'brickpi.nav.v1'),
      createEmptyInstance: PlaceRef.$_createMessage)
    ..aOS(1, _omitFieldNames ? '' : 'mapName')
    ..aOS(2, _omitFieldNames ? '' : 'placeId')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PlaceRef clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PlaceRef copyWith(void Function(PlaceRef) updates) =>
      super.copyWith((message) => updates(message as PlaceRef)) as PlaceRef;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use PlaceRef() / PlaceRef.new instead')
  static PlaceRef create() => PlaceRef._();
  static $pb.GeneratedMessage $_createMessage() => PlaceRef._();
  @$core.override
  PlaceRef createEmptyInstance() => PlaceRef._();
  @$core.pragma('dart2js:noInline')
  static PlaceRef getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<PlaceRef>(PlaceRef.$_createMessage);
  static PlaceRef? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get mapName => $_getSZ(0);
  @$pb.TagNumber(1)
  set mapName($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasMapName() => $_has(0);
  @$pb.TagNumber(1)
  void clearMapName() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get placeId => $_getSZ(1);
  @$pb.TagNumber(2)
  set placeId($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasPlaceId() => $_has(1);
  @$pb.TagNumber(2)
  void clearPlaceId() => $_clearField(2);
}

class RouteStop extends $pb.GeneratedMessage {
  factory RouteStop({
    $core.String? placeId,
    $core.double? wait,
  }) {
    final result = RouteStop._();
    if (placeId != null) result.placeId = placeId;
    if (wait != null) result.wait = wait;
    return result;
  }

  RouteStop._();

  factory RouteStop.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RouteStop()..mergeFromBuffer(data, registry);
  factory RouteStop.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RouteStop()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RouteStop',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'brickpi.nav.v1'),
      createEmptyInstance: RouteStop.$_createMessage)
    ..aOS(1, _omitFieldNames ? '' : 'placeId')
    ..aD(2, _omitFieldNames ? '' : 'wait')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RouteStop clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RouteStop copyWith(void Function(RouteStop) updates) =>
      super.copyWith((message) => updates(message as RouteStop)) as RouteStop;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use RouteStop() / RouteStop.new instead')
  static RouteStop create() => RouteStop._();
  static $pb.GeneratedMessage $_createMessage() => RouteStop._();
  @$core.override
  RouteStop createEmptyInstance() => RouteStop._();
  @$core.pragma('dart2js:noInline')
  static RouteStop getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<RouteStop>(RouteStop.$_createMessage);
  static RouteStop? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get placeId => $_getSZ(0);
  @$pb.TagNumber(1)
  set placeId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasPlaceId() => $_has(0);
  @$pb.TagNumber(1)
  void clearPlaceId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.double get wait => $_getN(1);
  @$pb.TagNumber(2)
  set wait($core.double value) => $_setDouble(1, value);
  @$pb.TagNumber(2)
  $core.bool hasWait() => $_has(1);
  @$pb.TagNumber(2)
  void clearWait() => $_clearField(2);
}

class Route extends $pb.GeneratedMessage {
  factory Route({
    $core.String? id,
    $core.String? name,
    $core.Iterable<RouteStop>? stops,
  }) {
    final result = Route._();
    if (id != null) result.id = id;
    if (name != null) result.name = name;
    if (stops != null) result.stops.addAll(stops);
    return result;
  }

  Route._();

  factory Route.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Route()..mergeFromBuffer(data, registry);
  factory Route.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Route()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Route',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'brickpi.nav.v1'),
      createEmptyInstance: Route.$_createMessage)
    ..aOS(1, _omitFieldNames ? '' : 'id')
    ..aOS(2, _omitFieldNames ? '' : 'name')
    ..pPM<RouteStop>(3, _omitFieldNames ? '' : 'stops',
        subBuilder: RouteStop.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Route clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Route copyWith(void Function(Route) updates) =>
      super.copyWith((message) => updates(message as Route)) as Route;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Route() / Route.new instead')
  static Route create() => Route._();
  static $pb.GeneratedMessage $_createMessage() => Route._();
  @$core.override
  Route createEmptyInstance() => Route._();
  @$core.pragma('dart2js:noInline')
  static Route getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Route>(Route.$_createMessage);
  static Route? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get id => $_getSZ(0);
  @$pb.TagNumber(1)
  set id($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasId() => $_has(0);
  @$pb.TagNumber(1)
  void clearId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get name => $_getSZ(1);
  @$pb.TagNumber(2)
  set name($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasName() => $_has(1);
  @$pb.TagNumber(2)
  void clearName() => $_clearField(2);

  @$pb.TagNumber(3)
  $pb.PbList<RouteStop> get stops => $_getList(2);
}

class RouteList extends $pb.GeneratedMessage {
  factory RouteList({
    $core.String? mapName,
    $core.Iterable<Route>? routes,
  }) {
    final result = RouteList._();
    if (mapName != null) result.mapName = mapName;
    if (routes != null) result.routes.addAll(routes);
    return result;
  }

  RouteList._();

  factory RouteList.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RouteList()..mergeFromBuffer(data, registry);
  factory RouteList.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RouteList()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RouteList',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'brickpi.nav.v1'),
      createEmptyInstance: RouteList.$_createMessage)
    ..aOS(1, _omitFieldNames ? '' : 'mapName')
    ..pPM<Route>(2, _omitFieldNames ? '' : 'routes',
        subBuilder: Route.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RouteList clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RouteList copyWith(void Function(RouteList) updates) =>
      super.copyWith((message) => updates(message as RouteList)) as RouteList;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use RouteList() / RouteList.new instead')
  static RouteList create() => RouteList._();
  static $pb.GeneratedMessage $_createMessage() => RouteList._();
  @$core.override
  RouteList createEmptyInstance() => RouteList._();
  @$core.pragma('dart2js:noInline')
  static RouteList getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<RouteList>(RouteList.$_createMessage);
  static RouteList? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get mapName => $_getSZ(0);
  @$pb.TagNumber(1)
  set mapName($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasMapName() => $_has(0);
  @$pb.TagNumber(1)
  void clearMapName() => $_clearField(1);

  @$pb.TagNumber(2)
  $pb.PbList<Route> get routes => $_getList(1);
}

class SaveRouteRequest extends $pb.GeneratedMessage {
  factory SaveRouteRequest({
    $core.String? mapName,
    Route? route,
  }) {
    final result = SaveRouteRequest._();
    if (mapName != null) result.mapName = mapName;
    if (route != null) result.route = route;
    return result;
  }

  SaveRouteRequest._();

  factory SaveRouteRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      SaveRouteRequest()..mergeFromBuffer(data, registry);
  factory SaveRouteRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      SaveRouteRequest()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SaveRouteRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'brickpi.nav.v1'),
      createEmptyInstance: SaveRouteRequest.$_createMessage)
    ..aOS(1, _omitFieldNames ? '' : 'mapName')
    ..aOM<Route>(2, _omitFieldNames ? '' : 'route',
        subBuilder: Route.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SaveRouteRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SaveRouteRequest copyWith(void Function(SaveRouteRequest) updates) =>
      super.copyWith((message) => updates(message as SaveRouteRequest))
          as SaveRouteRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use SaveRouteRequest() / SaveRouteRequest.new instead')
  static SaveRouteRequest create() => SaveRouteRequest._();
  static $pb.GeneratedMessage $_createMessage() => SaveRouteRequest._();
  @$core.override
  SaveRouteRequest createEmptyInstance() => SaveRouteRequest._();
  @$core.pragma('dart2js:noInline')
  static SaveRouteRequest getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<SaveRouteRequest>(
          SaveRouteRequest.$_createMessage);
  static SaveRouteRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get mapName => $_getSZ(0);
  @$pb.TagNumber(1)
  set mapName($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasMapName() => $_has(0);
  @$pb.TagNumber(1)
  void clearMapName() => $_clearField(1);

  @$pb.TagNumber(2)
  Route get route => $_getN(1);
  @$pb.TagNumber(2)
  set route(Route value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasRoute() => $_has(1);
  @$pb.TagNumber(2)
  void clearRoute() => $_clearField(2);
  @$pb.TagNumber(2)
  Route ensureRoute() => $_ensure(1);
}

class SaveRouteReply extends $pb.GeneratedMessage {
  factory SaveRouteReply({
    Ack? ack,
    Route? route,
  }) {
    final result = SaveRouteReply._();
    if (ack != null) result.ack = ack;
    if (route != null) result.route = route;
    return result;
  }

  SaveRouteReply._();

  factory SaveRouteReply.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      SaveRouteReply()..mergeFromBuffer(data, registry);
  factory SaveRouteReply.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      SaveRouteReply()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SaveRouteReply',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'brickpi.nav.v1'),
      createEmptyInstance: SaveRouteReply.$_createMessage)
    ..aOM<Ack>(1, _omitFieldNames ? '' : 'ack', subBuilder: Ack.$_createMessage)
    ..aOM<Route>(2, _omitFieldNames ? '' : 'route',
        subBuilder: Route.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SaveRouteReply clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SaveRouteReply copyWith(void Function(SaveRouteReply) updates) =>
      super.copyWith((message) => updates(message as SaveRouteReply))
          as SaveRouteReply;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use SaveRouteReply() / SaveRouteReply.new instead')
  static SaveRouteReply create() => SaveRouteReply._();
  static $pb.GeneratedMessage $_createMessage() => SaveRouteReply._();
  @$core.override
  SaveRouteReply createEmptyInstance() => SaveRouteReply._();
  @$core.pragma('dart2js:noInline')
  static SaveRouteReply getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<SaveRouteReply>(
          SaveRouteReply.$_createMessage);
  static SaveRouteReply? _defaultInstance;

  @$pb.TagNumber(1)
  Ack get ack => $_getN(0);
  @$pb.TagNumber(1)
  set ack(Ack value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasAck() => $_has(0);
  @$pb.TagNumber(1)
  void clearAck() => $_clearField(1);
  @$pb.TagNumber(1)
  Ack ensureAck() => $_ensure(0);

  @$pb.TagNumber(2)
  Route get route => $_getN(1);
  @$pb.TagNumber(2)
  set route(Route value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasRoute() => $_has(1);
  @$pb.TagNumber(2)
  void clearRoute() => $_clearField(2);
  @$pb.TagNumber(2)
  Route ensureRoute() => $_ensure(1);
}

class RouteRef extends $pb.GeneratedMessage {
  factory RouteRef({
    $core.String? mapName,
    $core.String? routeId,
  }) {
    final result = RouteRef._();
    if (mapName != null) result.mapName = mapName;
    if (routeId != null) result.routeId = routeId;
    return result;
  }

  RouteRef._();

  factory RouteRef.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RouteRef()..mergeFromBuffer(data, registry);
  factory RouteRef.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RouteRef()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RouteRef',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'brickpi.nav.v1'),
      createEmptyInstance: RouteRef.$_createMessage)
    ..aOS(1, _omitFieldNames ? '' : 'mapName')
    ..aOS(2, _omitFieldNames ? '' : 'routeId')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RouteRef clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RouteRef copyWith(void Function(RouteRef) updates) =>
      super.copyWith((message) => updates(message as RouteRef)) as RouteRef;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use RouteRef() / RouteRef.new instead')
  static RouteRef create() => RouteRef._();
  static $pb.GeneratedMessage $_createMessage() => RouteRef._();
  @$core.override
  RouteRef createEmptyInstance() => RouteRef._();
  @$core.pragma('dart2js:noInline')
  static RouteRef getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<RouteRef>(RouteRef.$_createMessage);
  static RouteRef? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get mapName => $_getSZ(0);
  @$pb.TagNumber(1)
  set mapName($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasMapName() => $_has(0);
  @$pb.TagNumber(1)
  void clearMapName() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get routeId => $_getSZ(1);
  @$pb.TagNumber(2)
  set routeId($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasRouteId() => $_has(1);
  @$pb.TagNumber(2)
  void clearRouteId() => $_clearField(2);
}

enum GoToRequest_Target { placeId, pose, notSet }

class GoToRequest extends $pb.GeneratedMessage {
  factory GoToRequest({
    $core.String? placeId,
    Pose2D? pose,
    $core.bool? ignoreYaw,
  }) {
    final result = GoToRequest._();
    if (placeId != null) result.placeId = placeId;
    if (pose != null) result.pose = pose;
    if (ignoreYaw != null) result.ignoreYaw = ignoreYaw;
    return result;
  }

  GoToRequest._();

  factory GoToRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      GoToRequest()..mergeFromBuffer(data, registry);
  factory GoToRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      GoToRequest()..mergeFromJson(json, registry);

  static const $core.Map<$core.int, GoToRequest_Target>
      _GoToRequest_TargetByTag = {
    1: GoToRequest_Target.placeId,
    2: GoToRequest_Target.pose,
    0: GoToRequest_Target.notSet
  };
  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'GoToRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'brickpi.nav.v1'),
      createEmptyInstance: GoToRequest.$_createMessage)
    ..oo(0, [1, 2])
    ..aOS(1, _omitFieldNames ? '' : 'placeId')
    ..aOM<Pose2D>(2, _omitFieldNames ? '' : 'pose',
        subBuilder: Pose2D.$_createMessage)
    ..aOB(3, _omitFieldNames ? '' : 'ignoreYaw')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GoToRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  GoToRequest copyWith(void Function(GoToRequest) updates) =>
      super.copyWith((message) => updates(message as GoToRequest))
          as GoToRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use GoToRequest() / GoToRequest.new instead')
  static GoToRequest create() => GoToRequest._();
  static $pb.GeneratedMessage $_createMessage() => GoToRequest._();
  @$core.override
  GoToRequest createEmptyInstance() => GoToRequest._();
  @$core.pragma('dart2js:noInline')
  static GoToRequest getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<GoToRequest>(
          GoToRequest.$_createMessage);
  static GoToRequest? _defaultInstance;

  @$pb.TagNumber(1)
  @$pb.TagNumber(2)
  GoToRequest_Target whichTarget() =>
      _GoToRequest_TargetByTag[$_whichOneof(0)]!;
  @$pb.TagNumber(1)
  @$pb.TagNumber(2)
  void clearTarget() => $_clearField($_whichOneof(0));

  @$pb.TagNumber(1)
  $core.String get placeId => $_getSZ(0);
  @$pb.TagNumber(1)
  set placeId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasPlaceId() => $_has(0);
  @$pb.TagNumber(1)
  void clearPlaceId() => $_clearField(1);

  @$pb.TagNumber(2)
  Pose2D get pose => $_getN(1);
  @$pb.TagNumber(2)
  set pose(Pose2D value) => $_setField(2, value);
  @$pb.TagNumber(2)
  $core.bool hasPose() => $_has(1);
  @$pb.TagNumber(2)
  void clearPose() => $_clearField(2);
  @$pb.TagNumber(2)
  Pose2D ensurePose() => $_ensure(1);

  @$pb.TagNumber(3)
  $core.bool get ignoreYaw => $_getBF(2);
  @$pb.TagNumber(3)
  set ignoreYaw($core.bool value) => $_setBool(2, value);
  @$pb.TagNumber(3)
  $core.bool hasIgnoreYaw() => $_has(2);
  @$pb.TagNumber(3)
  void clearIgnoreYaw() => $_clearField(3);
}

class FollowRouteRequest extends $pb.GeneratedMessage {
  factory FollowRouteRequest({
    $core.String? routeId,
    $core.bool? loop,
  }) {
    final result = FollowRouteRequest._();
    if (routeId != null) result.routeId = routeId;
    if (loop != null) result.loop = loop;
    return result;
  }

  FollowRouteRequest._();

  factory FollowRouteRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      FollowRouteRequest()..mergeFromBuffer(data, registry);
  factory FollowRouteRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      FollowRouteRequest()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'FollowRouteRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'brickpi.nav.v1'),
      createEmptyInstance: FollowRouteRequest.$_createMessage)
    ..aOS(1, _omitFieldNames ? '' : 'routeId')
    ..aOB(2, _omitFieldNames ? '' : 'loop')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  FollowRouteRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  FollowRouteRequest copyWith(void Function(FollowRouteRequest) updates) =>
      super.copyWith((message) => updates(message as FollowRouteRequest))
          as FollowRouteRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use FollowRouteRequest() / FollowRouteRequest.new instead')
  static FollowRouteRequest create() => FollowRouteRequest._();
  static $pb.GeneratedMessage $_createMessage() => FollowRouteRequest._();
  @$core.override
  FollowRouteRequest createEmptyInstance() => FollowRouteRequest._();
  @$core.pragma('dart2js:noInline')
  static FollowRouteRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<FollowRouteRequest>(
          FollowRouteRequest.$_createMessage);
  static FollowRouteRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get routeId => $_getSZ(0);
  @$pb.TagNumber(1)
  set routeId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasRouteId() => $_has(0);
  @$pb.TagNumber(1)
  void clearRouteId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.bool get loop => $_getBF(1);
  @$pb.TagNumber(2)
  set loop($core.bool value) => $_setBool(1, value);
  @$pb.TagNumber(2)
  $core.bool hasLoop() => $_has(1);
  @$pb.TagNumber(2)
  void clearLoop() => $_clearField(2);
}

class RecordingInfo extends $pb.GeneratedMessage {
  factory RecordingInfo({
    $core.String? name,
    $fixnum.Int64? started,
    $core.double? duration,
    $fixnum.Int64? sizeBytes,
    $core.bool? active,
  }) {
    final result = RecordingInfo._();
    if (name != null) result.name = name;
    if (started != null) result.started = started;
    if (duration != null) result.duration = duration;
    if (sizeBytes != null) result.sizeBytes = sizeBytes;
    if (active != null) result.active = active;
    return result;
  }

  RecordingInfo._();

  factory RecordingInfo.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RecordingInfo()..mergeFromBuffer(data, registry);
  factory RecordingInfo.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RecordingInfo()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RecordingInfo',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'brickpi.nav.v1'),
      createEmptyInstance: RecordingInfo.$_createMessage)
    ..aOS(1, _omitFieldNames ? '' : 'name')
    ..aInt64(2, _omitFieldNames ? '' : 'started')
    ..aD(3, _omitFieldNames ? '' : 'duration')
    ..a<$fixnum.Int64>(
        4, _omitFieldNames ? '' : 'sizeBytes', $pb.PbFieldType.OU6,
        defaultOrMaker: $fixnum.Int64.ZERO)
    ..aOB(5, _omitFieldNames ? '' : 'active')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RecordingInfo clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RecordingInfo copyWith(void Function(RecordingInfo) updates) =>
      super.copyWith((message) => updates(message as RecordingInfo))
          as RecordingInfo;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use RecordingInfo() / RecordingInfo.new instead')
  static RecordingInfo create() => RecordingInfo._();
  static $pb.GeneratedMessage $_createMessage() => RecordingInfo._();
  @$core.override
  RecordingInfo createEmptyInstance() => RecordingInfo._();
  @$core.pragma('dart2js:noInline')
  static RecordingInfo getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<RecordingInfo>(
          RecordingInfo.$_createMessage);
  static RecordingInfo? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get name => $_getSZ(0);
  @$pb.TagNumber(1)
  set name($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasName() => $_has(0);
  @$pb.TagNumber(1)
  void clearName() => $_clearField(1);

  @$pb.TagNumber(2)
  $fixnum.Int64 get started => $_getI64(1);
  @$pb.TagNumber(2)
  set started($fixnum.Int64 value) => $_setInt64(1, value);
  @$pb.TagNumber(2)
  $core.bool hasStarted() => $_has(1);
  @$pb.TagNumber(2)
  void clearStarted() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.double get duration => $_getN(2);
  @$pb.TagNumber(3)
  set duration($core.double value) => $_setDouble(2, value);
  @$pb.TagNumber(3)
  $core.bool hasDuration() => $_has(2);
  @$pb.TagNumber(3)
  void clearDuration() => $_clearField(3);

  @$pb.TagNumber(4)
  $fixnum.Int64 get sizeBytes => $_getI64(3);
  @$pb.TagNumber(4)
  set sizeBytes($fixnum.Int64 value) => $_setInt64(3, value);
  @$pb.TagNumber(4)
  $core.bool hasSizeBytes() => $_has(3);
  @$pb.TagNumber(4)
  void clearSizeBytes() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.bool get active => $_getBF(4);
  @$pb.TagNumber(5)
  set active($core.bool value) => $_setBool(4, value);
  @$pb.TagNumber(5)
  $core.bool hasActive() => $_has(4);
  @$pb.TagNumber(5)
  void clearActive() => $_clearField(5);
}

class RecordingList extends $pb.GeneratedMessage {
  factory RecordingList({
    $core.Iterable<RecordingInfo>? recordings,
  }) {
    final result = RecordingList._();
    if (recordings != null) result.recordings.addAll(recordings);
    return result;
  }

  RecordingList._();

  factory RecordingList.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RecordingList()..mergeFromBuffer(data, registry);
  factory RecordingList.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RecordingList()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RecordingList',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'brickpi.nav.v1'),
      createEmptyInstance: RecordingList.$_createMessage)
    ..pPM<RecordingInfo>(1, _omitFieldNames ? '' : 'recordings',
        subBuilder: RecordingInfo.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RecordingList clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RecordingList copyWith(void Function(RecordingList) updates) =>
      super.copyWith((message) => updates(message as RecordingList))
          as RecordingList;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use RecordingList() / RecordingList.new instead')
  static RecordingList create() => RecordingList._();
  static $pb.GeneratedMessage $_createMessage() => RecordingList._();
  @$core.override
  RecordingList createEmptyInstance() => RecordingList._();
  @$core.pragma('dart2js:noInline')
  static RecordingList getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<RecordingList>(
          RecordingList.$_createMessage);
  static RecordingList? _defaultInstance;

  @$pb.TagNumber(1)
  $pb.PbList<RecordingInfo> get recordings => $_getList(0);
}

class StartRecordingRequest extends $pb.GeneratedMessage {
  factory StartRecordingRequest({
    $core.String? name,
  }) {
    final result = StartRecordingRequest._();
    if (name != null) result.name = name;
    return result;
  }

  StartRecordingRequest._();

  factory StartRecordingRequest.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      StartRecordingRequest()..mergeFromBuffer(data, registry);
  factory StartRecordingRequest.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      StartRecordingRequest()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'StartRecordingRequest',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'brickpi.nav.v1'),
      createEmptyInstance: StartRecordingRequest.$_createMessage)
    ..aOS(1, _omitFieldNames ? '' : 'name')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  StartRecordingRequest clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  StartRecordingRequest copyWith(
          void Function(StartRecordingRequest) updates) =>
      super.copyWith((message) => updates(message as StartRecordingRequest))
          as StartRecordingRequest;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated(
      'Use StartRecordingRequest() / StartRecordingRequest.new instead')
  static StartRecordingRequest create() => StartRecordingRequest._();
  static $pb.GeneratedMessage $_createMessage() => StartRecordingRequest._();
  @$core.override
  StartRecordingRequest createEmptyInstance() => StartRecordingRequest._();
  @$core.pragma('dart2js:noInline')
  static StartRecordingRequest getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<StartRecordingRequest>(
          StartRecordingRequest.$_createMessage);
  static StartRecordingRequest? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get name => $_getSZ(0);
  @$pb.TagNumber(1)
  set name($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasName() => $_has(0);
  @$pb.TagNumber(1)
  void clearName() => $_clearField(1);
}

class RecordingRef extends $pb.GeneratedMessage {
  factory RecordingRef({
    $core.String? name,
  }) {
    final result = RecordingRef._();
    if (name != null) result.name = name;
    return result;
  }

  RecordingRef._();

  factory RecordingRef.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RecordingRef()..mergeFromBuffer(data, registry);
  factory RecordingRef.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      RecordingRef()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'RecordingRef',
      package: const $pb.PackageName(_omitMessageNames ? '' : 'brickpi.nav.v1'),
      createEmptyInstance: RecordingRef.$_createMessage)
    ..aOS(1, _omitFieldNames ? '' : 'name')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RecordingRef clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  RecordingRef copyWith(void Function(RecordingRef) updates) =>
      super.copyWith((message) => updates(message as RecordingRef))
          as RecordingRef;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use RecordingRef() / RecordingRef.new instead')
  static RecordingRef create() => RecordingRef._();
  static $pb.GeneratedMessage $_createMessage() => RecordingRef._();
  @$core.override
  RecordingRef createEmptyInstance() => RecordingRef._();
  @$core.pragma('dart2js:noInline')
  static RecordingRef getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<RecordingRef>(
          RecordingRef.$_createMessage);
  static RecordingRef? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get name => $_getSZ(0);
  @$pb.TagNumber(1)
  set name($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasName() => $_has(0);
  @$pb.TagNumber(1)
  void clearName() => $_clearField(1);
}

const $core.bool _omitFieldNames =
    $core.bool.fromEnvironment('protobuf.omit_field_names');
const $core.bool _omitMessageNames =
    $core.bool.fromEnvironment('protobuf.omit_message_names');
