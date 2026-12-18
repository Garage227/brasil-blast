"""Hero car, built from scratch from Daniel's Opala reference photos (2026-12-18).

Modeller's route, in code: a low cage per volume (lower body, cabin) traced off blueprint.py,
Catmull-Clark with creased feature lines, then booleans for the wheel arches, windows, fascia
openings and shut lines, then separate detail parts (bumpers, grille, lamps, glass, trim).

~/bpyenv/bin/python tools/blender/opala/opala.py --stage blockout|panels|full --out X.glb
    [--render DIR]   Workbench views (side/front/rear/top/3-4) for the silhouette checks
Godot space throughout (x right, y up, -z forward); _b() maps to Blender (x, -z, y)."""
import bpy  # noqa: F401  (bpy before bmesh/mathutils)
import bmesh
import math
import os
import sys
import argparse
from mathutils import Vector, Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import blueprint as B  # noqa: E402


def interp(table, z):
    if z <= table[0][0]:
        return table[0][1]
    for (z0, v0), (z1, v1) in zip(table, table[1:]):
        if z <= z1:
            t = (z - z0) / max(z1 - z0, 1e-9)
            return v0 + (v1 - v0) * t
    return table[-1][1]


def smooth(a, b, x):
    t = min(max((x - a) / (b - a), 0.0), 1.0)
    return t * t * (3 - 2 * t)


def _b(x, y, z):
    return Vector((x, -z, y))


# ---------------------------------------------------------------- materials
PAL = {
    "paint": (0.10, 0.50, 0.68, 1), "black": (0.03, 0.03, 0.03, 1), "well": (0.02, 0.02, 0.02, 1),
    "chrome": (0.85, 0.85, 0.83, 1), "glass": (0.25, 0.32, 0.36, 1), "lamp": (1.0, 0.96, 0.82, 1),
    "amber": (1.0, 0.55, 0.08, 1), "red": (0.80, 0.05, 0.04, 1), "rubber": (0.05, 0.05, 0.05, 1),
    "stripe": (0.025, 0.025, 0.025, 1), "pin": (0.92, 0.91, 0.86, 1), "grille": (0.04, 0.04, 0.04, 1),
    "cut": (0.03, 0.03, 0.03, 1), "trim": (0.08, 0.075, 0.07, 1), "plate": (0.95, 0.78, 0.15, 1),
    "tyre": (0.035, 0.035, 0.035, 1), "rim": (0.70, 0.70, 0.68, 1),
    # Interior (the Godot side recolours these per trim set: black SS, brown Standard).
    "seat": (0.05, 0.05, 0.05, 1), "seat_side": (0.035, 0.035, 0.035, 1), "carpet": (0.03, 0.03, 0.03, 1),
    "dash": (0.045, 0.045, 0.045, 1), "door": (0.06, 0.06, 0.06, 1), "headliner": (0.55, 0.53, 0.50, 1),
    "gauge_bg": (0.01, 0.01, 0.01, 1),
    # Engine bay and boot tub (seen when the bonnet or boot lid comes off in a crash).
    "bay": (0.09, 0.085, 0.08, 1), "engine": (0.16, 0.20, 0.26, 1),
}


def mat(name):
    m = bpy.data.materials.get(name)
    if m is None:
        m = bpy.data.materials.new(name)
        m.diffuse_color = PAL[name]
        m.use_nodes = True
        bsdf = m.node_tree.nodes.get("Principled BSDF")
        if bsdf:
            bsdf.inputs["Base Color"].default_value = PAL[name]
            bsdf.inputs["Metallic"].default_value = 0.9 if name == "chrome" else 0.0
            bsdf.inputs["Roughness"].default_value = 0.25 if name in ("paint", "chrome", "glass") else 0.6
    return m


def new_obj(name, mats):
    me = bpy.data.meshes.new(name)
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    for m in mats:
        me.materials.append(mat(m))
    return ob


# ---------------------------------------------------------------- cage lofting
def loft(name, stations, sections, mats, face_mat, creases, cap=(True, True), cap_crease=1.0):
    """stations: list of z; sections(z) -> list of (x, y) right half, bottom centre to top
    centre. Mirrored, quads between stations, n-gon caps. face_mat(i) -> material index for the
    band between section points i and i+1; creases: {point index: weight} along the length."""
    ob = new_obj(name, mats)
    bm = bmesh.new()
    cr = bm.edges.layers.float.new("crease_edge")
    rings = []
    for z in stations:
        half = sections(z)
        full = half + [(-x, y) for (x, y) in reversed(half[1:-1])]
        rings.append([bm.verts.new(_b(x, y, z)) for (x, y) in full])
    n = len(rings[0])
    nh = len(sections(stations[0]))
    def idx_half(j):                # ring index -> half-section point index
        return j if j < nh else n - j
    for a, b in zip(rings, rings[1:]):
        for j in range(n):
            k = (j + 1) % n
            f = bm.faces.new((a[j], a[k], b[k], b[j]))
            i0, i1 = idx_half(j), idx_half(k)
            f.material_index = face_mat(min(i0, i1))
    bm.edges.ensure_lookup_table()
    for r0, r1 in zip(rings, rings[1:]):
        for j in range(n):
            w = creases.get(idx_half(j))
            if w:
                e = bm.edges.get((r0[j], r1[j]))
                if e:
                    e[cr] = w
    for ci, ring in ((0, rings[0]), (1, rings[-1])):
        if cap[ci]:
            f = bm.faces.new(ring if ci == 1 else list(reversed(ring)))
            f.material_index = face_mat(nh)          # caps take the top band's material
            for j in range(n):
                e = bm.edges.get((ring[j], ring[(j + 1) % n]))
                if e:
                    e[cr] = cap_crease
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(ob.data)
    bm.free()
    return ob


# Game build (2026-12-18): the shell is decimated so dents (CarDeform walks every vertex in
# GDScript) stay cheap; flat panels lose triangles, curves and feature lines keep theirs.
GAME_RATIO = 1.0


def decimate(ob, ratio):
    m = ob.modifiers.new("dec", "DECIMATE")
    m.decimate_type = "COLLAPSE"
    m.ratio = ratio
    m.use_collapse_triangulate = True
    apply(ob)


def subdivide(ob, levels=2):
    m = ob.modifiers.new("sub", "SUBSURF")
    m.levels = levels
    m.render_levels = levels
    apply(ob)


def apply(ob):
    bpy.context.view_layer.objects.active = ob
    for m in list(ob.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)


def boolean(ob, cutter, op="DIFFERENCE"):
    m = ob.modifiers.new("b", "BOOLEAN")
    m.operation = op
    m.solver = "EXACT"
    m.object = cutter
    m.material_mode = "TRANSFER"
    apply(ob)


def stations_between(z0, z1, step, keys=()):
    zs = {round(z0, 4), round(z1, 4)}
    n = max(1, int(math.ceil((z1 - z0) / step)))
    for i in range(n + 1):
        zs.add(round(z0 + (z1 - z0) * i / n, 4))
    for k in keys:
        if z0 < k < z1:
            zs.add(round(k, 4))
    zs = sorted(zs)
    out = [zs[0]]
    for z in zs[1:]:
        if z - out[-1] > 0.012:
            out.append(z)
    return out


# ---------------------------------------------------------------- volumes
def lower_body():
    """Nose fascia to tail panel, rocker to the hood / belt deck / boot deck. Points:
    0 bottom centre, 1 floor edge, 2 rocker roll, 3 band crease, 4 side bulge, 5 below the
    shoulder, 6 shoulder (crisp), 7 roll-over, 8 fender top, 9 hood-edge valley, 10-12 top."""
    def sec(z):
        hw = interp(B.HW, z)
        rk = interp(B.ROCKER, z)
        bd = interp(B.BAND, z)
        in_cab = B.Z_WS + 0.03 < z < B.Z_RW - 0.03
        top = interp(B.BELT, z) - 0.005 if in_cab else interp(B.TOP, z)
        if not in_cab and B.Z_WS - 0.06 < z < B.Z_RW + 0.06:
            # Blend into the belt deck either side of the cabin.
            top = min(top, interp(B.BELT, min(max(z, B.Z_WS), B.Z_RW)) + 0.01) if z > B.Z_WS else top
        sh = min(interp(B.SHOULDER, z), top - 0.045)
        hood = z < B.HOOD[1] + 0.02
        ridge = 0.012 if hood else 0.0
        ftop = top - (0.022 if hood else 0.012)
        return [
            (0.0, rk), (hw - 0.11, rk), (hw - 0.02, rk + 0.035), (hw, bd),
            (hw + 0.012, bd + (sh - bd) * 0.5), (hw + 0.005, sh - 0.04), (hw - 0.002, sh),
            (hw - 0.05, sh + (ftop - sh) * 0.55), (hw - 0.12, ftop),
            (B.HOOD[2] if hood else hw - 0.24, ftop - (0.010 if hood else 0.002)),
            (0.36, top - 0.012 - ridge), (0.13, top - 0.004 - ridge * 0.5), (0.0, top),
        ]
    keys = [B.Z_NOSE + 0.025, B.Z_NOSE + 0.07, B.HOOD[0], B.HOOD[1], B.Z_WS, B.Z_RW, B.BOOT[0],
            B.Z_TAIL - 0.07, B.Z_TAIL - 0.025, *B.Z_DOOR,
            *[a + d for a in B.AXLES for d in (-0.40, 0.0, 0.40)]]
    zs = stations_between(B.Z_NOSE, B.Z_TAIL, 0.11, keys)
    face_mat = lambda i: 1 if i < 3 else 0            # below the band crease: black (SS paint)
    ob = loft("Body", zs, sec, ["paint", "black"], face_mat,
              {3: 0.45, 6: 0.95, 9: 0.55, 12: 0.35})
    return ob


def cabin():
    def rail(z):
        return interp([(B.Z_WS, 0.775), (B.Z_HEADER, 0.665), (0.0, B.ROOF_HW), (B.Z_ROOF_END, B.ROOF_HW),
                       (B.Z_RW, 0.785)], z)
    def sec(z):
        belt = interp(B.BELT, z)
        h = max(interp(B.TOP, z) - belt, 0.004)
        xr = rail(z)
        xs = B.SILL_HW
        return [
            (0.0, belt - 0.07), (xs - 0.03, belt - 0.07), (xs, belt),
            (xs + (xr - xs) * 0.30, belt + h * 0.30), (xs + (xr - xs) * 0.62, belt + h * 0.62),
            (xr, belt + h * 0.87), (xr - 0.04, belt + h * 0.955), (xr * 0.5, belt + h * 0.993), (0.0, belt + h),
        ]
    keys = [B.Z_HEADER, B.Z_VENT, B.Z_QTR, B.Z_ROOF_END, *B.Z_DOOR]
    zs = stations_between(B.Z_WS, B.Z_RW, 0.10, keys)
    return loft("Cabin", zs, sec, ["paint"], lambda i: 0, {2: 1.0, 5: 0.5})


def cylinder_x(name, cz, cy, r, x0, x1, segs=48, matname="well"):
    """A cylinder along x (wheel-arch cutter)."""
    ob = new_obj(name, [matname])
    bm = bmesh.new()
    rings = []
    for x in (x0, x1):
        rings.append([bm.verts.new(_b(x, cy + r * math.sin(2 * math.pi * i / segs), cz + r * math.cos(2 * math.pi * i / segs)))
                      for i in range(segs)])
    for i in range(segs):
        j = (i + 1) % segs
        bm.faces.new((rings[0][i], rings[0][j], rings[1][j], rings[1][i]))
    bm.faces.new(rings[0])
    bm.faces.new(list(reversed(rings[1])))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(ob.data)
    bm.free()
    return ob


def box(name, c, s, matname="black"):
    ob = new_obj(name, [matname])
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = _b(c[0] + v.co.x * s[0], c[1] + v.co.z * s[1], c[2] - v.co.y * s[2])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(ob.data)
    bm.free()
    return ob


def blockout():
    body = lower_body()
    cab = cabin()
    subdivide(body, 2)
    subdivide(cab, 2)
    boolean(body, cab, "UNION")
    bpy.data.objects.remove(cab)
    for az, which in zip(B.AXLES, ("front", "rear")):
        cy, r = B.arch_circle(which)
        for sx in (1, -1):
            c = cylinder_x("arch", az, cy, r, sx * 0.60, sx * 1.3, 64)
            boolean(body, c)
            bpy.data.objects.remove(c)
    return body



# ---------------------------------------------------------------- hollow cabin, windows, glass
def cabin_rail(z):
    return interp([(B.Z_WS, 0.775), (B.Z_HEADER, 0.665), (0.0, B.ROOF_HW), (B.Z_ROOF_END, B.ROOF_HW),
                   (B.Z_RW, 0.785)], z)


def cavity():
    """Passenger compartment: the body minus 3-4 cm walls, from under the cowl (dash) to the
    rear seat back. Its surfaces become the inner skins (door cards, headliner, floor)."""
    z0, z1 = -0.80, 1.88
    def sec(z):
        belt = interp(B.BELT, min(max(z, B.Z_WS), B.Z_RW))
        top = interp(B.TOP, z) - 0.035
        h = max(top - belt, 0.0)
        xr = cabin_rail(min(max(z, B.Z_WS), B.Z_RW))
        xs = 0.765
        yb = min(belt - 0.03, top - 0.01)
        pts = [(0.0, 0.30), (0.69, 0.30), (0.75, 0.45), (xs, yb)]
        for t, xf in ((0.30, 0.30), (0.62, 0.62), (0.87, 1.0)):
            pts.append((xs + (xr * 0.955 - xs) * xf, yb + h * t))
        pts += [(xr * 0.955 - 0.04, yb + h * 0.955), (xr * 0.48, yb + h * 0.99), (0.0, max(yb + h, yb + 0.002))]
        return pts
    zs = stations_between(z0, z1, 0.12, [B.Z_WS, B.Z_HEADER, 0.0, B.Z_ROOF_END])
    return loft("Cavity", zs, sec, ["trim"], lambda i: 0, {}, cap_crease=0.0)


def prism_x(name, outline, x0, x1, matname):
    """Extrude a side-view outline [(z, y)] across x (window cutters)."""
    ob = new_obj(name, [matname])
    bm = bmesh.new()
    ra = [bm.verts.new(_b(x0, y, z)) for (z, y) in outline]
    rb = [bm.verts.new(_b(x1, y, z)) for (z, y) in outline]
    n = len(outline)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((ra[i], ra[j], rb[j], rb[i]))
    bm.faces.new(ra)
    bm.faces.new(list(reversed(rb)))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(ob.data)
    bm.free()
    return ob


def prism_z(name, outline, z0, z1, matname):
    """Extrude a front-view outline [(x, y)] along z (windscreen / rear glass cutters)."""
    ob = new_obj(name, [matname])
    bm = bmesh.new()
    ra = [bm.verts.new(_b(x, y, z0)) for (x, y) in outline]
    rb = [bm.verts.new(_b(x, y, z1)) for (x, y) in outline]
    n = len(outline)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((ra[i], ra[j], rb[j], rb[i]))
    bm.faces.new(ra)
    bm.faces.new(list(reversed(rb)))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(ob.data)
    bm.free()
    return ob


def inset_outline(pts, d):
    """Shrink a closed 2D outline by d (towards its centroid, good enough for convex DLOs)."""
    cx = sum(p[0] for p in pts) / len(pts)
    cy = sum(p[1] for p in pts) / len(pts)
    out = []
    for (x, y) in pts:
        vx, vy = x - cx, y - cy
        l = math.hypot(vx, vy) or 1.0
        out.append((x - vx / l * d, y - vy / l * d))
    return out


def window_cutters():
    dlo = B.DLO
    cut = [prism_x("dloL", dlo, 0.45, 1.3, "cut"), prism_x("dloR", dlo, -0.45, -1.3, "cut")]
    # Windscreen and rear glass, front-view outlines inside the pillars.
    def ws_outline(yb, yt, xb, xt):
        return [(-xb, yb), (xb, yb), (xt, yt), (-xt, yt)]
    yb = interp(B.BELT, B.Z_WS) + 0.03
    # Up to 2 cm under the header (the cut stopped at z -0.30 before, leaving the top 17 cm of
    # the windscreen as a solid band across the driver's view).
    cut.append(prism_z("ws", ws_outline(yb, 1.322, 0.70, 0.60), -1.2, -0.155, "cut"))
    ybr = interp(B.TOP, B.Z_RW) + 0.03
    cut.append(prism_z("rw", ws_outline(ybr, 1.325, 0.60, 0.555), 0.95, 2.2, "cut"))
    return cut


def outer_faces_only(ob, centre_y=0.85):
    """Keep the faces of a cut-out shell chunk that face away from the car's middle."""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    kill = []
    for f in bm.faces:
        c = f.calc_center_median()
        g = Vector((c.x, -c.y, c.z))           # back to Godot (x, z, y) order is fine for a dot
        out = Vector((c.x, 0.0, c.z - centre_y))
        n = f.normal
        if Vector((n.x, 0.0, n.z)).dot(out) < 0.0 or f.material_index != 0:
            kill.append(f)
    bmesh.ops.delete(bm, geom=kill, context="FACES")
    bm.to_mesh(ob.data)
    bm.free()


# ---------------------------------------------------------------- simple solids
def sweep(name, path, profile, matname, closed=False, cap=True):
    """path: [(pos Godot Vector3, outward unit Vector3)], profile: [(u out, v up)]."""
    ob = new_obj(name, [matname])
    bm = bmesh.new()
    rings = []
    for (p, n) in path:
        rings.append([bm.verts.new(_b(*(p + n * u + Vector((0, v, 0))))) for (u, v) in profile])
    m = len(profile)
    for a, b in zip(rings, rings[1:] + ([rings[0]] if closed else [])):
        for j in range(m - 1):
            bm.faces.new((a[j], a[j + 1], b[j + 1], b[j]))
    if cap and not closed:
        for r in (rings[0], rings[-1]):
            try:
                bm.faces.new(r)
            except ValueError:
                pass
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(ob.data)
    bm.free()
    return ob


def plan_path(z_face, y, half, rc, z_back, sgn, n_mid=24, n_arc=10, n_side=5, sweep_back=0.03):
    """Bumper plan path: across the end (slightly swept back at the ends), round the corners,
    back along the flanks. sgn -1 front, +1 rear. Returns [(pos, outward)]."""
    pts = []
    a = half - rc
    for i in range(n_mid + 1):
        x = -a + 2 * a * i / n_mid
        z = z_face - sgn * sweep_back * (x / a) ** 2
        pts.append((Vector((x, y, z)), Vector((0, 0, sgn))))
    out = []
    for side in (-1.0, 1.0):
        arc = []
        zc = z_face - sgn * sweep_back - sgn * rc
        for j in range(1, n_arc + 1):
            t = (math.pi * 0.5) * j / n_arc
            nx, nz = side * math.sin(t), sgn * math.cos(t)
            arc.append((Vector((side * a + rc * nx, y, zc + rc * nz)), Vector((nx, 0, nz))))
        z_end = z_back
        for k in range(1, n_side + 1):
            z = zc + (z_end - zc) * k / n_side
            arc.append((Vector((side * half, y, z)), Vector((side, 0, 0))))
        if side < 0:
            out = list(reversed(arc))
        else:
            out_r = arc
    return out + pts + out_r


# Flat-faced blade (the SS photos): a near-vertical face, crisp top and bottom returns.
BLADE = [(-0.020, 0.054), (0.022, 0.058), (0.034, 0.055), (0.039, 0.046), (0.041, 0.020),
         (0.041, -0.020), (0.039, -0.044), (0.033, -0.053), (0.015, -0.056), (-0.020, -0.050)]


def tube_rect(name, cx, cy, z, w, h, t, d, matname, facing=-1):
    """A rectangular frame (bezel / grille surround) in the x-y plane at depth z."""
    parts = []
    for (px, py, sx, sy) in ((cx, cy + h / 2, w + t, t), (cx, cy - h / 2, w + t, t),
                             (cx - w / 2, cy, t, h + t), (cx + w / 2, cy, t, h + t)):
        parts.append(box(name, (px, py, z), (sx, sy, d), matname))
    return join(parts, name)


def join(obs, name):
    obs = [o for o in obs if o]
    if not obs:
        return None
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    if len(obs) > 1:
        bpy.ops.object.join()
    obs[0].name = name
    obs[0].data.name = name
    return obs[0]


def disc_z(name, cx, cy, z, r, depth, matname, segs=32, dome=0.0, facing=-1):
    """A round lens / cap along z, domed toward `facing`."""
    ob = new_obj(name, [matname])
    bm = bmesh.new()
    rings = []
    prof = [(1.0, 0.0), (1.0, depth)] + ([(0.8, depth + dome * 0.6), (0.45, depth + dome * 0.92)] if dome else [])
    for (rf, dz) in prof:
        rings.append([bm.verts.new(_b(cx + r * rf * math.cos(2 * math.pi * i / segs), cy + r * rf * math.sin(2 * math.pi * i / segs), z + facing * dz)) for i in range(segs)])
    for a, b in zip(rings, rings[1:]):
        for i in range(segs):
            j = (i + 1) % segs
            bm.faces.new((a[i], a[j], b[j], b[i]))
    tip = bm.verts.new(_b(cx, cy, z + facing * (depth + dome)))
    for i in range(segs):
        bm.faces.new((rings[-1][i], rings[-1][(i + 1) % segs], tip))
    bm.faces.new(list(reversed(rings[0])))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(ob.data)
    bm.free()
    return ob


def ring_z(name, cx, cy, z, r0, r1, depth, matname, segs=32, facing=-1):
    ob = new_obj(name, [matname])
    bm = bmesh.new()
    def rr(r, dz):
        return [bm.verts.new(_b(cx + r * math.cos(2 * math.pi * i / segs), cy + r * math.sin(2 * math.pi * i / segs), z + facing * dz)) for i in range(segs)]
    o0, o1, i1, i0 = rr(r1, 0), rr(r1 * 0.97, depth), rr(r0 * 1.02, depth), rr(r0, 0)
    for a, b in ((o0, o1), (o1, i1), (i1, i0), (i0, o0)):
        for i in range(segs):
            j = (i + 1) % segs
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(ob.data)
    bm.free()
    return ob


# ---------------------------------------------------------------- surface decals (raycast)
def bvh(ob):
    from mathutils.bvhtree import BVHTree
    return BVHTree.FromObject(ob, bpy.context.evaluated_depsgraph_get())


def shoot(tree, origin, direction):
    hit = tree.ray_cast(_b(*origin), _b(*direction) - _b(0, 0, 0))
    return hit if hit[0] is not None else None


def decal_grid(name, tree, rows, matname, lift, down=(0, -1, 0), from_y=2.0):
    """rows: [(z, [x0..xn])] -> faces laid on the surface hit straight down, lifted along the
    hit normal."""
    ob = new_obj(name, [matname])
    bm = bmesh.new()
    grid = []
    for (z, xs) in rows:
        row = []
        for x in xs:
            h = shoot(tree, (x, from_y, z), down)
            row.append(bm.verts.new(h[0] + h[1] * lift) if h else None)
        grid.append(row)
    for a, b in zip(grid, grid[1:]):
        for j in range(len(a) - 1):
            q = (a[j], a[j + 1], b[j + 1], b[j])
            if all(q):
                bm.faces.new(q)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:                      # face up
        if f.normal.z < 0:
            f.normal_flip()
    bm.to_mesh(ob.data)
    bm.free()
    return ob


def stripe_rows(x_in, x_out, z_front, z_back, r, nz=40, nx=8):
    rows = []
    for i in range(nz + 1):
        z = z_front + (z_back - z_front) * i / nz
        d = z - z_front
        inset = 0.0
        if d < r:                            # rounded front corners
            inset = r - math.sqrt(max(r * r - (r - d) ** 2, 0.0))
        a, b = x_in + inset, x_out - inset
        rows.append((z, [a + (b - a) * k / nx for k in range(nx + 1)]))
    return rows


def strip_on_side(name, tree, path_zy, width, matname, lift=0.003, side=1):
    """A band along a side-view path [(z, y)], laid on the body's side by raycasting inward."""
    ob = new_obj(name, [matname])
    bm = bmesh.new()
    prev = None
    for i, (z, y) in enumerate(path_zy):
        j0, j1 = max(i - 1, 0), min(i + 1, len(path_zy) - 1)
        dz, dy = path_zy[j1][0] - path_zy[j0][0], path_zy[j1][1] - path_zy[j0][1]
        l = math.hypot(dz, dy) or 1.0
        nz, ny = -dy / l, dz / l                 # in-plane normal of the path
        pair = []
        for s in (-0.5, 0.5):
            hz, hy = z + nz * width * s, y + ny * width * s
            h = shoot(tree, (side * 1.5, hy, hz), (-side, 0, 0))
            pair.append(bm.verts.new(h[0] + h[1] * lift) if h else None)
        if prev and all(prev) and all(pair):
            bm.faces.new((prev[0], prev[1], pair[1], pair[0]))
        prev = pair
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bm.faces and sum(f.normal.x for f in bm.faces) * side < 0:     # face out from the body
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    bm.to_mesh(ob.data)
    bm.free()
    return ob


# ---------------------------------------------------------------- wheel
def lathe_x(name, prof, matname, segs=40, x_sign=1, closed=True):
    """Revolve [(x, r)] around the x axis (wheel axis), x outward from the hub face.
    closed joins the last ring back to the first, so the part is a solid and its normals
    point out (open tubes came out with mixed normals and culled to a white ring in game)."""
    ob = new_obj(name, [matname])
    bm = bmesh.new()
    rings = [[bm.verts.new(Vector((x_sign * x, r * math.cos(2 * math.pi * i / segs), r * math.sin(2 * math.pi * i / segs))))
              for i in range(segs)] for (x, r) in prof]
    pairs = list(zip(rings, rings[1:]))
    if closed:
        pairs.append((rings[-1], rings[0]))
    for a, b in pairs:
        for i in range(segs):
            j = (i + 1) % segs
            try:
                bm.faces.new((a[i], a[j], b[j], b[i]))
            except ValueError:
                pass
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-6)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(ob.data)
    bm.free()
    return ob


def wheel():
    """Tyre on a 14 in. five-slot steel-look wheel (the SS photos), at the origin, axis +x out.
    Blender space (x out, y/z in the wheel plane)."""
    R = B.WHEEL_R
    tyre = lathe_x("Tyre", [(-0.10, 0.19), (-0.105, 0.24), (-0.098, 0.30), (-0.082, 0.326), (-0.05, R),
                            (0.05, R), (0.082, 0.326), (0.098, 0.30), (0.105, 0.24), (0.10, 0.19)], "tyre", 48)
    rim = lathe_x("Rim", [(0.085, 0.19), (0.092, 0.185), (0.075, 0.17), (0.06, 0.15), (0.058, 0.07),
                          (0.064, 0.05), (0.064, 0.0)], "rim", 40)
    for k in range(5):
        a = 2 * math.pi * k / 5
        c = box("slot", (0.0, 0.0, 0.0), (0.06, 0.035, 0.05), "black")
        c.location = Vector((0.06, 0.11 * math.cos(a), 0.11 * math.sin(a)))
        c.rotation_euler = (a, 0.0, 0.0)
        bpy.context.view_layer.update()
        apply_tf(c)
        boolean(rim, c)
        bpy.data.objects.remove(c)
    cap = lathe_x("Cap", [(0.066, 0.045), (0.072, 0.04), (0.076, 0.02), (0.077, 0.0)], "chrome", 24)
    lug = []
    for k in range(5):
        a = 2 * math.pi * (k + 0.5) / 5
        l = lathe_x("lug", [(0.064, 0.009), (0.072, 0.008), (0.074, 0.0)], "chrome", 8)
        l.location = Vector((0.0, 0.062 * math.cos(a), 0.062 * math.sin(a)))
        apply_tf(l)
        lug.append(l)
    hub = lathe_x("Hub", [(-0.09, 0.0), (-0.09, 0.19), (0.06, 0.19), (0.06, 0.0)], "black", 24)
    return join([tyre, rim, cap, hub] + lug, "Wheel")


def apply_tf(ob):
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)


# ---------------------------------------------------------------- the whole exterior
def exterior():
    body = lower_body()
    cab = cabin()
    subdivide(body, 2)
    subdivide(cab, 2)
    boolean(body, cab, "UNION")
    bpy.data.objects.remove(cab)
    # Wheel arches (wells take the well colour).
    for az, which in zip(B.AXLES, ("front", "rear")):
        cy, r = B.arch_circle(which)
        for sx in (1, -1):
            c = cylinder_x("arch", az, cy, r, sx * 0.60, sx * 1.3, 64)
            boolean(body, c)
            bpy.data.objects.remove(c)
    # Fascia: set back 3.5 cm under the bonnet lip, notching the corners for the amber pods.
    zb_f = B.Z_NOSE + 0.035
    # Top at 0.758 (1.6 cm over the grille): the lip's underside is one straight line.
    c = box("fascia", (0.0, 0.634, (B.Z_NOSE - 0.25 + zb_f) / 2), (2.2, 0.248, zb_f - B.Z_NOSE + 0.25), "black")
    boolean(body, c); bpy.data.objects.remove(c)
    # Tail panel set 3 cm under the boot lip, between the rounded rear quarters.
    zb_r = B.Z_TAIL - 0.03
    c = box("tail", (0.0, 0.6875, (zb_r + B.Z_TAIL + 0.25) / 2), (1.54, 0.205, B.Z_TAIL + 0.25 - zb_r), "paint")
    boolean(body, c); bpy.data.objects.remove(c)
    for (lx, ly) in B.TAIL_LAMPS:
        for sx in (1, -1):
            c = disc_z("hole", sx * lx, ly, zb_r + 0.05, B.TAIL_LAMP_R + 0.004, 0.30, "black", 32, 0.0, 1)
            boolean(body, c); bpy.data.objects.remove(c)
    # Hollow cabin.
    cav = cavity()
    subdivide(cav, 1)
    boolean(body, cav)
    bpy.data.objects.remove(cav)
    # Glass: the cabin skin inside each window outline, kept as a thin pane 8 mm in.
    cutters = window_cutters()
    panes = []
    for ct in cutters:
        g = body.copy(); g.data = body.data.copy(); bpy.context.collection.objects.link(g)
        boolean(g, ct, "INTERSECT")
        outer_faces_only(g)
        panes.append(g)
    glass = join(panes, "Glass")
    for v in glass.data.vertices:
        pass
    bm = bmesh.new(); bm.from_mesh(glass.data)
    bm.normal_update()
    for v in bm.verts:
        v.co -= v.normal * 0.008
    bm.to_mesh(glass.data); bm.free()
    glass.data.materials.clear(); glass.data.materials.append(mat("glass"))
    for ct in cutters:
        boolean(body, ct)
        bpy.data.objects.remove(ct)
    # Shut lines: 6 mm slots, 5 cm deep.
    slots = []
    zd0, zd1 = B.Z_DOOR
    for sx in (1, -1):
        for zd in (zd0, zd1):
            belt = interp(B.BELT, zd)
            slots.append(box("s", (sx * 1.0, (0.24 + belt) / 2, zd), (0.40, belt - 0.24, 0.006), "cut"))
        # Bonnet side shut lines stop 5 cm short of the lip (they notched the fender front).
        hz0 = B.HOOD[0] + 0.05
        slots.append(box("s", (sx * B.HOOD[2], 1.0, (hz0 + B.HOOD[1]) / 2), (0.005, 0.40, B.HOOD[1] - hz0), "cut"))
        slots.append(box("s", (sx * B.BOOT[2], 1.1, (B.BOOT[0] + B.BOOT[1]) / 2 + 0.1), (0.006, 0.40, B.BOOT[1] - B.BOOT[0] + 0.2), "cut"))
    slots.append(box("s", (0.0, 1.0, B.HOOD[1]), (B.HOOD[2] * 2, 0.30, 0.006), "cut"))
    # No slot across the bonnet front: the lip over the recessed fascia is that edge, and a cut
    # there left a thin wavy black sliver above the grille (Daniel 2026-12-18).
    slots.append(box("s", (0.0, 1.1, B.BOOT[0]), (B.BOOT[2] * 2, 0.30, 0.006), "cut"))
    for c in slots:
        boolean(body, c); bpy.data.objects.remove(c)
    valances(body)
    inner_skin(body)
    if GAME_RATIO < 1.0:
        decimate(body, GAME_RATIO)
    finish(body)
    tree = bvh(body)
    parts = [glass]

    # ---- front
    yc = (B.GRILLE[1] + B.GRILLE[2]) / 2
    gh = B.GRILLE[2] - B.GRILLE[1]
    gw = B.GRILLE[0] * 2
    parts.append(tube_rect("GrilleFrame", 0.0, yc, zb_f - 0.012, gw, gh, 0.014, 0.024, "chrome"))
    bars = []
    for i in range(9):
        y = B.GRILLE[1] + 0.018 + (gh - 0.036) * i / 8
        bars.append(box("bar", (0.0, y, zb_f - 0.006), (gw - 0.01, 0.022 if i == 4 else 0.008, 0.010), "grille"))
    for x in (-0.38, -0.13, 0.13, 0.38):
        bars.append(box("v", (x, yc, zb_f - 0.002), (0.008, gh - 0.01, 0.010), "black"))
    bars.append(box("badge", (0.0, yc, zb_f - 0.016), (0.11, 0.032, 0.008), "chrome"))
    bars.append(box("badge2", (0.0, yc, zb_f - 0.021), (0.085, 0.018, 0.004), "red"))
    parts.append(join(bars, "Grille"))
    lamps = []
    for sx in (1, -1):
        lx = sx * B.LAMP_X
        lamps.append(tube_rect("bez", lx, yc, zb_f - 0.014, 0.198, 0.198, 0.016, 0.03, "chrome"))
        lamps.append(ring_z("lr", lx, yc, zb_f - 0.006, B.LAMP_R - 0.008, B.LAMP_R + 0.004, 0.012, "chrome", 40))
        lamps.append(disc_z("lens", lx, yc, zb_f - 0.004, B.LAMP_R - 0.007, 0.004, "lamp", 40, 0.022))
        # Amber pod at the corner: chrome box, two lenses on the face and wrapping the side.
        x0, x1 = B.POD
        lamps.append(box("pod", (sx * (x0 + x1) / 2, yc, B.Z_NOSE + 0.035), ((x1 - x0), gh + 0.004, 0.06), "chrome"))
        for (y0, y1) in ((0.625, 0.712), (0.525, 0.612)):
            lamps.append(box("am", (sx * (x0 + x1) / 2, (y0 + y1) / 2, B.Z_NOSE + 0.003), ((x1 - x0) - 0.016, y1 - y0, 0.006), "amber"))
            lamps.append(box("am2", (sx * (x1 + 0.002), (y0 + y1) / 2, B.Z_NOSE + 0.035), (0.006, y1 - y0, 0.046), "amber"))
    parts.append(join(lamps, "LampsFront"))
    bf = sweep("BumperFront", plan_path(B.Z_NOSE - 0.006, sum(B.FRONT_BUMPER) / 2, 0.892, 0.12, B.Z_NOSE + 0.30, -1), BLADE, "chrome")
    parts.append(bf)
    over = [box("ov", (sx * 0.36, 0.41, B.Z_NOSE - 0.06), (0.055, 0.18, 0.05), "rubber") for sx in (1, -1)]
    parts.append(join(over, "Overriders"))
    # Fog lamps hung under the bumper with white covers (SS photos; no maker name on ours).
    fog = []
    for sx in (1, -1):
        fog.append(box("fh", (sx * 0.60, 0.30, B.Z_NOSE - 0.03), (0.14, 0.075, 0.06), "black"))
        fog.append(box("fc", (sx * 0.60, 0.30, B.Z_NOSE - 0.061), (0.125, 0.062, 0.004), "pin"))
        fog.append(box("fb", (sx * 0.60, 0.36, B.Z_NOSE - 0.02), (0.02, 0.05, 0.02), "black"))
    parts.append(join(fog, "FogLamps"))
    parts.append(box("PlateFront", (0.0, 0.335, B.Z_NOSE - 0.012), (0.40, 0.13, 0.01), "plate"))

    # ---- rear
    tl = []
    for (lx, ly) in B.TAIL_LAMPS:
        for sx in (1, -1):
            tl.append(ring_z("tr", sx * lx, ly, zb_r + 0.002, B.TAIL_LAMP_R - 0.006, B.TAIL_LAMP_R + 0.006, 0.012, "chrome", 36, 1))
            tl.append(disc_z("tlens", sx * lx, ly, zb_r - 0.01, B.TAIL_LAMP_R - 0.005, 0.006, "red", 36, 0.016, 1))
    tl.append(ring_z("fr", 0.0, 0.70, zb_r + 0.002, 0.026, 0.036, 0.008, "chrome", 28, 1))
    tl.append(disc_z("fc", 0.0, 0.70, zb_r - 0.004, 0.027, 0.004, "chrome", 28, 0.006, 1))
    parts.append(join(tl, "LampsRear"))
    parts.append(sweep("BumperRear", plan_path(B.Z_TAIL + 0.006, sum(B.REAR_BUMPER) / 2, 0.835, 0.15, B.Z_TAIL - 0.34, 1), BLADE, "chrome"))
    parts.append(box("PlateRear", (0.0, 0.415, B.Z_TAIL + 0.008), (0.40, 0.13, 0.01), "plate"))
    ex = disc_z("Exhaust", -0.42, 0.27, B.Z_TAIL - 0.45, 0.032, 0.50, "chrome", 20, 0.0, 1)
    parts.append(ex)

    # ---- stripes (bonnet), SS style: black with a pale pinstripe edge
    st = []
    for sgn in (1, -1):
        rows_pin = stripe_rows(0.026, 0.438, B.HOOD[0] + 0.105, B.HOOD[1] - 0.025, 0.065)
        rows_blk = stripe_rows(0.036, 0.428, B.HOOD[0] + 0.115, B.HOOD[1] - 0.035, 0.055)
        if sgn < 0:
            rows_pin = [(z, [-x for x in reversed(xs)]) for z, xs in rows_pin]
            rows_blk = [(z, [-x for x in reversed(xs)]) for z, xs in rows_blk]
        st.append(decal_grid("pin", tree, rows_pin, "pin", 0.0025))
        st.append(decal_grid("stripe", tree, rows_blk, "stripe", 0.004))
    parts.append(join(st, "Stripes"))

    # ---- side trim
    trim = []
    loop = inset_outline(B.DLO, -0.014)
    loop = loop + [loop[0]]
    dense = []
    for (a_, b_) in zip(loop, loop[1:]):
        for k in range(6):
            t = k / 6
            dense.append((a_[0] + (b_[0] - a_[0]) * t, a_[1] + (b_[1] - a_[1]) * t))
    dense.append(loop[0])
    for sd in (1, -1):
        trim.append(strip_on_side("dlo", tree, dense, 0.014, "chrome", 0.003, sd))
        h = shoot(tree, (sd * 1.5, 0.845, 0.595), (-sd, 0, 0))
        if h:
            x = h[0].x
            trim.append(box("handle", (x + sd * 0.008, 0.845, 0.595), (0.016, 0.022, 0.13), "chrome"))
    # Door mirror, driver's side (-x): stalk and a round head.
    h = shoot(tree, (-1.5, 0.975, -0.33), (1, 0, 0))
    if h:
        mx = h[0].x
        trim.append(box("mstalk", (mx - 0.05, 0.995, -0.33), (0.10, 0.018, 0.025), "chrome"))
        m = disc_z("mhead", mx - 0.10, 1.03, -0.31, 0.055, 0.03, "chrome", 24, 0.012, -1)
        trim.append(m)
    parts.append(join([t for t in trim if t], "Trim"))
    for ob in parts:
        if ob and ob.type == "MESH":
            finish(ob)
    return body, parts


def wells():
    """Arch liners: the inside of each wheel arch, normals toward the wheel (the shell was open
    to the hollow body behind the tyre)."""
    obs = []
    for az, which in zip(B.AXLES, ("front", "rear")):
        cy, r = B.arch_circle(which)
        for sx in (1, -1):
            xin = 0.50 if which == "front" else 0.62      # rear tubs stay outboard of the bench
            c = cylinder_x("well", az, cy, r + 0.015, sx * xin, sx * 0.90, 48, "well")
            bm = bmesh.new(); bm.from_mesh(c.data)
            # keep the inboard end disc (closes the arch), drop the outboard one and the liner
            # below the sill line
            drop = [f for f in bm.faces if (len(f.verts) > 4 and abs(f.calc_center_median().x) > 0.75)
                    or (len(f.verts) == 4 and f.calc_center_median().z < 0.30)]
            for f in drop:
                bm.faces.remove(f)
            bmesh.ops.reverse_faces(bm, faces=bm.faces)
            bm.to_mesh(c.data); bm.free()
            obs.append(c)
    return join(obs, "Wells")


def valances(body, y_top=0.465, reach=0.32):
    """Front and rear valances under the bumpers in the lower-band colour (black on the SS,
    body colour on the copper car). The body is cut along y_top first so the edge is straight."""
    names = [m.name for m in body.data.materials]
    if "paint" not in names or "black" not in names:
        return
    ip, ib = names.index("paint"), names.index("black")
    bm = bmesh.new(); bm.from_mesh(body.data)
    geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
    bmesh.ops.bisect_plane(bm, geom=geom, plane_co=(0, 0, y_top), plane_no=(0, 0, 1))
    for f in bm.faces:
        c = f.calc_center_median()
        zg = -c.y                                  # Godot z
        if f.material_index == ip and c.z < y_top and (zg < B.Z_NOSE + reach or zg > B.Z_TAIL - reach):
            f.material_index = ib
    bm.to_mesh(body.data); bm.free()



# ---------------------------------------------------------------- interior
def obox(name, c, s, matname, a=0.0, bevel=0.0, segs=2):
    """Box centred at c (Godot), size s=(w, h, d) on its own axes, tilted a rad about x (top
    goes rearward for a > 0), corners rounded by bevel."""
    ob = new_obj(name, [matname])
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    ca, sa = math.cos(a), math.sin(a)
    for v in bm.verts:
        lx, ly, lz = v.co.x * s[0], v.co.z * s[1], -v.co.y * s[2]
        y, z = ly * ca - lz * sa, ly * sa + lz * ca
        v.co = _b(c[0] + lx, c[1] + y, c[2] + z)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(ob.data)
    bm.free()
    if bevel > 0:
        m = ob.modifiers.new("bv", "BEVEL")
        m.width = bevel
        m.segments = segs
        m.limit_method = "NONE"
        apply(ob)
    return ob


def bucket(sx, x, parts):
    """High-back bucket seat (the SS photo): stitched rolls on cushion and back, side bolsters,
    an integrated head section."""
    # Cushion
    parts.append(obox("cush", (x, 0.40, 0.34), (0.50, 0.12, 0.50), "seat_side", -0.07, 0.03))
    for k in range(4):
        z = 0.15 + 0.115 * k
        parts.append(obox("roll", (x, 0.475 + 0.01 * (k / 3), z), (0.38, 0.05, 0.105), "seat", -0.07, 0.022, 3))
    for e in (-1, 1):
        parts.append(obox("bol", (x + e * 0.21, 0.49, 0.34), (0.08, 0.09, 0.48), "seat", -0.07, 0.03, 3))
    # Back: from (y 0.50, z 0.60), leaning back 0.30 rad, 0.72 m tall.
    a, base = 0.30, (0.50, 0.60)
    def at(t, n=0.0):
        return (base[0] + t * math.cos(a) + n * math.sin(a), base[1] + t * math.sin(a) - n * math.cos(a))
    # Shell: a lower back with wings and a narrower, rounded head section (high-back bucket).
    y, z = at(0.27)
    parts.append(obox("back", (x, y, z), (0.50, 0.54, 0.11), "seat_side", a, 0.05, 3))
    y, z = at(0.62)
    parts.append(obox("backh", (x, y, z), (0.36, 0.22, 0.10), "seat_side", a, 0.06, 3))
    for k in range(5):
        y, z = at(0.07 + 0.088 * k, 0.06)
        parts.append(obox("broll", (x, y, z), (0.34, 0.082, 0.05), "seat", a, 0.024, 3))
    for e in (-1, 1):
        y, z = at(0.25, 0.05)
        parts.append(obox("bbol", (x + e * 0.205, y, z), (0.085, 0.48, 0.08), "seat", a, 0.035, 3))
    y, z = at(0.63, 0.05)
    parts.append(obox("head", (x, y, z), (0.28, 0.16, 0.05), "seat", a, 0.035, 3))
    # Runner and recline knob
    parts.append(obox("rail", (x, 0.32, 0.36), (0.40, 0.03, 0.50), "black"))
    parts.append(obox("knob", (x + sx * 0.265, 0.47, 0.60), (0.02, 0.04, 0.04), "chrome", 0.0, 0.008))


def tub(name, x0, x1, y0, y1, z0, z1, matname):
    """An open-topped box seen from inside (floor, four walls, normals inward)."""
    ob = box(name, ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (x1 - x0, y1 - y0, z1 - z0), matname)
    bm = bmesh.new(); bm.from_mesh(ob.data)
    top = [f for f in bm.faces if f.normal.z > 0.9]
    bmesh.ops.delete(bm, geom=top, context="FACES")
    bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    bm.to_mesh(ob.data); bm.free()
    return ob


def bays():
    """Engine bay (inner fenders, firewall, radiator, a straight six with its air cleaner) and the
    boot tub: closed in by the panels, seen when the bonnet or the boot lid comes off."""
    p = [tub("bay", -0.60, 0.60, 0.30, 0.76, B.Z_NOSE + 0.07, B.HOOD[1] - 0.02, "bay")]
    p.append(box("rad", (0.0, 0.52, B.Z_NOSE + 0.10), (0.78, 0.36, 0.05), "black"))
    p.append(box("block", (0.0, 0.48, -1.10), (0.26, 0.28, 0.80), "engine"))
    p.append(box("head", (0.0, 0.655, -1.10), (0.22, 0.07, 0.76), "engine"))
    p.append(box("cover", (0.0, 0.705, -1.10), (0.20, 0.03, 0.70), "chrome"))
    p.append(disc_z("aircl", 0.0, 0.715, -1.10, 0.16, 0.05, "black", 24, 0.0, 1))
    ac = p[-1]
    # The disc faces along z; stand it on the engine (axis up).
    for v in ac.data.vertices:
        c = v.co.copy()
        gx, gy, gz = c.x, c.z, -c.y
        dz, dy = gz - (-1.10), gy - 0.715
        v.co = _b(gx, 0.715 + dz, -1.10 - dy)
    p.append(box("batt", (0.42, 0.62, -1.55), (0.16, 0.16, 0.24), "black"))
    p.append(tub("tub", -0.64, 0.64, 0.42, 0.80, B.BOOT[0] - 0.05, B.Z_TAIL - 0.08, "carpet"))
    return join(p, "Bays")


def _move_faces(src, name, keep):
    """Split the faces of `src` for which keep(centre_godot, normal_godot, material) is true into
    a new object `name` (a panel that can come off in a crash)."""
    ob = src.copy(); ob.data = src.data.copy(); ob.name = name
    bpy.context.collection.objects.link(ob)
    mats = [m.name if m else "" for m in src.data.materials]
    for target, want in ((ob, True), (src, False)):
        bm = bmesh.new(); bm.from_mesh(target.data)
        dead = []
        for f in bm.faces:
            c = f.calc_center_median(); n = f.normal
            hit = keep((c.x, c.z, -c.y), (n.x, n.z, -n.y), mats[f.material_index] if f.material_index < len(mats) else "")
            if hit != want:
                dead.append(f)
        bmesh.ops.delete(bm, geom=dead, context="FACES")
        bm.to_mesh(target.data); bm.free()
    return ob if len(ob.data.polygons) else None


def split_panels(objs):
    """Bonnet, boot lid and both doors (with their glass, door cards and handles) as their own
    objects, so the game can hinge and shed them whole (Daniel 2026-12-17: movable parts come
    off in crashes). Cut along the shut lines the body already has."""
    by = {o.name: o for o in objs if o}
    body = by["Body"]
    zd0, zd1 = B.Z_DOOR
    inner = ("carpet", "headliner")
    out = []
    out.append(_move_faces(body, "PanelBonnet", lambda c, n, m: m not in inner and n[1] > 0.3 and c[1] > 0.70
                           and c[2] < B.HOOD[1] - 0.002 and abs(c[0]) < B.HOOD[2] - 0.002))
    out.append(_move_faces(body, "PanelBoot", lambda c, n, m: m not in inner and n[1] > 0.3 and c[1] > 0.72
                           and B.BOOT[0] + 0.002 < c[2] < B.Z_TAIL and abs(c[0]) < B.BOOT[2] - 0.002))
    for sx, tag in ((-1, "L"), (1, "R")):
        def door(c, n, m, sx=sx):
            return m not in inner and c[0] * sx > 0.62 and zd0 + 0.003 < c[2] < zd1 - 0.003 \
                and 0.24 < c[1] < interp(B.BELT, c[2]) + 0.015
        out.append(_move_faces(body, "PanelDoor" + tag, door))
        if "Glass" in by:
            out.append(_move_faces(by["Glass"], "GlassDoor" + tag, lambda c, n, m, sx=sx: c[0] * sx > 0.50 and zd0 < c[2] < zd1))
        if "Interior" in by:
            out.append(_move_faces(by["Interior"], "DoorCard" + tag, lambda c, n, m, sx=sx: c[0] * sx > 0.60 and zd0 < c[2] < zd1))
        if "Trim" in by:
            out.append(_move_faces(by["Trim"], "TrimDoor" + tag, lambda c, n, m, sx=sx: c[0] * sx > 0.60 and zd0 < c[2] < zd1
                                   and c[1] < interp(B.BELT, c[2]) + 0.03))
    return [o for o in out if o]


def interior():
    parts = []
    for sx in (-1, 1):
        bucket(sx, sx * 0.375, parts)
    # Rear bench and parcel shelf.
    parts.append(obox("rcush", (0.0, 0.42, 1.18), (1.18, 0.14, 0.48), "seat_side", -0.06, 0.03))
    for k in range(3):
        parts.append(obox("rroll", (0.0, 0.50, 1.02 + 0.13 * k), (1.16, 0.05, 0.12), "seat", -0.06, 0.022, 3))
    a = 0.42
    for k in range(4):
        t = 0.08 + 0.11 * k
        parts.append(obox("rback", (0.0, 0.52 + t * math.cos(a), 1.46 + t * math.sin(a) - 0.04), (1.20, 0.10, 0.06), "seat", a, 0.022, 3))
    parts.append(obox("rbackb", (0.0, 0.52 + 0.25 * math.cos(a), 1.50 + 0.25 * math.sin(a)), (1.24, 0.52, 0.08), "seat_side", a, 0.03))
    parts.append(obox("shelf", (0.0, 0.985, 1.80), (1.20, 0.02, 0.30), "door"))
    # Dash (lartbr interior photo: flat dash, three dials in a pocket ahead of the driver,
    # glovebox right, radio and clock centre).
    # Dash: flat pad under the windscreen base and a full-width face; the three dials sit in a
    # raised binnacle on the pad edge so the driver reads them over the wheel hub and under its
    # rim (Daniel 2026-12-18: "they are covered now"). Dial markers: y 0.98, z -0.553. Pad top 0.91 and face top 0.89 stay under the eye-to-dial-bottom line (the pad edge read as a black bar across the dials).
    parts.append(obox("dtop", (0.0, 0.90, -0.68), (1.48, 0.02, 0.36), "dash", 0.0, 0.008))
    parts.append(obox("dash", (0.0, 0.755, -0.75), (1.46, 0.27, 0.22), "dash", 0.0, 0.008))
    parts.append(obox("dface", (0.0, 0.755, -0.605), (1.46, 0.27, 0.07), "dash", 0.0, 0.008))
    parts.append(obox("pod", (-0.375, 0.98, -0.62), (0.40, 0.125, 0.12), "dash", 0.0, 0.02))
    parts.append(obox("podbg", (-0.375, 0.98, -0.561), (0.35, 0.10, 0.004), "gauge_bg"))
    parts.append(obox("brow", (-0.375, 1.046, -0.60), (0.42, 0.018, 0.10), "dash", 0.0, 0.008))
    for e in (-1, 1):
        parts.append(obox("cheek", (-0.375 + e * 0.195, 0.98, -0.572), (0.022, 0.12, 0.05), "dash", 0.0, 0.006))
    parts.append(obox("podrim", (-0.375, 0.921, -0.560), (0.36, 0.006, 0.006), "chrome"))
    parts.append(obox("glove", (0.40, 0.77, -0.568), (0.38, 0.13, 0.008), "dash", 0.0, 0.004))
    parts.append(obox("gline", (0.40, 0.84, -0.566), (0.38, 0.008, 0.006), "chrome"))
    parts.append(obox("radio", (0.0, 0.73, -0.566), (0.19, 0.055, 0.01), "black"))
    parts.append(obox("rface", (0.0, 0.73, -0.560), (0.17, 0.035, 0.004), "chrome"))
    for e in (-1, 1):
        parts.append(obox("rknob", (e * 0.07, 0.73, -0.552), (0.018, 0.018, 0.014), "black", 0.0, 0.005))
    parts.append(obox("clock", (0.0, 0.84, -0.567), (0.07, 0.07, 0.008), "gauge_bg", 0.0, 0.01))
    parts.append(obox("dstripe", (0.0, 0.875, -0.567), (1.40, 0.012, 0.004), "chrome"))
    parts.append(obox("crim", (0.0, 0.84, -0.565), (0.08, 0.08, 0.004), "chrome", 0.0, 0.012))
    parts.append(obox("knee", (0.0, 0.60, -0.70), (1.40, 0.10, 0.14), "dash", -0.5, 0.02))
    # Console, shifter (four on the floor), tray.
    parts.append(obox("tunnel", (0.0, 0.36, -0.30), (0.26, 0.14, 0.82), "carpet", 0.0, 0.04))
    parts.append(obox("cons", (0.0, 0.46, -0.20), (0.22, 0.10, 0.52), "dash", 0.0, 0.015))
    parts.append(obox("tray", (0.0, 0.515, 0.02), (0.16, 0.012, 0.16), "black"))
    parts.append(obox("boot", (0.0, 0.53, -0.26), (0.09, 0.04, 0.09), "black", 0.0, 0.02))
    parts.append(obox("stick", (0.0, 0.61, -0.27), (0.014, 0.15, 0.014), "chrome", -0.12))
    parts.append(obox("ball", (0.0, 0.69, -0.28), (0.045, 0.045, 0.045), "black", 0.0, 0.02, 3))
    parts.append(obox("hbrake", (0.0, 0.53, 0.18), (0.04, 0.03, 0.20), "black", 0.20, 0.01))
    # Pedals: clutch, brake, gas (driver -x).
    for (px, w) in ((-0.52, 0.07), (-0.41, 0.08), (-0.27, 0.06)):
        parts.append(obox("pedal", (px, 0.42, -0.70), (w, 0.08, 0.012), "black", -0.5, 0.005))
        parts.append(obox("parm", (px, 0.52, -0.73), (0.012, 0.18, 0.012), "black", -0.3))
    # Door cards: armrest with a chrome pull, window crank, speaker grille.
    for sx in (-1, 1):
        x = sx * 0.735
        parts.append(obox("arm", (x - sx * 0.02, 0.66, 0.10), (0.06, 0.05, 0.42), "seat", 0.0, 0.015))
        parts.append(obox("pull", (x - sx * 0.04, 0.73, 0.02), (0.012, 0.012, 0.20), "chrome", 0.0, 0.004))
        parts.append(obox("crank", (x - sx * 0.015, 0.78, 0.30), (0.012, 0.012, 0.09), "chrome", 0.6, 0.004))
        parts.append(obox("spk", (x - sx * 0.005, 0.45, -0.25), (0.01, 0.13, 0.13), "black", 0.0, 0.02))
        parts.append(obox("dstrip", (x - sx * 0.005, 0.86, 0.05), (0.01, 0.008, 0.95), "chrome"))
        parts.append(obox("lock", (x - sx * 0.02, 0.945, 0.40), (0.008, 0.03, 0.008), "chrome", 0.0, 0.003))
    ob = join(parts, "Interior")
    finish(ob)
    return ob


def inner_skin(body):
    """Cavity faces (material trim): floor -> carpet, roof -> headliner, the rest -> door card."""
    for n in ("carpet", "headliner", "door"):
        body.data.materials.append(mat(n))
    names = [m.name for m in body.data.materials]
    it, ic, ih, idr = names.index("trim"), names.index("carpet"), names.index("headliner"), names.index("door")
    for p in body.data.polygons:
        if p.material_index != it:
            continue
        if p.normal.z > 0.55:
            p.material_index = ic
        elif p.normal.z < -0.45 and p.center.z > 1.05:
            p.material_index = ih
        else:
            p.material_index = idr


# ---------------------------------------------------------------- finish / export / views
def finish(ob):
    bpy.context.view_layer.objects.active = ob
    for p in ob.data.polygons:
        p.use_smooth = True
    ob.data.set_sharp_from_angle(angle=math.radians(34))
    wn = ob.modifiers.new("wn", "WEIGHTED_NORMAL")
    wn.keep_sharp = True
    apply(ob)


def views(out):
    os.makedirs(out, exist_ok=True)
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.display.shading.light = "STUDIO"
    sc.display.shading.color_type = "MATERIAL"
    sc.display.shading.show_cavity = True
    sc.display.shading.show_object_outline = True
    sc.render.film_transparent = False
    sc.world = sc.world or bpy.data.worlds.new("w")
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    shots = {
        # name: (ortho, location, look at, ortho scale / lens, resolution)
        # Same scale and framing as the side reference photo (2048x1464, 2.434 mm/px), for overlays.
        "side": (True, _b(8, 1.0435, 0.3159), _b(0, 1.0435, 0.3159), 2048 * B.PX, (2048, 1464)),
        "front": (True, _b(0, 0.70, -8), _b(0, 0.70, 0), 2.6, (1400, 1000)),
        "rear": (True, _b(0, 0.70, 8), _b(0, 0.70, 0), 2.6, (1400, 1000)),
        "top": (True, _b(0, 8, 0.36), _b(0, 0, 0.36), 5.6, (2048, 1000)),
        "q34": (False, _b(-4.2, 1.5, -5.0), _b(0, 0.6, 0.1), 50, (1600, 1000)),
        "r34": (False, _b(-4.0, 1.7, 5.4), _b(0, 0.6, 0.3), 50, (1600, 1000)),
        # Interior cutaways: the near plane slices the passenger side away (door-off view), and
        # one from the rear bench forward.
        "int_cut": (False, _b(3.0, 1.35, 0.15), _b(-0.1, 0.72, -0.05), 26, (1600, 1000)),
        "int_rear": (False, _b(0.05, 1.20, 1.30), _b(-0.30, 0.82, -0.62), 20, (1600, 1000)),
    }
    clip = {}
    # Door-off copy of the body for the cutaways: everything outboard of x 0.70 on the passenger
    # side cut away.
    body = bpy.data.objects.get("Body")
    cut = None
    if body:
        cut = body.copy(); cut.data = body.data.copy(); cut.name = "BodyCut"
        sc.collection.objects.link(cut)
        bm = bmesh.new(); bm.from_mesh(cut.data)
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0.70, 0, 0),
                               plane_no=(1, 0, 0), clear_outer=True)
        bm.to_mesh(cut.data); bm.free()
        cut.hide_render = True
    cut_hide = [o for o in sc.objects if o.name in ("Body", "Glass", "Trim", "Stripes")]
    for n, (ortho, loc, at, sc_, res) in shots.items():
        cam.data.type = "ORTHO" if ortho else "PERSP"
        if ortho:
            cam.data.ortho_scale = sc_
        else:
            cam.data.lens = sc_
        cam.location = loc
        d = at - loc
        cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
        if n == "top":
            cam.rotation_euler = (0.0, 0.0, math.pi * 0.5)
        cam.data.clip_start = clip.get(n, 0.05)
        inside = n.startswith("int_")
        for o in cut_hide:
            o.hide_render = inside if (n == "int_cut" or o.name == "Glass") else False
        if cut:
            cut.hide_render = n != "int_cut"
        sc.render.resolution_x, sc.render.resolution_y = res
        sc.render.filepath = os.path.join(out, n + ".png")
        bpy.ops.render.render(write_still=True)


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    ap = argparse.ArgumentParser()
    ap.add_argument("--stage", default="blockout")
    ap.add_argument("--out", default="")
    ap.add_argument("--render", default="")
    ap.add_argument("--ratio", type=float, default=1.0)
    ap.add_argument("--game", action="store_true", help="game asset: bays + split panels (use with --ratio 0.4)")
    a = ap.parse_args(argv)
    global GAME_RATIO
    GAME_RATIO = a.ratio
    bpy.ops.wm.read_factory_settings(use_empty=True)
    if a.stage == "blockout":
        body = blockout()
        finish(body)
        objs = [body]
    else:
        body, parts = exterior()
        w = wheel()
        objs = [body] + parts + [w, interior(), wells()]
        if a.game:
            objs += [bays()] + split_panels(objs)
        # Four wheel copies for the Blender views only (Godot uses "Wheel" on its own wheel nodes).
        for az in B.AXLES:
            for sx in (1, -1):
                c = w.copy(); c.data = w.data
                bpy.context.collection.objects.link(c)
                c.location = _b(sx * 0.77, B.WHEEL_R, az)
                c.scale = (sx, 1, 1)
                c.name = "view_wheel"
        w.hide_render = True
    tris = 0
    for ob in objs:
        if ob and ob.type == "MESH":
            t = sum(len(p.vertices) - 2 for p in ob.data.polygons)
            tris += t
            print("%-14s %7d" % (ob.name, t))
    print("total tris", tris)
    if a.render:
        views(a.render)
    if a.out:
        for ob in bpy.data.objects:
            ob.select_set(ob.name not in ("cam", "BodyCut") and not ob.name.startswith("view_wheel"))
        bpy.ops.export_scene.gltf(filepath=a.out, export_format="GLB", export_yup=True, export_apply=True,
                                  use_selection=True)


main()
