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

import 'package:protobuf/protobuf.dart' as $pb;

class Mode extends $pb.ProtobufEnum {
  static const Mode MODE_UNSPECIFIED =
      Mode._(0, _omitEnumNames ? '' : 'MODE_UNSPECIFIED');
  static const Mode MODE_IDLE = Mode._(1, _omitEnumNames ? '' : 'MODE_IDLE');
  static const Mode MODE_MAPPING =
      Mode._(2, _omitEnumNames ? '' : 'MODE_MAPPING');
  static const Mode MODE_REPLAY_MAPPING =
      Mode._(3, _omitEnumNames ? '' : 'MODE_REPLAY_MAPPING');
  static const Mode MODE_NAVIGATION =
      Mode._(4, _omitEnumNames ? '' : 'MODE_NAVIGATION');

  static const $core.List<Mode> values = <Mode>[
    MODE_UNSPECIFIED,
    MODE_IDLE,
    MODE_MAPPING,
    MODE_REPLAY_MAPPING,
    MODE_NAVIGATION,
  ];

  static final $core.List<Mode?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 4);
  static Mode? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const Mode._(super.value, super.name);
}

class NavState extends $pb.ProtobufEnum {
  static const NavState NAV_STATE_UNSPECIFIED =
      NavState._(0, _omitEnumNames ? '' : 'NAV_STATE_UNSPECIFIED');
  static const NavState NAV_IDLE =
      NavState._(1, _omitEnumNames ? '' : 'NAV_IDLE');
  static const NavState NAV_MOVING =
      NavState._(2, _omitEnumNames ? '' : 'NAV_MOVING');
  static const NavState NAV_WAITING =
      NavState._(3, _omitEnumNames ? '' : 'NAV_WAITING');
  static const NavState NAV_SUCCEEDED =
      NavState._(4, _omitEnumNames ? '' : 'NAV_SUCCEEDED');
  static const NavState NAV_FAILED =
      NavState._(5, _omitEnumNames ? '' : 'NAV_FAILED');
  static const NavState NAV_CANCELED =
      NavState._(6, _omitEnumNames ? '' : 'NAV_CANCELED');

  static const $core.List<NavState> values = <NavState>[
    NAV_STATE_UNSPECIFIED,
    NAV_IDLE,
    NAV_MOVING,
    NAV_WAITING,
    NAV_SUCCEEDED,
    NAV_FAILED,
    NAV_CANCELED,
  ];

  static final $core.List<NavState?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 6);
  static NavState? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const NavState._(super.value, super.name);
}

class PlaceKind extends $pb.ProtobufEnum {
  static const PlaceKind PLACE_KIND_UNSPECIFIED =
      PlaceKind._(0, _omitEnumNames ? '' : 'PLACE_KIND_UNSPECIFIED');
  static const PlaceKind PLACE_WAYPOINT =
      PlaceKind._(1, _omitEnumNames ? '' : 'PLACE_WAYPOINT');
  static const PlaceKind PLACE_FURNITURE =
      PlaceKind._(2, _omitEnumNames ? '' : 'PLACE_FURNITURE');
  static const PlaceKind PLACE_CHARGER =
      PlaceKind._(3, _omitEnumNames ? '' : 'PLACE_CHARGER');
  static const PlaceKind PLACE_NO_GO =
      PlaceKind._(4, _omitEnumNames ? '' : 'PLACE_NO_GO');

  static const $core.List<PlaceKind> values = <PlaceKind>[
    PLACE_KIND_UNSPECIFIED,
    PLACE_WAYPOINT,
    PLACE_FURNITURE,
    PLACE_CHARGER,
    PLACE_NO_GO,
  ];

  static final $core.List<PlaceKind?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 4);
  static PlaceKind? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const PlaceKind._(super.value, super.name);
}

class RobotLink_Programs extends $pb.ProtobufEnum {
  static const RobotLink_Programs PROGRAMS_UNSPECIFIED =
      RobotLink_Programs._(0, _omitEnumNames ? '' : 'PROGRAMS_UNSPECIFIED');
  static const RobotLink_Programs PROGRAMS_RUNNING =
      RobotLink_Programs._(1, _omitEnumNames ? '' : 'PROGRAMS_RUNNING');
  static const RobotLink_Programs PROGRAMS_STARTING =
      RobotLink_Programs._(2, _omitEnumNames ? '' : 'PROGRAMS_STARTING');
  static const RobotLink_Programs PROGRAMS_STOPPED =
      RobotLink_Programs._(3, _omitEnumNames ? '' : 'PROGRAMS_STOPPED');
  static const RobotLink_Programs PROGRAMS_FAILED =
      RobotLink_Programs._(4, _omitEnumNames ? '' : 'PROGRAMS_FAILED');

  static const $core.List<RobotLink_Programs> values = <RobotLink_Programs>[
    PROGRAMS_UNSPECIFIED,
    PROGRAMS_RUNNING,
    PROGRAMS_STARTING,
    PROGRAMS_STOPPED,
    PROGRAMS_FAILED,
  ];

  static final $core.List<RobotLink_Programs?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 4);
  static RobotLink_Programs? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const RobotLink_Programs._(super.value, super.name);
}

class Notice_Level extends $pb.ProtobufEnum {
  static const Notice_Level LEVEL_UNSPECIFIED =
      Notice_Level._(0, _omitEnumNames ? '' : 'LEVEL_UNSPECIFIED');
  static const Notice_Level INFO =
      Notice_Level._(1, _omitEnumNames ? '' : 'INFO');
  static const Notice_Level WARNING =
      Notice_Level._(2, _omitEnumNames ? '' : 'WARNING');
  static const Notice_Level ERROR =
      Notice_Level._(3, _omitEnumNames ? '' : 'ERROR');

  static const $core.List<Notice_Level> values = <Notice_Level>[
    LEVEL_UNSPECIFIED,
    INFO,
    WARNING,
    ERROR,
  ];

  static final $core.List<Notice_Level?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 3);
  static Notice_Level? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const Notice_Level._(super.value, super.name);
}

const $core.bool _omitEnumNames =
    $core.bool.fromEnvironment('protobuf.omit_enum_names');
