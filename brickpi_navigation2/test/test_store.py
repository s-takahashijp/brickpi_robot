import numpy as np
import pytest

from brickpi_navigation2.mapimage import MapInfo
from brickpi_navigation2.store import Store, StoreError


@pytest.fixture
def store(tmp_path):
    s = Store(str(tmp_path))
    grid = np.zeros((100, 100), dtype=np.int8)
    s.new_map('リビング', grid, MapInfo(100, 100, 0.03, -1.5, -1.5))
    return s


def waypoint(**kw):
    return {'name': '窓ぎわ', 'kind': 'waypoint', 'x': 0.0, 'y': 0.0, 'yaw': 0.3, **kw}


def test_map_life_cycle(store):
    assert [m['name'] for m in store.list_maps()] == ['リビング']
    with pytest.raises(StoreError, match='すでにあります'):
        store.new_map('リビング', np.zeros((2, 2), dtype=np.int8), MapInfo(2, 2, 0.03, 0, 0))
    store.rename_map('リビング', '居間')
    assert store.has_map('居間') and not store.has_map('リビング')
    grid, info = store.load_map('居間')
    assert grid.shape == (100, 100) and info.resolution == 0.03
    store.delete_map('居間')
    assert store.list_maps() == []
    with pytest.raises(StoreError, match='見つかりません'):
        store.load_map('居間')


@pytest.mark.parametrize('name', ['', '   ', 'a/b', 'x' * 41, 'bad\nname', '..\\up'])
def test_bad_map_names_are_refused(store, name):
    with pytest.raises(StoreError):
        store.rename_map('リビング', name)


def test_failed_map_write_leaves_nothing_behind(store):
    def boom(directory):
        raise RuntimeError('disk full')
    with pytest.raises(RuntimeError):
        store.new_map('台所', np.zeros((2, 2), dtype=np.int8), MapInfo(2, 2, 0.03, 0, 0), boom)
    assert [m['name'] for m in store.list_maps()] == ['リビング']


def test_place_create_update_delete(store):
    made = store.save_place('リビング', waypoint())
    assert made['id'] and made['size_x'] == 0 and made['icon'] == ''
    changed = store.save_place('リビング', {**made, 'name': '玄関', 'x': 1.0})
    assert changed['id'] == made['id']
    assert [(p['name'], p['x']) for p in store.list_places('リビング')] == [('玄関', 1.0)]
    store.delete_place('リビング', made['id'])
    assert store.list_places('リビング') == []
    with pytest.raises(StoreError):
        store.delete_place('リビング', made['id'])
    with pytest.raises(StoreError):
        store.save_place('リビング', {**made, 'name': 'ghost'})     # update of a deleted place


def test_place_validation(store):
    with pytest.raises(StoreError, match='地図の外'):
        store.save_place('リビング', waypoint(x=9.0))
    with pytest.raises(StoreError, match='大きさ'):
        store.save_place('リビング', {'name': 'ソファ', 'kind': 'furniture', 'x': 0, 'y': 0, 'size_x': 0, 'size_y': 1})
    with pytest.raises(StoreError, match='種類'):
        store.save_place('リビング', waypoint(kind=None))
    sofa = store.save_place('リビング', {'name': 'ソファ', 'kind': 'furniture', 'x': 0, 'y': 0, 'yaw': 7.0,
                                       'size_x': 0.8, 'size_y': 1.8, 'icon': 'sofa', 'approach': [0.5, 0, 3.1]})
    assert sofa['approach'] == [0.5, 0.0, 3.1] and -3.2 < sofa['yaw'] <= 3.2
    assert store.save_place('リビング', {**sofa, 'icon': 'spaceship'})['icon'] == 'other'


def test_only_one_charger_and_routes_follow(store):
    first = store.save_place('リビング', waypoint(name='充電台', kind='charger'))
    spot = store.save_place('リビング', waypoint())
    route = store.save_route('リビング', {'name': '見回り', 'stops': [
        {'place_id': first['id'], 'wait': 0}, {'place_id': spot['id'], 'wait': 5}]})
    second = store.save_place('リビング', waypoint(name='新しい充電台', kind='charger', x=0.5))
    chargers = [p for p in store.list_places('リビング') if p['kind'] == 'charger']
    assert [c['id'] for c in chargers] == [second['id']]
    # the replaced charger is no longer a stop
    assert store.get_route('リビング', route['id'])['stops'] == [{'place_id': spot['id'], 'wait': 5.0}]


def test_routes(store):
    a = store.save_place('リビング', waypoint(name='A'))
    zone = store.save_place('リビング', {'name': '階段', 'kind': 'no_go', 'x': 1, 'y': 1, 'size_x': 1, 'size_y': 1})
    with pytest.raises(StoreError, match='行き先にできない'):
        store.save_route('リビング', {'name': 'r', 'stops': [{'place_id': zone['id']}]})
    with pytest.raises(StoreError, match='待ち時間'):
        store.save_route('リビング', {'name': 'r', 'stops': [{'place_id': a['id'], 'wait': -1}]})
    route = store.save_route('リビング', {'name': 'r', 'stops': [{'place_id': a['id'], 'wait': 2}] * 2})
    assert len(store.list_routes('リビング')) == 1
    store.delete_place('リビング', a['id'])
    assert store.get_route('リビング', route['id'])['stops'] == []
    store.delete_route('リビング', route['id'])
    assert store.list_routes('リビング') == []


def test_turning_a_stop_into_a_no_go_area_removes_it_from_routes(store):
    a = store.save_place('リビング', waypoint(name='A'))
    route = store.save_route('リビング', {'name': 'r', 'stops': [{'place_id': a['id']}]})
    store.save_place('リビング', {**a, 'kind': 'no_go', 'size_x': 1, 'size_y': 1})
    assert store.get_route('リビング', route['id'])['stops'] == []


@pytest.mark.parametrize('name', ['../x', '.hidden', 'a/b', '-rf', ' lead', 'x' * 41, 'a\tb'])
def test_recording_names_cannot_escape_or_look_like_options(store, name):
    with pytest.raises(StoreError):
        store.recording_dir(name, must_exist=False)


def test_recordings_listing(store, tmp_path):
    name, directory = store.new_recording_dir('')
    assert name.startswith('録画 ')
    import os
    os.makedirs(directory)
    open(os.path.join(directory, 'a.mcap'), 'wb').write(b'x' * 10)
    assert store.list_recordings() == []                # no metadata yet: incomplete
    active = store.list_recordings(name, 1000.0)
    assert active[0]['active'] and active[0]['size_bytes'] == 10
    open(os.path.join(directory, 'metadata.yaml'), 'w').write(
        'rosbag2_bagfile_information:\n  duration:\n    nanoseconds: 2500000000\n'
        '  starting_time:\n    nanoseconds_since_epoch: 1798000000123456789\n')
    listed = store.list_recordings()
    assert listed[0]['duration'] == 2.5 and listed[0]['started'] == 1798000000 and not listed[0]['active']
    with pytest.raises(StoreError, match='すでにあります'):
        store.new_recording_dir(name)
    store.delete_recording(name)
    assert store.list_recordings() == []


def test_cleaned_up_map_replaces_the_cells_and_can_be_restored(store):
    grid, info = store.load_map('リビング')
    assert not store.map_edited('リビング') and store.list_maps()[0]['edited'] is False
    edited = grid.copy()
    edited[10:20, 30:40] = 100
    edited[0, :] = -1
    store.save_map_grid('リビング', edited)
    again, info2 = store.load_map('リビング')
    assert (again == edited).all() and info2 == info
    assert store.map_edited('リビング') and store.list_maps()[0]['edited'] is True
    edited[50, 50] = 100                         # a second change keeps the first original
    store.save_map_grid('リビング', edited)
    assert store.restore_map('リビング') is True
    assert (store.load_map('リビング')[0] == grid).all() and not store.map_edited('リビング')
    assert store.restore_map('リビング') is False


def test_cleaned_up_map_must_keep_its_size(store):
    with pytest.raises(StoreError, match='大きさ'):
        store.save_map_grid('リビング', np.zeros((99, 100), dtype=np.int8))
    with pytest.raises(StoreError, match='見つかりません'):
        store.save_map_grid('ない', np.zeros((100, 100), dtype=np.int8))
