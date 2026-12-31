"""Occupancy grids as numpy arrays, PNG for the screen, and map files (ROS map_server format).

A grid is an int8 array [row, col] with row 0 at the bottom (smallest y), as in nav_msgs/OccupancyGrid:
-1 unknown, 0 free .. 100 occupied. Images are stored top row first.
"""
import os
import struct
import zlib
from dataclasses import dataclass

import numpy as np
import yaml

FREE, OCCUPIED, UNKNOWN = 254, 0, 205      # grey values on screen and in map files
OCCUPIED_THRESH, FREE_THRESH = 0.65, 0.25  # as nav2_map_server's defaults
# In map.yaml the free threshold must lie below the grey of UNKNOWN (1 - 205/255 = 0.196), or
# nav2_map_server reads every unknown cell as free (checked with Jazzy on 2026-12-30).
YAML_FREE_THRESH = 0.196


@dataclass
class MapInfo:
    """Size and placement of a grid: (origin_x, origin_y) is the lower-left corner of cell [0, 0]."""

    width: int
    height: int
    resolution: float
    origin_x: float
    origin_y: float


def grid_from_msg(msg):
    """(grid, MapInfo) from a nav_msgs/OccupancyGrid."""
    info = msg.info
    grid = np.asarray(msg.data, dtype=np.int8).reshape(info.height, info.width)
    # the message carries 32-bit floats: 0.03 arrives as 0.029999999329447746
    return grid, MapInfo(info.width, info.height, round(info.resolution, 6),
                         round(info.origin.position.x, 6), round(info.origin.position.y, 6))


def trinary(grid):
    """Decide every cell: 100 where probably occupied, 0 where probably free, -1 otherwise."""
    out = np.full(grid.shape, -1, dtype=np.int8)
    out[(grid >= 0) & (grid <= FREE_THRESH * 100)] = 0
    out[grid >= OCCUPIED_THRESH * 100] = 100
    return out


def grey_image(grid):
    """uint8 image, top row first: darker = more likely occupied, UNKNOWN where not seen."""
    known = grid >= 0
    grey = np.full(grid.shape, UNKNOWN, dtype=np.uint8)
    grey[known] = np.rint(FREE - grid[known].astype(np.float32) * (FREE / 100.0)).astype(np.uint8)
    return grey[::-1]


def grid_from_grey(image):
    """Inverse of grey_image for map files (trinary values only)."""
    grid = np.full(image.shape, -1, dtype=np.int8)
    grid[image >= FREE] = 0
    grid[image == OCCUPIED] = 100
    return grid[::-1].copy()


def png_encode(image):
    """8-bit greyscale PNG of a uint8 array [row, col]."""
    image = np.ascontiguousarray(image, dtype=np.uint8)
    height, width = image.shape

    def chunk(kind, data):
        return struct.pack('>I', len(data)) + kind + data + struct.pack('>I', zlib.crc32(kind + data))

    rows = np.zeros((height, width + 1), dtype=np.uint8)   # filter byte 0 before every row
    rows[:, 1:] = image
    return (b'\x89PNG\r\n\x1a\n'
            + chunk(b'IHDR', struct.pack('>IIBBBBB', width, height, 8, 0, 0, 0, 0))
            + chunk(b'IDAT', zlib.compress(rows.tobytes(), 6))
            + chunk(b'IEND', b''))


def thumbnail(image, max_side=96):
    """Smaller image for lists: walls must survive, so each block takes its darkest pixel."""
    step = max(1, -(-max(image.shape) // max_side))
    h, w = (image.shape[0] // step) * step, (image.shape[1] // step) * step
    if h == 0 or w == 0:
        return image
    return image[:h, :w].reshape(h // step, step, w // step, step).min(axis=(1, 3))


def crop_to_known(grid, info, margin=5):
    """Cut away the unknown border, keeping `margin` cells around what was seen."""
    rows, cols = np.where(grid >= 0)
    if rows.size == 0:
        return grid, info
    r0, r1 = max(rows.min() - margin, 0), min(rows.max() + margin + 1, grid.shape[0])
    c0, c1 = max(cols.min() - margin, 0), min(cols.max() + margin + 1, grid.shape[1])
    return grid[r0:r1, c0:c1].copy(), MapInfo(
        int(c1 - c0), int(r1 - r0), info.resolution,
        info.origin_x + c0 * info.resolution, info.origin_y + r0 * info.resolution)


def clearance(grid, info, x, y, limit=0.6):
    """Distance from (x, y) to the nearest occupied cell, `limit` at most; None outside the known map."""
    res = info.resolution
    col, row = int(np.floor((x - info.origin_x) / res)), int(np.floor((y - info.origin_y) / res))
    if not (0 <= row < grid.shape[0] and 0 <= col < grid.shape[1]) or grid[row, col] < 0:
        return None
    n = int(np.ceil(limit / res))
    r0, c0 = max(row - n, 0), max(col - n, 0)
    rows, cols = np.nonzero(grid[r0:row + n + 1, c0:col + n + 1] >= OCCUPIED_THRESH * 100)
    if rows.size == 0:
        return limit
    dx = np.abs(info.origin_x + (cols + c0 + 0.5) * res - x) - res / 2      # to the edge of the cell
    dy = np.abs(info.origin_y + (rows + r0 + 0.5) * res - y) - res / 2
    return float(min(limit, np.hypot(np.maximum(dx, 0.0), np.maximum(dy, 0.0)).min()))


def room(costs, resolution, origin_x, origin_y, x, y, limit, shut=253):
    """How far a path can get from (x, y) on a planner's map of costs: the distance to the farthest cell
    it reaches, `limit` at most; None outside the map. Cells of `shut` and above are closed (253 too near
    something, 254 something in it, 255 unknown), the cell of (x, y) itself counts as open - the planner
    frees it - and a step goes to one of the four cells next to a cell, as the planner's do."""
    rows, cols = costs.shape
    col, row = int(np.floor((x - origin_x) / resolution)), int(np.floor((y - origin_y) / resolution))
    if not (0 <= row < rows and 0 <= col < cols):
        return None
    seen, todo, far = {(row, col)}, [(row, col)], 0.0
    while todo:
        r, c = todo.pop()
        for cell in ((r + 1, c), (r - 1, c), (r, c + 1), (r, c - 1)):
            if cell in seen or not (0 <= cell[0] < rows and 0 <= cell[1] < cols) or costs[cell] >= shut:
                continue
            away = float(np.hypot(cell[0] - row, cell[1] - col)) * resolution
            if away >= limit:
                return limit
            seen.add(cell)
            todo.append(cell)
            far = max(far, away)
    return far


def fill_rectangle(grid, info, corners, value=100):
    """Set every cell whose centre lies inside the convex polygon `corners` [(x, y), ...]."""
    xs = [p[0] for p in corners]
    ys = [p[1] for p in corners]
    res = info.resolution
    c0 = max(int((min(xs) - info.origin_x) / res) - 1, 0)
    c1 = min(int((max(xs) - info.origin_x) / res) + 2, info.width)
    r0 = max(int((min(ys) - info.origin_y) / res) - 1, 0)
    r1 = min(int((max(ys) - info.origin_y) / res) + 2, info.height)
    if c0 >= c1 or r0 >= r1:
        return
    x = info.origin_x + (np.arange(c0, c1) + 0.5) * res
    y = info.origin_y + (np.arange(r0, r1) + 0.5) * res
    gx, gy = np.meshgrid(x, y)
    inside_ccw = np.ones(gx.shape, dtype=bool)
    inside_cw = np.ones(gx.shape, dtype=bool)
    for (x0, y0), (x1, y1) in zip(corners, corners[1:] + corners[:1]):
        cross = (x1 - x0) * (gy - y0) - (y1 - y0) * (gx - x0)
        inside_ccw &= cross >= 0
        inside_cw &= cross <= 0
    grid[r0:r1, c0:c1][inside_ccw | inside_cw] = value


def save_map(directory, grid, info):
    """Write map.pgm + map.yaml (nav2_map_server format) from a trinary grid."""
    image = np.full(grid.shape, UNKNOWN, dtype=np.uint8)
    image[grid == 0] = FREE
    image[grid == 100] = OCCUPIED
    image = image[::-1]
    with open(os.path.join(directory, 'map.pgm'), 'wb') as f:
        f.write(b'P5\n%d %d\n255\n' % (info.width, info.height) + image.tobytes())
    with open(os.path.join(directory, 'map.yaml'), 'w') as f:
        yaml.safe_dump({
            'image': 'map.pgm', 'mode': 'trinary', 'resolution': float(info.resolution),
            'origin': [float(info.origin_x), float(info.origin_y), 0.0], 'negate': 0,
            'occupied_thresh': OCCUPIED_THRESH, 'free_thresh': YAML_FREE_THRESH}, f)


def load_map(directory):
    """(grid, MapInfo) from map.yaml + its P5 PGM."""
    with open(os.path.join(directory, 'map.yaml')) as f:
        meta = yaml.safe_load(f)
    with open(os.path.join(directory, meta['image']), 'rb') as f:
        raw = f.read()
    # header: magic, width, height, maxval separated by whitespace; '#' comments allowed
    tokens, pos = [], 0
    while len(tokens) < 4:
        while raw[pos:pos + 1].isspace():
            pos += 1
        if raw[pos:pos + 1] == b'#':
            pos = raw.index(b'\n', pos) + 1
            continue
        end = pos
        while not raw[end:end + 1].isspace():
            end += 1
        tokens.append(raw[pos:end])
        pos = end
    if tokens[0] != b'P5' or int(tokens[3]) != 255:
        raise ValueError('map image must be an 8-bit binary PGM')
    width, height = int(tokens[1]), int(tokens[2])
    image = np.frombuffer(raw, dtype=np.uint8, count=width * height, offset=pos + 1).reshape(height, width)
    return grid_from_grey(image), MapInfo(width, height, float(meta['resolution']),
                                          float(meta['origin'][0]), float(meta['origin'][1]))
