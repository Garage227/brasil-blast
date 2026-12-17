"""Blender-side checks for the car clean-up passes (2026-12-17).

Run with Blender 4.2+ (or the `bpy` wheel) on GLBs written by tools/car_lab.tscn --glb=DIR:

    blender -b -P tools/blender/car_check.py -- --glb DIR [--kinds coupe,police_sedan] [--out DIR] [--clay]
    python tools/blender/car_check.py --glb DIR ...          (with `pip install bpy`)

Per kind it reports, as JSON + a short text table:
  * tris per node, duplicate (unwelded) vertices, non-manifold edges, degenerate faces;
  * FLOATING parts: every loose island of the trim/ends/front/back meshes whose nearest point
    on any other geometry of the car is further than --gap (default 6 mm). That is the
    "headlight not attached to the car front" bug, measured instead of eyeballed;
  * with --clay, Workbench clay renders (3/4 front, 3/4 rear, side, front) with cavity and
    outline, so the shape reads without the paint pages.

Read-only on the game: it only reads the GLBs and writes the report and renders to --out.
"""
import argparse
import json
import math
import os
import sys

import bpy  # first: with the pip wheel, bmesh/mathutils only exist once bpy is loaded
import bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree

ATTACH_ROLES = ("Front", "Ends", "Back", "Trim", "GreenhouseTrim", "Exhaust")


def args():
    argv = sys.argv
    argv = argv[argv.index("--") + 1:] if "--" in argv else argv[1:]
    p = argparse.ArgumentParser()
    p.add_argument("--glb", required=True)
    p.add_argument("--kinds", default="")
    p.add_argument("--out", default="")
    p.add_argument("--gap", type=float, default=0.006)
    p.add_argument("--clay", action="store_true")
    p.add_argument("--res", default="1280x720")
    return p.parse_args(argv)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def world_bmesh(ob, weld=0.0005):
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bm.transform(ob.matrix_world)
    raw = len(bm.verts)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=weld)
    return bm, raw - len(bm.verts)


def islands(bm):
    bm.verts.ensure_lookup_table()
    seen = set()
    out = []
    for f in bm.faces:
        if f.index in seen:
            continue
        stack = [f]
        group = []
        seen.add(f.index)
        while stack:
            g = stack.pop()
            group.append(g)
            for e in g.edges:
                for h in e.link_faces:
                    if h.index not in seen:
                        seen.add(h.index)
                        stack.append(h)
        out.append(group)
    return out


def role(name):
    base = name.split("__")[-1]
    for r in ATTACH_ROLES:
        if base.startswith(r):
            return r
    return base


def check_kind(path, gap):
    reset()
    bpy.ops.import_scene.gltf(filepath=path)
    obs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    report = {"nodes": {}, "floating": [], "tris": 0}
    per = {}
    for o in obs:
        bm, dupes = world_bmesh(o)
        bm.faces.ensure_lookup_table()
        tris = sum(len(f.verts) - 2 for f in bm.faces)
        nm = sum(1 for e in bm.edges if not e.is_manifold)
        degen = sum(1 for f in bm.faces if f.calc_area() < 1e-8)
        report["nodes"][o.name] = {"tris": tris, "unwelded": dupes, "non_manifold_edges": nm, "degenerate": degen}
        report["tris"] += tris
        per[o.name] = bm
    # Floating assemblies: islands of the attached parts (a lens, a bezel, a grille bar) are joined
    # when they touch (within `gap`) or interpenetrate; an assembly must reach an anchor (body,
    # cabin, underbody). A lamp cluster stuck to its grille that floats off the nose is caught too.
    parts = []           # (node, faces, BVH, verts)
    anchors = []
    for name, bm in per.items():
        if role(name) not in ATTACH_ROLES:
            anchors.append(BVHTree.FromBMesh(bm))
            continue
        for group in islands(bm):
            sub = bmesh.new()
            vmap = {}
            for f in group:
                vs = []
                for v in f.verts:
                    if v not in vmap:
                        vmap[v] = sub.verts.new(v.co)
                    vs.append(vmap[v])
                try:
                    sub.faces.new(vs)
                except ValueError:
                    pass
            parts.append((name, len(group), BVHTree.FromBMesh(sub), [v.co.copy() for v in sub.verts]))
            sub.free()

    def touch(t, vs, other):
        if t.overlap(other):
            return 0.0
        best = 1e9
        for co in vs:
            hit = other.find_nearest(co, 1.0)
            if hit[0] is not None and hit[3] < best:
                best = hit[3]
                if best <= gap:
                    break
        return best

    n = len(parts)
    parent = list(range(n))

    def find(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i
    anchored = [False] * n
    gaps = [1e9] * n
    for i, (nm, nf, t, vs) in enumerate(parts):
        for at in anchors:
            d = touch(t, vs, at)
            gaps[i] = min(gaps[i], d)
            if d <= gap:
                anchored[i] = True
                break
    for i in range(n):
        for j in range(i + 1, n):
            if find(i) == find(j):
                continue
            if touch(parts[i][2], parts[i][3], parts[j][2]) <= gap:
                parent[find(i)] = find(j)
    comp_anchor = {}
    for i in range(n):
        r = find(i)
        comp_anchor[r] = comp_anchor.get(r, False) or anchored[i]
    comps = {}
    for i in range(n):
        if not comp_anchor[find(i)]:
            comps.setdefault(find(i), []).append(i)
    for r, members in comps.items():
        vs = [co for i in members for co in parts[i][3]]
        lo = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
        hi = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
        c = (lo + hi) * 0.5
        # glTF is Y-up; Blender imports it Z-up with Godot's +z as -y.
        report["floating"].append({"node": ",".join(sorted({parts[i][0] for i in members})),
            "gap_m": round(min(gaps[i] for i in members), 4), "islands": len(members),
            "centre_godot": [round(c.x, 3), round(c.z, 3), round(-c.y, 3)],
            "size": [round(hi.x - lo.x, 3), round(hi.z - lo.z, 3), round(hi.y - lo.y, 3)]})
    for bm in per.values():
        bm.free()
    return report


def clay(path, out_dir, kind, res):
    reset()
    bpy.ops.import_scene.gltf(filepath=path)
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    w, h = (int(x) for x in res.split("x"))
    sc.render.resolution_x, sc.render.resolution_y = w, h
    sh = sc.display.shading
    sh.light = "STUDIO"
    sh.color_type = "SINGLE"
    sh.single_color = (0.72, 0.70, 0.66)
    sh.show_cavity = True
    sh.cavity_type = "BOTH"
    sh.show_object_outline = True
    sh.show_specular_highlight = True
    sc.display.shading.background_type = "WORLD" if hasattr(sh, "background_type") else None
    world = bpy.data.worlds.new("w")
    world.color = (0.58, 0.62, 0.66)
    sc.world = world
    # Ground plate under the wheels.
    bpy.ops.mesh.primitive_plane_add(size=30)
    cam_data = bpy.data.cameras.new("cam")
    cam_data.lens = 55
    cam = bpy.data.objects.new("cam", cam_data)
    sc.collection.objects.link(cam)
    sc.camera = cam
    target = Vector((0, -0.1, 0.6))
    views = {"clay_front34": (-5.6, 6.6, 2.0), "clay_rear34": (5.4, -6.8, 2.1), "clay_side": (-9.5, -0.1, 0.8), "clay_front": (0, 9.0, 0.9)}
    for n, (x, y, z) in views.items():
        cam.location = Vector((x, y, z))
        d = target - cam.location
        cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(out_dir, "%s_%s.png" % (kind, n))
        bpy.ops.render.render(write_still=True)


def main():
    a = args()
    out = a.out or a.glb
    os.makedirs(out, exist_ok=True)
    kinds = [k for k in a.kinds.split(",") if k] or sorted(f[:-4] for f in os.listdir(a.glb) if f.endswith(".glb"))
    full = {}
    lines = []
    for k in kinds:
        path = os.path.join(a.glb, k + ".glb")
        r = check_kind(path, a.gap)
        full[k] = r
        nm = sum(n["non_manifold_edges"] for n in r["nodes"].values())
        uw = sum(n["unwelded"] for n in r["nodes"].values())
        lines.append("%-13s tris %6d  floating %3d  unwelded %6d  open-edges %6d" % (k, r["tris"], len(r["floating"]), uw, nm))
        for f in r["floating"]:
            lines.append("    floating %-28s gap to body %6.3f m, %d pieces, at %s size %s" % (f["node"], f["gap_m"], f["islands"], f["centre_godot"], f["size"]))
        if a.clay:
            clay(path, out, k, a.res)
    with open(os.path.join(out, "car_check.json"), "w") as fh:
        json.dump(full, fh, indent=1)
    with open(os.path.join(out, "car_check.txt"), "w") as fh:
        fh.write("\n".join(lines) + "\n")
    print("\n".join(lines))


if __name__ == "__main__":
    main()
