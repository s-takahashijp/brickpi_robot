import '../generated/nav.pb.dart' as pb;
import '../geometry/map_geometry.dart';

/// Small helpers on the generated messages, so the rest of the app does not
/// repeat conversions or depend on awkward generated names.
///
/// Two fields of the contract are called `has_goal` and `has_approach`. The
/// Dart generator already uses `hasGoal()` / `hasApproach()` for the presence
/// checks of the message fields `goal` and `approach`, so it renames one side
/// with the field number: `NavStatus.hasGoal_4` and `Place.approach_9`. Those
/// names are only used in this file.

extension Pose2DExt on pb.Pose2D {
  MapPose get mapPose => MapPose(x, y, yaw);
  MapPoint get point => MapPoint(x, y);
}

pb.Pose2D toPose2D(MapPose p) => pb.Pose2D(x: p.x, y: p.y, yaw: p.yaw);

extension NavStatusExt on pb.NavStatus {
  /// The proto field `has_goal`: whether `goal` is meaningful.
  bool get goalIsSet => hasGoal_4;

  bool get isActive => state == pb.NavState.NAV_MOVING || state == pb.NavState.NAV_WAITING;
}

/// Builds a [pb.NavStatus]; only here because of the generated name of
/// `has_goal`.
pb.NavStatus navStatusWithGoal(pb.NavStatus base, {required bool goalIsSet}) => base..hasGoal_4 = goalIsSet;

extension PlaceExt on pb.Place {
  /// The proto field `approach` (where the robot stops at this furniture).
  pb.Pose2D get approachPose => approach_9;
  set approachPose(pb.Pose2D value) => approach_9 = value;
  void clearApproachPose() => clearApproach_9();

  MapPose get mapPose => MapPose(pose.x, pose.y, pose.yaw);

  /// Furniture and no-go areas are rectangles; the others are spots.
  bool get isRect => kind == pb.PlaceKind.PLACE_FURNITURE || kind == pb.PlaceKind.PLACE_NO_GO;

  /// Whether the robot can be sent here.
  bool get isDestination =>
      kind == pb.PlaceKind.PLACE_WAYPOINT || kind == pb.PlaceKind.PLACE_FURNITURE || kind == pb.PlaceKind.PLACE_CHARGER;
}

/// Gives [place] a new position and heading. A hand-picked stopping spot of
/// furniture (`approach`) moves and turns with it.
void setPlacePose(pb.Place place, MapPose pose) {
  if (place.hasApproach) {
    final old = place.mapPose;
    final approach = place.approachPose.mapPose;
    final turn = normalizeAngle(pose.yaw - old.yaw);
    final offset = (approach.position - old.position).rotated(turn);
    place.approachPose = toPose2D(MapPose.at(pose.position + offset, normalizeAngle(approach.yaw + turn)));
  }
  place.pose = toPose2D(pose);
}

extension SystemStatusExt on pb.SystemStatus {
  bool get isMapping => mode == pb.Mode.MODE_MAPPING || mode == pb.Mode.MODE_REPLAY_MAPPING;
  bool get isNavigation => mode == pb.Mode.MODE_NAVIGATION;
  bool get isIdle => mode == pb.Mode.MODE_IDLE;
}
