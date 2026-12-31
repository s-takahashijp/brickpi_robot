// This is a generated file - do not edit.
//
// Generated from nav.proto.

// @dart = 3.3

// ignore_for_file: annotate_overrides, camel_case_types, comment_references
// ignore_for_file: constant_identifier_names
// ignore_for_file: curly_braces_in_flow_control_structures
// ignore_for_file: deprecated_member_use_from_same_package, library_prefixes
// ignore_for_file: non_constant_identifier_names, prefer_relative_imports
// ignore_for_file: unused_import

import 'dart:convert' as $convert;
import 'dart:core' as $core;
import 'dart:typed_data' as $typed_data;

@$core.Deprecated('Use modeDescriptor instead')
const Mode$json = {
  '1': 'Mode',
  '2': [
    {'1': 'MODE_UNSPECIFIED', '2': 0},
    {'1': 'MODE_IDLE', '2': 1},
    {'1': 'MODE_MAPPING', '2': 2},
    {'1': 'MODE_REPLAY_MAPPING', '2': 3},
    {'1': 'MODE_NAVIGATION', '2': 4},
  ],
};

/// Descriptor for `Mode`. Decode as a `google.protobuf.EnumDescriptorProto`.
final $typed_data.Uint8List modeDescriptor = $convert.base64Decode(
    'CgRNb2RlEhQKEE1PREVfVU5TUEVDSUZJRUQQABINCglNT0RFX0lETEUQARIQCgxNT0RFX01BUF'
    'BJTkcQAhIXChNNT0RFX1JFUExBWV9NQVBQSU5HEAMSEwoPTU9ERV9OQVZJR0FUSU9OEAQ=');

@$core.Deprecated('Use navStateDescriptor instead')
const NavState$json = {
  '1': 'NavState',
  '2': [
    {'1': 'NAV_STATE_UNSPECIFIED', '2': 0},
    {'1': 'NAV_IDLE', '2': 1},
    {'1': 'NAV_MOVING', '2': 2},
    {'1': 'NAV_WAITING', '2': 3},
    {'1': 'NAV_SUCCEEDED', '2': 4},
    {'1': 'NAV_FAILED', '2': 5},
    {'1': 'NAV_CANCELED', '2': 6},
  ],
};

/// Descriptor for `NavState`. Decode as a `google.protobuf.EnumDescriptorProto`.
final $typed_data.Uint8List navStateDescriptor = $convert.base64Decode(
    'CghOYXZTdGF0ZRIZChVOQVZfU1RBVEVfVU5TUEVDSUZJRUQQABIMCghOQVZfSURMRRABEg4KCk'
    '5BVl9NT1ZJTkcQAhIPCgtOQVZfV0FJVElORxADEhEKDU5BVl9TVUNDRUVERUQQBBIOCgpOQVZf'
    'RkFJTEVEEAUSEAoMTkFWX0NBTkNFTEVEEAY=');

@$core.Deprecated('Use placeKindDescriptor instead')
const PlaceKind$json = {
  '1': 'PlaceKind',
  '2': [
    {'1': 'PLACE_KIND_UNSPECIFIED', '2': 0},
    {'1': 'PLACE_WAYPOINT', '2': 1},
    {'1': 'PLACE_FURNITURE', '2': 2},
    {'1': 'PLACE_CHARGER', '2': 3},
    {'1': 'PLACE_NO_GO', '2': 4},
  ],
};

/// Descriptor for `PlaceKind`. Decode as a `google.protobuf.EnumDescriptorProto`.
final $typed_data.Uint8List placeKindDescriptor = $convert.base64Decode(
    'CglQbGFjZUtpbmQSGgoWUExBQ0VfS0lORF9VTlNQRUNJRklFRBAAEhIKDlBMQUNFX1dBWVBPSU'
    '5UEAESEwoPUExBQ0VfRlVSTklUVVJFEAISEQoNUExBQ0VfQ0hBUkdFUhADEg8KC1BMQUNFX05P'
    'X0dPEAQ=');

@$core.Deprecated('Use emptyDescriptor instead')
const Empty$json = {
  '1': 'Empty',
};

/// Descriptor for `Empty`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List emptyDescriptor =
    $convert.base64Decode('CgVFbXB0eQ==');

@$core.Deprecated('Use ackDescriptor instead')
const Ack$json = {
  '1': 'Ack',
  '2': [
    {'1': 'ok', '3': 1, '4': 1, '5': 8, '10': 'ok'},
    {'1': 'message', '3': 2, '4': 1, '5': 9, '10': 'message'},
  ],
};

/// Descriptor for `Ack`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List ackDescriptor = $convert.base64Decode(
    'CgNBY2sSDgoCb2sYASABKAhSAm9rEhgKB21lc3NhZ2UYAiABKAlSB21lc3NhZ2U=');

@$core.Deprecated('Use pose2DDescriptor instead')
const Pose2D$json = {
  '1': 'Pose2D',
  '2': [
    {'1': 'x', '3': 1, '4': 1, '5': 1, '10': 'x'},
    {'1': 'y', '3': 2, '4': 1, '5': 1, '10': 'y'},
    {'1': 'yaw', '3': 3, '4': 1, '5': 1, '10': 'yaw'},
  ],
};

/// Descriptor for `Pose2D`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List pose2DDescriptor = $convert.base64Decode(
    'CgZQb3NlMkQSDAoBeBgBIAEoAVIBeBIMCgF5GAIgASgBUgF5EhAKA3lhdxgDIAEoAVIDeWF3');

@$core.Deprecated('Use systemStatusDescriptor instead')
const SystemStatus$json = {
  '1': 'SystemStatus',
  '2': [
    {
      '1': 'mode',
      '3': 1,
      '4': 1,
      '5': 14,
      '6': '.brickpi.nav.v1.Mode',
      '10': 'mode'
    },
    {'1': 'mode_ready', '3': 2, '4': 1, '5': 8, '10': 'modeReady'},
    {'1': 'mode_detail', '3': 3, '4': 1, '5': 9, '10': 'modeDetail'},
    {'1': 'robot_online', '3': 4, '4': 1, '5': 8, '10': 'robotOnline'},
    {'1': 'active_map', '3': 5, '4': 1, '5': 9, '10': 'activeMap'},
    {'1': 'localized', '3': 6, '4': 1, '5': 8, '10': 'localized'},
    {
      '1': 'recording',
      '3': 7,
      '4': 1,
      '5': 11,
      '6': '.brickpi.nav.v1.RecordingStatus',
      '10': 'recording'
    },
    {
      '1': 'replay',
      '3': 8,
      '4': 1,
      '5': 11,
      '6': '.brickpi.nav.v1.ReplayStatus',
      '10': 'replay'
    },
    {
      '1': 'robot',
      '3': 9,
      '4': 1,
      '5': 11,
      '6': '.brickpi.nav.v1.RobotInfo',
      '10': 'robot'
    },
    {'1': 'scan_rate', '3': 10, '4': 1, '5': 1, '10': 'scanRate'},
    {'1': 'link_delay', '3': 11, '4': 1, '5': 1, '10': 'linkDelay'},
    {'1': 'warnings', '3': 12, '4': 3, '5': 9, '10': 'warnings'},
  ],
};

/// Descriptor for `SystemStatus`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List systemStatusDescriptor = $convert.base64Decode(
    'CgxTeXN0ZW1TdGF0dXMSKAoEbW9kZRgBIAEoDjIULmJyaWNrcGkubmF2LnYxLk1vZGVSBG1vZG'
    'USHQoKbW9kZV9yZWFkeRgCIAEoCFIJbW9kZVJlYWR5Eh8KC21vZGVfZGV0YWlsGAMgASgJUgpt'
    'b2RlRGV0YWlsEiEKDHJvYm90X29ubGluZRgEIAEoCFILcm9ib3RPbmxpbmUSHQoKYWN0aXZlX2'
    '1hcBgFIAEoCVIJYWN0aXZlTWFwEhwKCWxvY2FsaXplZBgGIAEoCFIJbG9jYWxpemVkEj0KCXJl'
    'Y29yZGluZxgHIAEoCzIfLmJyaWNrcGkubmF2LnYxLlJlY29yZGluZ1N0YXR1c1IJcmVjb3JkaW'
    '5nEjQKBnJlcGxheRgIIAEoCzIcLmJyaWNrcGkubmF2LnYxLlJlcGxheVN0YXR1c1IGcmVwbGF5'
    'Ei8KBXJvYm90GAkgASgLMhkuYnJpY2twaS5uYXYudjEuUm9ib3RJbmZvUgVyb2JvdBIbCglzY2'
    'FuX3JhdGUYCiABKAFSCHNjYW5SYXRlEh0KCmxpbmtfZGVsYXkYCyABKAFSCWxpbmtEZWxheRIa'
    'Cgh3YXJuaW5ncxgMIAMoCVIId2FybmluZ3M=');

@$core.Deprecated('Use robotInfoDescriptor instead')
const RobotInfo$json = {
  '1': 'RobotInfo',
  '2': [
    {'1': 'length', '3': 1, '4': 1, '5': 1, '10': 'length'},
    {'1': 'width', '3': 2, '4': 1, '5': 1, '10': 'width'},
    {'1': 'origin_to_front', '3': 3, '4': 1, '5': 1, '10': 'originToFront'},
    {'1': 'max_linear', '3': 4, '4': 1, '5': 1, '10': 'maxLinear'},
    {'1': 'max_angular', '3': 5, '4': 1, '5': 1, '10': 'maxAngular'},
  ],
};

/// Descriptor for `RobotInfo`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List robotInfoDescriptor = $convert.base64Decode(
    'CglSb2JvdEluZm8SFgoGbGVuZ3RoGAEgASgBUgZsZW5ndGgSFAoFd2lkdGgYAiABKAFSBXdpZH'
    'RoEiYKD29yaWdpbl90b19mcm9udBgDIAEoAVINb3JpZ2luVG9Gcm9udBIdCgptYXhfbGluZWFy'
    'GAQgASgBUgltYXhMaW5lYXISHwoLbWF4X2FuZ3VsYXIYBSABKAFSCm1heEFuZ3VsYXI=');

@$core.Deprecated('Use recordingStatusDescriptor instead')
const RecordingStatus$json = {
  '1': 'RecordingStatus',
  '2': [
    {'1': 'active', '3': 1, '4': 1, '5': 8, '10': 'active'},
    {'1': 'name', '3': 2, '4': 1, '5': 9, '10': 'name'},
    {'1': 'duration', '3': 3, '4': 1, '5': 1, '10': 'duration'},
    {'1': 'size_bytes', '3': 4, '4': 1, '5': 4, '10': 'sizeBytes'},
  ],
};

/// Descriptor for `RecordingStatus`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List recordingStatusDescriptor = $convert.base64Decode(
    'Cg9SZWNvcmRpbmdTdGF0dXMSFgoGYWN0aXZlGAEgASgIUgZhY3RpdmUSEgoEbmFtZRgCIAEoCV'
    'IEbmFtZRIaCghkdXJhdGlvbhgDIAEoAVIIZHVyYXRpb24SHQoKc2l6ZV9ieXRlcxgEIAEoBFIJ'
    'c2l6ZUJ5dGVz');

@$core.Deprecated('Use replayStatusDescriptor instead')
const ReplayStatus$json = {
  '1': 'ReplayStatus',
  '2': [
    {'1': 'recording', '3': 1, '4': 1, '5': 9, '10': 'recording'},
    {'1': 'position', '3': 2, '4': 1, '5': 1, '10': 'position'},
    {'1': 'duration', '3': 3, '4': 1, '5': 1, '10': 'duration'},
    {'1': 'finished', '3': 4, '4': 1, '5': 8, '10': 'finished'},
  ],
};

/// Descriptor for `ReplayStatus`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List replayStatusDescriptor = $convert.base64Decode(
    'CgxSZXBsYXlTdGF0dXMSHAoJcmVjb3JkaW5nGAEgASgJUglyZWNvcmRpbmcSGgoIcG9zaXRpb2'
    '4YAiABKAFSCHBvc2l0aW9uEhoKCGR1cmF0aW9uGAMgASgBUghkdXJhdGlvbhIaCghmaW5pc2hl'
    'ZBgEIAEoCFIIZmluaXNoZWQ=');

@$core.Deprecated('Use robotLinkDescriptor instead')
const RobotLink$json = {
  '1': 'RobotLink',
  '2': [
    {'1': 'address', '3': 1, '4': 1, '5': 9, '10': 'address'},
    {'1': 'reachable', '3': 2, '4': 1, '5': 8, '10': 'reachable'},
    {
      '1': 'programs',
      '3': 3,
      '4': 1,
      '5': 14,
      '6': '.brickpi.nav.v1.RobotLink.Programs',
      '10': 'programs'
    },
    {'1': 'data_arriving', '3': 4, '4': 1, '5': 8, '10': 'dataArriving'},
    {'1': 'motor_board', '3': 5, '4': 1, '5': 8, '10': 'motorBoard'},
    {'1': 'lidar_front', '3': 6, '4': 1, '5': 8, '10': 'lidarFront'},
    {'1': 'lidar_rear', '3': 7, '4': 1, '5': 8, '10': 'lidarRear'},
    {'1': 'imu', '3': 8, '4': 1, '5': 8, '10': 'imu'},
    {'1': 'advice', '3': 9, '4': 1, '5': 9, '10': 'advice'},
    {'1': 'can_restart', '3': 10, '4': 1, '5': 8, '10': 'canRestart'},
    {'1': 'restart_blocked', '3': 11, '4': 1, '5': 9, '10': 'restartBlocked'},
    {'1': 'restart_plan', '3': 12, '4': 1, '5': 9, '10': 'restartPlan'},
  ],
  '4': [RobotLink_Programs$json],
};

@$core.Deprecated('Use robotLinkDescriptor instead')
const RobotLink_Programs$json = {
  '1': 'Programs',
  '2': [
    {'1': 'PROGRAMS_UNSPECIFIED', '2': 0},
    {'1': 'PROGRAMS_RUNNING', '2': 1},
    {'1': 'PROGRAMS_STARTING', '2': 2},
    {'1': 'PROGRAMS_STOPPED', '2': 3},
    {'1': 'PROGRAMS_FAILED', '2': 4},
  ],
};

/// Descriptor for `RobotLink`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List robotLinkDescriptor = $convert.base64Decode(
    'CglSb2JvdExpbmsSGAoHYWRkcmVzcxgBIAEoCVIHYWRkcmVzcxIcCglyZWFjaGFibGUYAiABKA'
    'hSCXJlYWNoYWJsZRI+Cghwcm9ncmFtcxgDIAEoDjIiLmJyaWNrcGkubmF2LnYxLlJvYm90TGlu'
    'ay5Qcm9ncmFtc1IIcHJvZ3JhbXMSIwoNZGF0YV9hcnJpdmluZxgEIAEoCFIMZGF0YUFycml2aW'
    '5nEh8KC21vdG9yX2JvYXJkGAUgASgIUgptb3RvckJvYXJkEh8KC2xpZGFyX2Zyb250GAYgASgI'
    'UgpsaWRhckZyb250Eh0KCmxpZGFyX3JlYXIYByABKAhSCWxpZGFyUmVhchIQCgNpbXUYCCABKA'
    'hSA2ltdRIWCgZhZHZpY2UYCSABKAlSBmFkdmljZRIfCgtjYW5fcmVzdGFydBgKIAEoCFIKY2Fu'
    'UmVzdGFydBInCg9yZXN0YXJ0X2Jsb2NrZWQYCyABKAlSDnJlc3RhcnRCbG9ja2VkEiEKDHJlc3'
    'RhcnRfcGxhbhgMIAEoCVILcmVzdGFydFBsYW4ifAoIUHJvZ3JhbXMSGAoUUFJPR1JBTVNfVU5T'
    'UEVDSUZJRUQQABIUChBQUk9HUkFNU19SVU5OSU5HEAESFQoRUFJPR1JBTVNfU1RBUlRJTkcQAh'
    'IUChBQUk9HUkFNU19TVE9QUEVEEAMSEwoPUFJPR1JBTVNfRkFJTEVEEAQ=');

@$core.Deprecated('Use subscribeRequestDescriptor instead')
const SubscribeRequest$json = {
  '1': 'SubscribeRequest',
  '2': [
    {'1': 'scan_rate', '3': 1, '4': 1, '5': 1, '10': 'scanRate'},
    {'1': 'pose_rate', '3': 2, '4': 1, '5': 1, '10': 'poseRate'},
  ],
};

/// Descriptor for `SubscribeRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List subscribeRequestDescriptor = $convert.base64Decode(
    'ChBTdWJzY3JpYmVSZXF1ZXN0EhsKCXNjYW5fcmF0ZRgBIAEoAVIIc2NhblJhdGUSGwoJcG9zZV'
    '9yYXRlGAIgASgBUghwb3NlUmF0ZQ==');

@$core.Deprecated('Use eventDescriptor instead')
const Event$json = {
  '1': 'Event',
  '2': [
    {
      '1': 'status',
      '3': 1,
      '4': 1,
      '5': 11,
      '6': '.brickpi.nav.v1.SystemStatus',
      '9': 0,
      '10': 'status'
    },
    {
      '1': 'pose',
      '3': 2,
      '4': 1,
      '5': 11,
      '6': '.brickpi.nav.v1.RobotPose',
      '9': 0,
      '10': 'pose'
    },
    {
      '1': 'scan',
      '3': 3,
      '4': 1,
      '5': 11,
      '6': '.brickpi.nav.v1.Scan',
      '9': 0,
      '10': 'scan'
    },
    {
      '1': 'map',
      '3': 4,
      '4': 1,
      '5': 11,
      '6': '.brickpi.nav.v1.MapImage',
      '9': 0,
      '10': 'map'
    },
    {
      '1': 'nav',
      '3': 5,
      '4': 1,
      '5': 11,
      '6': '.brickpi.nav.v1.NavStatus',
      '9': 0,
      '10': 'nav'
    },
    {
      '1': 'places',
      '3': 6,
      '4': 1,
      '5': 11,
      '6': '.brickpi.nav.v1.PlaceList',
      '9': 0,
      '10': 'places'
    },
    {
      '1': 'routes',
      '3': 7,
      '4': 1,
      '5': 11,
      '6': '.brickpi.nav.v1.RouteList',
      '9': 0,
      '10': 'routes'
    },
    {
      '1': 'notice',
      '3': 8,
      '4': 1,
      '5': 11,
      '6': '.brickpi.nav.v1.Notice',
      '9': 0,
      '10': 'notice'
    },
  ],
  '8': [
    {'1': 'kind'},
  ],
};

/// Descriptor for `Event`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List eventDescriptor = $convert.base64Decode(
    'CgVFdmVudBI2CgZzdGF0dXMYASABKAsyHC5icmlja3BpLm5hdi52MS5TeXN0ZW1TdGF0dXNIAF'
    'IGc3RhdHVzEi8KBHBvc2UYAiABKAsyGS5icmlja3BpLm5hdi52MS5Sb2JvdFBvc2VIAFIEcG9z'
    'ZRIqCgRzY2FuGAMgASgLMhQuYnJpY2twaS5uYXYudjEuU2NhbkgAUgRzY2FuEiwKA21hcBgEIA'
    'EoCzIYLmJyaWNrcGkubmF2LnYxLk1hcEltYWdlSABSA21hcBItCgNuYXYYBSABKAsyGS5icmlj'
    'a3BpLm5hdi52MS5OYXZTdGF0dXNIAFIDbmF2EjMKBnBsYWNlcxgGIAEoCzIZLmJyaWNrcGkubm'
    'F2LnYxLlBsYWNlTGlzdEgAUgZwbGFjZXMSMwoGcm91dGVzGAcgASgLMhkuYnJpY2twaS5uYXYu'
    'djEuUm91dGVMaXN0SABSBnJvdXRlcxIwCgZub3RpY2UYCCABKAsyFi5icmlja3BpLm5hdi52MS'
    '5Ob3RpY2VIAFIGbm90aWNlQgYKBGtpbmQ=');

@$core.Deprecated('Use robotPoseDescriptor instead')
const RobotPose$json = {
  '1': 'RobotPose',
  '2': [
    {'1': 'valid', '3': 1, '4': 1, '5': 8, '10': 'valid'},
    {
      '1': 'pose',
      '3': 2,
      '4': 1,
      '5': 11,
      '6': '.brickpi.nav.v1.Pose2D',
      '10': 'pose'
    },
    {'1': 'linear', '3': 3, '4': 1, '5': 1, '10': 'linear'},
    {'1': 'angular', '3': 4, '4': 1, '5': 1, '10': 'angular'},
  ],
};

/// Descriptor for `RobotPose`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List robotPoseDescriptor = $convert.base64Decode(
    'CglSb2JvdFBvc2USFAoFdmFsaWQYASABKAhSBXZhbGlkEioKBHBvc2UYAiABKAsyFi5icmlja3'
    'BpLm5hdi52MS5Qb3NlMkRSBHBvc2USFgoGbGluZWFyGAMgASgBUgZsaW5lYXISGAoHYW5ndWxh'
    'chgEIAEoAVIHYW5ndWxhcg==');

@$core.Deprecated('Use scanDescriptor instead')
const Scan$json = {
  '1': 'Scan',
  '2': [
    {
      '1': 'xy',
      '3': 1,
      '4': 3,
      '5': 2,
      '8': {'2': true},
      '10': 'xy',
    },
  ],
};

/// Descriptor for `Scan`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List scanDescriptor =
    $convert.base64Decode('CgRTY2FuEhIKAnh5GAEgAygCQgIQAVICeHk=');

@$core.Deprecated('Use mapImageDescriptor instead')
const MapImage$json = {
  '1': 'MapImage',
  '2': [
    {'1': 'name', '3': 1, '4': 1, '5': 9, '10': 'name'},
    {'1': 'width', '3': 2, '4': 1, '5': 13, '10': 'width'},
    {'1': 'height', '3': 3, '4': 1, '5': 13, '10': 'height'},
    {'1': 'resolution', '3': 4, '4': 1, '5': 1, '10': 'resolution'},
    {'1': 'origin_x', '3': 5, '4': 1, '5': 1, '10': 'originX'},
    {'1': 'origin_y', '3': 6, '4': 1, '5': 1, '10': 'originY'},
    {'1': 'png', '3': 7, '4': 1, '5': 12, '10': 'png'},
    {'1': 'revision', '3': 8, '4': 1, '5': 4, '10': 'revision'},
    {'1': 'building', '3': 9, '4': 1, '5': 8, '10': 'building'},
  ],
};

/// Descriptor for `MapImage`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List mapImageDescriptor = $convert.base64Decode(
    'CghNYXBJbWFnZRISCgRuYW1lGAEgASgJUgRuYW1lEhQKBXdpZHRoGAIgASgNUgV3aWR0aBIWCg'
    'ZoZWlnaHQYAyABKA1SBmhlaWdodBIeCgpyZXNvbHV0aW9uGAQgASgBUgpyZXNvbHV0aW9uEhkK'
    'CG9yaWdpbl94GAUgASgBUgdvcmlnaW5YEhkKCG9yaWdpbl95GAYgASgBUgdvcmlnaW5ZEhAKA3'
    'BuZxgHIAEoDFIDcG5nEhoKCHJldmlzaW9uGAggASgEUghyZXZpc2lvbhIaCghidWlsZGluZxgJ'
    'IAEoCFIIYnVpbGRpbmc=');

@$core.Deprecated('Use navStatusDescriptor instead')
const NavStatus$json = {
  '1': 'NavStatus',
  '2': [
    {
      '1': 'state',
      '3': 1,
      '4': 1,
      '5': 14,
      '6': '.brickpi.nav.v1.NavState',
      '10': 'state'
    },
    {'1': 'task', '3': 2, '4': 1, '5': 9, '10': 'task'},
    {
      '1': 'goal',
      '3': 3,
      '4': 1,
      '5': 11,
      '6': '.brickpi.nav.v1.Pose2D',
      '10': 'goal'
    },
    {'1': 'has_goal', '3': 4, '4': 1, '5': 8, '10': 'hasGoal'},
    {
      '1': 'path_xy',
      '3': 5,
      '4': 3,
      '5': 2,
      '8': {'2': true},
      '10': 'pathXy',
    },
    {
      '1': 'distance_remaining',
      '3': 6,
      '4': 1,
      '5': 1,
      '10': 'distanceRemaining'
    },
    {'1': 'waypoint_index', '3': 7, '4': 1, '5': 13, '10': 'waypointIndex'},
    {'1': 'waypoint_count', '3': 8, '4': 1, '5': 13, '10': 'waypointCount'},
    {'1': 'message', '3': 9, '4': 1, '5': 9, '10': 'message'},
    {'1': 'target_place_id', '3': 10, '4': 1, '5': 9, '10': 'targetPlaceId'},
  ],
};

/// Descriptor for `NavStatus`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List navStatusDescriptor = $convert.base64Decode(
    'CglOYXZTdGF0dXMSLgoFc3RhdGUYASABKA4yGC5icmlja3BpLm5hdi52MS5OYXZTdGF0ZVIFc3'
    'RhdGUSEgoEdGFzaxgCIAEoCVIEdGFzaxIqCgRnb2FsGAMgASgLMhYuYnJpY2twaS5uYXYudjEu'
    'UG9zZTJEUgRnb2FsEhkKCGhhc19nb2FsGAQgASgIUgdoYXNHb2FsEhsKB3BhdGhfeHkYBSADKA'
    'JCAhABUgZwYXRoWHkSLQoSZGlzdGFuY2VfcmVtYWluaW5nGAYgASgBUhFkaXN0YW5jZVJlbWFp'
    'bmluZxIlCg53YXlwb2ludF9pbmRleBgHIAEoDVINd2F5cG9pbnRJbmRleBIlCg53YXlwb2ludF'
    '9jb3VudBgIIAEoDVINd2F5cG9pbnRDb3VudBIYCgdtZXNzYWdlGAkgASgJUgdtZXNzYWdlEiYK'
    'D3RhcmdldF9wbGFjZV9pZBgKIAEoCVINdGFyZ2V0UGxhY2VJZA==');

@$core.Deprecated('Use noticeDescriptor instead')
const Notice$json = {
  '1': 'Notice',
  '2': [
    {
      '1': 'level',
      '3': 1,
      '4': 1,
      '5': 14,
      '6': '.brickpi.nav.v1.Notice.Level',
      '10': 'level'
    },
    {'1': 'text', '3': 2, '4': 1, '5': 9, '10': 'text'},
  ],
  '4': [Notice_Level$json],
};

@$core.Deprecated('Use noticeDescriptor instead')
const Notice_Level$json = {
  '1': 'Level',
  '2': [
    {'1': 'LEVEL_UNSPECIFIED', '2': 0},
    {'1': 'INFO', '2': 1},
    {'1': 'WARNING', '2': 2},
    {'1': 'ERROR', '2': 3},
  ],
};

/// Descriptor for `Notice`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List noticeDescriptor = $convert.base64Decode(
    'CgZOb3RpY2USMgoFbGV2ZWwYASABKA4yHC5icmlja3BpLm5hdi52MS5Ob3RpY2UuTGV2ZWxSBW'
    'xldmVsEhIKBHRleHQYAiABKAlSBHRleHQiQAoFTGV2ZWwSFQoRTEVWRUxfVU5TUEVDSUZJRUQQ'
    'ABIICgRJTkZPEAESCwoHV0FSTklORxACEgkKBUVSUk9SEAM=');

@$core.Deprecated('Use driveCommandDescriptor instead')
const DriveCommand$json = {
  '1': 'DriveCommand',
  '2': [
    {'1': 'linear', '3': 1, '4': 1, '5': 1, '10': 'linear'},
    {'1': 'angular', '3': 2, '4': 1, '5': 1, '10': 'angular'},
    {'1': 'speed_scale', '3': 3, '4': 1, '5': 1, '10': 'speedScale'},
  ],
};

/// Descriptor for `DriveCommand`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List driveCommandDescriptor = $convert.base64Decode(
    'CgxEcml2ZUNvbW1hbmQSFgoGbGluZWFyGAEgASgBUgZsaW5lYXISGAoHYW5ndWxhchgCIAEoAV'
    'IHYW5ndWxhchIfCgtzcGVlZF9zY2FsZRgDIAEoAVIKc3BlZWRTY2FsZQ==');

@$core.Deprecated('Use driveReplyDescriptor instead')
const DriveReply$json = {
  '1': 'DriveReply',
  '2': [
    {'1': 'accepted', '3': 1, '4': 1, '5': 8, '10': 'accepted'},
    {'1': 'message', '3': 2, '4': 1, '5': 9, '10': 'message'},
    {'1': 'linear', '3': 3, '4': 1, '5': 1, '10': 'linear'},
    {'1': 'angular', '3': 4, '4': 1, '5': 1, '10': 'angular'},
  ],
};

/// Descriptor for `DriveReply`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List driveReplyDescriptor = $convert.base64Decode(
    'CgpEcml2ZVJlcGx5EhoKCGFjY2VwdGVkGAEgASgIUghhY2NlcHRlZBIYCgdtZXNzYWdlGAIgAS'
    'gJUgdtZXNzYWdlEhYKBmxpbmVhchgDIAEoAVIGbGluZWFyEhgKB2FuZ3VsYXIYBCABKAFSB2Fu'
    'Z3VsYXI=');

@$core.Deprecated('Use startMappingRequestDescriptor instead')
const StartMappingRequest$json = {
  '1': 'StartMappingRequest',
  '2': [
    {'1': 'recording', '3': 1, '4': 1, '5': 9, '10': 'recording'},
    {'1': 'replay_rate', '3': 2, '4': 1, '5': 1, '10': 'replayRate'},
  ],
};

/// Descriptor for `StartMappingRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List startMappingRequestDescriptor = $convert.base64Decode(
    'ChNTdGFydE1hcHBpbmdSZXF1ZXN0EhwKCXJlY29yZGluZxgBIAEoCVIJcmVjb3JkaW5nEh8KC3'
    'JlcGxheV9yYXRlGAIgASgBUgpyZXBsYXlSYXRl');

@$core.Deprecated('Use finishMappingRequestDescriptor instead')
const FinishMappingRequest$json = {
  '1': 'FinishMappingRequest',
  '2': [
    {'1': 'map_name', '3': 1, '4': 1, '5': 9, '10': 'mapName'},
  ],
};

/// Descriptor for `FinishMappingRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List finishMappingRequestDescriptor =
    $convert.base64Decode(
        'ChRGaW5pc2hNYXBwaW5nUmVxdWVzdBIZCghtYXBfbmFtZRgBIAEoCVIHbWFwTmFtZQ==');

@$core.Deprecated('Use startNavigationRequestDescriptor instead')
const StartNavigationRequest$json = {
  '1': 'StartNavigationRequest',
  '2': [
    {'1': 'map_name', '3': 1, '4': 1, '5': 9, '10': 'mapName'},
  ],
};

/// Descriptor for `StartNavigationRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List startNavigationRequestDescriptor =
    $convert.base64Decode(
        'ChZTdGFydE5hdmlnYXRpb25SZXF1ZXN0EhkKCG1hcF9uYW1lGAEgASgJUgdtYXBOYW1l');

@$core.Deprecated('Use mapRequestDescriptor instead')
const MapRequest$json = {
  '1': 'MapRequest',
  '2': [
    {'1': 'map_name', '3': 1, '4': 1, '5': 9, '10': 'mapName'},
  ],
};

/// Descriptor for `MapRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List mapRequestDescriptor = $convert
    .base64Decode('CgpNYXBSZXF1ZXN0EhkKCG1hcF9uYW1lGAEgASgJUgdtYXBOYW1l');

@$core.Deprecated('Use renameMapRequestDescriptor instead')
const RenameMapRequest$json = {
  '1': 'RenameMapRequest',
  '2': [
    {'1': 'map_name', '3': 1, '4': 1, '5': 9, '10': 'mapName'},
    {'1': 'new_name', '3': 2, '4': 1, '5': 9, '10': 'newName'},
  ],
};

/// Descriptor for `RenameMapRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List renameMapRequestDescriptor = $convert.base64Decode(
    'ChBSZW5hbWVNYXBSZXF1ZXN0EhkKCG1hcF9uYW1lGAEgASgJUgdtYXBOYW1lEhkKCG5ld19uYW'
    '1lGAIgASgJUgduZXdOYW1l');

@$core.Deprecated('Use mapInfoDescriptor instead')
const MapInfo$json = {
  '1': 'MapInfo',
  '2': [
    {'1': 'name', '3': 1, '4': 1, '5': 9, '10': 'name'},
    {'1': 'created', '3': 2, '4': 1, '5': 3, '10': 'created'},
    {'1': 'width', '3': 3, '4': 1, '5': 13, '10': 'width'},
    {'1': 'height', '3': 4, '4': 1, '5': 13, '10': 'height'},
    {'1': 'resolution', '3': 5, '4': 1, '5': 1, '10': 'resolution'},
    {'1': 'place_count', '3': 6, '4': 1, '5': 13, '10': 'placeCount'},
    {'1': 'route_count', '3': 7, '4': 1, '5': 13, '10': 'routeCount'},
    {'1': 'thumbnail_png', '3': 8, '4': 1, '5': 12, '10': 'thumbnailPng'},
    {'1': 'edited', '3': 9, '4': 1, '5': 8, '10': 'edited'},
  ],
};

/// Descriptor for `MapInfo`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List mapInfoDescriptor = $convert.base64Decode(
    'CgdNYXBJbmZvEhIKBG5hbWUYASABKAlSBG5hbWUSGAoHY3JlYXRlZBgCIAEoA1IHY3JlYXRlZB'
    'IUCgV3aWR0aBgDIAEoDVIFd2lkdGgSFgoGaGVpZ2h0GAQgASgNUgZoZWlnaHQSHgoKcmVzb2x1'
    'dGlvbhgFIAEoAVIKcmVzb2x1dGlvbhIfCgtwbGFjZV9jb3VudBgGIAEoDVIKcGxhY2VDb3VudB'
    'IfCgtyb3V0ZV9jb3VudBgHIAEoDVIKcm91dGVDb3VudBIjCg10aHVtYm5haWxfcG5nGAggASgM'
    'Ugx0aHVtYm5haWxQbmcSFgoGZWRpdGVkGAkgASgIUgZlZGl0ZWQ=');

@$core.Deprecated('Use saveMapImageRequestDescriptor instead')
const SaveMapImageRequest$json = {
  '1': 'SaveMapImageRequest',
  '2': [
    {'1': 'map_name', '3': 1, '4': 1, '5': 9, '10': 'mapName'},
    {'1': 'width', '3': 2, '4': 1, '5': 13, '10': 'width'},
    {'1': 'height', '3': 3, '4': 1, '5': 13, '10': 'height'},
    {'1': 'grey', '3': 4, '4': 1, '5': 12, '10': 'grey'},
  ],
};

/// Descriptor for `SaveMapImageRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List saveMapImageRequestDescriptor = $convert.base64Decode(
    'ChNTYXZlTWFwSW1hZ2VSZXF1ZXN0EhkKCG1hcF9uYW1lGAEgASgJUgdtYXBOYW1lEhQKBXdpZH'
    'RoGAIgASgNUgV3aWR0aBIWCgZoZWlnaHQYAyABKA1SBmhlaWdodBISCgRncmV5GAQgASgMUgRn'
    'cmV5');

@$core.Deprecated('Use mapListDescriptor instead')
const MapList$json = {
  '1': 'MapList',
  '2': [
    {
      '1': 'maps',
      '3': 1,
      '4': 3,
      '5': 11,
      '6': '.brickpi.nav.v1.MapInfo',
      '10': 'maps'
    },
  ],
};

/// Descriptor for `MapList`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List mapListDescriptor = $convert.base64Decode(
    'CgdNYXBMaXN0EisKBG1hcHMYASADKAsyFy5icmlja3BpLm5hdi52MS5NYXBJbmZvUgRtYXBz');

@$core.Deprecated('Use placeDescriptor instead')
const Place$json = {
  '1': 'Place',
  '2': [
    {'1': 'id', '3': 1, '4': 1, '5': 9, '10': 'id'},
    {'1': 'name', '3': 2, '4': 1, '5': 9, '10': 'name'},
    {
      '1': 'kind',
      '3': 3,
      '4': 1,
      '5': 14,
      '6': '.brickpi.nav.v1.PlaceKind',
      '10': 'kind'
    },
    {
      '1': 'pose',
      '3': 4,
      '4': 1,
      '5': 11,
      '6': '.brickpi.nav.v1.Pose2D',
      '10': 'pose'
    },
    {'1': 'size_x', '3': 5, '4': 1, '5': 1, '10': 'sizeX'},
    {'1': 'size_y', '3': 6, '4': 1, '5': 1, '10': 'sizeY'},
    {'1': 'icon', '3': 7, '4': 1, '5': 9, '10': 'icon'},
    {'1': 'has_approach', '3': 8, '4': 1, '5': 8, '10': 'hasApproach'},
    {
      '1': 'approach',
      '3': 9,
      '4': 1,
      '5': 11,
      '6': '.brickpi.nav.v1.Pose2D',
      '10': 'approach'
    },
  ],
};

/// Descriptor for `Place`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List placeDescriptor = $convert.base64Decode(
    'CgVQbGFjZRIOCgJpZBgBIAEoCVICaWQSEgoEbmFtZRgCIAEoCVIEbmFtZRItCgRraW5kGAMgAS'
    'gOMhkuYnJpY2twaS5uYXYudjEuUGxhY2VLaW5kUgRraW5kEioKBHBvc2UYBCABKAsyFi5icmlj'
    'a3BpLm5hdi52MS5Qb3NlMkRSBHBvc2USFQoGc2l6ZV94GAUgASgBUgVzaXplWBIVCgZzaXplX3'
    'kYBiABKAFSBXNpemVZEhIKBGljb24YByABKAlSBGljb24SIQoMaGFzX2FwcHJvYWNoGAggASgI'
    'UgtoYXNBcHByb2FjaBIyCghhcHByb2FjaBgJIAEoCzIWLmJyaWNrcGkubmF2LnYxLlBvc2UyRF'
    'IIYXBwcm9hY2g=');

@$core.Deprecated('Use placeListDescriptor instead')
const PlaceList$json = {
  '1': 'PlaceList',
  '2': [
    {'1': 'map_name', '3': 1, '4': 1, '5': 9, '10': 'mapName'},
    {
      '1': 'places',
      '3': 2,
      '4': 3,
      '5': 11,
      '6': '.brickpi.nav.v1.Place',
      '10': 'places'
    },
  ],
};

/// Descriptor for `PlaceList`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List placeListDescriptor = $convert.base64Decode(
    'CglQbGFjZUxpc3QSGQoIbWFwX25hbWUYASABKAlSB21hcE5hbWUSLQoGcGxhY2VzGAIgAygLMh'
    'UuYnJpY2twaS5uYXYudjEuUGxhY2VSBnBsYWNlcw==');

@$core.Deprecated('Use savePlaceRequestDescriptor instead')
const SavePlaceRequest$json = {
  '1': 'SavePlaceRequest',
  '2': [
    {'1': 'map_name', '3': 1, '4': 1, '5': 9, '10': 'mapName'},
    {
      '1': 'place',
      '3': 2,
      '4': 1,
      '5': 11,
      '6': '.brickpi.nav.v1.Place',
      '10': 'place'
    },
  ],
};

/// Descriptor for `SavePlaceRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List savePlaceRequestDescriptor = $convert.base64Decode(
    'ChBTYXZlUGxhY2VSZXF1ZXN0EhkKCG1hcF9uYW1lGAEgASgJUgdtYXBOYW1lEisKBXBsYWNlGA'
    'IgASgLMhUuYnJpY2twaS5uYXYudjEuUGxhY2VSBXBsYWNl');

@$core.Deprecated('Use savePlaceReplyDescriptor instead')
const SavePlaceReply$json = {
  '1': 'SavePlaceReply',
  '2': [
    {
      '1': 'ack',
      '3': 1,
      '4': 1,
      '5': 11,
      '6': '.brickpi.nav.v1.Ack',
      '10': 'ack'
    },
    {
      '1': 'place',
      '3': 2,
      '4': 1,
      '5': 11,
      '6': '.brickpi.nav.v1.Place',
      '10': 'place'
    },
  ],
};

/// Descriptor for `SavePlaceReply`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List savePlaceReplyDescriptor = $convert.base64Decode(
    'Cg5TYXZlUGxhY2VSZXBseRIlCgNhY2sYASABKAsyEy5icmlja3BpLm5hdi52MS5BY2tSA2Fjax'
    'IrCgVwbGFjZRgCIAEoCzIVLmJyaWNrcGkubmF2LnYxLlBsYWNlUgVwbGFjZQ==');

@$core.Deprecated('Use placeRefDescriptor instead')
const PlaceRef$json = {
  '1': 'PlaceRef',
  '2': [
    {'1': 'map_name', '3': 1, '4': 1, '5': 9, '10': 'mapName'},
    {'1': 'place_id', '3': 2, '4': 1, '5': 9, '10': 'placeId'},
  ],
};

/// Descriptor for `PlaceRef`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List placeRefDescriptor = $convert.base64Decode(
    'CghQbGFjZVJlZhIZCghtYXBfbmFtZRgBIAEoCVIHbWFwTmFtZRIZCghwbGFjZV9pZBgCIAEoCV'
    'IHcGxhY2VJZA==');

@$core.Deprecated('Use routeStopDescriptor instead')
const RouteStop$json = {
  '1': 'RouteStop',
  '2': [
    {'1': 'place_id', '3': 1, '4': 1, '5': 9, '10': 'placeId'},
    {'1': 'wait', '3': 2, '4': 1, '5': 1, '10': 'wait'},
  ],
};

/// Descriptor for `RouteStop`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List routeStopDescriptor = $convert.base64Decode(
    'CglSb3V0ZVN0b3ASGQoIcGxhY2VfaWQYASABKAlSB3BsYWNlSWQSEgoEd2FpdBgCIAEoAVIEd2'
    'FpdA==');

@$core.Deprecated('Use routeDescriptor instead')
const Route$json = {
  '1': 'Route',
  '2': [
    {'1': 'id', '3': 1, '4': 1, '5': 9, '10': 'id'},
    {'1': 'name', '3': 2, '4': 1, '5': 9, '10': 'name'},
    {
      '1': 'stops',
      '3': 3,
      '4': 3,
      '5': 11,
      '6': '.brickpi.nav.v1.RouteStop',
      '10': 'stops'
    },
  ],
};

/// Descriptor for `Route`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List routeDescriptor = $convert.base64Decode(
    'CgVSb3V0ZRIOCgJpZBgBIAEoCVICaWQSEgoEbmFtZRgCIAEoCVIEbmFtZRIvCgVzdG9wcxgDIA'
    'MoCzIZLmJyaWNrcGkubmF2LnYxLlJvdXRlU3RvcFIFc3RvcHM=');

@$core.Deprecated('Use routeListDescriptor instead')
const RouteList$json = {
  '1': 'RouteList',
  '2': [
    {'1': 'map_name', '3': 1, '4': 1, '5': 9, '10': 'mapName'},
    {
      '1': 'routes',
      '3': 2,
      '4': 3,
      '5': 11,
      '6': '.brickpi.nav.v1.Route',
      '10': 'routes'
    },
  ],
};

/// Descriptor for `RouteList`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List routeListDescriptor = $convert.base64Decode(
    'CglSb3V0ZUxpc3QSGQoIbWFwX25hbWUYASABKAlSB21hcE5hbWUSLQoGcm91dGVzGAIgAygLMh'
    'UuYnJpY2twaS5uYXYudjEuUm91dGVSBnJvdXRlcw==');

@$core.Deprecated('Use saveRouteRequestDescriptor instead')
const SaveRouteRequest$json = {
  '1': 'SaveRouteRequest',
  '2': [
    {'1': 'map_name', '3': 1, '4': 1, '5': 9, '10': 'mapName'},
    {
      '1': 'route',
      '3': 2,
      '4': 1,
      '5': 11,
      '6': '.brickpi.nav.v1.Route',
      '10': 'route'
    },
  ],
};

/// Descriptor for `SaveRouteRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List saveRouteRequestDescriptor = $convert.base64Decode(
    'ChBTYXZlUm91dGVSZXF1ZXN0EhkKCG1hcF9uYW1lGAEgASgJUgdtYXBOYW1lEisKBXJvdXRlGA'
    'IgASgLMhUuYnJpY2twaS5uYXYudjEuUm91dGVSBXJvdXRl');

@$core.Deprecated('Use saveRouteReplyDescriptor instead')
const SaveRouteReply$json = {
  '1': 'SaveRouteReply',
  '2': [
    {
      '1': 'ack',
      '3': 1,
      '4': 1,
      '5': 11,
      '6': '.brickpi.nav.v1.Ack',
      '10': 'ack'
    },
    {
      '1': 'route',
      '3': 2,
      '4': 1,
      '5': 11,
      '6': '.brickpi.nav.v1.Route',
      '10': 'route'
    },
  ],
};

/// Descriptor for `SaveRouteReply`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List saveRouteReplyDescriptor = $convert.base64Decode(
    'Cg5TYXZlUm91dGVSZXBseRIlCgNhY2sYASABKAsyEy5icmlja3BpLm5hdi52MS5BY2tSA2Fjax'
    'IrCgVyb3V0ZRgCIAEoCzIVLmJyaWNrcGkubmF2LnYxLlJvdXRlUgVyb3V0ZQ==');

@$core.Deprecated('Use routeRefDescriptor instead')
const RouteRef$json = {
  '1': 'RouteRef',
  '2': [
    {'1': 'map_name', '3': 1, '4': 1, '5': 9, '10': 'mapName'},
    {'1': 'route_id', '3': 2, '4': 1, '5': 9, '10': 'routeId'},
  ],
};

/// Descriptor for `RouteRef`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List routeRefDescriptor = $convert.base64Decode(
    'CghSb3V0ZVJlZhIZCghtYXBfbmFtZRgBIAEoCVIHbWFwTmFtZRIZCghyb3V0ZV9pZBgCIAEoCV'
    'IHcm91dGVJZA==');

@$core.Deprecated('Use goToRequestDescriptor instead')
const GoToRequest$json = {
  '1': 'GoToRequest',
  '2': [
    {'1': 'place_id', '3': 1, '4': 1, '5': 9, '9': 0, '10': 'placeId'},
    {
      '1': 'pose',
      '3': 2,
      '4': 1,
      '5': 11,
      '6': '.brickpi.nav.v1.Pose2D',
      '9': 0,
      '10': 'pose'
    },
    {'1': 'ignore_yaw', '3': 3, '4': 1, '5': 8, '10': 'ignoreYaw'},
  ],
  '8': [
    {'1': 'target'},
  ],
};

/// Descriptor for `GoToRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List goToRequestDescriptor = $convert.base64Decode(
    'CgtHb1RvUmVxdWVzdBIbCghwbGFjZV9pZBgBIAEoCUgAUgdwbGFjZUlkEiwKBHBvc2UYAiABKA'
    'syFi5icmlja3BpLm5hdi52MS5Qb3NlMkRIAFIEcG9zZRIdCgppZ25vcmVfeWF3GAMgASgIUglp'
    'Z25vcmVZYXdCCAoGdGFyZ2V0');

@$core.Deprecated('Use followRouteRequestDescriptor instead')
const FollowRouteRequest$json = {
  '1': 'FollowRouteRequest',
  '2': [
    {'1': 'route_id', '3': 1, '4': 1, '5': 9, '10': 'routeId'},
    {'1': 'loop', '3': 2, '4': 1, '5': 8, '10': 'loop'},
  ],
};

/// Descriptor for `FollowRouteRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List followRouteRequestDescriptor = $convert.base64Decode(
    'ChJGb2xsb3dSb3V0ZVJlcXVlc3QSGQoIcm91dGVfaWQYASABKAlSB3JvdXRlSWQSEgoEbG9vcB'
    'gCIAEoCFIEbG9vcA==');

@$core.Deprecated('Use recordingInfoDescriptor instead')
const RecordingInfo$json = {
  '1': 'RecordingInfo',
  '2': [
    {'1': 'name', '3': 1, '4': 1, '5': 9, '10': 'name'},
    {'1': 'started', '3': 2, '4': 1, '5': 3, '10': 'started'},
    {'1': 'duration', '3': 3, '4': 1, '5': 1, '10': 'duration'},
    {'1': 'size_bytes', '3': 4, '4': 1, '5': 4, '10': 'sizeBytes'},
    {'1': 'active', '3': 5, '4': 1, '5': 8, '10': 'active'},
  ],
};

/// Descriptor for `RecordingInfo`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List recordingInfoDescriptor = $convert.base64Decode(
    'Cg1SZWNvcmRpbmdJbmZvEhIKBG5hbWUYASABKAlSBG5hbWUSGAoHc3RhcnRlZBgCIAEoA1IHc3'
    'RhcnRlZBIaCghkdXJhdGlvbhgDIAEoAVIIZHVyYXRpb24SHQoKc2l6ZV9ieXRlcxgEIAEoBFIJ'
    'c2l6ZUJ5dGVzEhYKBmFjdGl2ZRgFIAEoCFIGYWN0aXZl');

@$core.Deprecated('Use recordingListDescriptor instead')
const RecordingList$json = {
  '1': 'RecordingList',
  '2': [
    {
      '1': 'recordings',
      '3': 1,
      '4': 3,
      '5': 11,
      '6': '.brickpi.nav.v1.RecordingInfo',
      '10': 'recordings'
    },
  ],
};

/// Descriptor for `RecordingList`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List recordingListDescriptor = $convert.base64Decode(
    'Cg1SZWNvcmRpbmdMaXN0Ej0KCnJlY29yZGluZ3MYASADKAsyHS5icmlja3BpLm5hdi52MS5SZW'
    'NvcmRpbmdJbmZvUgpyZWNvcmRpbmdz');

@$core.Deprecated('Use startRecordingRequestDescriptor instead')
const StartRecordingRequest$json = {
  '1': 'StartRecordingRequest',
  '2': [
    {'1': 'name', '3': 1, '4': 1, '5': 9, '10': 'name'},
  ],
};

/// Descriptor for `StartRecordingRequest`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List startRecordingRequestDescriptor =
    $convert.base64Decode(
        'ChVTdGFydFJlY29yZGluZ1JlcXVlc3QSEgoEbmFtZRgBIAEoCVIEbmFtZQ==');

@$core.Deprecated('Use recordingRefDescriptor instead')
const RecordingRef$json = {
  '1': 'RecordingRef',
  '2': [
    {'1': 'name', '3': 1, '4': 1, '5': 9, '10': 'name'},
  ],
};

/// Descriptor for `RecordingRef`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List recordingRefDescriptor =
    $convert.base64Decode('CgxSZWNvcmRpbmdSZWYSEgoEbmFtZRgBIAEoCVIEbmFtZQ==');
