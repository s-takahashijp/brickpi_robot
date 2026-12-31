import 'dart:math' as math;

import 'package:brickpi_nav_app/src/api/fake/fake_robot_api.dart';
import 'package:brickpi_nav_app/src/api/fake/fake_world.dart';
import 'package:brickpi_nav_app/src/api/pb_ext.dart';
import 'package:brickpi_nav_app/src/api/robot_api.dart';
import 'package:brickpi_nav_app/src/generated/nav.pb.dart' as pb;
import 'package:brickpi_nav_app/src/geometry/map_geometry.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

/// Collects what a subscriber of the fake server sees.
class _Listener {
  _Listener(FakeRobotApi api) {
    api.subscribe().listen(
      (e) {
        events.add(e);
        switch (e.whichKind()) {
          case pb.Event_Kind.status:
            status = e.status;
          case pb.Event_Kind.pose:
            pose = e.pose;
          case pb.Event_Kind.scan:
            scan = e.scan;
          case pb.Event_Kind.map:
            map = e.map;
            maps++;
          case pb.Event_Kind.nav:
            nav = e.nav;
            navStates.add(e.nav.state);
          case pb.Event_Kind.places:
            places = e.places;
          case pb.Event_Kind.routes:
            routes = e.routes;
          case pb.Event_Kind.notice:
            notices.add(e.notice);
          case pb.Event_Kind.notSet:
            break;
        }
      },
      onError: (Object e) => errors.add(e),
      onDone: () => done = true,
    );
  }

  final events = <pb.Event>[];
  final errors = <Object>[];
  final notices = <pb.Notice>[];
  final navStates = <pb.NavState>[];
  bool done = false;
  int maps = 0;
  pb.SystemStatus? status;
  pb.RobotPose? pose;
  pb.Scan? scan;
  pb.MapImage? map;
  pb.NavStatus? nav;
  pb.PlaceList? places;
  pb.RouteList? routes;
}

T _wait<T>(FakeAsync async, Future<T> future, [Duration d = const Duration(milliseconds: 100)]) {
  T? result;
  Object? error;
  var completed = false;
  future.then(
    (v) {
      result = v;
      completed = true;
    },
    onError: (Object e) {
      error = e;
      completed = true;
    },
  );
  async.elapse(d);
  if (error != null) throw error!;
  expect(completed, isTrue, reason: 'the call did not complete');
  return result as T;
}

const _sec = Duration(seconds: 1);

void main() {
  late FakeRobotApi api;

  FakeRobotApi make() => FakeRobotApi(now: () => DateTime(2026, 12, 29, 13, 5, 42));

  group('the world', () {
    final world = FakeWorld.demoHome();

    test('walls, floor and lidar', () {
      expect(world.isSolid(0, 0), isFalse);
      expect(world.isSolid(-1.55, 0), isTrue); // left wall
      expect(world.isSolid(0.3, 2.0), isTrue); // sofa
      expect(world.isSolid(2.55, 0), isFalse); // doorway
      expect(world.isSolid(2.55, 1.0), isTrue); // wall next to the doorway
      // From the middle of the room the left wall is 1.5 m away.
      expect(world.castRay(0, 0, math.pi, 6), closeTo(1.5, 0.06));
      // Nothing within 0.5 m.
      expect(world.castRay(0, 0, 0, 0.5), 0.5);
      expect(world.canStand(0, 0, 0.13), isTrue);
      expect(world.canStand(-1.45, 0, 0.13), isFalse);
    });

    test('a path leads through the doorway and keeps away from walls', () {
      final path = world.planPath(const MapPoint(0, 0), const MapPoint(3.2, 1.0), 0.2)!;
      expect(path.first, const MapPoint(0, 0));
      expect(path.last, const MapPoint(3.2, 1.0));
      // It has to cross the wall line x = 2.5 inside the doorway.
      final crossing = path.firstWhere((p) => p.x >= 2.5);
      expect(crossing.y, inInclusiveRange(-0.5, 0.4));
      for (final p in path) {
        expect(world.isSolid(p.x, p.y), isFalse, reason: '$p is inside a wall');
        expect(world.clearanceAt(p.x, p.y), greaterThan(0.13), reason: '$p');
      }
      // Consecutive points are close together.
      for (var i = 1; i < path.length; i++) {
        expect(path[i].distanceTo(path[i - 1]), lessThan(0.11));
      }
    });

    test('no path into a closed-off place', () {
      // Outside the house.
      expect(world.planPath(const MapPoint(0, 0), const MapPoint(4.9, 2.9), 0.2), isNull);
    });

    test('blocked rectangles are avoided', () {
      const wallAcross = BlockedRect(MapPose(1.0, -0.3, 0), 0.3, 1.6);
      final free = world.planPath(const MapPoint(0, -0.4), const MapPoint(2.0, -0.4), 0.2)!;
      final around = world.planPath(
        const MapPoint(0, -0.4),
        const MapPoint(2.0, -0.4),
        0.2,
        blocked: const [wallAcross],
      )!;
      expect(
        polylineLength([
          for (final p in around) ...[p.x, p.y],
        ]),
        greaterThan(
          polylineLength([
                for (final p in free) ...[p.x, p.y],
              ]) +
              0.3,
        ),
      );
      for (final p in around) {
        expect(rectContains(wallAcross.center, 0.3, 1.6, p), isFalse);
      }
    });

    test('the full map uses the three pixel values', () {
      final px = world.renderFullMap();
      expect(px.length, world.width * world.height);
      expect(px.toSet(), {kMapWall, kMapFree, kMapUnknown});
      // Top row first: the cell of map point (0, 0) is free.
      final cell = world.geometry.cellAt(const MapPoint(0.01, 0.01))!;
      expect(px[cell.row * world.width + cell.col], kMapFree);
      // A point outside the outer wall was never seen.
      final outside = world.geometry.cellAt(const MapPoint(-1.9, -1.9))!;
      expect(px[outside.row * world.width + outside.col], kMapUnknown);
      // The left wall.
      final wall = world.geometry.cellAt(const MapPoint(-1.52, 0.01))!;
      expect(px[wall.row * world.width + wall.col], kMapWall);
    });
  });

  group('the live stream', () {
    test('starts with the current state and keeps reporting', () {
      fakeAsync((async) {
        api = make();
        final l = _Listener(api);
        async.elapse(const Duration(milliseconds: 10));
        expect(l.status, isNotNull);
        expect(l.status!.mode, pb.Mode.MODE_IDLE);
        expect(l.status!.modeReady, isTrue);
        expect(l.status!.robotOnline, isTrue);
        expect(l.status!.robot.originToFront, greaterThan(0));
        // Idle: the position on a map is not known.
        expect(l.pose!.valid, isFalse);
        final before = l.events.length;
        async.elapse(_sec * 2);
        final statuses = l.events.skip(before).where((e) => e.hasStatus()).length;
        final poses = l.events.skip(before).where((e) => e.hasPose()).length;
        final scans = l.events.skip(before).where((e) => e.hasScan()).length;
        expect(statuses, inInclusiveRange(2, 3)); // about once a second
        expect(poses, inInclusiveRange(19, 21)); // 10 Hz
        expect(scans, inInclusiveRange(9, 11)); // 5 Hz
        api.close();
      });
    });

    test('breaks when the server becomes unreachable', () {
      fakeAsync((async) {
        api = make();
        final l = _Listener(api);
        async.elapse(_sec);
        api.reachable = false;
        async.elapse(const Duration(milliseconds: 10));
        expect(l.errors, hasLength(1));
        expect(l.errors.single, isA<ApiException>());
        expect(l.done, isTrue);
        expect(() => _wait(async, api.listMaps()), throwsA(isA<ApiException>()));
        // A new subscription fails as well, until the server is back.
        final l2 = _Listener(api);
        async.elapse(const Duration(milliseconds: 10));
        expect(l2.errors, hasLength(1));
        api.reachable = true;
        final l3 = _Listener(api);
        async.elapse(const Duration(milliseconds: 10));
        expect(l3.status, isNotNull);
        api.close();
      });
    });
  });

  group('manual driving', () {
    test('the robot moves while commands arrive and stops 0.4 s after the last', () {
      fakeAsync((async) {
        api = make();
        _Listener(api);
        final start = api.robotPose; // on the charger, facing the left wall
        // Back away from the wall for one second.
        for (var i = 0; i < 10; i++) {
          final reply = _wait(async, api.drive(linear: -1, angular: 0, speedScale: 1));
          expect(reply.accepted, isTrue);
          expect(reply.linear, closeTo(-0.30, 1e-9));
        }
        final afterDriving = api.robotPose;
        expect(afterDriving.x - start.x, greaterThan(0.2));
        expect(afterDriving.y, closeTo(start.y, 1e-6));
        // No more commands: it comes to rest within about 0.4 s.
        async.elapse(_sec);
        final rest = api.robotPose;
        expect(rest.x - afterDriving.x, lessThan(0.15));
        async.elapse(_sec);
        expect(api.robotPose.x, rest.x);
        api.close();
      });
    });

    test('speed_scale 0 means the default 0.5; turning left is positive', () {
      fakeAsync((async) {
        api = make();
        final reply = _wait(async, api.drive(linear: 1, angular: 1, speedScale: 0));
        expect(reply.linear, closeTo(0.15, 1e-9));
        expect(reply.angular, closeTo(0.8, 1e-9));
        final yaw0 = api.robotPose.yaw;
        async.elapse(const Duration(milliseconds: 200));
        expect(normalizeAngle(api.robotPose.yaw - yaw0), greaterThan(0));
        api.close();
      });
    });

    test('walls stop the robot', () {
      fakeAsync((async) {
        api = make();
        // Drive forward into the left wall for five seconds.
        for (var i = 0; i < 50; i++) {
          _wait(async, api.drive(linear: 1, angular: 0, speedScale: 1));
        }
        final p = api.robotPose;
        expect(p.x, greaterThan(-1.5 + 0.1));
        expect(api.world.isSolid(p.x, p.y), isFalse);
        api.close();
      });
    });
  });

  group('mapping', () {
    test('switching takes about two seconds and reports progress', () {
      fakeAsync((async) {
        api = make();
        final l = _Listener(api);
        expect(_wait(async, api.startMapping()).ok, isTrue);
        expect(l.status!.mode, pb.Mode.MODE_MAPPING);
        expect(l.status!.modeReady, isFalse);
        expect(l.status!.modeDetail, isNotEmpty);
        async.elapse(const Duration(milliseconds: 1500));
        expect(l.status!.modeReady, isFalse);
        async.elapse(const Duration(milliseconds: 600));
        expect(l.status!.modeReady, isTrue);
        expect(l.status!.modeDetail, isEmpty);
        api.close();
      });
    });

    test('the map grows while the robot looks around, then it is saved', () {
      fakeAsync((async) {
        api = make();
        final l = _Listener(api);
        _wait(async, api.startMapping());
        async.elapse(_sec * 3);
        final first = l.map!;
        expect(first.building, isTrue);
        expect(first.name, isEmpty);
        expect(first.width, greaterThan(20));
        expect(first.png.sublist(0, 8), [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
        expect(l.pose!.valid, isTrue);
        expect(l.scan!.xy, isNotEmpty);
        expect(l.scan!.xy.length.isEven, isTrue);

        // Drive through the doorway into the bedroom: more gets seen.
        api.debugPlaceRobot(const MapPose(3.0, 0.0, 0));
        async.elapse(_sec * 2);
        final second = l.map!;
        expect(second.revision, greaterThan(first.revision));
        expect(second.width, greaterThan(first.width));

        // Names: empty and existing ones are refused with a sentence.
        var ack = _wait(async, api.finishMapping('  '));
        expect(ack.ok, isFalse);
        expect(ack.message, isNotEmpty);
        ack = _wait(async, api.finishMapping(FakeRobotApi.demoMapName));
        expect(ack.ok, isFalse);
        expect(ack.message, contains('すでに'));

        ack = _wait(async, api.finishMapping('2階'));
        expect(ack.ok, isTrue);
        async.elapse(_sec * 3);
        expect(l.status!.mode, pb.Mode.MODE_IDLE);
        expect(l.status!.modeReady, isTrue);
        final maps = _wait(async, api.listMaps());
        expect(maps.map((m) => m.name), contains('2階'));
        final saved = _wait(async, api.getMap('2階'));
        expect(saved.building, isFalse);
        expect(saved.name, '2階');
        expect(saved.width, second.width);
        api.close();
      });
    });

    test('mapping cannot start while another mode is active', () {
      fakeAsync((async) {
        api = make();
        _wait(async, api.startNavigation(FakeRobotApi.demoMapName));
        async.elapse(_sec * 3);
        final ack = _wait(async, api.startMapping());
        expect(ack.ok, isFalse);
        expect(ack.message, isNotEmpty);
        expect(_wait(async, api.goIdle()).ok, isTrue);
        async.elapse(_sec * 3);
        expect(_wait(async, api.startMapping()).ok, isTrue);
        api.close();
      });
    });

    test('from a recording: progress, no driving, a notice at the end', () {
      fakeAsync((async) {
        api = make();
        final l = _Listener(api);
        expect(_wait(async, api.startMapping(recording: 'ない')).ok, isFalse);
        expect(_wait(async, api.startMapping(recording: 'リビング一周', replayRate: 2)).ok, isTrue);
        async.elapse(_sec * 3);
        expect(l.status!.mode, pb.Mode.MODE_REPLAY_MAPPING);
        expect(l.status!.replay.recording, 'リビング一周');
        expect(l.status!.replay.duration, 40);
        expect(l.status!.replay.finished, isFalse);
        expect(l.status!.replay.position, greaterThan(0));
        final drive = _wait(async, api.drive(linear: 1, angular: 0, speedScale: 1));
        expect(drive.accepted, isFalse);
        expect(drive.message, isNotEmpty);
        async.elapse(_sec * 25); // 40 s at double speed
        expect(l.status!.replay.finished, isTrue);
        expect(l.status!.replay.position, 40);
        expect(l.notices, hasLength(1));
        expect(l.notices.single.level, pb.Notice_Level.INFO);
        expect(_wait(async, api.finishMapping('録画から')).ok, isTrue);
        api.close();
      });
    });
  });

  group('navigation', () {
    void startNavigation(FakeAsync async) {
      expect(_wait(async, api.startNavigation(FakeRobotApi.demoMapName)).ok, isTrue);
      async.elapse(_sec * 3);
    }

    void localize(FakeAsync async, [MapPose pose = const MapPose(0, 0, 0)]) {
      expect(_wait(async, api.setInitialPose(toPose2D(pose))).ok, isTrue);
      async.elapse(_sec * 2);
    }

    test('the map, places and routes arrive; the position is unknown at first', () {
      fakeAsync((async) {
        api = make();
        final l = _Listener(api);
        startNavigation(async);
        expect(l.status!.mode, pb.Mode.MODE_NAVIGATION);
        expect(l.status!.activeMap, FakeRobotApi.demoMapName);
        expect(l.status!.localized, isFalse);
        expect(l.map!.name, FakeRobotApi.demoMapName);
        expect(l.map!.building, isFalse);
        expect(l.places!.mapName, FakeRobotApi.demoMapName);
        expect(l.places!.places.length, 10);
        expect(l.routes!.routes.single.name, '見回り');
        expect(l.pose!.valid, isFalse);
        expect(l.scan!.xy, isEmpty);

        // Going somewhere is refused until the position is known.
        final ack = _wait(async, api.returnToCharger());
        expect(ack.ok, isFalse);
        expect(ack.message, contains('現在地'));

        // A position inside a wall is refused.
        expect(_wait(async, api.setInitialPose(pb.Pose2D(x: -1.55, y: 0))).ok, isFalse);

        localize(async, const MapPose(0.5, 0.2, 1.0));
        expect(l.status!.localized, isTrue);
        expect(l.pose!.valid, isTrue);
        expect(l.pose!.pose.x, closeTo(0.5, 1e-9));
        expect(l.pose!.pose.yaw, closeTo(1.0, 1e-9));
        expect(l.scan!.xy, isNotEmpty);
        api.close();
      });
    });

    test('go to a place: moving, path, distance, arrival with the heading', () {
      fakeAsync((async) {
        api = make();
        final l = _Listener(api);
        startNavigation(async);
        localize(async);
        final door = l.places!.places.firstWhere((p) => p.name == 'ドアの前');
        expect(_wait(async, api.goToPlace(door.id)).ok, isTrue);
        async.elapse(_sec);
        expect(l.nav!.state, pb.NavState.NAV_MOVING);
        expect(l.nav!.task, 'ドアの前へ移動');
        expect(l.nav!.goalIsSet, isTrue);
        expect(l.nav!.goal.x, closeTo(1.9, 1e-9));
        expect(l.nav!.targetPlaceId, door.id);
        expect(l.nav!.pathXy.length, greaterThan(4));
        final d1 = l.nav!.distanceRemaining;
        expect(d1, inInclusiveRange(1.2, 2.0));
        async.elapse(_sec * 2);
        expect(l.nav!.distanceRemaining, lessThan(d1));
        async.elapse(_sec * 20);
        expect(l.nav!.state, pb.NavState.NAV_SUCCEEDED);
        final p = api.robotPose;
        expect(p.position.distanceTo(const MapPoint(1.9, -0.05)), lessThan(0.06));
        expect(normalizeAngle(p.yaw - 0).abs(), lessThan(0.05));
        api.close();
      });
    });

    test('furniture: the robot stops in front of it, facing it', () {
      fakeAsync((async) {
        api = make();
        final l = _Listener(api);
        startNavigation(async);
        localize(async);
        final sofa = l.places!.places.firstWhere((p) => p.name == 'ソファ');
        expect(_wait(async, api.goToPlace(sofa.id)).ok, isTrue);
        async.elapse(_sec * 30);
        expect(l.nav!.state, pb.NavState.NAV_SUCCEEDED);
        final p = api.robotPose;
        // The sofa's front edge is at y = 1.65 and faces down (-y).
        expect(p.x, closeTo(0.3, 0.06));
        expect(p.y, closeTo(1.65 - FakeRobotApi.approachClearance, 0.06));
        expect(normalizeAngle(p.yaw - math.pi / 2).abs(), lessThan(0.05));
        api.close();
      });
    });

    test('a hand-picked stopping point is used', () {
      fakeAsync((async) {
        api = make();
        final l = _Listener(api);
        startNavigation(async);
        localize(async);
        final table = l.places!.places.firstWhere((p) => p.name == 'テーブル').deepCopy()
          ..hasApproach = true
          ..approachPose = pb.Pose2D(x: 1.3, y: 0.1, yaw: math.pi / 2);
        expect(_wait(async, api.savePlace(FakeRobotApi.demoMapName, table)).ack.ok, isTrue);
        expect(_wait(async, api.goToPlace(table.id)).ok, isTrue);
        async.elapse(_sec * 30);
        expect(l.nav!.state, pb.NavState.NAV_SUCCEEDED);
        expect(api.robotPose.position.distanceTo(const MapPoint(1.3, 0.1)), lessThan(0.06));
        api.close();
      });
    });

    test('a point on the map, cancel, and manual override', () {
      fakeAsync((async) {
        api = make();
        final l = _Listener(api);
        startNavigation(async);
        localize(async);
        // Into a wall: refused with a sentence.
        var ack = _wait(async, api.goToPose(pb.Pose2D(x: 2.55, y: 1.5)));
        expect(ack.ok, isFalse);
        expect(ack.message, isNotEmpty);

        ack = _wait(async, api.goToPose(pb.Pose2D(x: 3.1, y: -0.2), ignoreYaw: true));
        expect(ack.ok, isTrue);
        async.elapse(_sec * 2);
        expect(l.nav!.state, pb.NavState.NAV_MOVING);
        expect(_wait(async, api.cancelNavigation()).ok, isTrue);
        async.elapse(const Duration(milliseconds: 200));
        expect(l.nav!.state, pb.NavState.NAV_CANCELED);
        final stopped = api.robotPose;
        async.elapse(_sec);
        expect(api.robotPose, stopped);

        // A drive command cancels the navigation first.
        _wait(async, api.goToPose(pb.Pose2D(x: 3.1, y: -0.2), ignoreYaw: true));
        async.elapse(_sec);
        expect(l.nav!.state, pb.NavState.NAV_MOVING);
        expect(_wait(async, api.drive(linear: 0, angular: 0, speedScale: 0.5)).accepted, isTrue);
        async.elapse(const Duration(milliseconds: 200));
        expect(l.nav!.state, pb.NavState.NAV_CANCELED);

        // Stop cancels too.
        _wait(async, api.goToPose(pb.Pose2D(x: 3.1, y: -0.2), ignoreYaw: true));
        async.elapse(_sec);
        expect(_wait(async, api.stop()).ok, isTrue);
        async.elapse(const Duration(milliseconds: 200));
        expect(l.nav!.state, pb.NavState.NAV_CANCELED);
        api.close();
      });
    });

    test('return to the charger', () {
      fakeAsync((async) {
        api = make();
        final l = _Listener(api);
        startNavigation(async);
        localize(async, const MapPose(0.5, -0.3, 0));
        expect(_wait(async, api.returnToCharger()).ok, isTrue);
        async.elapse(_sec);
        expect(l.nav!.task, '充電台へ戻る');
        async.elapse(_sec * 30);
        expect(l.nav!.state, pb.NavState.NAV_SUCCEEDED);
        expect(api.robotPose.position.distanceTo(const MapPoint(-1.15, -1.0)), lessThan(0.06));

        // Without a charger on the map the answer explains what to do.
        final charger = l.places!.places.firstWhere((p) => p.kind == pb.PlaceKind.PLACE_CHARGER);
        expect(_wait(async, api.deletePlace(FakeRobotApi.demoMapName, charger.id)).ok, isTrue);
        final ack = _wait(async, api.returnToCharger());
        expect(ack.ok, isFalse);
        expect(ack.message, contains('充電台'));
        api.close();
      });
    });

    test('a route: waypoint i/n, waiting, and looping', () {
      fakeAsync((async) {
        api = make();
        final l = _Listener(api);
        startNavigation(async);
        localize(async);
        // A short route of two stops with a pause at the first.
        final door = l.places!.places.firstWhere((p) => p.name == 'ドアの前');
        final window = l.places!.places.firstWhere((p) => p.name == '窓ぎわ');
        final saved = _wait(
          async,
          api.saveRoute(
            FakeRobotApi.demoMapName,
            pb.Route(
              name: '行ったり来たり',
              stops: [
                pb.RouteStop(placeId: door.id, wait: 2),
                pb.RouteStop(placeId: window.id),
              ],
            ),
          ),
        );
        expect(saved.ack.ok, isTrue);
        expect(saved.route.id, isNotEmpty);
        expect(l.routes!.routes.map((r) => r.name), contains('行ったり来たり'));

        expect(_wait(async, api.followRoute(saved.route.id, loop: true)).ok, isTrue);
        async.elapse(_sec);
        expect(l.nav!.state, pb.NavState.NAV_MOVING);
        expect(l.nav!.task, '巡回: 行ったり来たり 1/2');
        expect(l.nav!.waypointIndex, 0);
        expect(l.nav!.waypointCount, 2);
        async.elapse(_sec * 60);
        expect(l.navStates, contains(pb.NavState.NAV_WAITING));
        // Looping: it never reports success and comes back to stop 1.
        expect(l.navStates, isNot(contains(pb.NavState.NAV_SUCCEEDED)));
        final indices = l.events.where((e) => e.hasNav()).map((e) => e.nav.waypointIndex).toList();
        expect(indices, containsAllInOrder([0, 1, 0]));
        _wait(async, api.cancelNavigation());

        // Without the loop it ends with success.
        l.navStates.clear();
        expect(_wait(async, api.followRoute(saved.route.id)).ok, isTrue);
        async.elapse(_sec * 60);
        expect(l.nav!.state, pb.NavState.NAV_SUCCEEDED);
        api.close();
      });
    });
  });

  group('places and routes', () {
    test('create, update, delete; the server sets the id', () {
      fakeAsync((async) {
        api = make();
        const map = FakeRobotApi.demoMapName;
        final before = _wait(async, api.listPlaces(map)).places.length;
        final reply = _wait(
          async,
          api.savePlace(
            map,
            pb.Place(
              name: '本棚',
              kind: pb.PlaceKind.PLACE_FURNITURE,
              pose: pb.Pose2D(x: 2.0, y: -1.2, yaw: math.pi / 2),
              sizeX: 0.3,
              sizeY: 0.8,
              icon: 'shelf',
            ),
          ),
        );
        expect(reply.ack.ok, isTrue);
        expect(reply.place.id, isNotEmpty);
        expect(_wait(async, api.listPlaces(map)).places.length, before + 1);

        final moved = reply.place.deepCopy()..pose.x = 2.1;
        expect(_wait(async, api.savePlace(map, moved)).ack.ok, isTrue);
        final stored = _wait(async, api.listPlaces(map)).places.firstWhere((p) => p.id == reply.place.id);
        expect(stored.pose.x, 2.1);
        expect(_wait(async, api.listPlaces(map)).places.length, before + 1);

        expect(_wait(async, api.deletePlace(map, reply.place.id)).ok, isTrue);
        expect(_wait(async, api.deletePlace(map, reply.place.id)).ok, isFalse);
        expect(_wait(async, api.listPlaces(map)).places.length, before);
        api.close();
      });
    });

    test('only one charger per map; names are required', () {
      fakeAsync((async) {
        api = make();
        const map = FakeRobotApi.demoMapName;
        var reply = _wait(
          async,
          api.savePlace(map, pb.Place(name: '充電台2', kind: pb.PlaceKind.PLACE_CHARGER, pose: pb.Pose2D())),
        );
        expect(reply.ack.ok, isFalse);
        expect(reply.ack.message, contains('1つ'));
        reply = _wait(
          async,
          api.savePlace(map, pb.Place(name: ' ', kind: pb.PlaceKind.PLACE_WAYPOINT, pose: pb.Pose2D())),
        );
        expect(reply.ack.ok, isFalse);
        api.close();
      });
    });

    test('deleting a place removes it from routes', () {
      fakeAsync((async) {
        api = make();
        const map = FakeRobotApi.demoMapName;
        final places = _wait(async, api.listPlaces(map)).places;
        final bed = places.firstWhere((p) => p.name == 'ベッド');
        expect(_wait(async, api.listRoutes(map)).routes.single.stops.length, 4);
        expect(_wait(async, api.deletePlace(map, bed.id)).ok, isTrue);
        expect(_wait(async, api.listRoutes(map)).routes.single.stops.length, 3);
        api.close();
      });
    });

    test('routes: no-go areas cannot be stops; delete', () {
      fakeAsync((async) {
        api = make();
        const map = FakeRobotApi.demoMapName;
        final places = _wait(async, api.listPlaces(map)).places;
        final noGo = places.firstWhere((p) => p.kind == pb.PlaceKind.PLACE_NO_GO);
        final refused = _wait(
          async,
          api.saveRoute(
            map,
            pb.Route(
              name: 'だめ',
              stops: [pb.RouteStop(placeId: noGo.id)],
            ),
          ),
        );
        expect(refused.ack.ok, isFalse);
        final route = _wait(async, api.listRoutes(map)).routes.single;
        expect(_wait(async, api.deleteRoute(map, route.id)).ok, isTrue);
        expect(_wait(async, api.listRoutes(map)).routes, isEmpty);
        api.close();
      });
    });
  });

  group('maps', () {
    test('list with thumbnails, rename, delete', () {
      fakeAsync((async) {
        api = make();
        var maps = _wait(async, api.listMaps());
        expect(maps.single.name, FakeRobotApi.demoMapName);
        expect(maps.single.placeCount, 10);
        expect(maps.single.routeCount, 1);
        expect(maps.single.width, 140);
        expect(maps.single.resolution, 0.05);
        expect(maps.single.thumbnailPng.sublist(1, 4), 'PNG'.codeUnits);

        expect(_wait(async, api.renameMap(FakeRobotApi.demoMapName, '1階')).ok, isTrue);
        maps = _wait(async, api.listMaps());
        expect(maps.single.name, '1階');
        expect(_wait(async, api.listPlaces('1階')).places.length, 10);

        // The map in use cannot be deleted.
        _wait(async, api.startNavigation('1階'));
        async.elapse(_sec * 3);
        final ack = _wait(async, api.deleteMap('1階'));
        expect(ack.ok, isFalse);
        expect(ack.message, contains('使用中'));
        _wait(async, api.goIdle());
        async.elapse(_sec * 3);
        expect(_wait(async, api.deleteMap('1階')).ok, isTrue);
        expect(_wait(async, api.listMaps()), isEmpty);
        api.close();
      });
    });
  });

  group('a lidar that is switched off', () {
    FakeRobotApi makeSilent() => FakeRobotApi(now: () => DateTime(2026, 12, 29, 13, 5, 42), lidarSilent: true);

    test('the status says so in a sentence, and no lidar points arrive', () {
      fakeAsync((async) {
        api = makeSilent();
        final l = _Listener(api);
        async.elapse(_sec * 2);
        expect(l.status!.robotOnline, isTrue);
        expect(l.status!.warnings, [FakeRobotApi.lidarWarning]);
        expect(l.status!.scanRate, 0);
        expect(l.events.where((e) => e.hasScan() && e.scan.xy.isNotEmpty), isEmpty);

        // It comes back by itself: the warning leaves with the next status.
        api.lidarSilent = false;
        async.elapse(_sec * 2);
        expect(l.status!.warnings, isEmpty);
        expect(l.status!.scanRate, greaterThan(20));

        // And appears again.
        api.lidarSilent = true;
        async.elapse(_sec * 2);
        expect(l.status!.warnings, [FakeRobotApi.lidarWarning]);
        api.close();
      });
    });

    test('by default there are no warnings', () {
      fakeAsync((async) {
        api = make();
        final l = _Listener(api);
        async.elapse(_sec * 3);
        expect(l.events.where((e) => e.hasStatus()), isNotEmpty);
        expect(l.events.where((e) => e.hasStatus() && e.status.warnings.isNotEmpty), isEmpty);
        expect(_wait(async, api.getStatus()).warnings, isEmpty);
        api.close();
      });
    });

    test('more warnings are listed one after the other', () {
      fakeAsync((async) {
        api = makeSilent();
        const imu = '向きセンサー（IMU）のデータが届いていません。向きの精度が下がります。USB ケーブルを確認してください。';
        api.extraWarnings.add(imu);
        final l = _Listener(api);
        async.elapse(_sec * 2);
        expect(l.status!.warnings, [FakeRobotApi.lidarWarning, imu]);
        expect(_wait(async, api.getStatus()).warnings, [FakeRobotApi.lidarWarning, imu]);
        api.extraWarnings.clear();
        api.lidarSilent = false;
        async.elapse(_sec * 2);
        expect(l.status!.warnings, isEmpty);
        api.close();
      });
    });

    test('making a map and moving on a map are refused with the sentence', () {
      fakeAsync((async) {
        api = makeSilent();
        final l = _Listener(api);
        async.elapse(_sec);

        var ack = _wait(async, api.startMapping());
        expect(ack.ok, isFalse);
        expect(ack.message, FakeRobotApi.lidarWarning);
        ack = _wait(async, api.startNavigation(FakeRobotApi.demoMapName));
        expect(ack.ok, isFalse);
        expect(ack.message, FakeRobotApi.lidarWarning);
        async.elapse(_sec * 3);
        expect(l.status!.mode, pb.Mode.MODE_IDLE);

        // The lidar stops while the robot is used for navigation.
        api.lidarSilent = false;
        expect(_wait(async, api.startNavigation(FakeRobotApi.demoMapName)).ok, isTrue);
        async.elapse(_sec * 3);
        expect(_wait(async, api.setInitialPose(pb.Pose2D())).ok, isTrue);
        async.elapse(_sec * 2);
        expect(l.status!.localized, isTrue);
        api.lidarSilent = true;
        async.elapse(_sec * 2);

        final bed = l.places!.places.firstWhere((p) => p.name == 'ベッド');
        final route = l.routes!.routes.single;
        for (final call in <Future<pb.Ack> Function()>[
          () => api.goToPlace(bed.id),
          () => api.goToPose(pb.Pose2D(x: 1, y: 0), ignoreYaw: true),
          () => api.followRoute(route.id),
          () => api.returnToCharger(),
        ]) {
          ack = _wait(async, call());
          expect(ack.ok, isFalse);
          expect(ack.message, FakeRobotApi.lidarWarning);
        }
        async.elapse(_sec);
        expect(l.nav!.state, isNot(pb.NavState.NAV_MOVING));
        api.close();
      });
    });

    test('driving by hand keeps working', () {
      fakeAsync((async) {
        api = makeSilent();
        async.elapse(_sec);
        final before = api.robotPose;
        for (var i = 0; i < 10; i++) {
          final reply = _wait(async, api.drive(linear: 1, angular: 0, speedScale: 1));
          expect(reply.accepted, isTrue);
          expect(reply.message, isEmpty);
        }
        expect(api.robotPose.position.distanceTo(before.position), greaterThan(0.05));
        expect(_wait(async, api.stop()).ok, isTrue);
        api.close();
      });
    });

    test('a map can still be made from a recording, which brings its own data', () {
      fakeAsync((async) {
        api = makeSilent();
        final l = _Listener(api);
        expect(_wait(async, api.startMapping(recording: 'リビング一周')).ok, isTrue);
        async.elapse(_sec * 4);
        expect(l.status!.mode, pb.Mode.MODE_REPLAY_MAPPING);
        expect(l.status!.warnings, [FakeRobotApi.lidarWarning]);
        expect(l.map!.building, isTrue);
        expect(l.scan!.xy, isNotEmpty);
        api.close();
      });
    });
  });

  group('a robot that does not respond', () {
    test('the status says so; no warnings, no lidar points, no driving', () {
      fakeAsync((async) {
        api = FakeRobotApi(now: () => DateTime(2026, 12, 29, 13, 5, 42), lidarSilent: true)..robotOnline = false;
        final l = _Listener(api);
        async.elapse(_sec * 2);
        expect(l.status!.robotOnline, isFalse);
        expect(l.status!.scanRate, 0);
        // Warnings are only reported while the robot is online.
        expect(l.status!.warnings, isEmpty);
        expect(l.events.where((e) => e.hasScan() && e.scan.xy.isNotEmpty), isEmpty);

        final before = api.robotPose;
        final reply = _wait(async, api.drive(linear: 1, angular: 0, speedScale: 1));
        expect(reply.accepted, isFalse);
        expect(reply.message, FakeRobotApi.robotOfflineMessage);
        async.elapse(_sec);
        expect(api.robotPose.position.distanceTo(before.position), 0);

        for (final call in <Future<pb.Ack> Function()>[
          () => api.startMapping(),
          () => api.startNavigation(FakeRobotApi.demoMapName),
          () => api.returnToCharger(),
        ]) {
          final ack = _wait(async, call());
          expect(ack.ok, isFalse);
          expect(ack.message, FakeRobotApi.robotOfflineMessage);
        }
        // What needs no robot still works.
        expect(_wait(async, api.listMaps()), hasLength(1));
        expect(_wait(async, api.startMapping(recording: 'リビング一周')).ok, isTrue);

        // Back again: the warning of its lidar shows up.
        api.robotOnline = true;
        async.elapse(_sec * 2);
        expect(l.status!.robotOnline, isTrue);
        expect(l.status!.warnings, [FakeRobotApi.lidarWarning]);
        api.close();
      });
    });

    test('a move that is under way fails', () {
      fakeAsync((async) {
        api = make();
        final l = _Listener(api);
        expect(_wait(async, api.startNavigation(FakeRobotApi.demoMapName)).ok, isTrue);
        async.elapse(_sec * 3);
        expect(_wait(async, api.setInitialPose(pb.Pose2D())).ok, isTrue);
        async.elapse(_sec * 2);
        final bed = l.places!.places.firstWhere((p) => p.name == 'ベッド');
        expect(_wait(async, api.goToPlace(bed.id)).ok, isTrue);
        async.elapse(_sec * 2);
        expect(l.nav!.state, pb.NavState.NAV_MOVING);

        api.robotOnline = false;
        async.elapse(_sec);
        expect(l.nav!.state, pb.NavState.NAV_FAILED);
        expect(l.nav!.message, isNotEmpty);
        final stopped = api.robotPose;
        async.elapse(_sec * 2);
        expect(api.robotPose.position.distanceTo(stopped.position), 0);
        api.close();
      });
    });
  });

  group('recordings', () {
    test('start, status, stop, list, delete', () {
      fakeAsync((async) {
        api = make();
        final l = _Listener(api);
        expect(_wait(async, api.listRecordings()).length, 2);
        expect(_wait(async, api.startRecording()).ok, isTrue);
        expect(_wait(async, api.startRecording()).ok, isFalse);
        async.elapse(_sec * 5);
        expect(l.status!.recording.active, isTrue);
        expect(l.status!.recording.name, '2026-12-29_13-05-42');
        expect(l.status!.recording.duration, closeTo(5, 0.5));
        expect(l.status!.recording.sizeBytes.toInt(), greaterThan(500000));
        var list = _wait(async, api.listRecordings());
        expect(list.first.active, isTrue);
        // The one being recorded cannot be deleted.
        expect(_wait(async, api.deleteRecording('2026-12-29_13-05-42')).ok, isFalse);
        expect(_wait(async, api.stopRecording()).ok, isTrue);
        async.elapse(_sec);
        expect(l.status!.recording.active, isFalse);
        list = _wait(async, api.listRecordings());
        expect(list.length, 3);
        expect(list.every((r) => !r.active), isTrue);
        expect(_wait(async, api.deleteRecording('2026-12-29_13-05-42')).ok, isTrue);
        expect(_wait(async, api.listRecordings()).length, 2);
        expect(_wait(async, api.stopRecording()).ok, isFalse);
        expect(_wait(async, api.startRecording(name: '手動の名前')).ok, isTrue);
        async.elapse(_sec);
        expect(l.status!.recording.name, '手動の名前');
        api.close();
      });
    });
  });
}
