#!/usr/bin/env python3
"""A small door on the robot for the operator's PC: is everything running, and "start it again".

It runs all the time (brickpi-agent.service), also while the robot programs are stopped, and answers
on port 7450 (BRICKPI_AGENT_PORT; the settings come from /etc/brickpi/robot.conf):

    GET  /status   -> {"programs": "running" | "starting" | "stopped" | "failed",
                       "motor_board": bool, "lidar_front": bool, "lidar_rear": bool, "imu": bool}
    POST /restart  -> starts the robot programs (brickpi-robot.service), stopping them first when
                      they run; answers at once with {"ok": true, "done": "all"}, the start itself
                      takes ~20 s
    POST /restart?parts=motors,lidar,imu
                   -> starts only the named parts again while the rest keeps running (~10 s);
                      "done" names them. Everything is restarted instead ("done": "all") when the
                      programs are not running or a part cannot be restarted alone.

Nothing else can be asked of it. The navigation server on the PC uses it for the "connect" and
"reconnect" buttons of the screen.
"""
import json
import os
import subprocess
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

PORT = int(os.environ.get('BRICKPI_AGENT_PORT', 7450))
SERVICE = 'brickpi-robot.service'
LIDARS = {'lidar_front': os.environ.get('BRICKPI_LIDAR_FRONT_IP', '192.168.1.10'),
          'lidar_rear': os.environ.get('BRICKPI_LIDAR_REAR_IP', '192.168.1.11')}
IMU_PORT = os.environ.get('BRICKPI_IMU_DEVICE',
                          '/dev/serial/by-id/usb-RT_CORPORATION_RT-USB-9AXIS-00_9AXIS-00-if00')
# How each part is asked to start again (arguments of pkill). The lidar and IMU drivers are started
# again by the launch file when they end; motor_recovery.py restarts the motor programs on SIGUSR1.
PARTS = {'motors': ['-USR1', '-f', '[m]otor_recovery.py'],
         'lidar': ['-INT', '-x', 'urg_node2_node'],
         'imu': ['-INT', '-x', 'rt_usb_9axisimu']}
STOP_SCRIPT = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'stop_robot.sh')


def run(cmd, timeout=10):
    try:
        return subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)
    except (OSError, subprocess.TimeoutExpired):
        return None


def running(pattern, exact=False):
    r = run(['pgrep', '-x' if exact else '-f', pattern], timeout=3)
    return r is not None and r.returncode == 0


def programs_state(service_state, launch_running):
    """The state for the screen from systemd's word and whether a launch started by hand is running."""
    if service_state == 'active' or (launch_running and service_state not in ('activating', 'deactivating')):
        return 'running'
    if service_state in ('activating', 'deactivating', 'reloading'):
        return 'starting'
    if service_state == 'failed':
        return 'failed'
    return 'stopped'


class Watch:
    """Looks at the robot every few seconds, so that a question is answered at once."""

    def __init__(self):
        self.state = {'programs': 'stopped', 'motor_board': False, 'lidar_front': False, 'lidar_rear': False,
                      'imu': False}
        self._restart = threading.Lock()
        threading.Thread(target=self._loop, daemon=True).start()

    def look(self):
        r = run(['systemctl', 'is-active', SERVICE], timeout=3)
        service = r.stdout.strip() if r is not None else ''
        state = {'programs': programs_state(service, running('[r]os2 launch brickpi_driver'))}
        # the motor program ends, or is ended by motor_recovery.py, when the board does not answer
        state['motor_board'] = state['programs'] == 'running' and running('ros2_control_no', exact=True)
        for key, address in LIDARS.items():
            p = run(['ping', '-c', '1', '-W', '1', address], timeout=3)
            state[key] = p is not None and p.returncode == 0
        state['imu'] = os.path.exists(IMU_PORT)
        return state

    def _loop(self):
        while True:
            try:
                self.state = self.look()
            except Exception as e:      # never let the door close because one look failed
                print(f'look failed: {e!r}', file=sys.stderr, flush=True)
            time.sleep(2.0)

    def restart_parts(self, parts):
        """Start only these parts again; False when that is not possible and all must be restarted."""
        r = run(['systemctl', 'is-active', SERVICE], timeout=3)
        if r is None or r.stdout.strip() != 'active' or not parts or not set(parts) <= set(PARTS):
            return False
        if 'motors' in parts and not running('[m]otor_recovery.py'):
            return False
        if 'imu' in parts and not os.path.exists(IMU_PORT):
            return False            # the USB port has to be switched off and on: the service does that
        for part in parts:
            # the launch file starts each of them again by itself; see PARTS
            run(['pkill', *PARTS[part]], timeout=3)
        return True

    def restart(self):
        """Stop what runs and start the service; False when a restart is under way already."""
        if not self._restart.acquire(blocking=False):
            return False

        def work():
            try:
                r = run(['systemctl', 'is-active', SERVICE], timeout=3)
                if (r is None or r.stdout.strip() != 'active') and running('[r]os2 launch brickpi_driver'):
                    run([STOP_SCRIPT], timeout=30)      # programs started by hand: the service would refuse
                r = run(['sudo', '-n', 'systemctl', 'restart', SERVICE], timeout=150)
                if r is None or r.returncode != 0:
                    print(f'restart failed: {r.stderr.strip() if r else "timeout"}', file=sys.stderr, flush=True)
            finally:
                self._restart.release()
        self.state = dict(self.state, programs='starting', motor_board=False)
        threading.Thread(target=work, daemon=True).start()
        return True


def main():
    watch = Watch()

    class Handler(BaseHTTPRequestHandler):
        def log_message(self, *args):
            pass

        def _send(self, code, data):
            body = json.dumps(data).encode()
            self.send_response(code)
            self.send_header('Content-Type', 'application/json')
            self.send_header('Content-Length', str(len(body)))
            self.end_headers()
            self.wfile.write(body)

        def do_GET(self):
            if self.path == '/status':
                self._send(200, watch.state)
            else:
                self._send(404, {'error': 'unknown'})

        def do_POST(self):
            path, _, query = self.path.partition('?')
            if path == '/restart':
                parts = [p for p in query.partition('parts=')[2].split('&')[0].split(',') if p]
                if parts and watch.restart_parts(parts):
                    print(f'restart asked for: {", ".join(parts)}', flush=True)
                    self._send(200, {'ok': True, 'done': ','.join(parts)})
                    return
                started = watch.restart()
                print('restart asked for' + ('' if started else ' (one is under way already)'), flush=True)
                self._send(200, {'ok': True, 'done': 'all', 'already': not started})
            else:
                self._send(404, {'error': 'unknown'})

    server = ThreadingHTTPServer(('0.0.0.0', PORT), Handler)
    server.daemon_threads = True
    print(f'robot agent on port {PORT}', flush=True)
    server.serve_forever()


if __name__ == '__main__':
    main()
