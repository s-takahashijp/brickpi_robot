#!/usr/bin/env python3
"""Does the server know where the robot is on the map?  Against the pretend robot.

  sim_locate.py where                      what the server shows, against where the pretend robot really is
  sim_locate.py carry <x> <y> <yaw deg>    lift the pretend robot and put it down there (its odometry knows nothing)
  sim_locate.py point <x> <y> <yaw deg>    "the robot is here", as from the screen (SetInitialPose)

Start the pretend robot away from the map's start to test the finding at the beginning:
  start.sh --x 0.5 --y 1.8 --yaw 2.0
"""
import math
import sys
import time

from simcli import E, pb, stub
from sim_test import truth_rows


def where():
    status = stub.GetStatus(E)
    shown = None
    for event in stub.Subscribe(pb.SubscribeRequest()):
        if event.WhichOneof('kind') == 'pose':
            shown = event.pose
            break
    true = truth_rows(time.time() - 2.0)[-1]
    text = f'localized={status.localized}; really at ({true[1]:.2f}, {true[2]:.2f}, {math.degrees(true[3]):.0f} deg)'
    if shown is not None and shown.valid:
        p = shown.pose
        turn = math.degrees((p.yaw - true[3] + math.pi) % (2 * math.pi) - math.pi)
        text += (f', shown at ({p.x:.2f}, {p.y:.2f}, {math.degrees(p.yaw):.0f} deg): '
                 f'{math.hypot(p.x - true[1], p.y - true[2]) * 100:.1f} cm and {turn:+.1f} deg off')
    else:
        text += ', no position shown'
    print(text)


what = sys.argv[1]
if what == 'carry':
    import rclpy
    from geometry_msgs.msg import Point
    from rclpy.node import Node
    rclpy.init()
    node = Node('sim_carry')
    pub = node.create_publisher(Point, '/sim/carry', 5)
    time.sleep(1.0)
    for _ in range(3):
        pub.publish(Point(x=float(sys.argv[2]), y=float(sys.argv[3]), z=math.radians(float(sys.argv[4]))))
        rclpy.spin_once(node, timeout_sec=0.1)
    time.sleep(1.0)
    where()
elif what == 'point':
    t0 = time.time()
    ack = stub.SetInitialPose(pb.Pose2D(x=float(sys.argv[2]), y=float(sys.argv[3]), yaw=math.radians(float(sys.argv[4]))))
    print(f'SetInitialPose: ok={ack.ok} {ack.message!r} ({time.time() - t0:.1f} s)')
    time.sleep(1.5)
    where()
else:
    where()
