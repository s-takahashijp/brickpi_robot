#!/usr/bin/env python3
"""Convert a BrickLink Studio .io (LDraw inside) into per-link OBJ meshes for a URDF.

Usage: ldraw2mesh.py <model.io> <ldraw_library_dir> <out_dir>

- Resolves sub-parts from the .io's own CustomParts/ and embedded "0 FILE" sections,
  then from the Studio LDraw library (parts/, p/, LEGO/, UnOfficial/).
- Groups the top-level placements into links (see GROUPS below), converts LDU to metres
  (1 LDU = 0.4 mm) and the LDraw frame (Y down) to ROS (x fwd, y left, z up).
- Writes one OBJ + MTL per link, with one material per LDraw colour, plus a JSON with
  bounding boxes and the joint origins used.
"""
import json, os, re, sys, zipfile
import numpy as np

LDU = 0.0004

def rotm(v):
    return np.array(v, dtype=float).reshape(3, 3)

# ---------------------------------------------------------------- library
class Library:
    def __init__(self, lib_dir, extra):
        self.lib = lib_dir
        self.extra = extra          # name(lower) -> list of lines (embedded/custom)
        self.cache = {}
        self.missing = set()
        lowres = os.environ.get('LDRAW_LOWRES') == '1'
        self.dirs = ['parts', 'LEGO', os.path.join('UnOfficial', 'parts'), 'parts/s'] + \
                    (['p/8', 'p', os.path.join('UnOfficial', 'p')] if lowres
                     else ['p', os.path.join('UnOfficial', 'p'), 'p/48', 'p/8'])

    def lines(self, name):
        key = name.lower().replace('\\', '/')
        if key in self.cache:
            return self.cache[key]
        # library first (so the LOD choice applies), then the .io's own custom/embedded parts
        for d in self.dirs:
            p = os.path.join(self.lib, d, key)
            if os.path.isfile(p):
                with open(p, 'r', errors='replace') as f:
                    ls = [l.rstrip('\r\n') for l in f]
                self.cache[key] = ls
                return ls
        if key in self.extra:
            self.cache[key] = self.extra[key]
            return self.extra[key]
        self.missing.add(key)
        self.cache[key] = []
        return []

# ---------------------------------------------------------------- colours
def load_colors(path):
    cols = {}
    with open(path, 'r', errors='replace') as f:
        for l in f:
            m = re.match(r'0\s+!COLOUR\s+(\S+)\s+CODE\s+(\d+)\s+VALUE\s+#([0-9A-Fa-f]{6})(.*)', l)
            if m:
                name, code, hexv, rest = m.groups()
                rgb = tuple(int(hexv[i:i+2], 16) / 255 for i in (0, 2, 4))
                alpha = 1.0
                ma = re.search(r'ALPHA\s+(\d+)', rest)
                if ma:
                    alpha = int(ma.group(1)) / 255
                cols[int(code)] = (name, rgb, alpha)
    return cols

# ---------------------------------------------------------------- mesh building
class Builder:
    def __init__(self, lib):
        self.lib = lib
        self.tris = []      # list of (color, 3x3 vertices)

    def add_file(self, name, M, T, color, invert=False, depth=0):
        if depth > 40:
            return
        lines = self.lib.lines(name)
        det_neg = np.linalg.det(M) < 0
        inv = invert ^ det_neg
        invertnext = False
        for l in lines:
            s = l.split()
            if not s:
                continue
            t = s[0]
            if t == '0':
                if len(s) >= 3 and s[1] == 'BFC' and 'INVERTNEXT' in s[2:]:
                    invertnext = True
                continue
            if t == '1' and len(s) >= 15:
                c = int(s[1]); c = color if c == 16 else (color if c == 24 else c)
                x, y, z = map(float, s[2:5])
                m = rotm(list(map(float, s[5:14])))
                sub = ' '.join(s[14:])
                M2 = M @ m
                T2 = M @ np.array([x, y, z]) + T
                # pass only the BFC INVERTNEXT chain down; the mirror sign is taken from the total matrix at each level
                self.add_file(sub, M2, T2, c, invert ^ invertnext, depth + 1)
                invertnext = False
            elif t in ('3', '4') and len(s) >= 11:
                c = int(s[1]); c = color if c in (16, 24) else c
                n = 3 if t == '3' else 4
                pts = [M @ np.array(list(map(float, s[2+3*i:5+3*i]))) + T for i in range(n)]
                if inv:
                    pts = pts[::-1]
                self.tris.append((c, (pts[0], pts[1], pts[2])))
                if n == 4:
                    self.tris.append((c, (pts[0], pts[2], pts[3])))
                invertnext = False
            else:
                invertnext = False

# ---------------------------------------------------------------- io parsing
def read_io(path):
    z = zipfile.ZipFile(path)
    extra = {}
    for n in z.namelist():
        if n.startswith('CustomParts/') and n.lower().endswith('.dat'):
            key = n[len('CustomParts/'):].lower()
            extra[key] = z.read(n).decode('utf-8', 'replace').replace('\r', '').split('\n')
    model = z.read('model.ldr').decode('utf-8-sig', 'replace').replace('\r', '').split('\n')
    # embedded 0 FILE sections (submodels) in model.ldr and model2.ldr
    for fn in ('model.ldr', 'model2.ldr'):
        if fn not in z.namelist():
            continue
        txt = z.read(fn).decode('utf-8-sig', 'replace').replace('\r', '').split('\n')
        cur = None
        for l in txt:
            if l.startswith('0 FILE '):
                cur = l[7:].strip().lower(); extra.setdefault(cur, [])
                if fn == 'model2.ldr' and cur in extra and extra[cur]:
                    cur = None  # keep model.ldr's or CustomParts' version
                continue
            if l.startswith('0 NOFILE'):
                cur = None; continue
            if cur is not None:
                extra[cur].append(l)
    # top-level placements (before the first 0 FILE)
    top = []
    step = 1
    seen_file = 0
    for l in model:
        if l.startswith('0 FILE'):
            seen_file += 1
            if seen_file > 1:
                break
            continue
        if l.startswith('0 STEP'):
            step += 1; continue
        s = l.split()
        if s and s[0] == '1' and len(s) >= 15:
            top.append(dict(color=int(s[1]), pos=np.array(list(map(float, s[2:5]))),
                            rot=rotm(list(map(float, s[5:14]))), part=' '.join(s[14:]), step=step))
    return top, extra

# ---------------------------------------------------------------- grouping
# ROS frame: forward = +X_ldu, left = +Z_ldu, up = -Y_ldu
AXLE_X, AXLE_Z, GROUND_Y = 50.0, -21.0, 40.0   # LDU: drive-axle x, lateral centre, ground (tire bottom)

def ros_xyz(p):
    return np.array([(p[0] - AXLE_X) * LDU, (p[2] - AXLE_Z) * LDU, (GROUND_Y - p[1]) * LDU])

def group_of(pl):
    part, p = pl['part'].lower(), pl['pos']
    if part.startswith('nxt_caster'):
        return 'caster'
    if abs(p[0] - AXLE_X) < 2 and part in ('55976.dat', '56145.dat', '4519.dat', '54725c01.dat'):
        return 'left_wheel' if p[2] > AXLE_Z else 'right_wheel'
    return 'base'

def main():
    io_path, lib_dir, out = sys.argv[1:4]
    os.makedirs(out, exist_ok=True)
    top, extra = read_io(io_path)
    lib = Library(lib_dir, extra)
    colors = load_colors(os.path.join(lib_dir, 'LDConfig.ldr'))
    groups = {}
    for pl in top:
        groups.setdefault(group_of(pl), []).append(pl)

    # caster swivel axis: the vertical 3706/3705 axle nearest the submodel origin -> use submodel origin x,z
    cas = [pl for pl in top if pl['part'].lower().startswith('nxt_caster')]
    caster_origin_ldu = cas[0]['pos'] + np.array([1.667, 0, 0]) if cas else None

    info = {'links': {}, 'ldu_to_m': LDU, 'axle_x_ldu': AXLE_X, 'axle_z_ldu': AXLE_Z, 'ground_y_ldu': GROUND_Y}
    for g, pls in groups.items():
        b = Builder(lib)
        for pl in pls:
            b.add_file(pl['part'], pl['rot'], pl['pos'], pl['color'])
        if not b.tris:
            continue
        # link origin in ROS coords
        if g == 'left_wheel':
            origin = ros_xyz(np.array([AXLE_X, -30.0, AXLE_Z])) + np.array([0, 0, 0]); origin[1] = (166 - AXLE_Z) * LDU
        elif g == 'right_wheel':
            origin = ros_xyz(np.array([AXLE_X, -30.0, AXLE_Z])); origin[1] = (-208 - AXLE_Z) * LDU
        elif g == 'caster':
            origin = ros_xyz(caster_origin_ldu); origin[2] = 0.0  # swivel axis on the ground line; z set in urdf
        else:
            origin = np.zeros(3)
        verts = []
        faces_by_color = {}
        vmap = {}
        for c, tri in b.tris:
            idx = []
            for p in tri:
                q = tuple(np.round(ros_xyz(p) - origin, 6))
                i = vmap.get(q)
                if i is None:
                    i = len(verts); vmap[q] = i; verts.append(q)
                idx.append(i + 1)
            faces_by_color.setdefault(c, []).append(idx)
        V = np.array(verts)
        lo, hi = V.min(0), V.max(0)
        name = f'{g}'
        with open(os.path.join(out, name + '.mtl'), 'w') as f:
            for c in faces_by_color:
                cname, rgb, a = colors.get(c, (f'c{c}', (0.5, 0.5, 0.5), 1.0))
                if os.environ.get('LDRAW_OPAQUE', '1') == '1':
                    a = 1.0   # transparent LDraw colours render oddly in RViz/Ogre; keep everything opaque by default
                f.write(f'newmtl {cname}\nKd {rgb[0]:.4f} {rgb[1]:.4f} {rgb[2]:.4f}\nKa 0.2 0.2 0.2\nKs 0.1 0.1 0.1\nNs 10\nd {a:.3f}\n\n')
        with open(os.path.join(out, name + '.obj'), 'w') as f:
            f.write(f'# {name} from BrickPi_Navigation.io, metres, ROS frame\nmtllib {name}.mtl\n')
            for v in verts:
                f.write(f'v {v[0]:.6f} {v[1]:.6f} {v[2]:.6f}\n')
            for c, fl in faces_by_color.items():
                cname = colors.get(c, (f'c{c}',))[0]
                f.write(f'usemtl {cname}\n')
                for a, b2, c2 in fl:
                    f.write(f'f {a} {b2} {c2}\n')
        info['links'][g] = dict(parts=len(pls), triangles=len(b.tris), vertices=len(verts),
                                origin_in_base=origin.round(6).tolist(),
                                bbox_min=lo.round(5).tolist(), bbox_max=hi.round(5).tolist())
        print(f'{g:12s} parts={len(pls):3d} tris={len(b.tris):6d} bbox={lo.round(4)} .. {hi.round(4)}')
    info['missing_parts'] = sorted(lib.missing)
    json.dump(info, open(os.path.join(out, 'mesh_info.json'), 'w'), indent=1)
    print('missing:', sorted(lib.missing))

if __name__ == '__main__':
    main()
