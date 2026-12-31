"""The files for systemd and the settings: complete, and free of anything that belongs to one computer."""
import os
import re
import shutil
import subprocess

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')


def read(*path):
    with open(os.path.join(ROOT, *path)) as f:
        return f.read()


def settings():
    return dict(line.split('=', 1) for line in read('config', 'robot.conf').splitlines()
                if line and not line.startswith('#'))


def test_render(tmp_path):
    # the layout of an installed package
    lib, share = tmp_path / 'ws/lib/brickpi_driver', tmp_path / 'ws/share/brickpi_driver'
    lib.mkdir(parents=True)
    share.mkdir(parents=True)
    shutil.copy(os.path.join(ROOT, 'scripts', 'install_service.sh'), lib)
    shutil.copytree(os.path.join(ROOT, 'systemd'), share / 'systemd')
    out = tmp_path / 'out'
    subprocess.run(['bash', str(lib / 'install_service.sh'), '--render', str(out)], check=True)
    user = subprocess.run(['id', '-un'], capture_output=True, text=True).stdout.strip()
    robot, agent = (out / 'brickpi-robot.service').read_text(), (out / 'brickpi-agent.service').read_text()
    assert f'User={user}\n' in robot and f'User={user}\n' in agent
    assert f'ExecStart={lib}/start_robot.sh auto_recover:=true\n' in robot
    assert f'ExecStart=/usr/bin/python3 {lib}/robot_agent.py\n' in agent
    assert (out / 'brickpi-robot.sudoers').read_text().splitlines()[-1].startswith(f'{user} ALL=(root) NOPASSWD:')
    assert not any('@' in f.read_text() for f in out.iterdir())


def test_nothing_names_a_home_folder_or_a_workspace():
    for folder in ('scripts', 'systemd', 'launch', 'config'):
        for name in os.listdir(os.path.join(ROOT, folder)):
            if os.path.isfile(os.path.join(ROOT, folder, name)):
                assert not re.search(r'/home/|~/|/opt/ros/', read(folder, name)), f'{folder}/{name}'


def test_every_setting_is_plain_and_used():
    used = ''.join(read(*p) for p in (('launch', 'driver.launch.py'), ('launch', 'lidar.launch.py'),
                                      ('launch', 'imu.launch.py'), ('scripts', 'robot_agent.py'),
                                      ('systemd', 'brickpi-usb-reset')))
    assert settings()
    for name, value in settings().items():
        assert re.fullmatch(r'BRICKPI_[A-Z_]+', name) and re.fullmatch(r'[\w./:-]+', value), name
        assert name in used or f"setting('{name[8:]}'" in used, name
