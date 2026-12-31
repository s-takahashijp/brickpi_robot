#!/usr/bin/env python3
"""Navigation tests against the pretend robot (sim_robot.py) through the gRPC API of the second server.

  sim_test.py start                 navigation mode on the copied map
  sim_test.py places                create the test places (PLACES below) once
  sim_test.py goto A | B | x,y[,yaw_deg]     one trip, measured on the true path of the pretend robot
  sim_test.py charger | route | cancel B 9 | takeover B | unreachable | drive
  sim_test.py motors B              the motor board falls silent on the way, and comes back

PLACES and the points of "unreachable" belong to the map 「走行テスト」 made on 2026-12-30;
choose other points for another map.
"""
import glob
import json
import math
import os
import sys
import threading
import time

import numpy as np
import yaml

from sim_robot import load_map
from simcli import E, pb, stub

SIM = os.environ.get('BRICKPI_SIM_DIR') or os.path.expanduser('~/.cache/brickpi_sim')
MAP_DIR = sorted(glob.glob(f'{SIM}/data/maps/*/'))[0]
MAP = json.load(open(MAP_DIR + 'meta.json'))['name']
PLACES = (('A', 'waypoint', -0.06, 1.06, 90), ('B', 'waypoint', 0.57, 2.11, 60), ('充電台', 'charger', 0.0, 0.0, 0))
STATE = {1: 'IDLE', 2: 'MOVING', 3: 'WAITING', 4: 'SUCCEEDED', 5: 'FAILED', 6: 'CANCELED'}
_occ, RES, OX, OY = load_map(MAP_DIR)
try:        # metres from each cell to the nearest wall or unknown cell (needs scipy)
    from scipy import ndimage
    _raw = open(MAP_DIR + 'map.pgm', 'rb').read()
    _free = np.flipud(np.frombuffer(_raw, dtype=np.uint8, count=_occ.size, offset=len(_raw) - _occ.size).reshape(_occ.shape)) > 250
    CLEAR = ndimage.distance_transform_edt(_free) * RES
except ImportError:
    CLEAR = np.full(_occ.shape, np.nan)


def truth_rows(since):
    rows = []
    with open(f'{SIM}/track.csv') as f:
        next(f)
        for line in f:
            p = line.rstrip().split(',')
            if len(p) == 15 and float(p[0]) >= since:
                rows.append([float(v) for v in p[:13]] + [p[13] == 'turning', p[14] == '1'])
    return np.array(rows, dtype=float)


def norm(a):
    return (a + math.pi) % (2 * math.pi) - math.pi


class Watch:
    """Collects what a screen would see."""

    def __init__(self):
        self.nav, self.notices, self.pose, self.status = [], [], None, None
        self.call = stub.Subscribe(pb.SubscribeRequest())
        threading.Thread(target=self.run, daemon=True).start()

    def run(self):
        try:
            for e in self.call:
                k = e.WhichOneof('kind')
                if k == 'nav':
                    n = e.nav
                    self.nav.append((time.time(), n.state, n.task, n.message, n.distance_remaining,
                                     n.waypoint_index, n.waypoint_count, len(n.path_xy) // 2))
                elif k == 'notice':
                    self.notices.append((time.time(), e.notice.level, e.notice.text))
                elif k == 'pose':
                    self.pose = e.pose
                elif k == 'status':
                    self.status = e.status
        except Exception:
            pass

    def wait_done(self, t0, timeout, want_moving=True):
        """Until the task that started after t0 ends; returns the final NavStatus tuple or None."""
        seen_moving = not want_moving
        end = time.time() + timeout
        while time.time() < end:
            for n in list(self.nav):
                if n[0] < t0:
                    continue
                if n[1] in (2, 3):
                    seen_moving = True
                elif seen_moving and n[1] in (4, 5, 6):
                    return n
            time.sleep(0.1)
        return None


def report(t0, t1, goal, label):
    rows = truth_rows(t0)
    rows = rows[rows[:, 0] <= t1 + 2.5]
    if len(rows) < 5:
        print('   no track data')
        return
    x, y, yaw, v, w = rows[:, 1], rows[:, 2], rows[:, 3], rows[:, 4], rows[:, 5]
    way = float(np.sum(np.hypot(np.diff(x), np.diff(y))))
    turned = float(np.sum(np.abs(np.diff(yaw))))
    rolling = np.abs(v) > 0.03
    roll_w = w[rolling]
    flips = int(np.sum(np.diff(np.sign(roll_w[np.abs(roll_w) > 0.05])) != 0)) if rolling.any() else 0
    ci = np.clip(((x - OX) / RES).astype(int), 0, CLEAR.shape[1] - 1)
    cj = np.clip(((y - OY) / RES).astype(int), 0, CLEAR.shape[0] - 1)
    clear = CLEAR[cj, ci]
    moving = (np.abs(v) > 0.01) | (np.abs(w) > 0.03)
    msg = (f'   {label}: {t1 - t0:.0f} s, drove {way:.2f} m, turned {math.degrees(turned):.0f} deg in all, '
           f'moving {100 * moving.mean():.0f} % of the time; top speed {np.abs(v).max():.3f} m/s, '
           f'top turn rate {np.abs(w).max():.2f} rad/s')
    print(msg)
    if rolling.any():
        print(f'   while rolling: turn rate rms {np.sqrt(np.mean(roll_w ** 2)):.3f} rad/s, peak {np.abs(roll_w).max():.2f}, '
              f'{flips} changes of steering direction; nearest wall to the centre of the robot {clear.min():.2f} m')
    if goal is not None:
        ex, ey = x[-1] - goal[0], y[-1] - goal[1]
        line = f'   stopped {math.hypot(ex, ey) * 100:.1f} cm from the goal'
        if len(goal) > 2 and goal[2] is not None:
            line += f', heading off by {math.degrees(norm(yaw[-1] - goal[2])):+.1f} deg'
        print(line + f'   (true pose {x[-1]:.3f}, {y[-1]:.3f}, {math.degrees(norm(yaw[-1])):.1f} deg)')
    rej = rows[-1, 12] - rows[0, 12]
    if rej:
        print(f'   !! {rej:.0f} speed commands were refused as too old')


def screen_error(watch):
    """How far the pose on the screen is from the truth right now."""
    rows = truth_rows(time.time() - 1.0)
    p = watch.pose
    if p is None or not p.valid or not len(rows):
        return 'screen pose unknown'
    r = rows[-1]
    return (f'screen pose off by {math.hypot(p.pose.x - r[1], p.pose.y - r[2]) * 100:.1f} cm, '
            f'{math.degrees(norm(p.pose.yaw - r[3])):+.1f} deg')


def places():
    return {p.name: p for p in stub.ListPlaces(pb.MapRequest(map_name=MAP)).places}


def run_task(watch, call, label, goal, timeout=180, expect=4):
    t0 = time.time()
    time.sleep(0.05)
    ack = call()
    print(f'-- {label}: accepted={ack.ok} {ack.message!r}')
    if not ack.ok:
        return None
    done = watch.wait_done(t0, timeout)
    t1 = time.time()
    if done is None:
        print('   !! not finished after %d s; last status:' % timeout, watch.nav[-1][1:5] if watch.nav else None)
    else:
        print(f'   ended {STATE.get(done[1], done[1])} {done[3]!r}' + ('' if done[1] == expect else '   !! unexpected'))
    tasks = []
    for n in watch.nav:
        if n[0] >= t0 and (not tasks or tasks[-1] != (STATE.get(n[1]), n[2])):
            tasks.append((STATE.get(n[1]), n[2]))
    print('   seen on the screen:', ' > '.join(f'{s}:{t}' for s, t in tasks))
    for n in watch.notices:
        if n[0] >= t0:
            print('   notice:', n[2])
    time.sleep(2.0)
    report(t0, t1, goal, 'trip')
    print('   ' + screen_error(watch))
    return done


def main():
    what = sys.argv[1]
    if what == 'start':
        ack = stub.StartNavigation(pb.StartNavigationRequest(map_name=MAP))
        print('StartNavigation', ack.ok, repr(ack.message))
        t0 = time.time()
        while time.time() - t0 < 60:
            s = stub.GetStatus(E)
            if s.mode == pb.MODE_NAVIGATION and s.mode_ready and s.localized:
                break
            time.sleep(0.3)
        print(f'ready={s.mode_ready} localized={s.localized} after {time.time() - t0:.1f} s; warnings {list(s.warnings)}')
        return
    if what == 'places':
        have = places()
        kinds = {'waypoint': pb.PLACE_WAYPOINT, 'charger': pb.PLACE_CHARGER}
        for name, kind, x, y, yaw in PLACES:
            if name in have:
                continue
            r = stub.SavePlace(pb.SavePlaceRequest(map_name=MAP, place=pb.Place(
                name=name, kind=kinds[kind], pose=pb.Pose2D(x=x, y=y, yaw=math.radians(yaw)))))
            print('SavePlace', name, r.ack.ok, repr(r.ack.message), r.place.id)
        return
    watch = Watch()
    time.sleep(1.5)
    print('at the start: ' + screen_error(watch))
    if what == 'goto':
        target = sys.argv[2]
        if ',' in target:
            v = [float(s) for s in target.split(',')]
            pose = pb.Pose2D(x=v[0], y=v[1], yaw=math.radians(v[2]) if len(v) > 2 else 0.0)
            goal = (v[0], v[1], math.radians(v[2]) if len(v) > 2 else None)
            run_task(watch, lambda: stub.GoTo(pb.GoToRequest(pose=pose, ignore_yaw=len(v) < 3)), f'GoTo point {target}', goal)
        else:
            p = places()[target]
            run_task(watch, lambda: stub.GoTo(pb.GoToRequest(place_id=p.id)), f'GoTo place {target}',
                     (p.pose.x, p.pose.y, p.pose.yaw))
    elif what == 'charger':
        p = places()['充電台']
        run_task(watch, lambda: stub.ReturnToCharger(E), 'ReturnToCharger', (p.pose.x, p.pose.y, p.pose.yaw))
    elif what == 'route':
        have = places()
        routes = {r.name: r for r in stub.ListRoutes(pb.MapRequest(map_name=MAP)).routes}
        if '見回り' not in routes:
            r = stub.SaveRoute(pb.SaveRouteRequest(map_name=MAP, route=pb.Route(name='見回り', stops=[
                pb.RouteStop(place_id=have['A'].id, wait=2.0), pb.RouteStop(place_id=have['B'].id, wait=0.0),
                pb.RouteStop(place_id=have['充電台'].id, wait=0.0)])))
            print('SaveRoute', r.ack.ok, repr(r.ack.message), r.route.id)
            routes = {r.route.name: r.route}
        c = have['充電台']
        run_task(watch, lambda: stub.FollowRoute(pb.FollowRouteRequest(route_id=routes['見回り'].id)), 'FollowRoute 見回り',
                 (c.pose.x, c.pose.y, c.pose.yaw), timeout=420)
    elif what == 'cancel':
        p = places()[sys.argv[2]]
        t0 = time.time()
        ack = stub.GoTo(pb.GoToRequest(place_id=p.id))
        print(f'-- GoTo {sys.argv[2]} then cancel after {sys.argv[3]} s: accepted={ack.ok} {ack.message!r}')
        time.sleep(float(sys.argv[3]))
        tc = time.time()
        ack = stub.CancelNavigation(E)
        print(f'   CancelNavigation: {ack.ok} {ack.message!r}')
        done = watch.wait_done(t0, 20)
        print('   ended', STATE.get(done[1]) if done else None, repr(done[3]) if done else '')
        time.sleep(3.0)
        rows = truth_rows(tc)
        still = np.flatnonzero((np.abs(rows[:, 4]) < 0.005) & (np.abs(rows[:, 5]) < 0.02))
        print(f'   speed at the cancel {rows[0, 4]:.3f} m/s; standing still {rows[still[0], 0] - tc:.2f} s later, '
              f'{np.sum(np.hypot(np.diff(rows[:, 1]), np.diff(rows[:, 2]))) * 100:.1f} cm further on; '
              f'commands at the end: {rows[-1, 9]:.3f} m/s {rows[-1, 10]:.3f} rad/s')
    elif what == 'unreachable':
        for target in ((2.5, -2.5), (-0.9, 0.55), (0.45, 0.62)):
            t0 = time.time()
            ack = stub.GoTo(pb.GoToRequest(pose=pb.Pose2D(x=target[0], y=target[1]), ignore_yaw=True))
            print(f'-- GoTo {target}: accepted={ack.ok} {ack.message!r}')
            if ack.ok:
                done = watch.wait_done(t0, 150)
                print('   ended', STATE.get(done[1]) if done else None, repr(done[3]) if done else '')
                if done is None:
                    print('   cancel:', stub.CancelNavigation(E).ok)
            time.sleep(1.0)
            rows = truth_rows(t0)
            print(f'   took {time.time() - t0 - 1:.1f} s; the robot moved {np.sum(np.hypot(np.diff(rows[:, 1]), np.diff(rows[:, 2]))) * 100:.1f} cm and turned '
                  f'{math.degrees(np.sum(np.abs(np.diff(rows[:, 3])))):.0f} deg meanwhile')
    elif what == 'takeover':
        p = places()[sys.argv[2]]
        t0 = time.time()
        ack = stub.GoTo(pb.GoToRequest(place_id=p.id))
        print(f'-- GoTo {sys.argv[2]}, then the joystick after 7 s: accepted={ack.ok} {ack.message!r}')
        time.sleep(7.0)
        td = time.time()
        slowest = 0.0
        for _ in range(35):
            a = time.time()
            r = stub.Drive(pb.DriveCommand(linear=-1.0, angular=0.0, speed_scale=0.5))
            slowest = max(slowest, time.time() - a)
            time.sleep(0.1)
        print(f'   Drive (stick back, half speed): accepted={r.accepted} {r.message!r} commanded {r.linear:.3f} m/s; slowest call {slowest:.2f} s')
        time.sleep(2.0)
        states = [STATE.get(n[1]) for n in watch.nav if n[0] >= t0]
        rows = truth_rows(td)
        back = rows[rows[:, 4] < -0.02]
        print(f'   task states: {" > ".join(dict.fromkeys(states))}; speed when the stick was moved {rows[0, 4]:+.3f} m/s; '
              f'backwards from {back[0, 0] - td:.2f} s after it (lowest {rows[:, 4].min():+.3f} m/s); at rest at the end: {abs(rows[-1, 4]) < 0.005}')
    elif what == 'drive':
        t0 = time.time()
        r = None
        for _ in range(30):
            r = stub.Drive(pb.DriveCommand(linear=0.0, angular=1.0, speed_scale=0.5))
            time.sleep(0.1)
        print(f'-- Drive (stick left, half speed) for 3 s: accepted={r.accepted} {r.message!r} commanded {r.linear:.2f} m/s {r.angular:.2f} rad/s')
        time.sleep(1.5)
        rows = truth_rows(t0)
        print(f'   turned {math.degrees(rows[-1, 3] - rows[0, 3]):+.0f} deg, top rate {np.abs(rows[:, 5]).max():.2f} rad/s, '
              f'at rest again: {abs(rows[-1, 5]) < 0.02}')
    elif what == 'motors':
        import rclpy
        from geometry_msgs.msg import Point
        rclpy.init()
        node = rclpy.create_node('sim_motors')
        pub = node.create_publisher(Point, '/sim/motors', 5)

        def board(on):
            for _ in range(3):              # the first message can be lost while the link to the robot forms
                pub.publish(Point(x=1.0 if on else 0.0))
                time.sleep(0.3)

        time.sleep(1.0)
        p = places()[sys.argv[2]]
        t0 = time.time()
        ack = stub.GoTo(pb.GoToRequest(place_id=p.id))
        print(f'-- GoTo {sys.argv[2]}, the motor board falls silent after 6 s: accepted={ack.ok} {ack.message!r}')
        time.sleep(6.0)
        tc = time.time()
        board(False)
        done = watch.wait_done(t0, 30)
        print('   ended', STATE.get(done[1]) if done else None, repr(done[3]) if done else '',
              'after %.1f s' % ((done[0] if done else time.time()) - tc))
        time.sleep(3.0)
        rows = truth_rows(tc)
        s = stub.GetStatus(E)
        print(f'   speed when it fell silent {rows[0, 4]:+.3f} m/s; at rest at the end: {abs(rows[-1, 4]) < 0.005}; '
              f'commands at the end: {rows[-1, 9]:.3f} m/s {rows[-1, 10]:.3f} rad/s')
        print(f'   online={s.robot_online} warnings {list(s.warnings)}')
        ack = stub.GoTo(pb.GoToRequest(place_id=p.id))
        r = stub.Drive(pb.DriveCommand(linear=1.0, angular=0.0, speed_scale=0.5))
        print(f'   GoTo now: accepted={ack.ok} {ack.message!r}')
        print(f'   Drive now: accepted={r.accepted} {r.message!r}')
        board(True)
        time.sleep(1.5)
        print(f'   the board answers again: warnings {list(stub.GetStatus(E).warnings)}')
        run_task(watch, lambda: stub.GoTo(pb.GoToRequest(place_id=p.id)), f'GoTo place {sys.argv[2]}',
                 (p.pose.x, p.pose.y, p.pose.yaw))
        node.destroy_node()
    watch.call.cancel()


if __name__ == '__main__':
    main()
