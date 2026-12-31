#!/usr/bin/env python3
"""Furniture and no-go areas placed on the map, against the pretend robot.

  sim_places.py furniture     a shelf is placed (and stands in the pretend room): the robot is sent to it and
                              has to stop 35 cm in front of it, facing it
  sim_places.py nogo          a small no-go area beside the straight way between 充電台 and A, which leaves
                              0.6 m to pass: the trip there and the trip back go round it
  sim_places.py narrow        the same area in the middle of the corridor, 0.45 m left on either side: the trip
                              is refused before the robot moves (in such a gap it got stuck, 2026-12-30)
  sim_places.py wall          a no-go area across the whole map: the trip to the other side is refused before
                              the robot moves; with the area taken away again the same trip is made
  sim_places.py clean         takes away what these tests placed

Needs the places of sim_test.py (run "sim_test.py start" and "sim_test.py places" first). The spots belong to
the map 「走行テスト」 made on 2026-12-30, like those of sim_test.py.
"""
import math
import sys
import threading
import time

import numpy as np
import rclpy
from geometry_msgs.msg import Point
from rclpy.node import Node

from sim_test import MAP, STATE, Watch, norm, places, report, truth_rows
from simcli import E, pb, stub

# its front faces the open middle of that corner of the room: the robot stops at (-0.90, -0.75)
SHELF = dict(name='試験の棚', kind=pb.PLACE_FURNITURE, x=-1.27, y=-1.01, yaw=math.radians(35), size_x=0.20, size_y=0.30,
             icon='shelf')
NOGO = dict(name='試験の立入禁止', kind=pb.PLACE_NO_GO, x=0.10, y=0.45, yaw=0.0, size_x=0.15, size_y=0.15)
NARROW = dict(name='試験の立入禁止（中央）', kind=pb.PLACE_NO_GO, x=-0.03, y=0.50, yaw=0.0, size_x=0.15, size_y=0.15)
WALL = dict(name='試験の仕切り', kind=pb.PLACE_NO_GO, x=0.0, y=0.55, yaw=0.0, size_x=6.0, size_y=0.20)
MINE = (SHELF['name'], NOGO['name'], NARROW['name'], WALL['name'])
OUTLINE = np.array([(x, y) for x in np.arange(-0.20, 0.0701, 0.01) for y in (-0.10, 0.10)] +
                   [(x, y) for y in np.arange(-0.10, 0.1001, 0.01) for x in (-0.20, 0.07)])


def save(spec):
    """Creates the place, or moves the one of that name back to where the test wants it."""
    old = places().get(spec['name'])
    place = pb.Place(id=old.id if old else '', name=spec['name'], kind=spec['kind'],
                     pose=pb.Pose2D(x=spec['x'], y=spec['y'], yaw=spec['yaw']),
                     size_x=spec['size_x'], size_y=spec['size_y'], icon=spec.get('icon', ''))
    r = stub.SavePlace(pb.SavePlaceRequest(map_name=MAP, place=place))
    print(f"SavePlace {spec['name']}: ok={r.ack.ok} {r.ack.message!r}")
    return r.place


def remove(name):
    old = places().get(name)
    if old is not None:
        r = stub.DeletePlace(pb.PlaceRef(map_name=MAP, place_id=old.id))
        print(f'DeletePlace {name}: ok={r.ok} {r.message!r}')


def outline_gap(rows, spec):
    """Smallest distance between the robot's outline and the rectangle along the track, in metres."""
    c0, s0 = math.cos(spec['yaw']), math.sin(spec['yaw'])
    best = 9.0
    for r in rows[::2]:
        c, s = math.cos(r[3]), math.sin(r[3])
        px = r[1] + c * OUTLINE[:, 0] - s * OUTLINE[:, 1] - spec['x']
        py = r[2] + s * OUTLINE[:, 0] + c * OUTLINE[:, 1] - spec['y']
        u, v = c0 * px + s0 * py, -s0 * px + c0 * py
        d = np.hypot(np.maximum(np.abs(u) - spec['size_x'] / 2, 0), np.maximum(np.abs(v) - spec['size_y'] / 2, 0))
        best = min(best, float(d.min()))
    return best


def trip(watch, call, label, goal, timeout=240):
    """One task from the call to its end; returns (final NavStatus tuple or None, rows of the true track)."""
    t0 = time.time()
    time.sleep(0.05)
    ack = call()
    print(f'-- {label}: accepted={ack.ok} {ack.message!r}')
    if not ack.ok:
        time.sleep(3.0)
        rows = truth_rows(t0)
        way = float(np.sum(np.hypot(np.diff(rows[:, 1]), np.diff(rows[:, 2])))) if len(rows) > 1 else 0.0
        print(f'   the robot moved {way * 100:.1f} cm in the 3 s after the refusal')
        return None, rows
    done = watch.wait_done(t0, timeout)
    t1 = time.time()
    if done is None:
        print(f'   !! not finished after {timeout} s; last status:', watch.nav[-1][1:5] if watch.nav else None)
    else:
        print(f'   ended {STATE.get(done[1], done[1])} {done[3]!r}')
    time.sleep(2.0)
    report(t0, t1, goal, 'trip')
    return done, truth_rows(t0)


def true_pose():
    rows = truth_rows(time.time() - 1.0)
    return rows[-1, 1:4]


def main():
    what = sys.argv[1]
    if what == 'clean':
        for name in MINE:
            remove(name)
        return
    rclpy.init()
    node = Node('sim_places')
    box_pub = node.create_publisher(Point, '/sim/box', 5)
    threading.Thread(target=lambda: rclpy.spin(node), daemon=True).start()
    time.sleep(1.0)

    def box(x, y, half):
        for _ in range(3):
            box_pub.publish(Point(x=float(x), y=float(y), z=float(half)))
            time.sleep(0.05)

    watch = Watch()
    time.sleep(1.0)
    if what == 'furniture':
        shelf = save(SHELF)
        box(SHELF['x'], SHELF['y'], 0.10)           # it stands in the room too, the lidars see it
        time.sleep(3.0)                             # Nav2 takes the changed map
        d = SHELF['size_x'] / 2 + 0.35
        goal = (SHELF['x'] + d * math.cos(SHELF['yaw']), SHELF['y'] + d * math.sin(SHELF['yaw']),
                norm(SHELF['yaw'] + math.pi))
        print('   the robot should stop at (%.2f, %.2f) facing %.0f deg' % (goal[0], goal[1], math.degrees(goal[2])))
        done, rows = trip(watch, lambda: stub.GoTo(pb.GoToRequest(place_id=shelf.id)), 'GoTo the shelf', goal)
        if len(rows):
            print(f'   nearest the outline of the robot came to the shelf: {outline_gap(rows, SHELF) * 100:.1f} cm')
            x, y, yaw = rows[-1, 1:4]
            front = math.hypot(x - (SHELF['x'] + SHELF['size_x'] / 2 * math.cos(SHELF['yaw'])),
                               y - (SHELF['y'] + SHELF['size_x'] / 2 * math.sin(SHELF['yaw'])))
            print(f'   it stands {front * 100:.1f} cm from the front of the shelf (35 wanted)')
    elif what == 'nogo':
        save(NOGO)
        time.sleep(3.0)
        for _ in range(2):                          # there and back: once past each side, if the planner likes
            x, y, _yaw = true_pose()
            target = 'A' if y < NOGO['y'] else '充電台'
            p = places()[target]
            done, rows = trip(watch, lambda: stub.GoTo(pb.GoToRequest(place_id=p.id)),
                              f'GoTo {target} past the no-go area', (p.pose.x, p.pose.y, p.pose.yaw))
            if len(rows):
                print(f'   nearest the outline of the robot came to the no-go area: {outline_gap(rows, NOGO) * 100:.1f} cm '
                      '(0 = it went in)')
                side = rows[np.argmin(np.abs(rows[:, 2] - NOGO['y'])), 1] - NOGO['x']
                print(f"   it passed {abs(side) * 100:.0f} cm from its centre, on the side of {'+x' if side > 0 else '-x'}")
            if done is None or done[1] != 4:
                break
        remove(NOGO['name'])
    elif what == 'narrow':
        x, y, _yaw = true_pose()
        target = 'A' if y < NARROW['y'] else '充電台'
        p = places()[target]
        save(NARROW)
        time.sleep(3.0)
        done, rows = trip(watch, lambda: stub.GoTo(pb.GoToRequest(place_id=p.id)),
                          f'GoTo {target} with 0.45 m left on either side', (p.pose.x, p.pose.y, p.pose.yaw))
        if done is not None:
            print('   !! the trip was accepted')
            if len(rows):
                print(f'   nearest the outline of the robot came to the no-go area: {outline_gap(rows, NARROW) * 100:.1f} cm')
        remove(NARROW['name'])
    elif what == 'wall':
        x, y, _yaw = true_pose()
        target = 'A' if y < WALL['y'] else '充電台'
        p = places()[target]
        goal = (p.pose.x, p.pose.y, p.pose.yaw)
        save(WALL)
        time.sleep(3.0)
        done, rows = trip(watch, lambda: stub.GoTo(pb.GoToRequest(place_id=p.id)), f'GoTo {target} with the map cut in two', goal)
        if done is not None:
            print('   !! the trip was accepted although the area cuts the map in two')
            stub.CancelNavigation(E)
            time.sleep(3.0)
        remove(WALL['name'])
        time.sleep(3.0)
        trip(watch, lambda: stub.GoTo(pb.GoToRequest(place_id=p.id)), f'GoTo {target} with the area taken away', goal)
    else:
        print(__doc__)
    for n in watch.notices:
        print('   notice:', n[2])


if __name__ == '__main__':
    main()
