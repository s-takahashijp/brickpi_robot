#!/usr/bin/env python3
"""Does the robot stop for good when it is told to, whatever Nav2 does? Against the pretend robot.

  sim_gate.py orphan    Nav2's path follower gets a path directly, with no trip of the server under way
                        (as if its behaviour tree had lost track of it): the robot must not move
  sim_gate.py stop      the emergency stop during a trip to B: at rest within a second, still at rest 10 s later
  sim_gate.py stick     the stick during a trip to B: obeyed at once, and Nav2 does not get a word in afterwards

Needs the places of sim_test.py (run "sim_test.py start" and "sim_test.py places" first).
"""
import math
import sys
import threading
import time

import numpy as np
import rclpy
from geometry_msgs.msg import PoseStamped, TwistStamped
from nav2_msgs.action import ComputePathToPose, FollowPath
from rclpy.action import ActionClient
from rclpy.node import Node

from sim_test import places, truth_rows
from simcli import E, pb, stub


def moved(rows):
    if len(rows) < 2:
        return 0.0, 0.0
    return (float(np.sum(np.hypot(np.diff(rows[:, 1]), np.diff(rows[:, 2])))) * 100,
            math.degrees(float(np.sum(np.abs(np.diff(rows[:, 3]))))))


def at_rest_after(t0, timeout=8.0):
    """Seconds after t0 from which the true robot stands still (for 0.5 s), or None."""
    end = time.time() + timeout
    while time.time() < end:
        time.sleep(0.2)
        rows = truth_rows(t0)
        if len(rows) < 12:
            continue
        busy = (np.abs(rows[:, 4]) > 0.005) | (np.abs(rows[:, 5]) > 0.02)
        if not busy[-10:].any():
            last = np.where(busy)[0]
            return 0.0 if not len(last) else float(rows[last[-1], 0] - t0)
    return None


def main():
    what = sys.argv[1]
    rclpy.init()
    node = Node('sim_gate')
    seen = {'checked': [], 'robot': []}
    node.create_subscription(TwistStamped, '/cmd_vel_checked', lambda m: seen['checked'].append(
        (time.time(), m.twist.linear.x, m.twist.angular.z)), 10)
    node.create_subscription(TwistStamped, '/cmd_vel', lambda m: seen['robot'].append(
        (time.time(), m.twist.linear.x, m.twist.angular.z)), 10)
    threading.Thread(target=lambda: rclpy.spin(node), daemon=True).start()
    time.sleep(1.0)

    def count(kind, since, moving_only=True):
        return sum(1 for t, v, w in seen[kind] if t >= since and (not moving_only or abs(v) > 1e-4 or abs(w) > 1e-4))

    B = places()['B']
    if what == 'orphan':
        plan = ActionClient(node, ComputePathToPose, 'compute_path_to_pose')
        follow = ActionClient(node, FollowPath, 'follow_path')
        plan.wait_for_server(5.0)
        goal = ComputePathToPose.Goal()
        goal.goal = PoseStamped()
        goal.goal.header.frame_id = 'map'
        goal.goal.pose.position.x, goal.goal.pose.position.y = B.pose.x, B.pose.y
        goal.goal.pose.orientation.w = 1.0
        goal.planner_id = 'GridBased'
        h = plan.send_goal_async(goal)
        while not h.done():
            time.sleep(0.05)
        r = h.result().get_result_async()
        while not r.done():
            time.sleep(0.05)
        path = r.result().result.path
        print(f'a path to B of {len(path.poses)} poses, given straight to the path follower (no trip of the server)')
        t0 = time.time()
        fh = follow.send_goal_async(FollowPath.Goal(path=path, controller_id='FollowPath',
                                                    goal_checker_id='general_goal_checker', progress_checker_id='progress_checker'))
        while not fh.done():
            time.sleep(0.05)
        print('   accepted by the path follower:', fh.result().accepted)
        time.sleep(8.0)
        cm, deg = moved(truth_rows(t0))
        print(f'   in 8 s Nav2 sent {count("checked", t0)} speed commands that ask for motion; '
              f'{count("robot", t0)} of any motion reached the robot; it moved {cm:.1f} cm and turned {deg:.1f} deg')
        fh.result().cancel_goal_async()
        time.sleep(1.0)
    elif what in ('stop', 'stick'):
        t0 = time.time()
        ack = stub.GoTo(pb.GoToRequest(place_id=B.id))
        print(f'-- GoTo B: accepted={ack.ok} {ack.message!r}')
        time.sleep(float(sys.argv[2]) if len(sys.argv) > 2 else 7.0)
        v = truth_rows(time.time() - 0.3)[-1, 4]
        t1 = time.time()
        if what == 'stop':
            r = stub.Stop(E)
            took = time.time() - t1
            rest = at_rest_after(t1)
            print(f'   Stop at {v:.3f} m/s: answered ok={r.ok} after {took:.2f} s; the robot stands still '
                  + ('!! NOT within 8 s' if rest is None else f'{rest:.2f} s after the call'))
            time.sleep(10.0)
            late = truth_rows(t1 + (rest or 0.0) + 0.6)
            cm, deg = moved(late)
            print(f'   in the 10 s after that it moved {cm:.1f} cm and turned {deg:.1f} deg; Nav2 asked for motion '
                  f'{count("checked", t1 + 1.0)} more times, {count("robot", t1 + 1.0)} of them reached the robot')
        else:
            slow = 0.0
            for _ in range(40):                         # the stick held back for 4 s
                a = time.time()
                d = stub.Drive(pb.DriveCommand(linear=-1.0, angular=0.0, speed_scale=0.5))
                slow = max(slow, time.time() - a)
                time.sleep(max(0.0, 0.1 - (time.time() - a)))
            rows = truth_rows(t1)
            back = np.where(rows[:, 4] < -0.02)[0]
            forward_cmds = sum(1 for t, vv, w in seen['robot'] if t >= t1 + 0.3 and vv > 1e-4)
            print(f'   stick back at {v:.3f} m/s: accepted={d.accepted}, slowest call {slow:.2f} s; the robot rolls back from '
                  + ('!! never' if not len(back) else f'{rows[back[0], 0] - t1:.2f} s after the first call')
                  + f'; commands to go forward that reached the robot after it: {forward_cmds}')
            stub.Stop(E)
    else:
        print(__doc__)


if __name__ == '__main__':
    main()
