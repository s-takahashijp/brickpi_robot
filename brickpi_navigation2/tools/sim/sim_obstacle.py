#!/usr/bin/env python3
"""Things that are not on the map (or on the map and gone), against the pretend robot: does it stop, wait,
give up, go round?

  sim_obstacle.py nopath                   a goal without a path, sent to Nav2 past the server's own check
  sim_obstacle.py blocked                  a 20 cm box appears 55 cm ahead on the way to B, later it is taken away
  sim_obstacle.py around <side m>          a 10 cm box appears 60 cm ahead, that far to the left (+) or right (-)
  sim_obstacle.py static <x> <y> <half>    a box stands there before the trip to B starts
  sim_obstacle.py gone <x> <y> <half>      what the map shows in that square is not there any more (until a restart)

Needs the places of sim_test.py (run "sim_test.py start" and "sim_test.py places" first).
"""
import math, subprocess, sys, threading, time
import numpy as np
import rclpy
from geometry_msgs.msg import Point
from rclpy.node import Node
from simcli import E, pb, stub
from sim_test import STATE, Watch, places, truth_rows

rclpy.init()
node = Node('sim_obstacle')
box_pub = node.create_publisher(Point, '/sim/box', 5)
threading.Thread(target=lambda: rclpy.spin(node), daemon=True).start()
time.sleep(1.0)
OUTLINE = np.array([(x, y) for x in np.arange(-0.20, 0.0701, 0.01) for y in (-0.10, 0.10)] +
                   [(x, y) for y in np.arange(-0.10, 0.1001, 0.01) for x in (-0.20, 0.07)])


def box(x, y, half):
    for _ in range(3):
        box_pub.publish(Point(x=float(x), y=float(y), z=float(half)))
        time.sleep(0.05)


def gap(rows, bx, by, half):
    """Smallest distance between the robot's outline and the box along the track."""
    best = 9.0
    for r in rows[::2]:
        c, s = math.cos(r[3]), math.sin(r[3])
        px = r[1] + c * OUTLINE[:, 0] - s * OUTLINE[:, 1]
        py = r[2] + s * OUTLINE[:, 0] + c * OUTLINE[:, 1]
        d = np.hypot(np.maximum(np.abs(px - bx) - half, 0), np.maximum(np.abs(py - by) - half, 0)).min()
        best = min(best, d)
    return best


def moved(rows):
    return (np.sum(np.hypot(np.diff(rows[:, 1]), np.diff(rows[:, 2]))) * 100, math.degrees(np.sum(np.abs(np.diff(rows[:, 3])))))


what = sys.argv[1]
if what == 'gone':
    gone_pub = node.create_publisher(Point, '/sim/gone', 5)
    time.sleep(1.0)
    for _ in range(3):
        gone_pub.publish(Point(x=float(sys.argv[2]), y=float(sys.argv[3]), z=float(sys.argv[4])))
        time.sleep(0.05)
    print(f'-- the pretend room has nothing any more within {float(sys.argv[4]) * 100:.0f} cm of ({sys.argv[2]}, {sys.argv[3]})')
    sys.exit(0)
watch = Watch()
time.sleep(1.0)
if what == 'nopath':
    # Straight to Nav2, past the server's own check: what does the behaviour tree do without a path?
    t0 = time.time()
    out = subprocess.run(['ros2', 'action', 'send_goal', '/navigate_to_pose', 'nav2_msgs/action/NavigateToPose',
                          '{pose: {header: {frame_id: map}, pose: {position: {x: 2.5, y: -2.5}, orientation: {w: 1.0}}}}'],
                         capture_output=True, text=True, timeout=200)
    status = [l for l in out.stdout.splitlines() if 'status' in l.lower()]
    rows = truth_rows(t0)
    print(f'-- NavigateToPose to a place without a path, sent to Nav2 directly: {status[-1].strip() if status else out.stdout[-200:]}')
    print('   took %.0f s; the robot moved %.1f cm and turned %.0f deg meanwhile' % (time.time() - t0, *moved(rows)))
elif what in ('blocked', 'around'):
    target = places()['B']
    t0 = time.time()
    ack = stub.GoTo(pb.GoToRequest(place_id=target.id))
    print(f'-- GoTo B: accepted={ack.ok} {ack.message!r}')
    while True:                                   # until it is rolling north
        r = truth_rows(time.time() - 0.5)[-1]
        if r[4] > 0.08 and time.time() - t0 > 6.0:
            break
        time.sleep(0.1)
    ahead, side, half = (0.55, 0.0, 0.10) if what == 'blocked' else (0.60, float(sys.argv[2]), 0.05)
    bx = r[1] + ahead * math.cos(r[3]) - side * math.sin(r[3])
    by = r[2] + ahead * math.sin(r[3]) + side * math.cos(r[3])
    box(bx, by, half)
    tb = time.time()
    print(f'   after {tb - t0:.0f} s a box of {2 * half * 100:.0f} cm appears {ahead * 100:.0f} cm ahead' +
          (f', {side * 100:+.0f} cm to the side' if side else '') + f' at ({bx:.2f}, {by:.2f}); robot at ({r[1]:.2f}, {r[2]:.2f}) doing {r[4]:.2f} m/s')
    done = watch.wait_done(t0, 240)
    t1 = time.time()
    rows = truth_rows(tb)
    still = np.flatnonzero(np.abs(rows[:, 4]) < 0.005)
    print(f'   ended {STATE.get(done[1]) if done else None} {done[3] if done else ""!r} after {t1 - t0:.0f} s')
    stood = f'first standing still after {rows[still[0], 0] - tb:.1f} s' if still.size else 'never standing still'
    print('   from the box appearing: moved %.1f cm, turned %.0f deg; ' % moved(rows) +
          f'{stood}; the outline never came nearer to the box than {gap(rows, bx, by, half) * 100:.1f} cm')
    for n in watch.notices:
        if n[0] >= t0:
            print('   notice:', n[2])
    if what == 'blocked':
        box(0, 0, 0)
        time.sleep(4.0)
        t2 = time.time()
        ack = stub.GoTo(pb.GoToRequest(place_id=target.id))
        done = watch.wait_done(t2, 120)
        r = truth_rows(time.time() - 0.5)[-1]
        print(f'   box taken away, GoTo B again: accepted={ack.ok} {ack.message!r}, ended {STATE.get(done[1]) if done else None}; '
              f'{math.hypot(r[1] - target.pose.x, r[2] - target.pose.y) * 100:.1f} cm from B')
    else:
        box(0, 0, 0)
if what == 'static':
    # Something that was there before the trip started and is not on the map.
    bx, by, half = float(sys.argv[2]), float(sys.argv[3]), float(sys.argv[4])
    box(bx, by, half)
    time.sleep(3.0)
    target = places()['B']
    t0 = time.time()
    ack = stub.GoTo(pb.GoToRequest(place_id=target.id))
    print(f'-- a box of {2 * half * 100:.0f} cm stands at ({bx:.2f}, {by:.2f}) from the start; GoTo B: accepted={ack.ok} {ack.message!r}')
    if ack.ok:
        done = watch.wait_done(t0, 240)
        rows = truth_rows(t0)
        print(f'   ended {STATE.get(done[1]) if done else None} {done[3] if done else ""!r} after {time.time() - t0:.0f} s; '
              'moved %.0f cm, turned %.0f deg; ' % moved(rows) + f'the outline never came nearer to the box than {gap(rows, bx, by, half) * 100:.1f} cm; '
              f'{math.hypot(rows[-1, 1] - target.pose.x, rows[-1, 2] - target.pose.y) * 100:.1f} cm from B')
    box(0, 0, 0)
watch.call.cancel()
