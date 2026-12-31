#!/usr/bin/env python3
"""Generate meshes/cables.obj: tubes along Catmull-Rom splines through waypoints (base_link frame, m).

Edit WAYPOINTS to match the real routing, then run:  python3 scripts/make_cables.py
"""
import os, numpy as np, trimesh
from shapely.geometry import Point

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', 'meshes')

# name: (radius_m, material, [waypoints])
# Key positions (base_link frame):
#   NXT motor RJ12 ports      : (-0.093, +/-0.048, 0.044)  (plug models in the Studio file)
#   UST cable boss ends       : front (-0.040, 0, 0.087), rear (-0.080, 0, 0.087)
#   BrickPi3 HAT (2F)         : centre (-0.060, 0.016, 0.126..0.158), motor ports on the +y edge
#   ELECOM hub (2F)           : centre (-0.060, -0.028, 0.126..0.142), ports on the -y side
#   RPi Ethernet jack         : +x short edge of the board, ~(-0.018, 0.000, 0.134)
#   Battery box (1F)          : (-0.060, 0, 0.074..0.106), 58 x 62 mm (4 cells x 2 tiers)
WAYPOINTS = {
    'nxt_left': (0.0025, 'nxt_black', [
        (-0.093, 0.048, 0.044), (-0.112, 0.056, 0.052), (-0.122, 0.054, 0.090),
        (-0.118, 0.050, 0.130), (-0.100, 0.046, 0.150), (-0.080, 0.046, 0.152)]),
    'nxt_right': (0.0025, 'nxt_black', [
        (-0.093, -0.048, 0.044), (-0.112, -0.056, 0.052), (-0.124, -0.050, 0.090),
        (-0.126, -0.020, 0.120), (-0.120, 0.030, 0.145), (-0.095, 0.046, 0.152)]),
    'eth_front_lidar': (0.0025, 'ethernet', [
        (-0.040, 0.000, 0.087), (-0.046, -0.030, 0.090), (-0.050, -0.056, 0.100),
        (-0.054, -0.060, 0.125), (-0.056, -0.050, 0.134)]),
    'eth_rear_lidar': (0.0025, 'ethernet', [
        (-0.080, 0.000, 0.087), (-0.076, -0.032, 0.090), (-0.070, -0.058, 0.100),
        (-0.066, -0.062, 0.125), (-0.064, -0.050, 0.134)]),
    'eth_hub_rpi': (0.0025, 'ethernet', [
        (-0.060, -0.049, 0.134), (-0.040, -0.052, 0.136), (-0.012, -0.030, 0.138),
        (-0.010, -0.005, 0.136), (-0.018, 0.000, 0.134)]),
    'power_battery_brickpi': (0.0018, 'power_red', [
        (-0.032, 0.010, 0.100), (-0.020, 0.030, 0.105), (-0.010, 0.050, 0.125),
        (-0.020, 0.050, 0.148), (-0.030, 0.046, 0.152)]),
}

MATERIALS = {
    'nxt_black': (0.08, 0.08, 0.08),
    'ethernet':  (0.25, 0.45, 0.80),
    'power_red': (0.80, 0.12, 0.10),
}


def catmull_rom(pts, n_per_seg=12):
    p = np.array(pts, float)
    p = np.vstack([p[0], p, p[-1]])
    out = []
    for i in range(1, len(p) - 2):
        p0, p1, p2, p3 = p[i - 1], p[i], p[i + 1], p[i + 2]
        for t in np.linspace(0, 1, n_per_seg, endpoint=False):
            out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t
                              + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3))
    out.append(p[-2])
    return np.array(out)


def tube(path, r):
    return trimesh.creation.sweep_polygon(Point(0, 0).buffer(r, resolution=4), path)


def main():
    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(OUT, 'cables.mtl'), 'w') as f:
        for name, rgb in MATERIALS.items():
            f.write(f'newmtl {name}\nKd {rgb[0]:.3f} {rgb[1]:.3f} {rgb[2]:.3f}\nKa 0.2 0.2 0.2\nKs 0.05 0.05 0.05\nNs 5\nd 1.0\n\n')
    with open(os.path.join(OUT, 'cables.obj'), 'w') as f:
        f.write('# cable tubes, base_link frame, metres (scripts/make_cables.py)\nmtllib cables.mtl\n')
        off = 0
        for name, (r, mat, wps) in WAYPOINTS.items():
            m = tube(catmull_rom(wps), r)
            f.write(f'o {name}\nusemtl {mat}\n')
            for v in m.vertices:
                f.write(f'v {v[0]:.6f} {v[1]:.6f} {v[2]:.6f}\n')
            for a, b, c in m.faces + 1 + off:
                f.write(f'f {a} {b} {c}\n')
            off += len(m.vertices)
            print(f'{name:24s} {len(m.faces):5d} tris, length {np.linalg.norm(np.diff(catmull_rom(wps), axis=0), axis=1).sum()*1000:.0f} mm')


if __name__ == '__main__':
    main()
