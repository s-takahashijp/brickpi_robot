"""Where on a saved map is the robot?  Fits what the lidars see now to the walls of the map.

AMCL follows a position it was given once; it cannot find one, and with a wrong start it never
recovers. The server uses this module to find the robot when navigation starts, to check a position
the user points at, and to check the position again before a trip.

Everything works on lidar points in the robot's frame (N x 2, metres) and poses (x, y, yaw) on the map.
"""
import math
from dataclasses import dataclass

import numpy as np

from .mapimage import FREE_THRESH, OCCUPIED_THRESH

SIGMA = 0.05                # m: how far a point may lie from a wall of the map and still count
MAX_RANGE = 6.0             # m: points further away are left out (a heading error moves them too much)
VOXEL = 0.04                # m: one point per square of this size, so that near things do not outvote far walls
MIN_POINTS = 40             # fewer points than this say nothing

# Decisions. Measured on the map of 2026-12-30 (score 0.61 for the real robot at its true place, 0.44 at
# the best wrong one; in 600 simulated scans of that room with things added and taken away the true
# place scored 0.54 .. 0.96, and in 200 scans of a room that is not on the map the best "fit" scored
# 0.70 at most and beat the next best place by a factor of 1.23 at most).
GOOD = 0.50                 # a fit with at least this score is believable without anybody's word for it ...
CLEARLY = 1.30              # ... as the only place when it beats every other place by this factor
AS_GOOD = 0.90              # the guess is not contradicted while it fits this fraction as well as the best place
FLOOR = 0.30                # when not even the best place reaches this, the lidars cannot tell where the robot is
SAME_PLACE = (0.30, math.radians(20))    # poses closer than this are one and the same candidate
SETTLE = (0.15, math.radians(10))        # a fit is settled within this of where it was found or believed to be


def thin(points, voxel=VOXEL, max_range=MAX_RANGE):
    """One point per `voxel` square, none beyond `max_range`."""
    points = np.asarray(points, dtype=np.float64).reshape(-1, 2)
    points = points[np.hypot(points[:, 0], points[:, 1]) <= max_range]
    if not len(points):
        return points
    _, first = np.unique(np.floor(points / voxel).astype(np.int64), axis=0, return_index=True)
    return points[np.sort(first)]


def angle_diff(a, b):
    return (a - b + math.pi) % (2 * math.pi) - math.pi


def same_place(a, b, within=SAME_PLACE):
    return math.hypot(a[0] - b[0], a[1] - b[1]) <= within[0] and abs(angle_diff(a[2], b[2])) <= within[1]


def within(pose, other, reach, turn):
    return math.hypot(pose[0] - other[0], pose[1] - other[1]) <= reach and abs(angle_diff(pose[2], other[2])) <= turn


def _fast_size(n):
    """The next size >= n whose only prime factors are 2, 3 and 5 (quick for the FFT)."""
    while True:
        m = n
        for p in (2, 3, 5):
            while m % p == 0:
                m //= p
        if m == 1:
            return n
        n += 1


def _wall_field(occupied, res, sigma):
    """1 on a wall cell, falling off with the distance to the nearest one (0 beyond 3 sigma)."""
    n = int(math.ceil(3 * sigma / res))
    h, w = occupied.shape
    padded = np.zeros((h + 2 * n, w + 2 * n), dtype=np.float32)
    padded[n:n + h, n:n + w] = occupied
    field = np.zeros((h, w), dtype=np.float32)
    for dy in range(-n, n + 1):
        for dx in range(-n, n + 1):
            d = math.hypot(dx, dy) * res
            if d <= 3 * sigma:
                np.maximum(field, math.exp(-0.5 * (d / sigma) ** 2) * padded[n + dy:n + dy + h, n + dx:n + dx + w],
                           out=field)
    return field


def _pool(a, how):
    """Halve the resolution: every 2 x 2 block becomes one cell."""
    h, w = a.shape
    padded = np.zeros((h + h % 2, w + w % 2), dtype=a.dtype)
    padded[:h, :w] = a
    return how(how(padded.reshape(padded.shape[0] // 2, 2, padded.shape[1] // 2, 2), axis=3), axis=1)


@dataclass
class Fix:
    """Answer of locate()."""

    pose: tuple             # the best pose; the guess itself when nothing better is known
    score: float            # how well the points fit there, 0 .. 1
    sure: bool              # the lidars alone say so: it fits well and, unless it is the guess, nowhere else nearly
    agrees: bool            # the pose is at the guess, and nothing speaks against the guess


class ScanMatcher:
    """The walls of one map, prepared for fitting lidar points to them."""

    def __init__(self, grid, info, sigma=SIGMA):
        self.res, self.ox, self.oy = info.resolution, info.origin_x, info.origin_y
        self.free = (grid >= 0) & (grid <= FREE_THRESH * 100)
        self.field = _wall_field(grid >= OCCUPIED_THRESH * 100, self.res, sigma)
        self._coarse = None

    # ------------------------------------------------------------------ one pose
    def _values(self, x, y):
        """Field values at map points (any shape); 0 outside the map."""
        col = np.floor((x - self.ox) / self.res).astype(np.int64)
        row = np.floor((y - self.oy) / self.res).astype(np.int64)
        h, w = self.field.shape
        inside = (col >= 0) & (col < w) & (row >= 0) & (row < h)
        out = np.zeros(np.shape(x), dtype=np.float32)
        out[inside] = self.field[row[inside], col[inside]]
        return out

    def score(self, pose, points):
        """How well the points fit the walls with the robot at `pose`: 0 (not at all) .. 1 (every point on a wall)."""
        if len(points) < MIN_POINTS:
            return 0.0
        c, s = math.cos(pose[2]), math.sin(pose[2])
        return float(self._values(pose[0] + c * points[:, 0] - s * points[:, 1],
                                  pose[1] + s * points[:, 0] + c * points[:, 1]).mean())

    def is_free(self, x, y):
        col, row = int(math.floor((x - self.ox) / self.res)), int(math.floor((y - self.oy) / self.res))
        return 0 <= row < self.free.shape[0] and 0 <= col < self.free.shape[1] and bool(self.free[row, col])

    # ------------------------------------------------------------------ near a pose
    def _best_near(self, pose, points, reach, step, turn, turn_step):
        offsets = np.arange(-reach, reach + 1e-9, step)
        dx, dy = (a.ravel() for a in np.meshgrid(offsets, offsets))
        best = (self.score(pose, points), tuple(pose))
        for dyaw in np.arange(-turn, turn + 1e-9, turn_step):
            yaw = pose[2] + dyaw
            c, s = math.cos(yaw), math.sin(yaw)
            px = pose[0] + c * points[:, 0] - s * points[:, 1]
            py = pose[1] + s * points[:, 0] + c * points[:, 1]
            scores = self._values(px[None, :] + dx[:, None], py[None, :] + dy[:, None]).mean(axis=1)
            k = int(np.argmax(scores))
            if scores[k] > best[0]:
                best = (float(scores[k]), (pose[0] + dx[k], pose[1] + dy[k], yaw))
        return best

    def refine(self, pose, points, reach=0.30, turn=math.radians(20)):
        """(pose, score) of the best fit within `reach` metres and `turn` radians of `pose`."""
        pose = tuple(float(v) for v in pose)
        if len(points) < MIN_POINTS:
            return pose, 0.0
        score, best = self._best_near(pose, points, reach, self.res, turn, math.radians(2))
        score, best = self._best_near(best, points, self.res, 0.01, math.radians(2), math.radians(0.5))
        score, best = self._best_near(best, points, 0.01, 0.005, math.radians(0.5), math.radians(0.125))
        return (best[0], best[1], math.atan2(math.sin(best[2]), math.cos(best[2]))), score

    # ------------------------------------------------------------------ anywhere on the map
    def search(self, points, step=math.radians(3), keep=4, around=None):
        """The best fits anywhere on the free part of the map: [(pose, score), ...], best first.
        With around=(pose, reach, turn) only places within `reach` metres and `turn` radians of `pose`.

        For every heading the picture of the turned points is slid over the walls (one FFT per heading,
        at half the map's resolution); the best places are then fitted at full resolution. Candidates
        closer than SAME_PLACE to a better one are dropped, so the second entry is the best *other* place.
        """
        if len(points) < MIN_POINTS:
            return []
        if self._coarse is None:
            field, free = _pool(self.field, np.max), _pool(self.free, np.max)
            reach = int(math.ceil(MAX_RANGE / (2 * self.res))) + 2
            size = (_fast_size(field.shape[0] + reach), _fast_size(field.shape[1] + reach))
            self._coarse = (field.shape, free, size, np.fft.rfft2(field, size))
        (h, w), free, size, spectrum = self._coarse
        res = 2 * self.res
        if around is not None:
            (x0, y0, yaw0), reach, turn = around
            rows, cols = np.mgrid[0:h, 0:w]
            x, y = self.ox + (cols + 0.5) * res, self.oy + (rows + 0.5) * res
            free = free & (np.hypot(x - x0, y - y0) <= reach + res)
        cut = int(math.ceil(SAME_PLACE[0] / res))
        rough = []
        for k in range(int(round(2 * math.pi / step))):
            yaw = -math.pi + k * step
            if around is not None and abs(angle_diff(yaw, yaw0)) > turn + step:
                continue
            c, s = math.cos(yaw), math.sin(yaw)
            col = np.rint((c * points[:, 0] - s * points[:, 1]) / res).astype(np.int64)
            row = np.rint((s * points[:, 0] + c * points[:, 1]) / res).astype(np.int64)
            picture = np.zeros(size, dtype=np.float32)
            np.add.at(picture, (row % size[0], col % size[1]), 1.0)
            fit = np.fft.irfft2(spectrum * np.conj(np.fft.rfft2(picture)), size)[:h, :w] / len(points)
            fit[~free] = 0.0
            for _ in range(2):                      # the best place of this heading and the best one away from it
                row0, col0 = np.unravel_index(int(np.argmax(fit)), fit.shape)
                if fit[row0, col0] <= 0.0:
                    break
                rough.append((float(fit[row0, col0]),
                              (self.ox + (col0 + 0.5) * res, self.oy + (row0 + 0.5) * res, yaw)))
                fit[max(row0 - cut, 0):row0 + cut + 1, max(col0 - cut, 0):col0 + cut + 1] = 0.0
        rough.sort(reverse=True)
        picked = []
        for _, pose in rough:
            if not any(same_place(pose, other) for other in picked):
                picked.append(pose)
                if len(picked) == 3 * keep:
                    break
        fits = []
        for pose in picked:                         # the rough order is not the final one: fit them all
            fine, score = self.refine(pose, points, reach=res, turn=step)
            if around is not None and not within(fine, around[0], around[1], around[2]):
                continue
            if self.is_free(fine[0], fine[1]) and not any(same_place(fine, other) for other, _ in fits):
                fits.append((fine, score))
        fits.sort(key=lambda f: -f[1])
        kept = []
        for fine, score in fits:
            if not any(same_place(fine, other) for other, _ in kept):
                kept.append((fine, score))
        return kept[:keep]


def locate(matcher, points, guess=None, reach=SAME_PLACE[0], turn=SAME_PLACE[1]):
    """Find the robot on the map from its lidar points; `guess` is where it is believed to be, give or
    take `reach` metres and `turn` radians.

    The guess is kept while the points fit there about as well as anywhere: a room can look the same
    from two places, and then the lidars have nothing to say against it. Another place is taken only
    when the points fit it well and clearly better than every other place.
    """
    points = thin(points)
    found = matcher.search(points)
    best = found[0] if found else None
    near = None
    if guess is not None:
        guess = tuple(float(v) for v in guess)
        near = matcher.refine(guess, points, min(reach, SAME_PLACE[0]), min(turn, SAME_PLACE[1]))
        if reach > SAME_PLACE[0] or turn > SAME_PLACE[1]:       # a rough guess: look further around it
            wide = matcher.search(points, keep=1, around=(guess, reach, turn))
            if wide and wide[0][1] > near[1]:
                near = wide[0]
        if near[1] >= FLOOR:        # the look around the guess may have ended at its edge: settle from there
            near = max(near, matcher.refine(near[0], points, *SETTLE), key=lambda fit: fit[1])
        if best and same_place(best[0], near[0]) and best[1] > near[1] and within(best[0], guess, reach, turn):
            near = best                                         # the same place, fitted better
        if best is None or best[1] < FLOOR or near[1] >= AS_GOOD * best[1]:
            if near[1] < FLOOR:                                 # no fit worth the name: leave the guess as it is
                near = (guess, near[1])
            return Fix(near[0], near[1], sure=near[1] >= GOOD, agrees=True)
    if best and best[1] >= GOOD:
        others = [score for _, score in found[1:]]
        if near and not same_place(near[0], best[0]):
            others.append(near[1])
        if all(best[1] >= CLEARLY * other for other in others):
            return Fix(best[0], best[1], sure=True, agrees=False)
    if guess is not None:
        return Fix(guess, matcher.score(guess, points), sure=False, agrees=False)
    return Fix(best[0] if best else (0.0, 0.0, 0.0), best[1] if best else 0.0, sure=False, agrees=False)


def check(matcher, points, pose):
    """Is the robot where `pose` says?  Quick when it plainly is; otherwise locate() with `pose` as the guess."""
    fine, score = matcher.refine(pose, thin(points), *SETTLE)
    if score >= GOOD:
        return Fix(fine, score, sure=True, agrees=True)
    return locate(matcher, points, pose)
