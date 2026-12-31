"""Maps, places, routes and recordings on disk.

    <data>/maps/<id>/meta.json     {"name": ..., "created": unix seconds}
                     map.pgm, map.yaml        nav2_map_server format, 0.03 m cells
                     map.pbstream             Cartographer state (kept for later use; may be missing)
                     places.json, routes.json
    <data>/recordings/<name>/      a rosbag2 directory

Maps are found by their name; the directory id never changes, so renaming is cheap and safe.
Every method that can fail for a reason the user should read raises StoreError with a Japanese sentence.
"""
import json
import os
import re
import shutil
import threading
import time
import uuid

import yaml

from . import geometry, mapimage

PLACE_KINDS = ('waypoint', 'furniture', 'charger', 'no_go')
ICONS = ('sofa', 'table', 'bed', 'shelf', 'chair', 'tv', 'desk', 'plant', 'other')
_BAD_NAME = re.compile(r'[\x00-\x1f\x7f/\\]')
# A recording name becomes a directory name and a command-line argument.
_RECORDING_NAME = re.compile(r'^[^\x00-\x1f\x7f/\\\s.\-][^\x00-\x1f\x7f/\\]{0,39}$')


ORIGINAL = 'map_original.pgm'      # the picture as mapped, kept once a map has been cleaned up by hand


class StoreError(Exception):
    """Refused for a reason the user can act on; the message is shown as it is."""


def clean_name(name, what):
    name = (name or '').strip()
    if not name:
        raise StoreError(f'{what}の名前を入力してください。')
    if len(name) > 40:
        raise StoreError(f'{what}の名前は 40 文字以内にしてください。')
    if _BAD_NAME.search(name):
        raise StoreError(f'{what}の名前に使えない文字が含まれています。')
    return name


def _write_json(path, data):
    tmp = path + '.tmp'
    with open(tmp, 'w', encoding='utf-8') as f:
        json.dump(data, f, ensure_ascii=False, indent=1)
    os.replace(tmp, path)       # a crash never leaves a half-written file


def _read_json(path, default):
    try:
        with open(path, encoding='utf-8') as f:
            return json.load(f)
    except FileNotFoundError:
        return default


class Store:
    def __init__(self, data_dir):
        self.data_dir = data_dir
        self.maps_dir = os.path.join(data_dir, 'maps')
        self.recordings_dir = os.path.join(data_dir, 'recordings')
        os.makedirs(self.maps_dir, exist_ok=True)
        os.makedirs(self.recordings_dir, exist_ok=True)
        self._lock = threading.RLock()

    # ------------------------------------------------------------------ maps
    def _map_dirs(self):
        """{name: directory} of every complete map."""
        found = {}
        for entry in sorted(os.listdir(self.maps_dir)):
            directory = os.path.join(self.maps_dir, entry)
            meta = _read_json(os.path.join(directory, 'meta.json'), None)
            if meta and os.path.exists(os.path.join(directory, 'map.yaml')):
                found[meta['name']] = directory
        return found

    def map_dir(self, name):
        with self._lock:
            directory = self._map_dirs().get(name)
        if directory is None:
            raise StoreError(f'地図「{name}」が見つかりません。')
        return directory

    def has_map(self, name):
        with self._lock:
            return name in self._map_dirs()

    def list_maps(self):
        """[{name, created, info: MapInfo, grid, place_count, route_count}], newest first."""
        with self._lock:
            maps = []
            for name, directory in self._map_dirs().items():
                grid, info = mapimage.load_map(directory)
                maps.append({
                    'name': name,
                    'created': _read_json(os.path.join(directory, 'meta.json'), {}).get('created', 0),
                    'info': info, 'grid': grid,
                    'edited': os.path.exists(os.path.join(directory, ORIGINAL)),
                    'place_count': len(_read_json(os.path.join(directory, 'places.json'), [])),
                    'route_count': len(_read_json(os.path.join(directory, 'routes.json'), [])),
                })
            return sorted(maps, key=lambda m: -m['created'])

    def load_map(self, name):
        return mapimage.load_map(self.map_dir(name))

    def new_map(self, name, grid, info, write_extra=None):
        """Store a trinary grid under a new name. write_extra(directory) may add files (pbstream)."""
        name = clean_name(name, '地図')
        with self._lock:
            if name in self._map_dirs():
                raise StoreError(f'「{name}」という地図はすでにあります。別の名前にしてください。')
            directory = os.path.join(self.maps_dir, uuid.uuid4().hex[:12])
            os.makedirs(directory)
            try:
                mapimage.save_map(directory, grid, info)
                if write_extra:
                    write_extra(directory)
                _write_json(os.path.join(directory, 'places.json'), [])
                _write_json(os.path.join(directory, 'routes.json'), [])
                # meta.json last: a map without it is incomplete and ignored
                _write_json(os.path.join(directory, 'meta.json'), {'name': name, 'created': int(time.time())})
            except Exception:
                shutil.rmtree(directory, ignore_errors=True)
                raise
        return name

    def map_edited(self, name):
        return os.path.exists(os.path.join(self.map_dir(name), ORIGINAL))

    def save_map_grid(self, name, grid):
        """Replace the cells of a saved map (same size). The picture as mapped is kept for restore_map."""
        with self._lock:
            directory = self.map_dir(name)
            old, info = mapimage.load_map(directory)
            if grid.shape != old.shape:
                raise StoreError('地図の大きさが合いません。画面を開き直してからもう一度試してください。')
            original = os.path.join(directory, ORIGINAL)
            if not os.path.exists(original):
                shutil.copyfile(os.path.join(directory, 'map.pgm'), original + '.tmp')
                os.replace(original + '.tmp', original)
            self._write_cells(directory, grid, info)

    def restore_map(self, name):
        """Bring back the picture as it was mapped; False when it was never changed."""
        with self._lock:
            directory = self.map_dir(name)
            original = os.path.join(directory, ORIGINAL)
            if not os.path.exists(original):
                return False
            os.replace(original, os.path.join(directory, 'map.pgm'))
            return True

    @staticmethod
    def _write_cells(directory, grid, info):
        # into a side directory first: a map file is never left half written
        side = os.path.join(directory, '.new')
        shutil.rmtree(side, ignore_errors=True)
        os.makedirs(side)
        try:
            mapimage.save_map(side, grid, info)
            os.replace(os.path.join(side, 'map.pgm'), os.path.join(directory, 'map.pgm'))
        finally:
            shutil.rmtree(side, ignore_errors=True)

    def rename_map(self, name, new_name):
        new_name = clean_name(new_name, '地図')
        with self._lock:
            directory = self.map_dir(name)
            if new_name != name and new_name in self._map_dirs():
                raise StoreError(f'「{new_name}」という地図はすでにあります。')
            meta = _read_json(os.path.join(directory, 'meta.json'), {})
            meta['name'] = new_name
            _write_json(os.path.join(directory, 'meta.json'), meta)
        return new_name

    def delete_map(self, name):
        with self._lock:
            shutil.rmtree(self.map_dir(name))

    # ------------------------------------------------------------------ places
    def last_pose(self, map_name):
        """Where the robot was when this map was last used: [x, y, yaw] or None."""
        pose = _read_json(os.path.join(self.map_dir(map_name), 'last_pose.json'), None)
        ok = isinstance(pose, list) and len(pose) == 3 and all(isinstance(v, (int, float)) for v in pose)
        return [float(v) for v in pose] if ok else None

    def save_last_pose(self, map_name, pose):
        _write_json(os.path.join(self.map_dir(map_name), 'last_pose.json'), [float(v) for v in pose])

    def list_places(self, map_name):
        with self._lock:
            return _read_json(os.path.join(self.map_dir(map_name), 'places.json'), [])

    def get_place(self, map_name, place_id):
        for place in self.list_places(map_name):
            if place['id'] == place_id:
                return place
        raise StoreError('指定した場所が見つかりません。')

    def save_place(self, map_name, place):
        """Create (no id) or update a place; returns it as stored.

        place: {id, name, kind, x, y, yaw, size_x, size_y, icon, approach: [x, y, yaw] or None}
        """
        kind = place.get('kind')
        if kind not in PLACE_KINDS:
            raise StoreError('場所の種類が正しくありません。')
        name = clean_name(place.get('name'), '場所')
        size_x, size_y = float(place.get('size_x') or 0), float(place.get('size_y') or 0)
        if kind in ('furniture', 'no_go'):
            if not (0.05 <= size_x <= 10 and 0.05 <= size_y <= 10):
                raise StoreError('大きさは 5 cm から 10 m の間にしてください。')
        else:
            size_x = size_y = 0.0
        approach = place.get('approach') if kind == 'furniture' else None
        with self._lock:
            path = os.path.join(self.map_dir(map_name), 'places.json')
            places = _read_json(path, [])
            _, info = self.load_map(map_name)
            x, y = float(place['x']), float(place['y'])
            if not (info.origin_x <= x <= info.origin_x + info.width * info.resolution
                    and info.origin_y <= y <= info.origin_y + info.height * info.resolution):
                raise StoreError('地図の外には置けません。')
            stored = {
                'id': place.get('id') or uuid.uuid4().hex[:10],
                'name': name, 'kind': kind, 'x': x, 'y': y,
                'yaw': geometry.norm_angle(float(place.get('yaw') or 0)),
                'size_x': size_x, 'size_y': size_y,
                'icon': place.get('icon') if place.get('icon') in ICONS else 'other',
                'approach': [float(v) for v in approach] if approach else None,
            }
            if kind != 'furniture':
                stored['icon'] = ''
            if place.get('id'):
                index = next((i for i, p in enumerate(places) if p['id'] == stored['id']), None)
                if index is None:
                    raise StoreError('指定した場所が見つかりません。')
                places[index] = stored
            else:
                places.append(stored)
            if kind == 'charger':   # at most one: a new charger replaces the old one
                replaced = [p['id'] for p in places if p['kind'] == 'charger' and p['id'] != stored['id']]
                places = [p for p in places if p['id'] not in replaced]
                self._drop_from_routes(map_name, replaced)
            if kind == 'no_go':     # never a destination
                self._drop_from_routes(map_name, [stored['id']])
            _write_json(path, places)
        return stored

    def delete_place(self, map_name, place_id):
        with self._lock:
            path = os.path.join(self.map_dir(map_name), 'places.json')
            places = _read_json(path, [])
            remaining = [p for p in places if p['id'] != place_id]
            if len(remaining) == len(places):
                raise StoreError('指定した場所が見つかりません。')
            _write_json(path, remaining)
            self._drop_from_routes(map_name, [place_id])

    def _drop_from_routes(self, map_name, place_ids):
        if not place_ids:
            return
        path = os.path.join(self.map_dir(map_name), 'routes.json')
        routes = _read_json(path, [])
        for route in routes:
            route['stops'] = [s for s in route['stops'] if s['place_id'] not in place_ids]
        _write_json(path, routes)

    # ------------------------------------------------------------------ routes
    def list_routes(self, map_name):
        with self._lock:
            return _read_json(os.path.join(self.map_dir(map_name), 'routes.json'), [])

    def get_route(self, map_name, route_id):
        for route in self.list_routes(map_name):
            if route['id'] == route_id:
                return route
        raise StoreError('指定した巡回ルートが見つかりません。')

    def save_route(self, map_name, route):
        """route: {id, name, stops: [{place_id, wait}]}."""
        name = clean_name(route.get('name'), '巡回ルート')
        with self._lock:
            targets = {p['id'] for p in self.list_places(map_name) if p['kind'] != 'no_go'}
            stops = []
            for stop in route.get('stops', []):
                if stop['place_id'] not in targets:
                    raise StoreError('巡回ルートに、行き先にできない場所が含まれています。')
                wait = float(stop.get('wait') or 0)
                if not 0 <= wait <= 3600:
                    raise StoreError('待ち時間は 0 秒から 1 時間の間にしてください。')
                stops.append({'place_id': stop['place_id'], 'wait': wait})
            path = os.path.join(self.map_dir(map_name), 'routes.json')
            routes = _read_json(path, [])
            stored = {'id': route.get('id') or uuid.uuid4().hex[:10], 'name': name, 'stops': stops}
            if route.get('id'):
                index = next((i for i, r in enumerate(routes) if r['id'] == stored['id']), None)
                if index is None:
                    raise StoreError('指定した巡回ルートが見つかりません。')
                routes[index] = stored
            else:
                routes.append(stored)
            _write_json(path, routes)
        return stored

    def delete_route(self, map_name, route_id):
        with self._lock:
            path = os.path.join(self.map_dir(map_name), 'routes.json')
            routes = _read_json(path, [])
            remaining = [r for r in routes if r['id'] != route_id]
            if len(remaining) == len(routes):
                raise StoreError('指定した巡回ルートが見つかりません。')
            _write_json(path, remaining)

    # ------------------------------------------------------------------ recordings
    def recording_dir(self, name, must_exist=True):
        if not _RECORDING_NAME.match(name or ''):
            raise StoreError('録画データの名前が正しくありません。')
        directory = os.path.join(self.recordings_dir, name)
        if must_exist and not os.path.isdir(directory):
            raise StoreError(f'録画データ「{name}」が見つかりません。')
        return directory

    def new_recording_dir(self, name):
        """Directory for a new recording (not created: rosbag2 wants to create it itself)."""
        name = (name or '').strip() or time.strftime('録画 %Y-%m-%d %H%M%S')
        directory = self.recording_dir(name, must_exist=False)
        if os.path.exists(directory):
            raise StoreError(f'「{name}」という録画データはすでにあります。')
        return name, directory

    def list_recordings(self, active_name=None, active_since=None):
        """[{name, started, duration, size_bytes, active}], newest first."""
        with self._lock:
            recordings = []
            for name in os.listdir(self.recordings_dir):
                directory = os.path.join(self.recordings_dir, name)
                if not os.path.isdir(directory):
                    continue
                size = sum(os.path.getsize(os.path.join(directory, f)) for f in os.listdir(directory)
                           if os.path.isfile(os.path.join(directory, f)))
                if name == active_name:
                    recordings.append({'name': name, 'started': int(active_since),
                                       'duration': time.time() - active_since, 'size_bytes': size,
                                       'active': True})
                    continue
                meta = self.recording_metadata(name)
                if meta is None:
                    continue    # incomplete: no metadata.yaml (crashed recorder)
                recordings.append({'name': name, 'size_bytes': size, 'active': False, **meta})
            return sorted(recordings, key=lambda r: -r['started'])

    def recording_metadata(self, name):
        """{started, duration} from rosbag2's metadata.yaml, or None while it does not exist."""
        try:
            with open(os.path.join(self.recordings_dir, name, 'metadata.yaml')) as f:
                info = yaml.safe_load(f)['rosbag2_bagfile_information']
        except (FileNotFoundError, KeyError, TypeError, yaml.YAMLError):
            return None
        return {'started': int(info['starting_time']['nanoseconds_since_epoch'] // 10**9),
                'duration': info['duration']['nanoseconds'] / 1e9}

    def delete_recording(self, name):
        with self._lock:
            shutil.rmtree(self.recording_dir(name))
