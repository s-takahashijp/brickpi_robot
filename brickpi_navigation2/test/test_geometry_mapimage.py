import io
import math

import numpy as np
import pytest
from PIL import Image

from brickpi_navigation2 import geometry, mapimage
from brickpi_navigation2.mapimage import MapInfo


def test_norm_angle_range_and_values():
    assert geometry.norm_angle(3 * math.pi) == pytest.approx(math.pi)
    assert geometry.norm_angle(-math.pi) == pytest.approx(math.pi)
    assert geometry.norm_angle(-0.5) == pytest.approx(-0.5)
    assert geometry.norm_angle(2 * math.pi + 0.25) == pytest.approx(0.25)


def test_rect_corners_rotated_quarter_turn():
    # size_x lies along yaw: facing +y, a 2 x 1 rectangle is 1 wide in x and 2 long in y
    corners = geometry.rect_corners(1.0, 2.0, math.pi / 2, 2.0, 1.0)
    xs, ys = [c[0] for c in corners], [c[1] for c in corners]
    assert min(xs) == pytest.approx(0.5) and max(xs) == pytest.approx(1.5)
    assert min(ys) == pytest.approx(1.0) and max(ys) == pytest.approx(3.0)


def test_default_approach_is_in_front_and_faces_the_furniture():
    x, y, yaw = geometry.default_approach(0.0, 0.0, math.pi / 2, 0.6, gap=0.35)
    assert (x, y) == pytest.approx((0.0, 0.65))
    assert yaw == pytest.approx(-math.pi / 2)       # looking back at the furniture


def test_compose_pose():
    assert geometry.compose((1.0, 1.0, math.pi / 2), (1.0, 0.0, 0.0)) == pytest.approx((1.0, 2.0, math.pi / 2))


def test_quaternion_round_trip():
    class Q:
        pass
    q = Q()
    q.x, q.y, q.z, q.w = geometry.quaternion_from_yaw(-2.5)
    assert geometry.yaw_from_quaternion(q) == pytest.approx(-2.5)


def test_grey_image_is_top_row_first_and_png_decodes_to_it():
    grid = np.array([[0, 100, -1],      # bottom row (smallest y)
                     [50, 0, 0]], dtype=np.int8)
    grey = mapimage.grey_image(grid)
    assert grey.tolist() == [[127, 254, 254], [254, 0, 205]]
    decoded = np.array(Image.open(io.BytesIO(mapimage.png_encode(grey))))
    assert decoded.dtype == np.uint8 and decoded.tolist() == grey.tolist()


def test_trinary_thresholds():
    grid = np.array([[-1, 0, 25, 26, 64, 65, 100]], dtype=np.int8)
    assert mapimage.trinary(grid).tolist() == [[-1, 0, 0, -1, -1, 100, 100]]


def test_crop_keeps_margin_and_moves_origin():
    grid = np.full((40, 50), -1, dtype=np.int8)
    grid[10:20, 30:35] = 0
    cropped, info = mapimage.crop_to_known(grid, MapInfo(50, 40, 0.1, -1.0, -2.0), margin=2)
    assert cropped.shape == (14, 9) and (info.width, info.height) == (9, 14)
    assert info.origin_x == pytest.approx(-1.0 + 28 * 0.1) and info.origin_y == pytest.approx(-2.0 + 8 * 0.1)
    assert (cropped[2:12, 2:7] == 0).all() and (cropped[:2] == -1).all()


def test_crop_of_empty_map_is_unchanged():
    grid = np.full((4, 4), -1, dtype=np.int8)
    info = MapInfo(4, 4, 0.1, 0.0, 0.0)
    assert mapimage.crop_to_known(grid, info)[1] == info


def test_fill_rectangle_axis_aligned_and_rotated():
    info = MapInfo(40, 40, 0.1, -2.0, -2.0)
    grid = np.zeros((40, 40), dtype=np.int8)
    mapimage.fill_rectangle(grid, info, geometry.rect_corners(0.0, 0.0, 0.0, 1.0, 0.4))
    rows, cols = np.where(grid == 100)
    # cell centres: x = -2 + (col + .5) * .1; a 1.0 x 0.4 rectangle covers 10 x 4 cells
    assert (cols.min(), cols.max(), rows.min(), rows.max()) == (15, 24, 18, 21)
    grid[:] = 0
    mapimage.fill_rectangle(grid, info, geometry.rect_corners(0.0, 0.0, math.pi / 2, 1.0, 0.4))
    rows, cols = np.where(grid == 100)
    assert (cols.min(), cols.max(), rows.min(), rows.max()) == (18, 21, 15, 24)
    grid[:] = 0
    mapimage.fill_rectangle(grid, info, geometry.rect_corners(0.0, 0.0, math.pi / 4, 1.0, 0.4))
    assert grid[20, 20] == 100 and grid[23, 23] == 100      # along the diagonal
    assert grid[23, 16] == 0 and grid[16, 23] == 0          # across it, beyond half the width


def test_fill_rectangle_partly_or_fully_outside():
    info = MapInfo(10, 10, 0.1, 0.0, 0.0)
    grid = np.zeros((10, 10), dtype=np.int8)
    mapimage.fill_rectangle(grid, info, geometry.rect_corners(0.0, 0.5, 0.0, 0.4, 0.2))
    assert grid[4:6, 0:2].all() and grid.sum() == 4 * 100
    mapimage.fill_rectangle(grid, info, geometry.rect_corners(5.0, 5.0, 0.0, 0.4, 0.2))
    assert grid.sum() == 4 * 100


def test_save_and_load_map_round_trip(tmp_path):
    grid = np.full((6, 8), -1, dtype=np.int8)
    grid[1:5, 1:7] = 0
    grid[1, 1:7] = 100
    info = MapInfo(8, 6, 0.03, -1.25, 0.5)
    mapimage.save_map(str(tmp_path), grid, info)
    loaded, loaded_info = mapimage.load_map(str(tmp_path))
    assert loaded.tolist() == grid.tolist() and loaded_info == info
    # the file is a standard map_server image: top row first, 254 free / 0 occupied / 205 unknown
    image = np.array(Image.open(tmp_path / 'map.pgm'))
    assert image[-2, 1] == 0 and image[0, 0] == 205 and image[2, 3] == 254


def test_thumbnail_keeps_walls():
    image = np.full((200, 300), 254, dtype=np.uint8)
    image[100, :] = 0                                   # a one-pixel wall
    small = mapimage.thumbnail(image, 96)
    assert max(small.shape) <= 96 and (small == 0).any()
