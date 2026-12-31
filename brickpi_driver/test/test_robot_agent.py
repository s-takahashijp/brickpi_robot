import importlib.util
import os

spec = importlib.util.spec_from_file_location(
    'robot_agent', os.path.join(os.path.dirname(__file__), '..', 'scripts', 'robot_agent.py'))
agent = importlib.util.module_from_spec(spec)
spec.loader.exec_module(agent)


def test_programs_state_follows_the_service():
    assert agent.programs_state('active', True) == 'running'
    assert agent.programs_state('activating', False) == 'starting'
    assert agent.programs_state('activating', True) == 'starting'
    assert agent.programs_state('failed', False) == 'failed'
    assert agent.programs_state('inactive', False) == 'stopped'
    assert agent.programs_state('', False) == 'stopped'


def test_programs_started_by_hand_count_as_running():
    assert agent.programs_state('inactive', True) == 'running'
    assert agent.programs_state('failed', True) == 'running'
