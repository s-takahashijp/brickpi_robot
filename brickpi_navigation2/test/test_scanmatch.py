"""Finding the robot on a map from what its lidars see."""
import math

import numpy as np
import pytest

from brickpi_navigation2 import scanmatch
from brickpi_navigation2.mapimage import MapInfo

RES = 0.03


def room(mirror=False, plain=False):
    """A room of 6 m x 4.5 m with its lower-left corner at (-3, -2). Unless `plain` (four bare walls) it is
    L-shaped and furnished, so that no two places in it look alike."""
    grid = np.full((190, 240), -1, dtype=np.int8)
    grid[20:170, 20:220] = 0
    grid[18:20, 18:222] = grid[170:172, 18:222] = 100
    grid[18:172, 18:20] = grid[18:172, 220:222] = 100
    if not plain:
        grid[112:170, 152:220] = -1         # the corner that makes it an L ...
        grid[110:112, 150:222] = grid[110:172, 150:152] = 100       # ... behind these two walls
        grid[20:70, 90:92] = 100            # a wall into the room
        grid[30:46, 30:52] = 100            # a cupboard
        grid[60:66, 180:186] = 100          # a pillar
        grid[100:104, 20:60] = 100          # a shelf on the left wall
        grid[150:170, 60:64] = 100          # a screen at the top wall
    return (grid[:, ::-1] if mirror else grid), MapInfo(240, 190, RES, -3.6, -2.6)


def see(grid, info, pose, seed=1, beams=720):
    """Lidar points in the robot's frame for a robot at `pose` (one lidar all round, 5 mm of noise)."""
    rng = np.random.default_rng(seed)
    angles = np.linspace(-math.pi, math.pi, beams, endpoint=False)
    ranges = np.arange(0.05, 8.0, RES / 2)
    x = pose[0] + np.cos(angles + pose[2])[:, None] * ranges[None, :]
    y = pose[1] + np.sin(angles + pose[2])[:, None] * ranges[None, :]
    col = np.floor((x - info.origin_x) / RES).astype(int)
    row = np.floor((y - info.origin_y) / RES).astype(int)
    inside = (col >= 0) & (col < grid.shape[1]) & (row >= 0) & (row < grid.shape[0])
    hit = np.zeros(x.shape, dtype=bool)
    hit[inside] = grid[row[inside], col[inside]] == 100
    seen = hit.any(axis=1)
    r = ranges[hit.argmax(axis=1)][seen] + rng.normal(0.0, 0.005, int(seen.sum()))
    return np.stack([r * np.cos(angles[seen]), r * np.sin(angles[seen])], 1)


def off(pose, truth):
    return (math.hypot(pose[0] - truth[0], pose[1] - truth[1]),
            abs(math.degrees(scanmatch.angle_diff(pose[2], truth[2]))))


TRUTH = (0.80, -0.40, math.radians(40))


@pytest.fixture(scope='module')
def home():
    grid, info = room()
    return scanmatch.ScanMatcher(grid, info), see(grid, info, TRUTH)


def test_thin_keeps_one_point_per_square_and_drops_far_ones():
    points = np.array([[1.00, 1.00], [1.01, 1.01], [1.30, 1.00], [7.0, 0.0], [1.005, 1.002]])
    assert scanmatch.thin(points).tolist() == [[1.00, 1.00], [1.30, 1.00]]
    assert len(scanmatch.thin(np.zeros((0, 2)))) == 0


def test_score_is_high_where_the_robot_is_and_low_elsewhere(home):
    matcher, points = home
    points = scanmatch.thin(points)
    assert matcher.score(TRUTH, points) > 0.9
    assert matcher.score((TRUTH[0] + 0.3, TRUTH[1], TRUTH[2]), points) < 0.55
    assert matcher.score((TRUTH[0], TRUTH[1], TRUTH[2] + math.radians(30)), points) < 0.3
    assert matcher.score(TRUTH, points[:10]) == 0.0         # too few points say nothing


def test_refine_finds_the_exact_place_from_a_rough_one(home):
    matcher, points = home
    pose, score = matcher.refine((TRUTH[0] + 0.20, TRUTH[1] - 0.15, TRUTH[2] + math.radians(12)),
                                 scanmatch.thin(points))
    assert off(pose, TRUTH) == pytest.approx((0.0, 0.0), abs=0.02) and off(pose, TRUTH)[1] < 0.6
    assert score > 0.9


def test_search_finds_the_robot_anywhere_and_ranks_other_places_clearly_lower(home):
    matcher, points = home
    found = matcher.search(scanmatch.thin(points))
    (pose, score), others = found[0], found[1:]
    assert off(pose, TRUTH)[0] < 0.03 and off(pose, TRUTH)[1] < 1.0 and score > 0.9
    assert others and all(score > scanmatch.CLEARLY * other for _, other in others)
    assert all(not scanmatch.same_place(pose, other) for other, _ in others)


def test_search_around_a_pose_looks_only_there(home):
    matcher, points = home
    points = scanmatch.thin(points)
    away = (-1.5, 1.0, math.radians(-120))
    found = matcher.search(points, around=(away, 0.6, math.radians(60)))
    assert found and all(scanmatch.within(pose, away, 0.6, math.radians(60)) for pose, _ in found)
    assert found[0][1] < 0.6                                # nothing there fits
    near = matcher.search(points, around=((TRUTH[0] - 0.4, TRUTH[1] + 0.3, TRUTH[2] + 0.8), 0.6, math.radians(60)))
    assert off(near[0][0], TRUTH)[0] < 0.03


def test_locate_without_a_guess(home):
    matcher, points = home
    fix = scanmatch.locate(matcher, points)
    assert fix.sure and not fix.agrees and off(fix.pose, TRUTH)[0] < 0.03 and off(fix.pose, TRUTH)[1] < 1.0


def test_locate_keeps_a_right_guess_and_replaces_a_wrong_one(home):
    matcher, points = home
    right = scanmatch.locate(matcher, points, (TRUTH[0] + 0.1, TRUTH[1] + 0.1, TRUTH[2] - 0.1))
    assert right.sure and right.agrees and off(right.pose, TRUTH)[0] < 0.03
    wrong = scanmatch.locate(matcher, points, (-1.5, 1.0, 2.0))
    assert wrong.sure and not wrong.agrees and off(wrong.pose, TRUTH)[0] < 0.03


def test_a_guess_at_the_edge_of_what_is_looked_at_is_settled_all_the_way(home):
    matcher, points = home          # a look 20 degrees to either side ends 0.5 degrees short of this one
    guess = (TRUTH[0] + 0.19, TRUTH[1] - 0.23, TRUTH[2] - math.radians(23))
    for fix in (scanmatch.locate(matcher, points, guess), scanmatch.check(matcher, points, guess)):
        assert fix.sure and fix.score > 0.96 and off(fix.pose, TRUTH)[0] < 0.005 and off(fix.pose, TRUTH)[1] < 0.2


def test_a_place_the_user_points_at_is_settled_by_the_lidars_or_contradicted(home):
    matcher, points = home
    rough = (TRUTH[0] + 0.40, TRUTH[1] - 0.35, TRUTH[2] + math.radians(50))
    assert not scanmatch.locate(matcher, points, rough).agrees                  # too far for a remembered pose
    fix = scanmatch.locate(matcher, points, rough, 0.6, math.radians(60))
    assert fix.agrees and off(fix.pose, TRUTH)[0] < 0.03 and off(fix.pose, TRUTH)[1] < 1.0
    backwards = scanmatch.locate(matcher, points, (TRUTH[0], TRUTH[1], TRUTH[2] + math.pi), 0.6, math.radians(60))
    assert not backwards.agrees
    elsewhere = scanmatch.locate(matcher, points, (-2.0, 1.2, 0.0), 0.6, math.radians(60))
    assert not elsewhere.agrees and elsewhere.sure                              # the lidars know better


def test_a_room_that_looks_the_same_from_two_places():
    grid, info = room(plain=True)                           # four bare walls: the same after half a turn
    matcher = scanmatch.ScanMatcher(grid, info)
    truth = (0.6, 0.15, math.radians(20))
    twin = (-0.6, 0.35, math.radians(200))                  # the same view from the other half of the room
    points = see(grid, info, truth)
    alone = scanmatch.locate(matcher, points)
    assert not alone.sure                                   # two places fit: the lidars cannot decide
    remembered = scanmatch.locate(matcher, points, (truth[0] + 0.05, truth[1], truth[2]))
    assert remembered.sure and remembered.agrees and off(remembered.pose, truth)[0] < 0.03
    other = scanmatch.locate(matcher, points, twin)         # ... nor contradict the other one
    assert other.agrees and off(other.pose, twin)[0] < 0.05


def test_a_room_that_is_not_the_map(home):
    matcher, _ = home
    grid, info = room(mirror=True)
    points = see(grid, info, (-0.8, -0.4, math.radians(140)))
    assert not scanmatch.locate(matcher, points).sure
    fix = scanmatch.locate(matcher, points, TRUTH)
    assert not fix.sure


def test_no_points_say_nothing(home):
    matcher, _ = home
    assert matcher.search(np.zeros((0, 2))) == []
    alone = scanmatch.locate(matcher, np.zeros((0, 2)))
    assert not alone.sure and not alone.agrees
    told = scanmatch.locate(matcher, np.zeros((0, 2)), TRUTH)
    assert told.agrees and not told.sure and told.pose == pytest.approx(TRUTH)   # nothing against the guess


def test_check_is_quick_where_the_robot_is_and_finds_it_when_it_was_carried(home):
    matcher, points = home
    here = scanmatch.check(matcher, points, (TRUTH[0] + 0.04, TRUTH[1] - 0.03, TRUTH[2] + 0.03))
    assert here.sure and here.agrees and off(here.pose, TRUTH)[0] < 0.03
    carried = scanmatch.check(matcher, points, (-1.5, 1.0, 2.0))
    assert carried.sure and not carried.agrees and off(carried.pose, TRUTH)[0] < 0.03
