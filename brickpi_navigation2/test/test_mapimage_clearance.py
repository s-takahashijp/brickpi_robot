"""Distance to the nearest wall, used to say why a place cannot be reached."""
import numpy as np
import pytest

from brickpi_navigation2.mapimage import MapInfo, clearance, room


def test_clearance():
    grid = np.zeros((100, 100), dtype=np.int8)
    info = MapInfo(100, 100, 0.05, -1.0, -2.0)          # x -1 .. 4, y -2 .. 3
    grid[40, 60] = 100                                  # the cell x 2.00 .. 2.05, y 0.00 .. 0.05
    grid[:, 90:] = -1
    assert clearance(grid, info, 2.025, 0.025) == 0.0                   # inside it
    assert clearance(grid, info, 1.80, 0.02) == pytest.approx(0.20)     # 20 cm left of its edge
    assert clearance(grid, info, 2.35, 0.35) == pytest.approx(0.3 * 2 ** 0.5)   # diagonal, to its corner
    assert clearance(grid, info, 0.0, 0.0) == 0.6                       # nothing within the limit
    assert clearance(grid, info, 0.0, 0.0, limit=3.0) == pytest.approx(2.0)
    assert clearance(grid, info, 3.7, 0.0) is None                      # unknown
    assert clearance(grid, info, -1.2, 0.0) is None and clearance(grid, info, 0.0, 3.2) is None    # off the map
    grid[41, 60] = 60                                   # below the occupied threshold: not a wall
    assert clearance(grid, info, 2.025, 0.30) == pytest.approx(0.25)


def test_room_is_how_far_a_path_can_get_on_the_planners_map():
    costs = np.zeros((100, 100), dtype=np.uint8)
    at = (0.03, -1.5, -1.5, 0.0, 0.0)                    # 3 cm cells; the point asked about is the cell (50, 50)
    assert room(costs, *at, 0.15) == 0.15       # open floor: as far as was asked
    costs[40:61, 40:61] = 253                            # too near something on every side
    assert room(costs, *at, 0.15) == 0.0        # the cell itself counts as open, it leads nowhere
    costs[49:52, 49:52] = 0
    assert room(costs, *at, 0.15) == pytest.approx(0.03 * 2 ** 0.5)       # a pocket of three by three cells
    costs[50, 50:56] = 0
    assert room(costs, *at, 0.15) == 0.15       # a corridor one cell wide is a way out
    costs[50, 53] = 255                                  # unknown floor is closed to the planner, like a wall
    assert room(costs, *at, 0.15) == pytest.approx(0.06)
    costs[:] = 254
    for i in range(50, 60):
        costs[i, i] = 0                                  # open cells that touch only at their corners
    assert room(costs, *at, 0.15) == 0.0                 # no step from corner to corner
    assert room(costs, 0.03, -1.5, -1.5, 9.0, 0.0, 0.15) is None          # not on this map
    assert room(costs[:51, :51], *at, 0.15) is not None                   # the last cell of a map is on it
