"""The connection to the robot's own computer, for the "connect / reconnect" panel of the screen.

The robot runs a small agent (brickpi_driver: robot_agent.py, port 7450) that tells whether its
programs run and starts them again when asked. This module asks it and puts into words what is wrong.
"""
import json
import urllib.error
import urllib.request

AGENT_PORT = 7450
TIMEOUT = 1.5       # s for one question; the panel asks every two seconds

NO_ADDRESS = 'ロボットのアドレスがわからないため、接続の状態を調べられません。'
UNREACHABLE = 'ロボットのコンピューター（{address}）に届きません。ロボットの電源と Wi-Fi を確認してください。'
UNREACHABLE_BUT_DATA = 'ロボットのデータは届いていますが、ロボット側の受け口に届かないため、ここからは起動し直せません。'
STOPPED = 'ロボットのプログラムが止まっています。「接続する」を押すと起動します。'
FAILED = 'ロボットのプログラムが異常終了しました。「接続する」を押すと起動し直します。'
STARTING = 'ロボットのプログラムを起動しています。約 30 秒お待ちください。'
NO_DATA = 'ロボットのプログラムは動いていますが、データがこのパソコンに届いていません。少し待っても変わらなければ「再接続する」を試してください。'
MOTOR_BOARD = 'モーターの基板（BrickPi）が応答していません。基板の電池と配線を確認してください。電源が戻れば自動でつながります。'
LIDAR = 'LiDAR に届きません。LiDAR とハブの電源、LAN ケーブルを確認してください。戻れば自動でつながります。'
IMU = '向きセンサー（IMU）が見つかりません。USB ケーブルを確認してください。'
PART_NAMES = {'motors': 'モーター', 'lidar': 'LiDAR', 'imu': 'IMU'}
STARTING_PARTS = '止まっている部分（{parts}）を起動し直しています。約 10 秒お待ちください。'
PLAN_ALL = 'ロボットのプログラムをすべて起動し直します（約 20 秒）。移動モード中は移動モードを終了し、地図の上の現在地はつながったあとで探し直します。'
PLAN_START = 'ロボットのプログラムを起動します（約 20 秒）。'
PLAN_PARTS = '止まっている部分（{parts}）だけを起動し直します（約 10 秒）。ほかの部分は動いたままで、地図の上の現在地も保たれます。'
NOTHING_TO_RESTART = 'プログラムは動いています。届いていないのは電源やケーブルが原因です。'
CANNOT_RESTART_UNREACHABLE = 'ロボットのコンピューターに届かないため、ここからは起動できません。'


class Agent:
    """The robot's agent over HTTP. Every call answers within TIMEOUT, also when the robot is off."""

    def __init__(self, address, port=AGENT_PORT):
        self.address = address
        self._base = f'http://{address}:{port}' if address else None

    def _ask(self, path, post=False):
        if self._base is None:
            return None
        request = urllib.request.Request(self._base + path, data=b'' if post else None,
                                         method='POST' if post else 'GET')
        try:
            with urllib.request.urlopen(request, timeout=TIMEOUT) as reply:
                return json.loads(reply.read().decode())
        except (OSError, ValueError, urllib.error.URLError):
            return None

    def status(self):
        """The agent's answer, or None when the robot's computer does not answer."""
        return self._ask('/status')

    def restart(self, parts=()):
        """Ask for a restart of everything, or of the named parts only (see PART_NAMES).

        Returns what the robot restarts: 'all' or the parts (it restarts everything when a part
        cannot be restarted alone); None when it did not take the request.
        """
        reply = self._ask('/restart' + (f'?parts={",".join(parts)}' if parts else ''), post=True)
        if not reply or not reply.get('ok'):
            return None
        return reply.get('done', 'all')


def names(parts):
    return '、'.join(PART_NAMES[p] for p in parts)


def plan(agent_state, data_arriving, down):
    """What a restart should cover: 'all', a list of parts, or [] when no program is at fault.

    down: the parts whose data does not arrive at the PC ('motors', 'lidar', 'imu').
    Only what a restart can bring back is restarted: a lidar that is not reachable on the robot's
    network has no power, and a board without power is brought back by the robot itself later.
    """
    if agent_state is None or agent_state.get('programs') != 'running' or not data_arriving:
        return 'all'
    if not down:
        return 'all'                # everything runs: the user wants a fresh start
    if 'imu' in down and not agent_state.get('imu'):
        return 'all'                # its USB port must be switched off and on: done at a full start
    parts = [p for p in ('motors', 'imu') if p in down]
    if 'lidar' in down and (agent_state.get('lidar_front') or agent_state.get('lidar_rear')):
        parts.append('lidar')
    return parts


def describe(address, agent_state, data_arriving):
    """What the panel shows, from the agent's answer (None: no answer) and whether data arrives.

    Returns a dict with the fields of RobotLink except can_restart / restart_blocked for reasons that
    lie in this server (the caller adds those).
    """
    link = {'address': address or '', 'reachable': agent_state is not None, 'programs': 'unknown',
            'data_arriving': data_arriving, 'motor_board': False, 'lidar_front': False, 'lidar_rear': False,
            'imu': False, 'advice': '', 'can_restart': agent_state is not None, 'restart_blocked': '',
            'restart_plan': ''}
    if not address:
        link.update(advice=NO_ADDRESS, restart_blocked=NO_ADDRESS)
        return link
    if agent_state is None:
        link['advice'] = UNREACHABLE_BUT_DATA if data_arriving else UNREACHABLE.format(address=address)
        link['restart_blocked'] = CANNOT_RESTART_UNREACHABLE
        return link
    programs = agent_state.get('programs', 'unknown')
    link['programs'] = programs if programs in ('running', 'starting', 'stopped', 'failed') else 'unknown'
    for key in ('motor_board', 'lidar_front', 'lidar_rear', 'imu'):
        link[key] = bool(agent_state.get(key))
    if programs == 'starting':
        link['advice'] = STARTING
    elif programs == 'failed':
        link['advice'] = FAILED
    elif programs != 'running':
        link['advice'] = STOPPED
    elif not data_arriving:
        link['advice'] = NO_DATA
    else:
        problems = []
        if not link['motor_board']:
            problems.append(MOTOR_BOARD)
        if not (link['lidar_front'] and link['lidar_rear']):
            problems.append(LIDAR)
        if not link['imu']:
            problems.append(IMU)
        link['advice'] = '\n'.join(problems)
    return link
