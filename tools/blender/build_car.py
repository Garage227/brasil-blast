"""Build a car body in Blender from its game spec (2026-12-17, hero car look-dev).

    python tools/blender/build_car.py --spec SPEC.json --style smooth|facet --out OUT.glb [--blend OUT.blend]
    blender -b -P tools/blender/build_car.py -- (same arguments)

SPEC.json is written by tools/car_lab.tscn --glb=DIR (DIR/<kind>.json): the same profiles the
game's LoftCar reads (hw, top, belt along z; axles, wheel_r, clear, roof_hw ...), so the new body
lands exactly where the painted pages, glass fields, wheels, CarUnder and the deform regions
expect it. Godot space throughout: x right, y up, nose toward -z, origin on the ground.

What it adds over the code loft:
  * dense rounded sections (sill tuck, a slightly crowned flank, one crisp shoulder line at the
    belt, rounded roof edges, tumblehome) instead of 10 points per half;
  * real panel gaps cut as 4 mm grooves: doors, bonnet and boot shut lines. They sit where
    CarDeform cuts its panels, so a shed panel leaves along a line you could already see
    (canon 2026-12-07: cars deform or shed whole factory-stamped panels, never shards);
  * rolled wheel-arch lips; rounded nose and tail edges;
  * style "smooth": smooth panels + crisp feature lines (auto smooth 32 deg + weighted normals),
    Daniel's pick 2026-12-17; style "facet": the same clean shape at an even I'76 facet density
    for flat shading (the shader's look_flat).
Output GLB: two meshes, "Body" (lower body, panels, lips) and "Greenhouse" (cabin sides and roof
above the belt, hidden from the driver's own cockpit), same split as LoftCar.body_meshes.
"""
import argparse
import json
import math
import sys

import bpy  # first: with the pip wheel, bmesh/mathutils only exist once bpy is loaded
import bmesh
from mathutils import Vector


# ----------------------------------------------------------------------------- spec helpers

def lin(p, z):
    a = p[0]
    if z <= a[0]:
        return a[1]
    for b in p[1:]:
        if z <= b[0]:
            return a[1] + (b[1] - a[1]) * (z - a[0]) / max(b[0] - a[0], 1e-4)
        a = b
    return a[1]


def prof(p, z, smooth=0.05):
    return sum(lin(p, z + smooth * (i - 2) / 2.0) for i in range(5)) / 5.0


def smoothstep(a, b, x):
    t = min(max((x - a) / (b - a), 0.0), 1.0)
    return t * t * (3 - 2 * t)


class Car:
    def __init__(self, spec, style, extra):
        self.s = spec
        self.style = style
        self.zf, self.zr = spec["z"]
        self.ax = spec["axles"]
        self.r = spec["wheel_r"]
        self.ra = self.r + spec.get("arch_gap", 0.07)
        self.clear = spec["clear"]
        self.roof_hw = spec["roof_hw"]
        self.tuck = spec.get("tuck", 0.86)
        self.crown = spec.get("crown", 0.025)
        self.doors = extra.get("doors", [])
        self.door_y = extra.get("door_y", [0.32, 0.90])
        self.bonnet = extra.get("bonnet")      # [z0, z1]
        self.boot = extra.get("boot")
        self.gap = 0.004 if style == "smooth" else 0.006
        self.gap_w = 0.004 if style == "smooth" else 0.006
        self.hips = extra.get("hips", 0.012)

    def bottom(self, z):
        y = self.clear
        for a in self.ax:
            dz = z - a
            if abs(dz) < self.ra:
                y = max(y, self.r + math.sqrt(self.ra * self.ra - dz * dz))
        return y

    def in_range(self, rng, z, pad=0.0):
        return rng is not None and rng[0] + pad <= z <= rng[1] - pad

    def section(self, z, groove_ring=None):
        """Right half, bottom centre to top centre. Same count of points at every z."""
        s = self.s
        smooth = self.style == "smooth"
        hw = prof(s["hw"], z)
        # Hips: the wings swell a little over each wheel (the 70s coke-bottle line), flank only.
        hip = sum(self.hips * math.exp(-((z - a) / 0.55) ** 2) for a in self.ax)
        top = prof(s["top"], z)
        belt = min(prof(s["belt"], z), top)
        bot = min(self.bottom(z), belt - 0.03)
        cabin_t = min(max((top - belt - 0.12) / 0.28, 0.0), 1.0)
        cw_low = hw * 0.93
        cw_hi = cw_low * 0.97 + (self.roof_hw - cw_low * 0.97) * cabin_t
        arch = smoothstep(0.0, 0.03, self.bottom(z) - self.clear)
        tx = hw * (self.tuck + (1.0 - self.tuck) * arch)
        ysill = max(self.clear + 0.10, bot + 0.004 * (1.0 - arch))
        yflank = max(self.clear + (belt - self.clear) * 0.55, bot + 0.008)
        pts = [(0.0, bot), (tx, bot)]
        # Sill roll-under: a quarter round from the floor edge up to the flank.
        for t in ([0.35, 0.75] if smooth else [0.55]):
            a = t * math.pi * 0.5
            pts.append((tx + (hw * (1.0 - 0.004 * (1 - arch)) - tx) * math.sin(a), bot + (ysill - bot) * (1.0 - math.cos(a))))
        pts.append((hw * (0.975 + 0.025 * arch), ysill))
        # Flank: a gentle crown out to the full width at the swage, then up to the shoulder.
        flank = [0.5] if smooth else []
        for t in flank:
            y = ysill + (yflank - ysill) * t
            pts.append((hw * (0.99 + 0.01 * arch) + 0.004 * math.sin(math.pi * t), y))
        pts.append((hw, yflank))
        for t in ([0.5] if smooth else []):
            pts.append((hw + 0.003, yflank + (belt - 0.045 - yflank) * t))
        pts.append((hw, belt - 0.045))
        # Shoulder: the crisp character line along the belt.
        pts.append((hw * 0.985, belt + 0.002))
        if smooth:
            pts.append((hw * 0.972, belt + 0.012))
        # Bonnet / boot shut line, just inboard of the shoulder (a V groove where the lid is).
        g = 1.0 if (self.in_range(self.bonnet, z) or self.in_range(self.boot, z)) else 0.0
        xg = hw * 0.955
        yg = belt + 0.016
        pts.append((xg + self.gap_w * 0.5, yg))
        pts.append((xg, yg - self.gap * g))
        pts.append((xg - self.gap_w * 0.5, yg))
        # Deck edge / cabin foot.
        pts.append((cw_low, min(belt + 0.02, top)))
        # Cabin side with tumblehome, then the roof edge and the crowned roof.
        for t in ([0.4, 0.75] if smooth else [0.5]):
            pts.append((cw_low + (cw_hi - cw_low) * t * (1.0 + 0.15 * (1 - t)),
                        min(belt + 0.02, top) + (top - 0.06 * (0.3 + cabin_t) - min(belt + 0.02, top)) * t))
        pts.append((cw_hi, max(top - 0.06 * (0.3 + cabin_t), belt + 0.035)))
        if smooth:
            pts.append((cw_hi * 0.95, top - 0.012 * (0.3 + cabin_t)))
        pts.append((cw_hi * 0.86, top))
        if smooth:
            pts.append((cw_hi * 0.45, top + self.crown * 0.8))
        pts.append((0.0, top + self.crown))
        for i, (x, y) in enumerate(pts):
            if x > hw * 0.95 and y < belt + 0.005 and y > bot + 0.01:
                pts[i] = (x + hip, y)
        for i in range(1, len(pts)):
            pts[i] = (pts[i][0], max(pts[i][1], pts[i - 1][1]))
        # Door gap: the flank points between sill and shoulder pushed in on the door ring.
        if groove_ring == "door":
            for i, (x, y) in enumerate(pts):
                if self.door_y[0] <= y <= self.door_y[1] + 0.04 and x > hw * 0.9:
                    pts[i] = (x - self.gap, y)
        # Bonnet/boot rear-or-front edge: the deck points inboard of the side groove pushed down.
        if groove_ring == "lid":
            for i, (x, y) in enumerate(pts):
                if x < xg - self.gap_w * 0.5 + 1e-6 and y >= belt - 0.01 and (cabin_t < 0.05):
                    pts[i] = (x, y - self.gap)
        return pts, cabin_t

    def ring_zs(self):
        step = 0.045 if self.style == "smooth" else 0.11
        n = int(math.ceil((self.zr - self.zf) / step)) + 1
        raw = [self.zf + (self.zr - self.zf) * i / (n - 1) for i in range(n)]
        k = 24 if self.style == "smooth" else 10
        for a in self.ax:
            for j in range(k + 1):
                raw.append(a - self.ra * math.cos(math.pi * j / k))
            raw += [a - self.ra - 0.004, a + self.ra + 0.004]
        # Rounded nose and tail edges.
        for e in ([0.004, 0.012, 0.024, 0.04, 0.06, 0.09] if self.style == "smooth" else [0.012, 0.04, 0.09]):
            raw += [self.zf + e, self.zr - e]
        tags = {}
        grooves = [(d, "door") for d in self.doors]
        if self.bonnet:
            grooves.append((self.bonnet[1], "lid"))
        if self.boot:
            grooves.append((self.boot[0], "lid"))
        for z, tag in grooves:
            raw = [r for r in raw if abs(r - z) > 0.012]
            for dz in (-self.gap_w * 0.5, self.gap_w * 0.5):
                raw.append(z + dz)
            raw.append(z)
            tags[round(z, 5)] = tag
        raw.sort()
        out = []
        for z in raw:
            if z < self.zf - 1e-6 or z > self.zr + 1e-6:
                continue
            if out and z - out[-1] < 0.0015:
                continue
            out.append(z)
        return out, tags


# ----------------------------------------------------------------------------- mesh build

def g2b(p):
    """Godot (x, y up, z back) to Blender (x, y = -z, z up)."""
    return Vector((p[0], -p[2], p[1]))


def build(car):
    zs, tags = car.ring_zs()
    rings = []
    cabin = []
    for z in zs:
        half, ct = car.section(z, tags.get(round(z, 5)))
        # Rounded ends: shrink the outermost rings toward the section centre.
        # Plan-view corners take a bigger radius than the vertical ones (a lamp face, not a soap).
        e = min(z - car.zf, car.zr - z)
        t = max(0.0, 1.0 - e / 0.09)
        sx = 1.0 - 0.07 * (1.0 - math.sqrt(max(0.0, 1.0 - t * t)))
        sy = 1.0 - 0.015 * (1.0 - math.sqrt(max(0.0, 1.0 - t * t)))
        cy = sum(p[1] for p in half) / len(half)
        half = [(x * sx, cy + (y - cy) * sy) for (x, y) in half]
        full = [(x, y) for (x, y) in half] + [(-x, y) for (x, y) in reversed(half[1:-1])]
        rings.append([(x, y, z) for (x, y) in full])
        cabin.append(ct > 0.02 and (half[-1][1] - half[len(half) // 2][1]) > 0.14)
    m = len(rings[0])
    nh = (m + 2) // 2                    # points per half incl. both centres
    # Greenhouse = the cabin foot (cw_low) up to the roof centre, where a cabin stands; the same
    # split as LoftCar.body_meshes. Count the points the section lists after cw_low.
    n_half = len(car.section(zs[0])[0])
    smooth = car.style == "smooth"
    n_cab = (2 if smooth else 1) + 1 + (1 if smooth else 0) + 1 + (1 if smooth else 0) + 1
    foot = n_half - n_cab - 1
    i_shoulder = foot - (5 if smooth else 4)
    i_cwhi = foot + (3 if smooth else 2)
    objs = {}
    for name in ("Body", "Greenhouse"):
        me = bpy.data.meshes.new(name)
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        bmn = bmesh.new()
        bmn.loops.layers.float_color.new("Page")
        objs[name] = (ob, bmn)
    vcache = {}

    def page(bm, f, pg):
        lay = bm.loops.layers.float_color["Page"]
        for l in f.loops:
            l[lay] = (pg, 0.0, 0.0, 1.0)

    def vert(bm, key, co):
        k = (id(bm), key)
        if k not in vcache:
            vcache[k] = bm.verts.new(g2b(co))
        return vcache[k]
    for i in range(len(rings) - 1):
        for k in range(m):
            k2 = (k + 1) % m
            # Right half index of this quad's lower point, mirrored for the left half.
            kr = k if k < nh else m - k
            kr2 = k2 if k2 < nh else m - k2
            up = (cabin[i] or cabin[i + 1]) and min(kr, kr2) >= foot and max(kr, kr2) <= n_half - 1
            bm = objs["Greenhouse" if up else "Body"][1]
            a = vert(bm, (i, k), rings[i][k])
            b = vert(bm, (i, k2), rings[i][k2])
            c = vert(bm, (i + 1, k2), rings[i + 1][k2])
            d = vert(bm, (i + 1, k), rings[i + 1][k])
            try:
                f = bm.faces.new((a, b, c, d))
            except ValueError:
                continue
            lo = min(kr, kr2)
            # The page this face reads (car_paint vpage): 0 side, 0.5 top, 1 nose/tail.
            if up:
                pg = 0.5 if lo >= i_cwhi else 0.0
            else:
                pg = 0.5 if (lo >= i_shoulder or lo == 0) else 0.0
            page(bm, f, pg)
    # Caps: nose and tail, fanned from the centre.
    bm = objs["Body"][1]
    for ri, flip in ((0, True), (len(rings) - 1, False)):
        ring = rings[ri]
        cen = tuple(sum(p[j] for p in ring) / m for j in range(3))
        c = bm.verts.new(g2b(cen))
        for k in range(m):
            a = vert(bm, (ri, k), ring[k])
            b = vert(bm, (ri, (k + 1) % m), ring[(k + 1) % m])
            try:
                f = bm.faces.new((c, b, a) if flip else (c, a, b))
                page(bm, f, 1.0)
            except ValueError:
                pass
    arch_lips(car, objs["Body"][1])
    for name, (ob, bm) in objs.items():
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0002)
        bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=0.0001)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(ob.data)
        bm.free()
        ob.data.color_attributes.active_color_name = "Page"
        ob.data.color_attributes.render_color_index = ob.data.color_attributes.active_color_index
    return {n: o for n, (o, _) in objs.items()}


def arch_lips(car, bm):
    """A rolled lip round each wheel opening, on the flank, 14 mm proud, 22 mm deep."""
    seg = 28 if car.style == "smooth" else 12
    roll = [(0.0, 0.0), (0.006, 0.004), (0.012, 0.012), (0.012, 0.022)] if car.style == "smooth" else [(0.0, 0.0), (0.012, 0.006), (0.012, 0.022)]
    for a in car.ax:
        for side in (1.0, -1.0):
            loops = []
            for j in range(seg + 1):
                t = math.pi * j / seg
                z = a - car.ra * math.cos(t)
                y = car.r + car.ra * math.sin(t)
                hw = prof(car.s["hw"], z)
                # Radial direction in the (z, y) plane, out of the opening.
                dz, dy = -math.cos(t), math.sin(t)
                loop = []
                for (out_x, up_r) in roll:
                    loop.append(bm.verts.new(g2b((side * (hw + out_x - 0.006), y + dy * up_r - dy * 0.004, z + dz * up_r - dz * 0.004))))
                loops.append(loop)
            for j in range(seg):
                for q in range(len(roll) - 1):
                    v = (loops[j][q], loops[j + 1][q], loops[j + 1][q + 1], loops[j][q + 1])
                    try:
                        f = bm.faces.new(v if side > 0 else tuple(reversed(v)))
                        lay = bm.loops.layers.float_color["Page"]
                        for l in f.loops:
                            l[lay] = (0.0, 0.0, 0.0, 1.0)
                    except ValueError:
                        pass


def surface_x(car, z, y):
    """Outer x of the right flank at height y (the section polyline, below the shoulder)."""
    pts, _ = car.section(z)
    best = None
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        if y0 <= y <= y1 and y1 > y0 and min(x0, x1) > 0.5:
            x = x0 + (x1 - x0) * (y - y0) / (y1 - y0)
            best = x if best is None else max(best, x)
    return best


def chrome_strips(car, strips):
    """Half-round chrome mouldings stuck on the flank: [z0, z1, y, height]. Skips the arches."""
    me = bpy.data.meshes.new("Chrome")
    ob = bpy.data.objects.new("Chrome", me)
    bpy.context.scene.collection.objects.link(ob)
    bm = bmesh.new()
    nseg = 6 if car.style == "smooth" else 3
    for z0, z1, y, h in strips:
        for side in (1.0, -1.0):
            run = []
            n = max(2, int((z1 - z0) / 0.04))
            for i in range(n + 1):
                z = z0 + (z1 - z0) * i / n
                if y < car.bottom(z) + 0.02:
                    if run:
                        _strip(bm, run, side, h, nseg)
                    run = []
                    continue
                x = surface_x(car, z, y)
                if x is not None:
                    run.append((x, y, z))
            if run:
                _strip(bm, run, side, h, nseg)
    bm.to_mesh(me)
    bm.free()
    return ob


def _strip(bm, run, side, h, nseg):
    if len(run) < 2:
        return
    rings = []
    for (x, y, z) in run:
        ring = []
        for k in range(nseg + 1):
            a = math.pi * k / nseg
            ring.append(bm.verts.new(g2b((side * (x - 0.002 + 0.006 * math.sin(a)), y - h * 0.5 * math.cos(a), z))))
        rings.append(ring)
    for r0, r1 in zip(rings, rings[1:]):
        for k in range(nseg):
            f = (r0[k], r1[k], r1[k + 1], r0[k + 1])
            bm.faces.new(f if side > 0 else tuple(reversed(f)))
    # End caps.
    for r, flip in ((rings[0], True), (rings[-1], False)):
        try:
            bm.faces.new(tuple(reversed(r)) if (flip == (side > 0)) else tuple(r))
        except ValueError:
            pass


def finish(objs, style):
    for ob in objs.values():
        bpy.context.view_layer.objects.active = ob
        ob.select_set(True)
        if style == "smooth":
            for p in ob.data.polygons:
                p.use_smooth = True
            # Crisp lines where panels meet at more than ~32 deg; weighted normals keep the big
            # panels flat-reading and the grooves dark.
            ob.data.set_sharp_from_angle(angle=math.radians(32))
            wn = ob.modifiers.new("wn", "WEIGHTED_NORMAL")
            wn.keep_sharp = True
            wn.weight = 50
        else:
            for p in ob.data.polygons:
                p.use_smooth = False
        tri = ob.modifiers.new("tri", "TRIANGULATE")
        tri.keep_custom_normals = True
        ob.select_set(False)


def main():
    argv = sys.argv
    argv = argv[argv.index("--") + 1:] if "--" in argv else argv[1:]
    p = argparse.ArgumentParser()
    p.add_argument("--spec", required=True)
    p.add_argument("--style", default="smooth", choices=["smooth", "facet"])
    p.add_argument("--out", required=True)
    p.add_argument("--blend", default="")
    p.add_argument("--extra", default="", help="JSON: doors, door_y, bonnet [z0,z1], boot [z0,z1]")
    a = p.parse_args(argv)
    spec = json.load(open(a.spec))
    extra = json.loads(a.extra) if a.extra else {}
    bpy.ops.wm.read_factory_settings(use_empty=True)
    car = Car(spec, a.style, extra)
    objs = build(car)
    if extra.get("chrome"):
        objs["Chrome"] = chrome_strips(car, extra["chrome"])
    finish(objs, a.style)
    tris = 0
    dg = bpy.context.evaluated_depsgraph_get()
    for ob in objs.values():
        ev = ob.evaluated_get(dg)
        tris += len(ev.data.polygons)
        print("%-11s %6d tris" % (ob.name, len(ev.data.polygons)))
    print("total %d tris" % tris)
    if a.blend:
        bpy.ops.wm.save_as_mainfile(filepath=a.blend)
    bpy.ops.export_scene.gltf(filepath=a.out, export_format="GLB", export_yup=True, export_apply=True,
                              export_normals=True, export_materials="NONE", use_selection=False,
                              export_vertex_color="ACTIVE", export_all_vertex_colors=False)


if __name__ == "__main__":
    main()
