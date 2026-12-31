import json
import threading
from http.server import BaseHTTPRequestHandler, HTTPServer

import pytest

from brickpi_navigation2 import robotlink

ALL_OK = {'programs': 'running', 'motor_board': True, 'lidar_front': True, 'lidar_rear': True, 'imu': True}


def test_no_answer_from_the_robot():
    link = robotlink.describe('10.0.0.5', None, False)
    assert not link['reachable'] and not link['can_restart']
    assert '10.0.0.5' in link['advice'] and '電源' in link['advice']
    assert link['restart_blocked']


def test_no_answer_but_data_arrives():
    link = robotlink.describe('10.0.0.5', None, True)
    assert '届いています' in link['advice'] and not link['can_restart']


def test_no_address():
    link = robotlink.describe('', None, True)
    assert not link['can_restart'] and 'アドレス' in link['advice']


@pytest.mark.parametrize('programs, word', [('stopped', '接続する'), ('failed', '異常終了'), ('starting', '起動して')])
def test_programs_not_running(programs, word):
    link = robotlink.describe('r', dict(ALL_OK, programs=programs, motor_board=False), False)
    assert link['programs'] == programs and word in link['advice'] and link['can_restart']


def test_running_without_data():
    assert '届いていません' in robotlink.describe('r', ALL_OK, False)['advice']


def test_all_well_has_no_advice():
    link = robotlink.describe('r', ALL_OK, True)
    assert link['advice'] == '' and link['can_restart'] and link['restart_blocked'] == ''
    assert link['motor_board'] and link['lidar_front'] and link['lidar_rear'] and link['imu']


def test_each_missing_part_is_named():
    link = robotlink.describe('r', dict(ALL_OK, motor_board=False, lidar_rear=False, imu=False), True)
    assert 'BrickPi' in link['advice'] and 'LiDAR' in link['advice'] and 'IMU' in link['advice']
    assert robotlink.describe('r', dict(ALL_OK, lidar_front=False), True)['advice'] == robotlink.LIDAR


def test_unknown_words_from_the_agent_do_not_break():
    link = robotlink.describe('r', {'programs': 'odd'}, True)
    assert link['programs'] == 'unknown' and link['advice'] == robotlink.STOPPED


def test_agent_over_http():
    asked = []

    class Handler(BaseHTTPRequestHandler):
        def log_message(self, *a):
            pass

        def _answer(self, data):
            asked.append((self.command, self.path))
            body = json.dumps(data).encode()
            self.send_response(200)
            self.send_header('Content-Length', str(len(body)))
            self.end_headers()
            self.wfile.write(body)

        def do_GET(self):
            self._answer(ALL_OK)

        def do_POST(self):
            self._answer({'ok': True})

    server = HTTPServer(('127.0.0.1', 0), Handler)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    try:
        agent = robotlink.Agent('127.0.0.1', server.server_address[1])
        assert agent.status() == ALL_OK
        assert agent.restart() == 'all'
        assert agent.restart(['motors', 'lidar']) == 'all'      # an agent that names nothing restarted all
        assert asked == [('GET', '/status'), ('POST', '/restart'), ('POST', '/restart?parts=motors,lidar')]
    finally:
        server.shutdown()
        server.server_close()


def test_agent_absent_answers_none_quickly():
    agent = robotlink.Agent('127.0.0.1', 1)        # nothing listens there
    assert agent.status() is None and agent.restart() is None
    assert robotlink.Agent('').status() is None


def test_plan():
    plan = robotlink.plan
    assert plan(None, False, []) == 'all'
    assert plan(dict(ALL_OK, programs='stopped'), False, ['motors']) == 'all'
    assert plan(ALL_OK, False, ['motors', 'lidar', 'imu']) == 'all'         # nothing arrives: not a single part
    assert plan(ALL_OK, True, []) == 'all'
    assert plan(ALL_OK, True, ['motors']) == ['motors']
    assert plan(ALL_OK, True, ['lidar', 'motors', 'imu']) == ['motors', 'imu', 'lidar']
    assert plan(dict(ALL_OK, lidar_front=False), True, ['lidar']) == ['lidar']
    assert plan(dict(ALL_OK, lidar_front=False, lidar_rear=False), True, ['lidar']) == []
    assert plan(dict(ALL_OK, imu=False), True, ['imu']) == 'all'
