class_name PeopleKit
extends RefCounted
## LOOK-DEV (characters, 2026-12-06), not wired into the game. Builds a posable low-poly person
## from a cast spec in one of three art directions, so Daniel can pick one before any production:
##   A "Bloco"   - closest to the 1997 reference spirit: 6-sided faceted lofts, flat colour, faceless.
##   B "Gibi"    - pulp comic: big heads and hands, 8 sides, ink outline, pixel-painted faces.
##   C "Retrato" - natural proportions, 12 sides, smooth shading, painted faces and fabrics.
## Every part is a loft of rings hung under a joint (Node3D), so a pose is a few joint angles.
## The figure faces -Z with its feet at the origin; its right hand is +X.

const STYLES := {
	"A": {"name": "Bloco", "sides": 6, "head_sides": 6, "flat": true, "head": 1.08, "hands": 1.15,
		"outline": 0.0, "faces": false, "tex": 0, "build": 1.08, "spec": 0.15},
	"B": {"name": "Gibi", "sides": 8, "head_sides": 8, "flat": true, "head": 1.3, "hands": 1.45,
		"outline": 0.011, "toon": true, "faces": true, "tex": 32, "build": 1.12, "spec": 0.2},
	"C": {"name": "Retrato", "sides": 12, "head_sides": 14, "flat": false, "head": 1.06, "hands": 1.0,
		"outline": 0.0, "faces": true, "tex": 64, "build": 1.0, "spec": 0.12},
	# Daniel's pick (2026-12-06): A's faceted bodies with B's fabrics and details, adult and hard:
	# smaller heads, broad shoulders, angular jaws, shadowed eye sockets instead of cartoon eyes.
	"D": {"name": "Bloco+", "sides": 6, "head_sides": 6, "flat": true, "head": 0.95, "hands": 1.0,
		"outline": 0.0, "faces": true, "hard": true, "block": true, "tex": 32, "build": 1.16, "spec": 0.15},
}

const POSES := {
	"stand": {"sh_L": Vector3(0, 0, -8), "sh_R": Vector3(0, 0, 8), "el_L": Vector3(8, 0, 0), "el_R": Vector3(8, 0, 0)},
	"relaxed": {"sh_L": Vector3(4, 0, -6), "sh_R": Vector3(-6, 0, 10), "el_L": Vector3(14, 0, 0), "el_R": Vector3(20, 0, 0),
		"hip_L": Vector3(0, 0, -3), "hip_R": Vector3(4, 0, 6), "kn_R": Vector3(-8, 0, 0), "chest": Vector3(0, 6, 0), "head": Vector3(0, -8, 0)},
	"hips": {"sh_L": Vector3(-10, 0, -38), "sh_R": Vector3(-10, 0, 38), "el_L": Vector3(70, -40, 0), "el_R": Vector3(70, 40, 0),
		"hip_L": Vector3(0, 0, -6), "hip_R": Vector3(0, 0, 6)},
	"talk": {"sh_L": Vector3(0, 0, -8), "sh_R": Vector3(40, 0, 16), "el_L": Vector3(10, 0, 0), "el_R": Vector3(70, 0, 0),
		"wr_R": Vector3(0, 0, 0), "head": Vector3(-4, 10, 0), "chest": Vector3(0, -6, 0)},
	"point": {"sh_R": Vector3(80, 0, 10), "el_R": Vector3(4, 0, 0), "sh_L": Vector3(0, 0, -10), "el_L": Vector3(12, 0, 0),
		"chest": Vector3(0, 10, 0), "head": Vector3(0, 6, 0)},
	"cross": {"sh_L": Vector3(28, 0, 8), "sh_R": Vector3(28, 0, -8), "el_L": Vector3(95, -60, 0), "el_R": Vector3(95, 60, 0),
		"hip_L": Vector3(0, 0, -5), "hip_R": Vector3(0, 0, 5)},
	"lean": {"sh_L": Vector3(-20, 0, -10), "sh_R": Vector3(10, 0, 12), "el_L": Vector3(20, 0, 0), "el_R": Vector3(60, 0, 0),
		"chest": Vector3(-4, -10, 0), "hips": Vector3(0, 0, 4), "hip_L": Vector3(0, 0, -4), "hip_R": Vector3(10, 0, 12), "kn_R": Vector3(-12, 0, 0)},
	"work": {"chest": Vector3(28, 0, 0), "head": Vector3(-14, 0, 0), "sh_L": Vector3(50, 0, -6), "sh_R": Vector3(60, 0, 8),
		"el_L": Vector3(40, 0, 0), "el_R": Vector3(30, 0, 0), "hip_L": Vector3(-18, 0, -6), "hip_R": Vector3(-18, 0, 6), "kn_L": Vector3(-10, 0, 0), "kn_R": Vector3(-10, 0, 0)},
	"gun": {"sh_L": Vector3(62, 0, 14), "sh_R": Vector3(62, 0, -14), "el_L": Vector3(30, 0, 0), "el_R": Vector3(30, 0, 0),
		"chest": Vector3(8, 0, 0), "hip_L": Vector3(-6, 0, -6), "hip_R": Vector3(6, 0, 6)},
	"drive": {"hip_L": Vector3(82, 0, -6), "hip_R": Vector3(82, 0, 6), "kn_L": Vector3(-78, 0, 0), "kn_R": Vector3(-74, 0, 0),
		"chest": Vector3(-8, 0, 0), "sh_L": Vector3(58, 0, 12), "sh_R": Vector3(58, 0, -12), "el_L": Vector3(38, 0, 0), "el_R": Vector3(38, 0, 0)},
	"ride": {"hip_L": Vector3(82, 0, -8), "hip_R": Vector3(82, 0, 8), "kn_L": Vector3(-80, 0, 0), "kn_R": Vector3(-80, 0, 0),
		"chest": Vector3(-10, 18, 0), "head": Vector3(-6, 50, 0), "sh_L": Vector3(40, 0, 18), "sh_R": Vector3(20, 0, 30), "el_L": Vector3(60, 0, 0), "el_R": Vector3(50, 0, 0)},
	"sit": {"hip_L": Vector3(85, 0, -8), "hip_R": Vector3(85, 0, 10), "kn_L": Vector3(-85, 0, 0), "kn_R": Vector3(-85, 0, 0),
		"sh_L": Vector3(30, 0, -6), "sh_R": Vector3(34, 0, 6), "el_L": Vector3(50, 0, 0), "el_R": Vector3(50, 0, 0)},
	"gunner": {"chest": Vector3(14, 0, 0), "sh_R": Vector3(42, 0, -14), "el_R": Vector3(62, 0, 0), "sh_L": Vector3(46, 0, 20), "el_L": Vector3(66, -20, 0),
		"hip_L": Vector3(-8, 0, -12), "hip_R": Vector3(10, 0, 12), "kn_L": Vector3(-14, 0, 0), "head": Vector3(-8, 0, 0)},
	"lean_out": {"chest": Vector3(0, 0, 18), "head": Vector3(0, -20, -10), "sh_R": Vector3(80, 0, 0), "el_R": Vector3(8, 0, 0),
		"sh_L": Vector3(60, 0, 30), "el_L": Vector3(30, 0, 0), "hip_L": Vector3(82, 0, -6), "hip_R": Vector3(82, 0, 6), "kn_L": Vector3(-80, 0, 0), "kn_R": Vector3(-80, 0, 0)},
	"walk_a": {"hip_L": Vector3(22, 0, -2), "hip_R": Vector3(-18, 0, 2), "kn_R": Vector3(-24, 0, 0), "kn_L": Vector3(-6, 0, 0),
		"sh_L": Vector3(-20, 0, -6), "sh_R": Vector3(22, 0, 6), "el_L": Vector3(10, 0, 0), "el_R": Vector3(26, 0, 0)},
	"walk_b": {"hip_R": Vector3(22, 0, 2), "hip_L": Vector3(-18, 0, -2), "kn_L": Vector3(-24, 0, 0), "kn_R": Vector3(-6, 0, 0),
		"sh_R": Vector3(-20, 0, 6), "sh_L": Vector3(22, 0, -6), "el_R": Vector3(10, 0, 0), "el_L": Vector3(26, 0, 0)},
	"dance": {"sh_L": Vector3(130, 0, -30), "sh_R": Vector3(20, 0, 50), "el_L": Vector3(30, 0, 0), "el_R": Vector3(60, 0, 0),
		"chest": Vector3(0, 14, -8), "hips": Vector3(0, -8, 6), "hip_R": Vector3(14, 0, 10), "kn_R": Vector3(-24, 0, 0), "head": Vector3(-10, 0, 8)},
}

static var _white: ImageTexture
static var _shader: Shader
static var car_match := true     ## people lit like the approved car look (painted light + glint on hard materials)
static var sun_dir := Vector3.ZERO
## Bible v3 (2026-12-06): people at the cars' geometry level. Bloco+ only: 8-sided body lofts with
## extra muscle rings, block hands with finger slabs, soled shoes, collars, lapels, buttons, belts,
## pockets, cuffs, two-part ears and hair chunks. The head stays 6-sided and planar.
static var hi := true
static var _outline: Shader
static var _toon: Shader
## v5 polish (2026-12-08, Daniel: "polish the art to look way better, more unique within our style"):
## Bloco+ people go fully solid like the cars. No painted face page: eye sockets, eye slits, brows
## and the mouth are geometry laid on the head's planes, crisp at native 3440x1440 (Daniel
## 2026-12-07: no stair-stepped texels). Trapezius slope, V-taper, fuller limbs and hands; hair and
## jeans in flat colour; the torso page (open collars, stripes) painted at 128 px and sampled smooth.
static var v5 := true


## Build a person. `spec` is a cast entry (see PeopleCast); `style` is "A", "B" or "C".
static func build(spec: Dictionary, style: String, pose := "stand") -> Node3D:
	var f := _Fig.new(spec, STYLES[style], style)
	f.make()
	f.root.set_meta("spec", spec)
	apply_pose(f.root, pose)
	return f.root


## One mesh for a whole person (crowds, many copies): every part baked into the root's space, one surface
## per material, so a MultiMesh draws a figure in as many calls as it has materials (2-4), not ~80.
## lite = the body at crowd detail (6-sided lofts, mitten hands, no v3 extras): about a third of the triangles.
static func merged(spec: Dictionary, style := "D", pose := "stand", lite := true) -> ArrayMesh:
	var was := hi
	hi = not lite
	var root := build(spec, style, pose)
	hi = was
	var by_mat := {}
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if not n is MeshInstance3D:
			continue
		var mi := n as MeshInstance3D
		var xf := Transform3D.IDENTITY
		var p: Node = mi
		while p != root and p is Node3D:
			xf = (p as Node3D).transform * xf
			p = p.get_parent()
		var mat: Material = mi.material_override
		if not by_mat.has(mat):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			by_mat[mat] = st
		(by_mat[mat] as SurfaceTool).append_from(mi.mesh, 0, xf)
	var out := ArrayMesh.new()
	for mat: Material in by_mat:
		var st: SurfaceTool = by_mat[mat]
		st.index()
		out = st.commit(out)
		out.surface_set_material(out.get_surface_count() - 1, mat)
	root.free()
	return out


static func apply_pose(root: Node3D, pose: String) -> void:
	var j: Dictionary = root.get_meta("joints")
	for k in j:
		(j[k] as Node3D).rotation = Vector3.ZERO
	var p: Dictionary = POSES.get(pose, POSES.stand)
	for k in p:
		if j.has(k):
			(j[k] as Node3D).rotation_degrees = p[k]
	# Seated poses drop the hips onto the seat: the root then sits at seat height.
	var seated := pose in ["drive", "ride", "sit", "lean_out"]
	(j["hips"] as Node3D).position.y = 0.0 if seated else float(root.get_meta("leg"))
	root.set_meta("pose", pose)


## World height of the eyes above the root for this pose (to place drivers by the camera eye).
static func joint(root: Node3D, name: String) -> Node3D:
	return (root.get_meta("joints") as Dictionary)[name]


static func white() -> ImageTexture:
	if _white == null:
		var im := Image.create(2, 2, false, Image.FORMAT_RGBA8)
		im.fill(Color.WHITE)
		_white = ImageTexture.create_from_image(im)
	return _white


static func material(st: Dictionary, tex: Texture2D = null) -> ShaderMaterial:
	if _shader == null:
		_shader = load("res://art/people/person.gdshader")
		_outline = load("res://art/people/outline.gdshader")
		_toon = load("res://art/people/person_toon.gdshader")
	var m := ShaderMaterial.new()
	m.shader = _toon if st.get("toon", false) else _shader
	var t: Texture2D = tex if tex else white()
	m.set_shader_parameter("tex", t)
	m.set_shader_parameter("tex_s", t)
	m.set_shader_parameter("smooth_tex", not st.flat or (v5 and st.get("block", false)))
	m.set_shader_parameter("flat_shade", st.flat)
	m.set_shader_parameter("specular", st.spec)
	m.set_shader_parameter("rim", 0.0 if st.flat else 0.1)
	if car_match:
		m.set_shader_parameter("painted", 1.0)
		m.set_shader_parameter("sun_dir", sun_dir)
	if float(st.outline) > 0.0:
		var o := ShaderMaterial.new()
		o.shader = _outline
		o.set_shader_parameter("width", st.outline)
		m.next_pass = o
	return m


## ---------------------------------------------------------------------------------------------
class _Fig:
	var s: Dictionary
	var st: Dictionary
	var style: String
	var root := Node3D.new()
	var joints := {}
	var sides := 6
	var hs := 1.0          # head scale
	var k := 1.0           # overall scale (height / 1.75)
	var g := 1.0           # girth
	var b := 1.0           # shoulder build
	var fem := false
	var skin: Color
	var mats := {}
	var tex_n := 0
	var key_col := Color(0, 0, 0, 0)   ## ring colour that shows the painted page
	var surf := {}   ## shell name -> {rings, n, arc}: where details may sit (no floating, no poke-through)

	func _init(spec: Dictionary, sty: Dictionary, sname: String) -> void:
		s = spec
		st = sty
		style = sname
		sides = st.sides
		hs = float(st.head) * float(s.get("head", 1.0))
		k = float(s.get("height", 1.75)) / 1.75
		g = float(s.get("girth", 1.0))
		fem = s.get("sex", "m") == "f"
		b = float(s.get("build", 1.0)) * (0.86 if fem else 1.0) * float(st.build)
		skin = s.get("skin", Color(0.72, 0.52, 0.38))
		tex_n = st.tex
		if PeopleKit.hi and st.get("block", false):
			sides = 8
		root.name = str(s.get("name", "person"))

	func v5b() -> bool:
		return PeopleKit.v5 and st.get("block", false)

	func col(key: String, def := Color(0.5, 0.5, 0.5)) -> Color:
		return s.get(key, def)

	func has(x: String) -> bool:
		return x in s.get("extras", [])

	# ---- joints -------------------------------------------------------------------------------
	func make() -> void:
		var leg := (0.41 + 0.40 + 0.075) * k
		root.set_meta("leg", leg)
		var hips := _j("hips", root, Vector3(0, leg, 0))
		var chest := _j("chest", hips, Vector3(0, 0.10 * k, 0))
		var torso_h := 0.47 * k
		var neck := _j("neck", chest, Vector3(0, torso_h, 0))
		var head := _j("head", neck, Vector3(0, (0.032 if PeopleKit.v5 and st.get("block", false) else 0.045) * k, 0))
		var sw := 0.175 * b * k
		var sh_y := torso_h - 0.065 * k
		var arm := 0.29 * k
		var fore := 0.26 * k
		for side in [-1.0, 1.0]:
			var L := "L" if side < 0 else "R"
			var sh := _j("sh_" + L, chest, Vector3(side * sw, sh_y, 0))
			var el := _j("el_" + L, sh, Vector3(0, -arm, 0))
			var wr := _j("wr_" + L, el, Vector3(0, -fore, 0))
			_arm(sh, el, wr, side, arm, fore)
			var hp := _j("hip_" + L, hips, Vector3(side * 0.09 * k * sqrt(g), -0.03 * k, 0))
			var kn := _j("kn_" + L, hp, Vector3(0, -0.41 * k, 0))
			var an := _j("an_" + L, kn, Vector3(0, -0.40 * k, 0))
			_leg(hp, kn, an, side)
		_pelvis(hips)
		_torso(chest, torso_h)
		_neck(neck)
		_head(head)
		_props()
		root.set_meta("joints", joints)

	func _j(n: String, parent: Node3D, pos: Vector3) -> Node3D:
		var j := Node3D.new()
		j.name = n
		j.position = pos
		parent.add_child(j)
		joints[n] = j
		return j

	# ---- loft core ----------------------------------------------------------------------------
	## rings: [y, rx, rz, cz, colour] top to bottom, in the joint's space. arc: [a0, a1] in turns
	## around the axis (0.5 = front, -Z). Returns a MeshInstance3D added under `parent`.
	func loft(parent: Node3D, rings: Array, mat: Material, n := -1, arc := Vector2(0, 1), caps := true,
			v_range := Vector2(0, 1), cx := 0.0, key := Color(0, 0, 0, 0)) -> MeshInstance3D:
		if n < 0:
			n = sides
		var stl := SurfaceTool.new()
		stl.begin(Mesh.PRIMITIVE_TRIANGLES)
		var full := arc.x == 0.0 and arc.y == 1.0
		var paged: bool = tex_n > 0 and not (mat is ShaderMaterial and (mat as ShaderMaterial).get_shader_parameter("tex") == PeopleKit.white())
		var cols := n + 1
		var rows := rings.size()
		var pts := []
		for r in rows:
			var ring: Array = rings[r]
			var row := []
			for i in cols:
				var u := lerpf(arc.x, arc.y, float(i) / n)
				var a := TAU * (u - 0.5)
				var rcx: float = cx + (float(ring[5]) if ring.size() > 5 else 0.0)
				var p := Vector3(rcx + float(ring[1]) * sin(a), float(ring[0]), float(ring[3]) - float(ring[2]) * cos(a))
				var rc: Color = ring[4]
				var kc := key if key.a > 0.0 else key_col
				rc.a = 1.0 if paged and kc.a > 0.0 and rc.is_equal_approx(Color(kc, 1.0)) else 0.0
				row.append([p, Vector2(u, lerpf(v_range.x, v_range.y, float(r) / maxf(rows - 1, 1))), rc])
			pts.append(row)
		for r in rows - 1:
			for i in n:
				var q = [pts[r][i], pts[r][i + 1], pts[r + 1][i + 1], pts[r + 1][i]]
				_tri(stl, q[0], q[2], q[1])
				_tri(stl, q[0], q[3], q[2])
		if caps and full:
			for e in [0, rows - 1]:
				var c := Vector3.ZERO
				for i in n:
					c += pts[e][i][0]
				c /= n
				var cv := [c, Vector2(0.5, v_range.x if e == 0 else v_range.y), pts[e][0][2]]
				for i in n:
					if e == 0:
						_tri(stl, cv, pts[e][i], pts[e][i + 1])
					else:
						_tri(stl, cv, pts[e][i + 1], pts[e][i])
		stl.index()
		stl.generate_normals()
		var mi := MeshInstance3D.new()
		mi.mesh = stl.commit()
		mi.material_override = mat
		parent.add_child(mi)
		return mi

	func _tri(stl: SurfaceTool, a: Array, b2: Array, c: Array) -> void:
		for v in [a, b2, c]:
			stl.set_color(v[2])
			stl.set_uv(v[1])
			stl.add_vertex(v[0])

	## An axis-aligned box (optionally tapered) under a joint.
	func box(parent: Node3D, c: Vector3, size: Vector3, colr: Color, rot := Vector3.ZERO, mat: Material = null) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		var stl := SurfaceTool.new()
		stl.create_from(bm, 0)
		var arr := stl.commit_to_arrays()
		var cs := PackedColorArray()
		cs.resize((arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
		cs.fill(Color(colr, 0.0))
		arr[Mesh.ARRAY_COLOR] = cs
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		mi.mesh = am
		mi.material_override = mat if mat else plain()
		mi.position = c
		mi.rotation_degrees = rot
		parent.add_child(mi)
		return mi

	func plain() -> Material:
		if not mats.has("plain"):
			mats["plain"] = PeopleKit.material(st)
		return mats["plain"]

	func shiny(c: Color) -> Material:
		var key := "shiny" + c.to_html()
		if not mats.has(key):
			var m := PeopleKit.material(st)
			m.set_shader_parameter("specular", 0.9)
			m.set_shader_parameter("roughness", 0.2)
			if PeopleKit.car_match:
				m.set_shader_parameter("painted", 0.6)
				m.set_shader_parameter("glint", 1.0)
			m.next_pass = null
			mats[key] = m
		return mats[key]

	func textured(key: String, tex: Texture2D) -> Material:
		if tex == null:
			return plain()
		if v5b() and key == "face" and tex.get_meta("v6", false) == false:
			return plain()
		if not mats.has(key):
			mats[key] = PeopleKit.material(st, tex)
		return mats[key]

	# ---- body ---------------------------------------------------------------------------------
	func top_col() -> Color:
		return col("top_col", Color(0.9, 0.9, 0.85))

	func bot_col() -> Color:
		return col("bottom_col", Color(0.2, 0.22, 0.3))

	func sleeve() -> String:
		return s.get("sleeves", "short")

	func _arm(sh: Node3D, el: Node3D, wr: Node3D, side: float, arm: float, fore: float) -> void:
		var tc := top_col() if s.get("top", "") != "dress_sleeveless" else skin
		if s.get("top", "") in ["jacket", "suit", "suit_tie", "safari"]:
			tc = col("jacket_col", tc)
		var sl := sleeve()
		var r0 := 0.052 * k * sqrt(g) * (0.85 if fem else 1.0) * (1.05 if style == "B" else 1.0) * (1.08 * sqrt(b / float(st.build)) if v5b() else 1.0)
		var r1 := r0 * 0.8
		var upper := []
		var tex_arm: Texture2D = null
		if sl == "none":
			upper = [[0.03 * k, r0 * 0.8, r0 * 0.8, 0.0, skin], [0.0, r0 * 1.05, r0 * 1.0, 0.0, skin], [-arm * 0.5, r0 * 0.95, r0 * 0.95, 0.0, skin], [-arm, r1, r1, 0.0, skin]]
		elif sl == "short" and v5b():
			# v5: the sleeve hangs off the shoulder, wider at the hem than the arm (no puff at the top).
			upper = [[0.03 * k, r0 * 0.80, r0 * 0.80, 0.0, tc], [0.0, r0 * 0.98, r0 * 0.96, 0.0, tc], [-arm * 0.45, r0 * 1.10, r0 * 1.06, 0.0, tc],
				[-arm * 0.45, r0 * 0.90, r0 * 0.90, 0.0, skin], [-arm * 0.7, r0 * 0.88, r0 * 0.84, 0.0, skin], [-arm, r1, r1, 0.0, skin]]
		elif sl == "short":
			upper = [[0.03 * k, r0 * 0.85, r0 * 0.85, 0.0, tc], [0.0, r0 * 1.04, r0 * 1.0, 0.0, tc], [-arm * 0.45, r0 * 1.04, r0 * 1.04, 0.0, tc],
				[-arm * 0.45, r0 * 0.92, r0 * 0.92, 0.0, skin], [-arm, r1, r1, 0.0, skin]]
		else:
			upper = [[0.03 * k, r0 * 0.85, r0 * 0.85, 0.0, tc], [0.0, r0 * 1.1, r0 * 1.04, 0.0, tc], [-arm * 0.5, r0 * 1.08, r0 * 1.08, 0.0, tc], [-arm, r1 * 1.08, r1 * 1.08, 0.0, tc]]
		var arm_mat: Material = plain()
		if tex_n > 0 and sl != "none" and s.get("pattern", "plain") != "plain" and tc == top_col():
			arm_mat = textured("arm", PeopleTex.fabric(self, 64 if v5b() else 16, 64 if v5b() else 16, true))
		key_col = tc if arm_mat != plain() else Color(0, 0, 0, 0)
		loft(sh, _more(upper, 1.04), arm_mat)
		if PeopleKit.hi and st.get("block", false) and sl == "short":
			var hb := 1.16 if v5b() else 1.10
			loft(sh, [[-arm * 0.42, r0 * hb, r0 * hb, 0.0, tc.darkened(0.1)], [-arm * 0.47, r0 * hb, r0 * hb, 0.0, tc.darkened(0.1)]], plain(), sides, Vector2(0, 1), false)
		var fc := skin if sl != "long" else tc
		var fore_r := [[0.0, r1 * 1.02, r1 * 1.02, 0.0, fc], [-fore * 0.85, r1 * 0.78, r1 * 0.72, 0.0, fc]]
		if v5b():
			fore_r = [[0.0, r1 * 1.02, r1 * 1.02, 0.0, fc], [-fore * 0.3, r1 * 1.08, r1 * 1.0, 0.0, fc], [-fore * 0.85, r1 * 0.74, r1 * 0.66, 0.0, fc]]
		if sl == "long":
			fore_r.append([-fore * 0.85, r1 * 0.66, r1 * 0.6, 0.0, skin])
		fore_r.append([-fore, r1 * 0.66, r1 * 0.6, 0.0, skin])
		loft(el, _more(fore_r, 1.05), arm_mat)
		key_col = Color(0, 0, 0, 0)
		if PeopleKit.hi and st.get("block", false):
			_hand_hi(wr, side, sl, tc, r1)
			return
		# Hand: a mitten with a thumb wedge, palm inward.
		var hk := float(st.hands) * k
		var hc := skin
		if has("gloves"):
			hc = col("glove_col", Color(0.35, 0.25, 0.15))
		var hand := [[0.0, 0.030 * hk, 0.022 * hk, 0.0, hc], [-0.05 * hk, 0.042 * hk, 0.021 * hk, 0.0, hc],
			[-0.11 * hk, 0.036 * hk, 0.017 * hk, 0.0, hc], [-0.145 * hk, 0.022 * hk, 0.013 * hk, 0.0, hc]]
		var hm := loft(wr, hand, plain(), maxi(4, sides - 2))
		hm.rotation_degrees.y = 90.0
		box(wr, Vector3(-side * 0.0, -0.05 * hk, -0.03 * hk), Vector3(0.022, 0.06, 0.022) * hk, hc, Vector3(-30, 0, 0))
		if has("watch") and side < 0:
			box(wr, Vector3(0, 0.005, 0), Vector3(0.07, 0.025, 0.06) * k, Color(0.85, 0.7, 0.3), Vector3.ZERO, shiny(Color.GOLD))

	func _leg(hp: Node3D, kn: Node3D, an: Node3D, side: float) -> void:
		var bot: String = s.get("bottom", "jeans")
		var bc := bot_col()
		var r0 := 0.085 * k * sqrt(g) * (1.04 if fem else 1.0) * (1.08 if v5b() else 1.0)
		var shorts := bot in ["shorts", "trunks", "skirt", "minidress"]
		var skirt_long := bot in ["long_skirt"]
		var tc := skin if shorts or skirt_long else bc
		if bot == "overalls":
			tc = bc
		var thigh := [[0.03 * k, r0, r0 * 1.02, 0.0, bc]]
		if shorts:
			var cut := 0.12 * k if bot == "trunks" else 0.2 * k
			thigh += [[-cut, r0 * 0.96, r0 * 0.98, 0.0, bc], [-cut, r0 * 0.88, r0 * 0.9, 0.0, skin]]
			if bot in ["skirt", "minidress"]:
				thigh = [[0.03 * k, r0 * 0.95, r0, 0.0, skin]]
		thigh.append([-0.41 * k, r0 * 0.62, r0 * 0.65, 0.0, tc])
		var leg_mat := plain()
		if tex_n > 0 and bot == "jeans":
			leg_mat = textured("jeans", PeopleTex.denim(self))
		key_col = bc if leg_mat != plain() else Color(0, 0, 0, 0)
		loft(hp, _more(thigh, 1.03), leg_mat)
		var flare := 1.0
		if bot in ["flares", "jeans", "suit", "overalls"]:
			flare = 1.45 if bot == "flares" else (1.2 if bot == "jeans" else 1.05)
		var rk := r0 * 0.6
		var shin := [[0.0, rk, rk, 0.0, tc], [-0.25 * k, rk * 0.85, rk * 0.88, -0.008 * k, tc],
			[-0.37 * k, rk * 0.72 * flare, rk * 0.72 * flare, 0.0, tc]]
		if v5b():
			# Calf: the widest point a third of the way down, behind the shin line.
			var cb := 1.0 if (shorts or skirt_long or tc == skin) else 0.5
			shin.insert(1, [-0.12 * k, rk * (1.0 + 0.10 * cb), rk * (1.0 + 0.16 * cb), 0.012 * k * cb, tc])
		if shorts or skirt_long:
			shin[1][1] = rk * 0.9
			shin[1][2] = rk * 0.95
		shin.append([-0.40 * k, rk * 0.7 * flare, rk * 0.7 * flare, 0.0, tc])
		loft(kn, _more(shin, 1.05), leg_mat)
		if PeopleKit.hi and st.get("block", false) and not shorts and not skirt_long:
			var hr := rk * 0.72 * flare * 1.06
			loft(kn, [[-0.36 * k, hr, hr, 0.0, tc.darkened(0.12)], [-0.40 * k, hr, hr, 0.0, tc.darkened(0.12)]], plain(), sides, Vector2(0, 1), false)
		key_col = Color(0, 0, 0, 0)
		var sc := col("shoe_col", Color(0.12, 0.09, 0.07))
		if s.get("shoes", "") == "bare":
			sc = skin
		var foot_len := 0.25 * k * (0.9 if fem else 1.0)
		var heel := 0.035 * k if s.get("shoes", "") == "heels" else 0.0
		var fm := loft(an, [[0.0, 0.040 * k, 0.045 * k, -0.01 * k, sc], [-0.03 * k - heel, 0.048 * k, 0.07 * k, -0.04 * k, sc],
			[-0.075 * k, 0.05 * k, foot_len * 0.5, -foot_len * 0.25, sc]], shiny(sc) if s.get("shoe_shine", false) else plain(), maxi(5, sides - 2) if not PeopleKit.hi else sides)
		if PeopleKit.hi and st.get("block", false) and s.get("shoes", "") != "bare":
			# Sole, heel block and toe cap: the shoe reads as a made thing, not a lump.
			var sole := sc.darkened(0.5)
			box(an, Vector3(0, -0.083 * k - heel, -foot_len * 0.25), Vector3(0.105 * k, 0.018 * k, foot_len * 1.02), sole)
			box(an, Vector3(0, -0.07 * k - heel * 0.5, foot_len * 0.17), Vector3(0.085 * k, 0.03 * k + heel, 0.07 * k), sole)
			box(an, Vector3(0, -0.058 * k - heel, -foot_len * 0.62), Vector3(0.09 * k, 0.035 * k, 0.06 * k), sc.lightened(0.06), Vector3(-14, 0, 0),
				shiny(sc.lightened(0.06)) if s.get("shoe_shine", false) else null)
		if s.get("shoes", "") == "boots" and (shorts or skirt_long):
			loft(an, [[0.10 * k, 0.052 * k, 0.052 * k, 0.0, sc], [0.0, 0.052 * k, 0.055 * k, 0.0, sc]], plain(), sides, Vector2(0, 1), false)

	func _pelvis(hips: Node3D) -> void:
		var bot: String = s.get("bottom", "jeans")
		var bc := bot_col()
		var w := 0.155 * k * g * (1.1 if fem else 1.0)
		var d := 0.105 * k * sqrt(g)
		var belt := col("belt_col", Color(0.18, 0.11, 0.06))
		var tex: Texture2D = null
		if tex_n > 0 and bot == "jeans":
			tex = PeopleTex.denim(self)
		var top_c := bc if bot != "dress" else top_col()
		var rings := [[0.10 * k, w * 0.98, d, 0.0, top_c], [0.05 * k, w, d * 1.02, 0.0, top_c],
			[-0.04 * k, w * 0.96, d * 0.95, 0.0, bc], [-0.09 * k, w * 0.6, d * 0.7, 0.0, bc]]
		if bot in ["trunks", "skirt", "minidress"]:
			rings[3][4] = bc
		key_col = bc if tex else Color(0, 0, 0, 0)
		var prings := _more(rings, 1.02)
		loft(hips, prings, textured("jeans", tex) if tex else plain())
		_keep("pelvis", prings, sides)
		key_col = Color(0, 0, 0, 0)
		if bot in ["long_skirt", "dress", "minidress", "skirt"]:
			var len_ := 0.78 * k if bot in ["long_skirt", "dress"] else 0.30 * k
			var dc := bc if bot != "dress" else top_col()
			var sk := [[0.10 * k, w * 1.0, d * 1.05, 0.0, dc], [-0.05 * k, w * 1.15, d * 1.25, 0.0, dc],
				[-len_, w * (1.55 if len_ > 0.5 else 1.35), d * 1.9, 0.0, dc]]
			var smat := plain()
			if tex_n > 0 and s.get("pattern", "plain") != "plain":
				smat = textured("skirt", PeopleTex.fabric(self, 64 if v5b() else 32, 64 if v5b() else 32, false, true))
			key_col = dc
			loft(hips, sk, smat, sides + 2, Vector2(0, 1), false)
			key_col = Color(0, 0, 0, 0)
		if bot == "overalls" or s.get("top", "") == "apron":
			pass
		if PeopleKit.hi and st.get("block", false) and bot in ["jeans", "suit", "flares", "trousers", "slacks", "uniform", "shorts"]:
			var bk := col("buckle_col", Color(0.80, 0.70, 0.40))
			var brings := _over(prings, 1.05, 0.002 * k, belt, 0.105 * k, 0.055 * k)
			if brings.size() < 2:
				brings = [[0.10 * k, w * 1.05, d * 1.07, 0.0, belt], [0.06 * k, w * 1.06, d * 1.09, 0.0, belt]]
			loft(hips, brings, plain(), sides * 2, Vector2(0, 1), false)
			var zb := _zat("pelvis", 0.0, 0.08 * k) * 1.05 - 0.002 * k
			box(hips, Vector3(0, 0.08 * k, zb - 0.005 * k), Vector3(0.05 * k, 0.035 * k, 0.012 * k), bk, Vector3.ZERO, shiny(bk))
			var covered: bool = s.get("top", "") in ["jacket", "suit", "suit_tie", "safari", "overalls", "farda"] or bot == "overalls"
			if not covered:
				for sd: float in [-1.0, 1.0]:
					_on("pelvis", hips, sd * w * 0.5, -0.005 * k, 0.085 * k, 0.09 * k, 0.004 * k, bc.darkened(0.12), true)
					_on("pelvis", hips, sd * w * 0.62, 0.02 * k, 0.012 * k, 0.07 * k, 0.003 * k, bc.darkened(0.25))

	func _torso(chest: Node3D, h: float) -> void:
		var top: String = s.get("top", "tshirt")
		var tc := top_col()
		var w := 0.185 * b * k
		var d := 0.115 * k * (1.0 if not fem else 1.05)
		var gb := clampf((g - 1.0) * 2.0, 0.0, 1.0)
		var belly_z := -0.05 * k * gb
		var neck_c := tc if top in ["turtleneck", "uniform", "suit_tie", "farda"] else skin
		var rings := [
			[h + 0.01 * k, 0.06 * k, 0.055 * k, 0.0, neck_c],
			[h - 0.02 * k, w * 0.72, d * 0.8, 0.005 * k, tc],
			[h - 0.07 * k, w * 1.02, d * 0.98, 0.0, tc],
			[h - 0.17 * k, w * 0.98, d * (1.08 if fem else 1.0), -0.01 * k if fem else 0.0, tc],
			[h - 0.28 * k, w * 0.86 * lerpf(1.0, g, 0.6), d * lerpf(1.0, g * 1.1, 0.8), belly_z * 0.6, tc],
			[h - 0.37 * k, w * 0.84 * g, d * g * 1.05, belly_z, tc],
			[0.0, 0.155 * k * g * (1.1 if fem else 1.0), 0.105 * k * sqrt(g), belly_z * 0.4, tc],
		]
		if v5b():
			# Trapezius: the neck runs down into sloped shoulders instead of a flat yoke, and men
			# taper from a broad chest to the waist (O Agente Secreto men: heavy shoulders, no neck).
			rings[1] = [h - 0.012 * k, w * 0.58, d * 0.80, 0.010 * k, tc]
			rings.insert(2, [h - 0.040 * k, w * 0.90, d * 0.92, 0.004 * k, tc])
			rings[3] = [h - 0.085 * k, w * 1.03, d * 1.0, 0.0, tc]
			if not fem:
				rings[4][1] = w * 0.97
				var slim := clampf(1.15 - g, 0.0, 0.2)
				rings[5][1] *= 1.0 - slim * 0.6
				rings[6][1] *= 1.0 - slim * 0.7
		if top in ["tank", "bikini", "dress_sleeveless"]:
			# Bare shoulders: the top ring band at the shoulders is skin.
			rings[1][4] = skin
			var ti := 2
			if v5b():
				rings[2][4] = skin
				ti = 3
			rings.insert(ti, [h - 0.06 * k, w * 0.98, d * 0.96, 0.0, skin])
			rings.insert(ti + 1, [h - 0.06 * k, w * 0.98, d * 0.96, 0.0, tc])
		if top == "bikini":
			for i in range(4, rings.size()):
				rings[i][4] = skin
			rings.insert(4, [h - 0.14 * k, w * 0.98, d * 1.08, -0.01 * k, tc])
			rings.insert(5, [h - 0.20 * k, w * 0.95, d * 1.04, -0.01 * k, tc])
			rings.insert(6, [h - 0.20 * k, w * 0.95, d * 1.04, -0.01 * k, skin])
		var overalls: bool = top == "overalls" or s.get("bottom", "") == "overalls"
		if overalls:
			# Hard edge where the shirt meets the trousers: a zero-height band of two rings.
			for i in rings.size():
				if float(rings[i][0]) < h - 0.26 * k:
					var edge: Array = rings[i].duplicate()
					for r in range(i, rings.size()):
						rings[r][4] = bot_col()
					rings.insert(i, edge)
					break
		var mat := plain()
		if tex_n > 0:
			mat = textured("torso", PeopleTex.torso(self, 128 if v5b() else tex_n, 128 if v5b() else tex_n))
		key_col = tc
		var trings := _more(rings, 1.02)
		loft(chest, trings, mat)
		_keep("torso", trings, sides)
		key_col = Color(0, 0, 0, 0)
		# Jackets and vests: a shell over the shirt, open at the front.
		if top in ["jacket", "suit", "suit_tie", "safari", "vest"]:
			var jc := col("jacket_col", Color(0.3, 0.2, 0.12))
			var jr := [[h - 0.01 * k, w * 0.78, d * 0.86, 0.004 * k, jc], [h - 0.07 * k, w * 1.07, d * 1.04, 0.0, jc],
				[h - 0.20 * k, w * 1.03, d * 1.06, 0.0, jc], [h - 0.37 * k, w * 0.9 * g, d * g * 1.1, belly_z, jc],
				[-0.08 * k, 0.165 * k * g, 0.115 * k * sqrt(g), belly_z * 0.3, jc]]
			var arc := Vector2(0.56, 1.44) if top != "safari" else Vector2(0.53, 1.47)
			var jn := sides + 2
			if PeopleKit.hi and st.get("block", false):
				# The shell is the shirt scaled out, ring for ring, on twice the facets: no shirt through it.
				jr = _over(trings, 1.08, 0.004 * k, jc, h - 0.015 * k)
				var last: Array = jr[jr.size() - 1]
				jr.append([-0.08 * k, float(last[1]) * 1.04, float(last[2]) * 1.04, float(last[3]) * 0.8, jc])
				jn = sides * 2
			else:
				jr = _more(jr, 1.02)
			var jm := plain()
			if tex_n > 0:
				jm = textured("jacket", PeopleTex.jacket(self))
			key_col = jc
			loft(chest, jr, jm, jn, arc, false)
			_keep("jacket", jr, jn, arc)
			key_col = Color(0, 0, 0, 0)
		if top == "overalls" or s.get("bottom", "") == "overalls":
			var oc := bot_col()
			if PeopleKit.hi and st.get("block", false):
				# Bib, straps and the shoulder bridge all follow the body underneath.
				var bib := _over(trings, 1.04, 0.002 * k, oc, h - 0.10 * k, h - 0.30 * k)
				loft(chest, bib, plain(), sides * 2, Vector2(0.37, 0.63), false)
				var ysh := h - 0.02 * k
				for u: float in [0.43, 0.57]:
					_strip(chest, trings, u, 0.016, oc, ysh, h - 0.11 * k)
				for u: float in [0.07, 0.93]:
					_strip(chest, trings, u, 0.016, oc, ysh, h - 0.30 * k)
				for sd: float in [-1.0, 1.0]:
					var xs := sd * w * 0.38
					# v6: the bridge sits ON the shoulder slope at this x (it floated over the trapezius).
					var yt := _top_y("torso", absf(xs), ysh) if v5b() else ysh
					var zf := _zat("torso", xs, yt - 0.004 * k)
					var zb := _zat("torso", xs, yt - 0.004 * k, true)
					box(chest, Vector3(xs, yt - 0.001 * k, (zf + zb) * 0.5), Vector3(0.034 * k, 0.010 * k, zb - zf + 0.008 * k), oc)
					_on("torso", chest, sd * w * 0.2, h - 0.125 * k, 0.026 * k, 0.022 * k, 0.016 * k, Color(0.45, 0.44, 0.42), false, shiny(Color(0.45, 0.44, 0.42)))
			else:
				# Bib over the chest, the trousers' waist band up to the belly, straps over the shoulders.
				loft(chest, [[h - 0.11 * k, w * 0.9, d * 1.06, -0.004 * k, oc], [h - 0.27 * k, w * 0.86 * lerpf(1.0, g, 0.6), d * lerpf(1.0, g * 1.1, 0.8) * 1.05, belly_z * 0.6, oc]],
					plain(), sides * 2, Vector2(0.38, 0.62), false)
				for sd in [-1.0, 1.0]:
					box(chest, Vector3(sd * w * 0.42, h - 0.06 * k, -d * 0.55), Vector3(0.035 * k, 0.13 * k, 0.012), oc, Vector3(-35, 0, 0))
					box(chest, Vector3(sd * w * 0.42, h - 0.03 * k, 0.0), Vector3(0.036 * k, 0.012, d * 1.0), oc)
					box(chest, Vector3(sd * w * 0.42, h - 0.2 * k, d * 0.98), Vector3(0.035 * k, 0.3 * k, 0.012), oc, Vector3(8, 0, 0))
		if s.get("top", "") == "apron" or has("apron"):
			var ac := col("apron_col", Color(0.92, 0.9, 0.84))
			if PeopleKit.hi and st.get("block", false):
				# Bib on the chest following the body, a skirt that drops straight from the waist.
				var ar := _over(trings, 1.05, 0.003 * k, ac, h - 0.14 * k)
				var last: Array = ar[ar.size() - 1]
				ar.append([-0.08 * k, float(last[1]) * 1.06, float(last[2]) * 1.1, float(last[3]), ac])
				ar.append([-0.42 * k, float(last[1]) * 1.06, float(last[2]) * 1.1, float(last[3]), ac])
				loft(chest, ar, plain(), sides * 2, Vector2(0.36, 0.64), false)
				for sd: float in [-1.0, 1.0]:
					_strip(chest, trings, 0.5 + sd * 0.2, 0.012, ac.darkened(0.1), h - 0.01 * k, h - 0.15 * k, 1.03)
			else:
				box(chest, Vector3(0, -0.12 * k, -0.115 * k * g - 0.04 * k * gb), Vector3(0.30 * k * g, 0.5 * k, 0.012), ac)
		if has("chain"):
			var gold := Color(0.95, 0.78, 0.30)
			box(chest, Vector3(0, h - 0.14 * k, -d * 0.99), Vector3(0.022, 0.028, 0.008) * k, gold, Vector3.ZERO, shiny(gold))
			loft(chest, [[h - 0.005 * k, 0.075 * k, 0.07 * k, 0.0, gold], [h - 0.035 * k, 0.085 * k, 0.085 * k, -0.01 * k, gold]],
				shiny(gold), sides + 2, Vector2(0, 1), false)
		if has("holster"):
			box(chest, Vector3(0.16 * k * g, -0.04 * k, 0.02), Vector3(0.05, 0.14, 0.08) * k, Color(0.25, 0.15, 0.08))
		if has("rag"):
			box(chest, Vector3(-0.1 * k, -0.18 * k, 0.11 * k * g), Vector3(0.08, 0.18, 0.012) * k, Color(0.75, 0.15, 0.1), Vector3(0, 0, 8))
		if has("bandolier"):
			var bcol := Color(0.35, 0.24, 0.12)
			box(chest, Vector3(0, h * 0.62, -d * 0.98), Vector3(0.06 * k, h * 1.1, 0.02), bcol, Vector3(0, 0, 38))
			box(chest, Vector3(0, h * 0.62, d * 0.98), Vector3(0.06 * k, h * 1.1, 0.02), bcol, Vector3(0, 0, -38))
		if has("vest_armor"):
			var vc := Color(0.24, 0.27, 0.2)
			loft(chest, [[h - 0.04 * k, w * 0.9, d * 1.1, 0.0, vc], [0.04 * k, w * 0.92 * g, d * 1.15 * g, belly_z, vc]], plain(), sides, Vector2(0, 1), false)

		if PeopleKit.hi and st.get("block", false):
			_torso_hi(chest, h, w, d, belly_z, top, tc)

	func _neck(neck: Node3D) -> void:
		var r := 0.056 * k * lerpf(1.0, g, 0.5) * (0.85 if fem else 1.0) * (1.16 if v5b() and not fem else 1.0)
		var nc := skin
		var top: String = s.get("top", "")
		if top == "turtleneck":
			nc = top_col()
		loft(neck, _more([[0.07 * k, r * 0.95, r * 0.95, 0.005 * k, nc], [-0.01 * k, r * 1.05, r * 1.05, 0.0, nc]], 0.97), plain())

	# ---- head ---------------------------------------------------------------------------------
	func _head(head: Node3D) -> void:
		var q := hs * k
		var fat := lerpf(1.0, g, 0.35)
		var jaw := float(s.get("jaw", 1.0))
		var hn: int = st.head_sides
		var rings := [
			[0.245 * q, 0.0 * q, 0.0 * q, 0.0, skin],
			[0.235 * q, 0.045 * q, 0.055 * q, 0.004 * q, skin],
			[0.205 * q, 0.074 * q, 0.090 * q, 0.002 * q, skin],
			[0.155 * q, 0.082 * q, 0.100 * q, 0.0, skin],
			[0.105 * q, 0.080 * q * fat, 0.098 * q, -0.002 * q, skin],
			[0.060 * q, 0.072 * q * fat * jaw, 0.092 * q, -0.008 * q, skin],
			[0.025 * q, 0.056 * q * fat * jaw, 0.074 * q, -0.016 * q, skin],
			[0.004 * q, 0.032 * q * jaw, 0.040 * q, -0.020 * q, skin],
		]
		if st.get("hard", false):
			# Cheekbones, a square jaw and a chin that sits forward: the 1997 heads were all planes.
			rings[4][1] *= 1.05
			rings[5][1] *= 1.12
			rings[6][1] *= 1.16
			rings[6][3] -= 0.006 * q
			rings[7][1] *= 1.3
			rings[7][3] -= 0.01 * q
		if st.get("block", false):
			_shape_head(rings, q)
		if fem:
			for r in rings:
				r[1] *= 0.93
				r[2] *= 0.95
		var mat := plain()
		if v5b() and tex_n > 0:
			mat = textured("face", _face6())
		elif st.faces:
			mat = textured("face", PeopleTex.face(self, tex_n, tex_n))
		key_col = skin
		var hm := loft(head, rings, mat, hn)
		_keep("head", rings, hn)
		key_col = Color(0, 0, 0, 0)
		# Nose: a wedge (every direction keeps it; it is the profile read).
		var nose := 0.022 * q * float(s.get("nose", 1.0))
		if st.get("block", false):
			_nose_block(head, q)
		else:
			box(head, Vector3(0, 0.112 * q, -0.097 * q), Vector3(nose * 0.85, nose * 1.8, nose * 1.0), skin, Vector3(-22, 0, 0))
		# Ears: v6 places them after the hair, on whatever is outermost there (_ears).
		if not v5b():
			for sd in [-1.0, 1.0]:
				box(head, Vector3(sd * 0.082 * q, 0.13 * q, 0.005 * q), Vector3(0.016, 0.05, 0.035) * q, skin.darkened(0.08))
		# Faceless: suggest a brow ridge and eye shadow with geometry, the way the 1997 heads did.
		if not st.faces or st.get("hard", false):
			if v5b():
				pass                     # v5: brows, sockets, eyes and mouth come from _face_v5
			elif st.get("block", false):
				box(head, Vector3(0, 0.152 * q, -0.088 * q), Vector3(0.112, 0.02, 0.022) * q, skin.darkened(0.18), Vector3(14, 0, 0))
			else:
				box(head, Vector3(0, 0.155 * q, -0.094 * q), Vector3(0.125, 0.022, 0.024) * q, skin.darkened(0.3), Vector3(8, 0, 0))
		key_col = col("hair_col", Color(0.08, 0.06, 0.05))
		if v5b():
			_skin_x = float(_ext(head, 0.146 * q, 0.008 * q).x)
		_hair(head, q)
		key_col = Color(0, 0, 0, 0)
		if v5b():
			_ears(head, q)
		if PeopleKit.hi and st.get("block", false):
			_head_hi(head, q)
		if v5b():
			_face_v5(head, q)
		_facial(head, q)
		_hat(head, q)
		_eyewear(head, q)
		if has("earrings"):
			var gold := Color(0.96, 0.78, 0.28)
			for sd in [-1.0, 1.0]:
				# v6: hang from the lobe actually built (_ears), not a fixed x that floated off narrow heads.
				var ex: float = (float(_ear_x) + 0.002 * q) * sd if v5b() and _ear_x > 0.0 else sd * 0.088 * q
				var ey: float = 0.095 * q if not v5b() else _ear_lobe - 0.004 * q
				loft(head, [[ey, 0.012 * q, 0.012 * q, 0.0, gold], [ey - 0.035 * q, 0.020 * q, 0.020 * q, 0.0, gold]],
					shiny(gold), 6, Vector2(0, 1), true, Vector2(0, 1), ex)
		if has("cigarette"):
			box(head, Vector3(0.025 * q, 0.06 * q, -0.115 * q), Vector3(0.008, 0.008, 0.06) * q, Color(0.95, 0.93, 0.88), Vector3(0, -25, 0))
			box(head, Vector3(0.04 * q, 0.06 * q, -0.142 * q), Vector3(0.009, 0.009, 0.008) * q, Color(1.0, 0.45, 0.1))
		if has("toothpick"):
			box(head, Vector3(0.02 * q, 0.055 * q, -0.11 * q), Vector3(0.004, 0.004, 0.05) * q, Color(0.85, 0.75, 0.5), Vector3(0, -30, 0))

	## Bloco+ head shapes: planes, not roundness. Picked by spec "head_shape" or by name hash.
	func shape_name() -> String:
		if s.has("head_shape"):
			return s.head_shape
		return ["block", "wedge", "long", "pear"][absi(hash(s.get("name", ""))) % 4]

	func _shape_head(rings: Array, q: float) -> void:
		match shape_name():
			"block":   # square skull, wide flat jaw, chin cut square
				for i in [2, 3, 4]:
					rings[i][1] *= 1.06
				rings[5][1] *= 1.22
				rings[5][2] *= 1.05
				rings[6][1] *= 1.42
				rings[6][2] *= 1.1
				rings[7][1] *= 2.3
				rings[7][2] *= 1.5
				rings[7][0] += 0.01 * q
			"wedge":   # high cheekbones, jaw narrowing to a pointed chin set forward
				rings[3][1] *= 1.06
				rings[4][1] *= 1.10
				rings[5][1] *= 0.92
				rings[4][1] *= 1.04
				rings[5][1] *= 0.85
				rings[6][1] *= 0.6
				rings[6][3] -= 0.012 * q
				rings[7][1] *= 0.3
				rings[7][2] *= 0.6
				rings[7][3] -= 0.03 * q
				rings[7][0] -= 0.03 * q
			"long":    # tall and narrow, long jaw
				for r in rings:
					r[1] *= 0.86
				for i in range(1, 8):
					rings[i][0] -= 0.008 * q * i
				rings[7][1] *= 1.4
				rings[7][3] -= 0.008 * q
			"pear":    # narrow crown, heavy jowls (older, heavier men)
				for i in [1, 2, 3]:
					rings[i][1] *= 0.92
				rings[2][1] *= 0.94
				rings[5][1] *= 1.3
				rings[6][1] *= 1.42
				rings[6][2] *= 1.12
				rings[6][0] -= 0.01 * q
				rings[7][1] *= 1.9
				rings[7][0] -= 0.012 * q

	## Nose as a tetrahedron: bridge, two nostril wings, a tip pushed forward. Shapes by "nose_shape".
	func _nose_block(head: Node3D, q: float) -> void:
		# Rework 2026-12-06 (Daniel: noses ugly, wrong colour). The nose is a low ridge that grows
		# out of the face: wide wings flush with the face, a short projection, a near-vertical
		# underside. It samples the face page's own skin pixel, so it is exactly the face colour,
		# and its facets lean forward so they take the same light as the face front.
		var ns: String = s.get("nose_shape", ["wedge", "pointy", "broad", "hook"][absi(hash(str(s.get("name", "")) + "n")) % 4])
		var sz := float(s.get("nose", 1.0))
		var zf := -0.095 * q
		var top := 0.140 * q
		var bot := 0.094 * q
		var wing := 0.024 * q * sz
		var depth := 0.030 * q * sz
		var tipy := 0.099 * q
		match ns:
			"pointy":
				wing *= 0.8
				depth *= 1.35
				tipy = 0.100 * q
			"broad":
				wing *= 1.35
				depth *= 0.85
			"hook":
				depth *= 1.25
				tipy = 0.096 * q
				bot = 0.096 * q
		var T := Vector3(0, top, zf + 0.002 * q)
		var P := Vector3(0, tipy, zf - depth)
		var L := Vector3(-wing, bot, zf + 0.004 * q)
		var R := Vector3(wing, bot, zf + 0.004 * q)
		var U := Vector3(0, bot - 0.002 * q, zf - depth * 0.35)
		var stl := SurfaceTool.new()
		stl.begin(Mesh.PRIMITIVE_TRIANGLES)
		var c := Color(skin, 1.0)
		var uv := Vector2(0.5, 0.62)          # a plain skin pixel on the face page, between eyes and mouth
		for tri in [[T, L, P], [T, P, R], [L, U, P], [P, U, R]]:
			var n: Vector3 = ((tri[2] - tri[0]) as Vector3).cross(tri[1] - tri[0]).normalized()
			for v in tri:
				stl.set_color(c)
				stl.set_normal(n)
				stl.set_uv(uv)
				stl.add_vertex(v)
		var mi := MeshInstance3D.new()
		mi.mesh = stl.commit()
		mi.material_override = (textured("face", _face6()) if v5b() and tex_n > 0 else (textured("face", PeopleTex.face(self, tex_n, tex_n)) if st.faces else plain()))
		head.add_child(mi)
		if ns == "hook":
			box(head, Vector3(0, 0.124 * q, zf - 0.006 * q), Vector3(0.012, 0.024, 0.014) * q, skin, Vector3(-25, 0, 0))

	func _hair(head: Node3D, q: float) -> void:
		var hair: String = s.get("hair", "short")
		var hc := col("hair_col", Color(0.08, 0.06, 0.05))
		var hn: int = st.head_sides
		var m := plain()
		if tex_n > 0:
			m = textured("hair", PeopleTex.hair(self, hc, hair))
		match hair:
			"bald":
				# Horseshoe fringe: from the temples round the back, down to the nape (a band at eye
				# height alone read as a blindfold from behind).
				var bald_rings := [[0.16 * q, 0.085 * q, 0.09 * q, 0.02 * q, hc], [0.09 * q, 0.084 * q, 0.095 * q, 0.012 * q, hc]]
				if v5b():
					bald_rings = [[0.158 * q, 0.086 * q, 0.092 * q, 0.022 * q, hc], [0.11 * q, 0.087 * q, 0.096 * q, 0.018 * q, hc],
						[0.055 * q, 0.072 * q, 0.082 * q, 0.022 * q, hc]]
				loft(head, bald_rings, m, hn, Vector2(-0.22, 0.22), false)
			"short", "crop", "curly":
				var puff := 1.05 if hair == "crop" else (1.12 if hair == "curly" else 1.08)
				loft(head, _cover([[0.25 * q * (puff * 0.98), 0.0, 0.0, 0.006 * q, hc], [0.235 * q * puff, 0.05 * q * puff, 0.06 * q * puff, 0.006 * q, hc],
					[0.20 * q, 0.08 * q * puff, 0.096 * q * puff, 0.005 * q, hc], [0.17 * q, 0.086 * q * puff, 0.104 * q * puff, 0.006 * q, hc]]),
					m, hn)
				loft(head, _cover([[0.18 * q, 0.087 * q * puff, 0.104 * q * puff, 0.006 * q, hc], [0.07 * q, 0.08 * q, 0.09 * q, 0.012 * q, hc]]),
					m, hn, Vector2(-0.3, 0.3), false)
			"slick", "pompadour":
				var fr := 1.07
				loft(head, _cover([[0.255 * q, 0.0, 0.0, 0.004 * q, hc], [0.24 * q, 0.052 * q, 0.064 * q, 0.002 * q, hc],
					[0.205 * q, 0.080 * q * fr, 0.098 * q * fr, 0.003 * q, hc], [0.17 * q, 0.085 * q, 0.104 * q, 0.006 * q, hc]]), m, hn)
				loft(head, _cover([[0.18 * q, 0.086 * q, 0.104 * q, 0.006 * q, hc], [0.06 * q, 0.078 * q, 0.088 * q, 0.016 * q, hc]]),
					m, hn, Vector2(-0.3, 0.3), false)
				if hair == "pompadour":
					loft(head, [[0.27 * q, 0.04 * q, 0.03 * q, -0.07 * q, hc], [0.215 * q, 0.07 * q, 0.04 * q, -0.08 * q, hc]], m, hn)
			"afro", "afro_big":
				var r := 1.0 if hair == "afro" else 1.3
				loft(head, [[0.34 * q * lerpf(1.0, r, 0.6), 0.0, 0.0, 0.03 * q, hc],
					[0.31 * q * lerpf(1.0, r, 0.6), 0.10 * q * r, 0.10 * q * r, 0.03 * q, hc],
					[0.24 * q, 0.15 * q * r, 0.145 * q * r, 0.035 * q * r, hc],
					[0.16 * q, 0.135 * q * r, 0.135 * q * r, (0.075 if v5b() else 0.04) * q * r, hc],
					[0.085 * q, 0.10 * q * r, (0.09 if v5b() else 0.10) * q, (0.085 if v5b() else 0.04) * q * r, hc]], m, hn + 2)
				# v6: the lower rings sit back off the face (they hid Lia's eyes and brows).
			"long", "long_wavy":
				loft(head, _cover([[0.25 * q, 0.0, 0.0, 0.006 * q, hc], [0.24 * q, 0.054 * q, 0.064 * q, 0.004 * q, hc],
					[0.205 * q, 0.084 * q, 0.1 * q, 0.004 * q, hc], [0.17 * q, 0.09 * q, 0.106 * q, 0.004 * q, hc]]), m, hn)
				var wav := 1.25 if hair == "long_wavy" else 1.0
				loft(head, _cover([[0.19 * q, 0.092 * q, 0.106 * q, 0.004 * q, hc], [0.10 * q, 0.096 * q * wav, 0.1 * q, 0.02 * q, hc],
					[-0.06 * q, 0.11 * q * wav, 0.07 * q, 0.05 * q, hc], [-0.12 * q * wav, 0.12 * q * wav, 0.05 * q, 0.06 * q, hc]]),
					m, hn, Vector2(-0.33, 0.33), false)
			"medium":
				loft(head, _cover([[0.25 * q, 0.0, 0.0, 0.006 * q, hc], [0.24 * q, 0.056 * q, 0.066 * q, 0.004 * q, hc],
					[0.20 * q, 0.090 * q, 0.105 * q, 0.004 * q, hc], [0.16 * q, 0.096 * q, 0.11 * q, 0.004 * q, hc]]), m, hn)
				loft(head, _cover([[0.17 * q, 0.097 * q, 0.11 * q, 0.004 * q, hc], [0.03 * q, 0.1 * q, 0.1 * q, 0.02 * q, hc],
					[-0.02 * q, 0.095 * q, 0.085 * q, 0.03 * q, hc]]), m, hn, Vector2(-0.34, 0.34), false)
			"bun":
				loft(head, _cover([[0.25 * q, 0.0, 0.0, 0.006 * q, hc], [0.24 * q, 0.052 * q, 0.062 * q, 0.004 * q, hc],
					[0.20 * q, 0.082 * q, 0.098 * q, 0.004 * q, hc], [0.165 * q, 0.086 * q, 0.104 * q, 0.006 * q, hc]]), m, hn)
				loft(head, [[0.25 * q, 0.03 * q, 0.03 * q, 0.10 * q, hc], [0.22 * q, 0.05 * q, 0.05 * q, 0.11 * q, hc],
					[0.17 * q, 0.03 * q, 0.03 * q, 0.10 * q, hc]], m, hn)
			"none":
				pass

	func _facial(head: Node3D, q: float) -> void:
		var fh: String = s.get("facial", "")
		var hc := col("beard_col", col("hair_col", Color(0.08, 0.06, 0.05)))
		if fh == "":
			return
		# Painted on the face page in B and C; geometry where it carries the silhouette.
		if fh in ["mustache", "walrus", "pencil"] and (not st.faces or fh == "walrus" or style == "B" or st.get("hard", false)):
			var big := 1.6 if fh == "walrus" else (0.55 if fh == "pencil" else 1.0)
			box(head, Vector3(0, 0.075 * q, -0.1 * q), Vector3(0.07 * big, 0.016 * big, 0.022) * q, hc)
			if fh == "walrus":
				for sd in [-1.0, 1.0]:
					box(head, Vector3(sd * 0.05 * q, 0.055 * q, -0.092 * q), Vector3(0.03, 0.05, 0.02) * q, hc, Vector3(0, 0, sd * 15))
		if fh in ["beard", "goatee"] and (not st.faces or style == "B" or st.get("hard", false)):
			var r := 1.0 if fh == "beard" else 0.5
			loft(head, [[0.08 * q, 0.075 * q * r, 0.085 * q, -0.012 * q, hc], [0.02 * q, 0.06 * q * r, 0.08 * q, -0.022 * q, hc],
				[-0.01 * q, 0.03 * q * r, 0.05 * q, -0.03 * q, hc]], plain(), st.head_sides, Vector2(0.15, 0.85) if fh == "beard" else Vector2(0.38, 0.62), false)

	func _hat(head: Node3D, q: float) -> void:
		var hat: String = s.get("hat", "")
		var hc := col("hat_col", Color(0.85, 0.8, 0.65))
		var n: int = st.head_sides
		match hat:
			"cap":
				loft(head, [[0.27 * q, 0.0, 0.0, 0.0, hc], [0.255 * q, 0.06 * q, 0.07 * q, 0.0, hc], [0.19 * q, 0.092 * q, 0.108 * q, 0.004 * q, hc]], plain(), n)
				box(head, Vector3(0, 0.195 * q, -0.15 * q), Vector3(0.16, 0.012, 0.09) * q, hc.darkened(0.15), Vector3(-8, 0, 0))
			"flat_cap":
				loft(head, [[0.25 * q, 0.07 * q, 0.07 * q, -0.01 * q, hc], [0.235 * q, 0.1 * q, 0.12 * q, -0.015 * q, hc], [0.2 * q, 0.092 * q, 0.106 * q, 0.004 * q, hc]], plain(), n)
				box(head, Vector3(0, 0.205 * q, -0.125 * q), Vector3(0.15, 0.01, 0.05) * q, hc.darkened(0.1), Vector3(-14, 0, 0))
			"panama", "fedora":
				var band := col("hat_band", Color(0.12, 0.1, 0.1))
				loft(head, [[0.31 * q, 0.06 * q, 0.07 * q, 0.0, hc], [0.295 * q, 0.085 * q, 0.1 * q, 0.0, hc],
					[0.235 * q, 0.092 * q, 0.106 * q, 0.0, band], [0.205 * q, 0.092 * q, 0.106 * q, 0.0, band]], plain(), n)
				var br := 1.0 if hat == "panama" else 0.85
				loft(head, [[0.212 * q, 0.092 * q, 0.106 * q, 0.0, hc], [0.205 * q, 0.165 * q * br, 0.18 * q * br, -0.005 * q, hc]], plain(), n + 2, Vector2(0, 1), false)
			"quepe":
				var vis := Color(0.05, 0.05, 0.05)
				var bw := 1.12 if PeopleKit.hi and st.get("block", false) else 1.0
				loft(head, [[0.29 * q, 0.10 * q * bw, 0.115 * q * bw, -0.01 * q, hc], [0.275 * q, 0.11 * q * bw, 0.125 * q * bw, -0.01 * q, hc],
					[0.25 * q, 0.092 * q * bw, 0.106 * q * bw, 0.0, col("hat_band", Color(0.1, 0.1, 0.1))], [0.195 * q, 0.092 * q * bw, 0.106 * q * bw, 0.0, col("hat_band", Color(0.1, 0.1, 0.1))]], plain(), n)
				box(head, Vector3(0, 0.2 * q, -0.135 * q), Vector3(0.15, 0.01, 0.07) * q, vis, Vector3(-18, 0, 0), shiny(vis))
			"gorro":
				# Garrison cap (gorro sem pala): a band round the crown closing to a ridge on top, a hard
				# boat shape; rank miniature on the left side, front third.
				var gb := 1.12 if PeopleKit.hi and st.get("block", false) else 1.0
				var gw := 0.092 * q * gb
				var gd := 0.110 * q * gb
				loft(head, [[0.300 * q, 0.012 * q, gd * 1.02, 0.004 * q, hc.darkened(0.1)], [0.262 * q, gw * 0.98, gd * 1.01, 0.004 * q, hc],
					[0.235 * q, gw, gd, 0.004 * q, hc], [0.200 * q, gw, gd, 0.004 * q, hc]], plain(), n)
				var rk: String = s.get("rank", "")
				if rk != "":
					var gold := Color(0.92, 0.76, 0.32)
					var stars := {"major": [1, 2], "tenente_coronel": [2, 1], "coronel": [3, 0]}
					var sr: Array = stars.get(rk, [0, 0])
					for i in int(sr[0]) + int(sr[1]):
						var sz := (0.017 if i < int(sr[0]) else 0.012) * q
						box(head, Vector3(-gw - 0.002 * q, 0.232 * q, (-0.070 + 0.024 * i) * q), Vector3(0.006 * q, sz, sz), gold, Vector3.ZERO, shiny(gold))
			"turban":
				loft(head, [[0.315 * q, 0.0, 0.0, 0.025 * q, hc], [0.30 * q, 0.085 * q, 0.09 * q, 0.025 * q, hc], [0.26 * q, 0.115 * q, 0.125 * q, 0.015 * q, hc],
					[0.2 * q, 0.10 * q, 0.115 * q, 0.01 * q, hc], [0.16 * q, 0.09 * q, 0.106 * q, 0.012 * q, hc]], plain(), n + 2)
			"bandana":
				if v5b():
					_band(head, 0.178 * q, 0.208 * q, 0.004 * q, hc)
				else:
					var br := 1.62 if str(s.get("hair", "")).begins_with("afro") else 1.0
					var bz := 0.004 * q + (0.03 * q if br > 1.0 else 0.0)
					loft(head, [[0.21 * q, 0.096 * q * br, 0.112 * q * br * 0.92, bz, hc],
						[0.18 * q, 0.096 * q * br, 0.112 * q * br * 0.92, bz, hc]], plain(), n, Vector2(0, 1), false)
			"headscarf":
				loft(head, [[0.265 * q, 0.0, 0.0, 0.0, hc], [0.25 * q, 0.07 * q, 0.08 * q, 0.0, hc], [0.19 * q, 0.095 * q, 0.11 * q, 0.004 * q, hc],
					[0.08 * q, 0.092 * q, 0.1 * q, 0.02 * q, hc]], plain(), n, Vector2(-0.36, 0.36))
			"helmet":
				loft(head, [[0.28 * q, 0.0, 0.0, 0.0, hc], [0.265 * q, 0.08 * q, 0.09 * q, 0.0, hc], [0.19 * q, 0.105 * q, 0.12 * q, 0.004 * q, hc],
					[0.05 * q, 0.10 * q, 0.115 * q, 0.01 * q, hc]], shiny(hc), n, Vector2(-0.4, 0.4))
		if has("headphones"):
			var pc := Color(0.12, 0.12, 0.13)
			loft(head, [[0.29 * q, 0.10 * q, 0.03 * q, 0.0, Color(0.7, 0.7, 0.72)], [0.26 * q, 0.105 * q, 0.03 * q, 0.0, Color(0.7, 0.7, 0.72)]], shiny(pc), 8, Vector2(0.25, 0.75), false)
			for sd in [-1.0, 1.0]:
				var cup := box(head, Vector3(sd * 0.1 * q, 0.13 * q, 0.0), Vector3(0.04, 0.08, 0.08) * q, pc)
		if has("sweatband"):
			loft(head, [[0.20 * q, 0.088 * q, 0.104 * q, 0.004 * q, Color(0.95, 0.95, 0.9)], [0.18 * q, 0.088 * q, 0.104 * q, 0.004 * q, Color(0.95, 0.95, 0.9)]], plain(), st.head_sides, Vector2(0, 1), false)
		if has("goggles"):
			var gc := Color(0.15, 0.12, 0.1)
			if v5b():
				# Welding goggles pushed up: strap round the outermost layer above any band, two round
				# cups in a rubber frame sitting on the hair front, tipped back with the skull.
				var gy := 0.235 * q if s.get("hat", "") == "bandana" else 0.215 * q
				_band(head, gy - 0.009 * q, gy + 0.009 * q, 0.003 * q, gc)
				var lens := Color(0.25, 0.55, 0.45)
				for sd: float in [-1.0, 1.0]:
					var x := sd * 0.036 * q
					var zf := _front_at(head, x, gy, 0.02 * q)
					var cup := loft(head, [[0.016 * q, 0.022 * q, 0.022 * q, 0.0, gc], [0.0, 0.022 * q, 0.022 * q, 0.0, gc]],
						plain(), 8, Vector2(0, 1), true, Vector2(0, 1), 0.0)
					cup.position = Vector3(x, gy, zf - 0.002 * q)
					cup.rotation_degrees = Vector3(-90.0 + 32.0, 0.0, 0.0)
					box(head, Vector3(x, gy + 0.004 * q, zf - 0.017 * q), Vector3(0.032, 0.030, 0.004) * q, lens, Vector3(32, 0, 0), shiny(lens))
				box(head, Vector3(0, gy, _front_at(head, 0.0, gy, 0.02 * q) - 0.004 * q), Vector3(0.022, 0.008, 0.008) * q, gc)
			else:
				loft(head, [[0.215 * q, 0.092 * q, 0.108 * q, 0.004 * q, gc], [0.198 * q, 0.092 * q, 0.108 * q, 0.004 * q, gc]], plain(), st.head_sides, Vector2(0, 1), false)
				for sd in [-1.0, 1.0]:
					var lens := Color(0.25, 0.55, 0.45)
					box(head, Vector3(sd * 0.033 * q, 0.215 * q, -0.1 * q), Vector3(0.042, 0.035, 0.03) * q, lens, Vector3(-20, 0, 0), shiny(lens))

	func _eyewear(head: Node3D, q: float) -> void:
		var gl: String = s.get("glasses", "")
		if gl == "":
			return
		var lens := col("lens_col", Color(0.08, 0.07, 0.06))
		var frame := Color(0.85, 0.72, 0.35) if gl == "aviator" else Color(0.1, 0.08, 0.07)
		var lm := shiny(lens)
		(lm as ShaderMaterial).set_shader_parameter("specular", 0.5)
		(lm as ShaderMaterial).set_shader_parameter("roughness", 0.35)
		if gl == "aviator":
			_aviators(head, q, lens, frame, lm)
			return
		for sd in [-1.0, 1.0]:
			var w := 0.036 if gl != "round" else 0.03
			var h := 0.03 if gl != "big" else 0.042
			if gl == "big":
				w = 0.045
			box(head, Vector3(sd * 0.036 * q, 0.135 * q, -0.104 * q), Vector3(w, h, 0.008) * q, lens, Vector3(0, -sd * 8, 0), lm)
		box(head, Vector3(0, 0.145 * q, -0.106 * q), Vector3(0.03, 0.005, 0.006) * q, frame)
		if PeopleKit.hi and st.get("block", false):
			var ax := _arm_x(head, q)
			var wl := 0.036 if gl != "round" else 0.03
			if gl == "big":
				wl = 0.045
			for sd: float in [-1.0, 1.0]:
				_temple(head, q, sd, 0.036 * q + wl * 0.5 * q, ax, frame, null)

	## Temple arms ride over short hair and ears, never through them. Under long hair they run
	## along the skin and vanish into the hair, the way real arms do.
	func _arm_x(head: Node3D, q: float) -> float:
		if not v5b():
			return 0.088 * q
		var hair: String = s.get("hair", "short")
		if hair in ["long", "long_wavy", "medium", "afro", "afro_big"] and _skin_x > 0.0:
			return _skin_x + 0.004 * q
		var e := _ext(head, 0.146 * q, 0.008 * q)
		return maxf(0.088 * q, float(e.x) + 0.003 * q)

	## One temple: a hinge piece from the lens rim out to the arm, then the arm back to the ear,
	## so the frame is one connected piece seen from any angle.
	func _temple(head: Node3D, q: float, sd: float, x_rim: float, ax: float, frame: Color, m: Material) -> void:
		var hw := maxf(ax - x_rim, 0.004 * q)
		box(head, Vector3(sd * (x_rim + hw * 0.5), 0.146 * q, -0.101 * q), Vector3(hw / q + 0.006, 0.006, 0.006) * q, frame, Vector3.ZERO, m)
		box(head, Vector3(sd * ax, 0.146 * q, -0.052 * q), Vector3(0.006, 0.006, 0.098) * q, frame, Vector3.ZERO, m)

	## Aviators read by four things, all geometry: the teardrop (wide top, narrow bottom swept
	## outward), the gold rim showing round each lens, the double bridge, and gold temple arms.
	func _aviators(head: Node3D, q: float, lens: Color, frame: Color, lm: Material) -> void:
		var gold := shiny(frame)
		var z := -0.106 * q
		var ax := _arm_x(head, q)
		for sd in [-1.0, 1.0]:
			var cx: float = sd * 0.037 * q
			# Rim: gold plates just behind the lens, a little larger, so a gold edge shows round it.
			box(head, Vector3(cx, 0.141 * q, z + 0.003 * q), Vector3(0.050, 0.024, 0.006) * q, frame, Vector3(0, -sd * 8, 0), gold)
			box(head, Vector3(cx + sd * 0.005 * q, 0.123 * q, z + 0.003 * q), Vector3(0.040, 0.020, 0.006) * q, frame, Vector3(0, -sd * 8, sd * 14), gold)
			# Lens: the same teardrop, inset.
			box(head, Vector3(cx, 0.141 * q, z - 0.001 * q), Vector3(0.043, 0.018, 0.006) * q, lens, Vector3(0, -sd * 8, 0), lm)
			box(head, Vector3(cx + sd * 0.005 * q, 0.124 * q, z - 0.001 * q), Vector3(0.033, 0.016, 0.006) * q, lens, Vector3(0, -sd * 8, sd * 14), lm)
			# Temple arm back to the ear, hinged at the rim.
			_temple(head, q, sd, absf(cx) + 0.025 * q, ax, frame, gold)
		# Double bridge.
		box(head, Vector3(0, 0.151 * q, z), Vector3(0.026, 0.005, 0.006) * q, frame, Vector3.ZERO, gold)
		box(head, Vector3(0, 0.140 * q, z + 0.002 * q), Vector3(0.018, 0.004, 0.006) * q, frame, Vector3.ZERO, gold)

	# ---- props --------------------------------------------------------------------------------
	func _props() -> void:
		var prop: String = s.get("prop", "")
		if prop == "":
			return
		var wr: Node3D = joints["wr_R"]
		var hk := float(st.hands) * k
		var metal := Color(0.15, 0.15, 0.16)
		var wood := Color(0.42, 0.25, 0.12)
		match prop:
			"revolver":
				box(wr, Vector3(0, -0.1 * hk, -0.06), Vector3(0.025, 0.03, 0.18) * k, metal, Vector3.ZERO, shiny(metal))
				box(wr, Vector3(0, -0.07 * hk, 0.0), Vector3(0.025, 0.08, 0.03) * k, wood)
			"smg":
				box(wr, Vector3(0, -0.1 * hk, -0.14), Vector3(0.035, 0.05, 0.38) * k, metal, Vector3.ZERO, shiny(metal))
				box(wr, Vector3(0, -0.16 * hk, -0.12), Vector3(0.025, 0.12, 0.03) * k, metal)
			"shotgun":
				var g2 := box(wr, Vector3(0, -0.1 * hk, -0.25), Vector3(0.035, 0.045, 0.75) * k, metal, Vector3.ZERO, shiny(metal))
				box(wr, Vector3(0, -0.12 * hk, 0.15), Vector3(0.035, 0.07, 0.25) * k, wood)
			"wrench":
				box(wr, Vector3(0, -0.2 * hk, 0), Vector3(0.025, 0.32, 0.012) * k, Color(0.7, 0.7, 0.72), Vector3.ZERO, shiny(Color.GRAY))
			"torch":
				box(wr, Vector3(0, -0.12 * hk, -0.08), Vector3(0.03, 0.03, 0.2) * k, Color(0.6, 0.55, 0.2))
			"mic":
				box(wr, Vector3(0, -0.08 * hk, -0.05), Vector3(0.03, 0.03, 0.12) * k, metal)
			"tray":
				box(wr, Vector3(0.05, -0.12 * hk, -0.12), Vector3(0.3, 0.012, 0.3) * k, Color(0.8, 0.8, 0.82), Vector3(0, 0, 0), shiny(Color.GRAY))
			"keg":
				# Mate vendor: two silver barrels on a yoke.
				var ch: Node3D = joints["chest"]
				for sd in [-1.0, 1.0]:
					loft(ch, [[0.15 * k, 0.11 * k, 0.11 * k, 0.0, Color(0.78, 0.78, 0.8)], [-0.25 * k, 0.11 * k, 0.11 * k, 0.0, Color(0.78, 0.78, 0.8)]],
						shiny(Color.GRAY), 10, Vector2(0, 1), true, Vector2(0, 1), sd * 0.3 * k)
			"bag":
				box(wr, Vector3(0, -0.22 * hk, 0), Vector3(0.1, 0.22, 0.3) * k, col("bag_col", Color(0.45, 0.25, 0.1)))
			"cigar_holder":
				box(wr, Vector3(0, -0.14 * hk, -0.06), Vector3(0.008, 0.008, 0.16) * k, Color(0.08, 0.08, 0.08))
			"bottle":
				box(wr, Vector3(0, -0.12 * hk, 0), Vector3(0.05, 0.16, 0.05) * k, Color(0.3, 0.5, 0.25))


	# ---- surface helpers: details sit ON the faceted cloth --------------------------------------
	func _keep(name: String, rings: Array, n: int, arc := Vector2(0, 1)) -> void:
		surf[name] = {"rings": rings, "n": n, "arc": arc}

	## z of a lofted shell's real faceted surface at (x, y): front (-z) or back (+z).
	func _zat(name: String, x: float, y: float, back := false) -> float:
		var sf: Dictionary = surf[name]
		var rings: Array = sf.rings
		var i0 := rings.size() - 2
		for i in rings.size() - 1:
			if float(rings[i + 1][0]) <= y:
				i0 = i
				break
		var a: Array = rings[i0]
		var c: Array = rings[i0 + 1]
		var dy := float(a[0]) - float(c[0])
		var t := 0.0 if absf(dy) < 0.00001 else clampf((float(a[0]) - y) / dy, 0.0, 1.0)
		return lerpf(_ring_z(a, int(sf.n), sf.arc, x, back), _ring_z(c, int(sf.n), sf.arc, x, back), t)

	func _ring_z(ring: Array, n: int, arc: Vector2, x: float, back: bool) -> float:
		var cz := float(ring[3])
		var prev := Vector2.ZERO
		for i in n + 1:
			var a := TAU * (lerpf(arc.x, arc.y, float(i) / n) - 0.5)
			var p := Vector2(float(ring[1]) * sin(a), cz - float(ring[2]) * cos(a))
			if i > 0 and (prev.x - x) * (p.x - x) <= 0.0 and absf(p.x - prev.x) > 0.000001:
				var z := lerpf(prev.y, p.y, (x - prev.x) / (p.x - prev.x))
				if (z > cz) == back:
					return z
			prev = p
		var f := sqrt(maxf(0.0, 1.0 - pow(x / maxf(float(ring[1]), 0.001), 2.0)))
		return cz + float(ring[2]) * f * (1.0 if back else -1.0)

	## A flat detail (pocket, flap, button, plate) laid on a shell: tilted to the local slope of
	## the cloth and sunk 1 mm into it, so it reads as sewn on, never as a slab standing off.
	func _on(name: String, parent: Node3D, x: float, y: float, sx: float, sy: float, thick: float, colr: Color,
			back := false, mat: Material = null) -> MeshInstance3D:
		var zt := _zat(name, x, y + sy * 0.5, back)
		var zb := _zat(name, x, y - sy * 0.5, back)
		var zl := _zat(name, x - sx * 0.5, y, back)
		var zr := _zat(name, x + sx * 0.5, y, back)
		var zc := (zt + zb + zl + zr) * 0.25
		var sg := 1.0 if back else -1.0
		# v6: never sink behind the surface at the middle (a facet ridge down the face split the lips).
		var zm := _zat(name, x, y, back)
		zc = maxf(zc, zm) if back else minf(zc, zm)
		var pitch := rad_to_deg(atan2(zt - zb, sy))
		var yaw := -rad_to_deg(atan2(zr - zl, sx))
		return box(parent, Vector3(x, y, zc + sg * (thick * 0.5 - 0.001)), Vector3(sx, sy, thick), colr, Vector3(pitch, yaw, 0.0), mat)

	## A ring list interpolated at height y (rings run top to bottom).
	func _ring_at(rings: Array, y: float) -> Array:
		if y >= float(rings[0][0]):
			return (rings[0] as Array).duplicate()
		for i in rings.size() - 1:
			var a: Array = rings[i]
			var c: Array = rings[i + 1]
			if float(c[0]) <= y:
				var dy := float(a[0]) - float(c[0])
				var t := 0.0 if dy < 0.00001 else (float(a[0]) - y) / dy
				return [y, lerpf(a[1], c[1], t), lerpf(a[2], c[2], t), lerpf(a[3], c[3], t), a[4]]
		return (rings[rings.size() - 1] as Array).duplicate()

	## Hair over the skull: every hair ring at least `scale` times the head at that height, with the
	## head's own rings added between, so the scalp never shows through the hair.
	func _cover(rings: Array, scale := 1.05) -> Array:
		if not (PeopleKit.hi and st.get("block", false)) or not surf.has("head"):
			return rings
		var hr: Array = surf["head"].rings
		var top := float(rings[0][0])
		var bot := float(rings[rings.size() - 1][0])
		var ys: Array[float] = []
		for r: Array in rings:
			ys.append(float(r[0]))
		for r: Array in hr:
			var y := float(r[0])
			if y < top - 0.001 and y > bot + 0.001:
				ys.append(y)
		ys.sort()
		ys.reverse()
		var out := []
		for y: float in ys:
			var o := _ring_at(rings, y)
			var hh := _ring_at(hr, y)
			if float(o[1]) > 0.0 and y >= float(hr[hr.size() - 1][0]):
				o[1] = maxf(float(o[1]), float(hh[1]) * scale)
				o[2] = maxf(float(o[2]) + absf(float(o[3]) - float(hh[3])), float(hh[2]) * scale + absf(float(o[3]) - float(hh[3])))
			out.append(o)
		return out

	## Rings of a shell scaled out from another: the same heights, so nothing underneath pokes through.
	func _over(rings: Array, scale: float, add: float, colr: Color, y_max := 99.0, y_min := -99.0) -> Array:
		var out := []
		for r: Array in rings:
			if float(r[0]) > y_max or float(r[0]) < y_min:
				continue
			var m: Array = r.duplicate()
			m[1] = float(r[1]) * scale + add
			m[2] = float(r[2]) * scale + add
			m[4] = colr
			out.append(m)
		return out

	## A strap or lapel: a narrow strip of a shell, centred at u, from y_max down to y_min.
	func _strip(parent: Node3D, rings: Array, u: float, half: float, colr: Color, y_max: float, y_min: float, scale := 1.03) -> void:
		var r := _over(rings, scale, 0.002 * k, colr, y_max, y_min)
		if r.size() >= 2:
			loft(parent, r, plain(), 2, Vector2(u - half, u + half), false)

	# ---- bible v3 detail (PeopleKit.hi) -------------------------------------------------------
	## One extra ring between each pair, pushed out a touch: a muscle or a fold, not a curve.
	func _more(rings: Array, bulge: float) -> Array:
		if not (PeopleKit.hi and st.get("block", false)) or rings.size() < 2:
			return rings
		var out := []
		for i in rings.size():
			out.append(rings[i])
			if i + 1 < rings.size():
				var a: Array = rings[i]
				var c: Array = rings[i + 1]
				if absf(float(a[0]) - float(c[0])) < 0.02:
					continue
				for t: float in [0.33, 0.66]:
					var m: Array = a.duplicate()
					var bl := lerpf(1.0, bulge, 1.0 - absf(t - 0.5) * 1.2)
					m[0] = lerpf(a[0], c[0], t)
					m[1] = lerpf(a[1], c[1], t) * bl
					m[2] = lerpf(a[2], c[2], t) * bl
					m[3] = lerpf(a[3], c[3], t)
					out.append(m)
		return out

	## Block hand: palm slab, a two-joint finger slab curled toward the palm, a thumb, and a cuff
	## band at the wrist for long sleeves.
	func _hand_hi(wr: Node3D, side: float, sl: String, tc: Color, r1: float) -> void:
		var hk := float(st.hands) * k * (1.12 if v5b() else 1.0)
		var hc := skin
		if has("gloves"):
			hc = col("glove_col", Color(0.35, 0.25, 0.15))
		var inward := -side
		box(wr, Vector3(0, -0.045 * hk, 0), Vector3(0.030, 0.085, 0.080) * hk, hc)
		# Four fingers, two joints each, curling toward the palm; knuckle line on the back.
		for f in 4:
			var fz := (-0.027 + f * 0.018) * hk
			var fl: float = [1.0, 1.08, 1.0, 0.82][f]
			box(wr, Vector3(inward * 0.004 * hk, -0.103 * hk * fl, fz), Vector3(0.024, 0.042 * fl, 0.016) * hk, hc, Vector3(0, 0, inward * 12.0))
			box(wr, Vector3(inward * 0.013 * hk, -0.137 * hk * fl, fz), Vector3(0.022, 0.032 * fl, 0.015) * hk, hc.darkened(0.04), Vector3(0, 0, inward * 34.0))
		box(wr, Vector3(-inward * 0.012 * hk, -0.082 * hk, 0), Vector3(0.008, 0.014, 0.074) * hk, hc.darkened(0.08))
		box(wr, Vector3(inward * 0.018 * hk, -0.045 * hk, -0.040 * hk), Vector3(0.024, 0.065, 0.024) * hk, hc, Vector3(-28, 0, inward * 18.0))
		if sl == "long":
			loft(wr, [[0.03 * k, r1 * 0.74, r1 * 0.68, 0.0, tc.darkened(0.08)], [0.0, r1 * 0.74, r1 * 0.68, 0.0, tc.darkened(0.08)]], plain(), sides, Vector2(0, 1), false)
		if has("watch") and side < 0:
			box(wr, Vector3(0, 0.005, 0), Vector3(0.07, 0.025, 0.06) * k, Color(0.85, 0.7, 0.3), Vector3.ZERO, shiny(Color.GOLD))

	## Collar, plackets and buttons, jacket lapels and pockets. Every flat detail is laid on the
	## real faceted surface with _on, so nothing floats off the cloth or sinks into it.
	func _torso_hi(chest: Node3D, h: float, w: float, d: float, belly_z: float, top: String, tc: Color) -> void:
		var trings: Array = surf["torso"].rings
		var jacketed := top in ["jacket", "suit", "suit_tie", "safari"]
		var overalls: bool = top == "overalls" or s.get("bottom", "") == "overalls"
		if top in ["shirt", "polo", "uniform", "suit", "suit_tie", "jacket", "safari", "shirt_open", "vest", "farda"]:
			var cc := tc.lightened(0.04)
			var closed := top in ["suit_tie", "farda"]
			for sd: float in [-1.0, 1.0]:
				# Collar points: flat on the collarbone, turned down, not standing off the neck.
				var cx := sd * 0.045 * k
				var cy := h - 0.035 * k
				var z := _zat("torso", cx, cy)
				box(chest, Vector3(cx, cy, z - 0.004 * k), Vector3(0.05 * k, 0.04 * k, 0.008 * k), cc, Vector3(0, 0, sd * (-24.0 if closed else -34.0)))
			if not overalls:
				for i in 4:
					var by := h - (0.10 + 0.075 * i) * k
					if by > 0.02 * k:
						_on("torso", chest, 0.0, by, 0.012 * k, 0.012 * k, 0.004 * k, tc.darkened(0.35))
		if top in ["suit_tie", "farda"]:
			var tie := col("tie_col", Color(0.45, 0.08, 0.06))
			_on("torso", chest, 0.0, h - 0.045 * k, 0.03 * k, 0.026 * k, 0.012 * k, tie)
			for i in 4:
				var ty := h - (0.085 + 0.055 * i) * k
				_on("torso", chest, 0.0, ty, (0.034 + 0.005 * i) * k, 0.056 * k, 0.006 * k, tie)
		if top == "farda":
			# Army shirt (RUE 1970, 5th uniform): two breast pockets with buttoned flaps, shoulder
			# loops, the name plate on the right pocket flap.
			for sd: float in [-1.0, 1.0]:
				var px := sd * w * 0.46
				_on("torso", chest, px, h - 0.155 * k, 0.085 * k, 0.095 * k, 0.006 * k, tc.darkened(0.06))
				_on("torso", chest, px, h - 0.155 * k, 0.012 * k, 0.09 * k, 0.009 * k, tc.darkened(0.14))
				_on("torso", chest, px, h - 0.098 * k, 0.092 * k, 0.03 * k, 0.010 * k, tc.darkened(0.1))
				_on("torso", chest, px, h - 0.104 * k, 0.012 * k, 0.012 * k, 0.014 * k, tc.darkened(0.35))
				var lx := sd * w * 0.62
				var ly := h - 0.045 * k
				var zf := _zat("torso", lx, ly)
				var zb := _zat("torso", lx, ly, true)
				box(chest, Vector3(lx, ly + 0.006 * k, (zf + zb) * 0.5), Vector3(0.04 * k, 0.010 * k, (zb - zf) * 0.8), tc.darkened(0.08))
			var plate := Color(0.08, 0.08, 0.07)
			_on("torso", chest, -w * 0.46, h - 0.075 * k, 0.07 * k, 0.016 * k, 0.016 * k, plate)
		if jacketed:
			var jc := col("jacket_col", Color(0.3, 0.2, 0.12))
			var jr: Array = surf["jacket"].rings
			var arc: Vector2 = surf["jacket"].arc
			# Lapels: strips of the shell along its open edge, one shade lighter, down to the top button.
			_strip(chest, jr, arc.x + 0.035, 0.035, jc.lightened(0.07), h, h - 0.24 * k, 1.02)
			_strip(chest, jr, arc.y - 0.035, 0.035, jc.lightened(0.07), h, h - 0.24 * k, 1.02)
			for sd: float in [-1.0, 1.0]:
				_on("jacket", chest, sd * w * 0.5, h - 0.36 * k, 0.09 * k, 0.025 * k, 0.006 * k, jc.darkened(0.15))
				if top == "safari":
					_on("jacket", chest, sd * w * 0.5, h - 0.13 * k, 0.08 * k, 0.08 * k, 0.006 * k, jc.darkened(0.08))
		# Hem band at the waist: only where it shows.
		if top in ["shirt", "shirt_open", "polo", "tshirt", "uniform", "tank"] and not overalls:
			var hem := _over(trings, 1.03, 0.002 * k, tc.darkened(0.1), 0.035 * k, -0.01 * k)
			if hem.size() >= 2:
				loft(chest, hem, plain(), sides, Vector2(0, 1), false)
		if top == "shirt_open":
			for sd: float in [-1.0, 1.0]:
				for i in 3:
					_on("torso", chest, sd * 0.03 * k, h - (0.09 + 0.11 * i) * k, 0.012 * k, 0.11 * k, 0.004 * k, tc.darkened(0.15))
			_on("torso", chest, -w * 0.45, h - 0.13 * k, 0.07 * k, 0.075 * k, 0.004 * k, tc.darkened(0.08))
		if top in ["tshirt", "tank"] and not overalls:
			loft(chest, [[h - 0.005 * k, 0.064 * k, 0.06 * k, 0.0, tc.darkened(0.12)], [h - 0.025 * k, 0.07 * k, 0.066 * k, 0.0, tc.darkened(0.12)]], plain(), sides, Vector2(0, 1), false)

	## Two-part ears (rim and lobe) and hair blocks: sideburns, a nape step, a fringe edge.
	func _head_hi(head: Node3D, q: float) -> void:
		for sd: float in [-1.0, 1.0]:
			box(head, Vector3(sd * 0.086 * q, 0.145 * q, 0.012 * q), Vector3(0.012, 0.035, 0.03) * q, skin.darkened(0.12), Vector3(0, sd * -12.0, 0))
			box(head, Vector3(sd * 0.084 * q, 0.112 * q, 0.004 * q), Vector3(0.012, 0.022, 0.018) * q, skin.darkened(0.06))
		var hair: String = s.get("hair", "short")
		if hair in ["bald", "none"]:
			return
		var hc := col("hair_col", Color(0.08, 0.06, 0.05))
		for sd: float in [-1.0, 1.0]:
			box(head, Vector3(sd * 0.081 * q, 0.135 * q, -0.022 * q), Vector3(0.01, 0.05, 0.022) * q, hc)
		if hair in ["short", "crop", "slick", "pompadour", "curly", "medium"]:
			box(head, Vector3(0, 0.12 * q, 0.096 * q), Vector3(0.11, 0.05, 0.02) * q, hc, Vector3(-12, 0, 0))
			box(head, Vector3(0, 0.215 * q, -0.072 * q), Vector3(0.12, 0.022, 0.03) * q, hc, Vector3(24, 0, 0))


	# ---- v5 face (2026-12-08): every mark is geometry on the head's planes -----------------------
	## Bloco+ faces with no paint: a socket plane under a brow block per eye, a dark eye slit in it,
	## a cheekbone plane, a mouth slot (lips for women). Brow angle carries the mood: "frown" drops
	## the inner ends, "smile" lifts the mouth corners. Built on the head's real facets with _on.
	# ---- v6 fit (Daniel 2026-12-08: "properly place the meshes for overlapping") -------------
	var _ear_x := 0.0
	var _skin_x := 0.0
	var _ear_lobe := 0.0

	## Height of a shell's top surface at half-width x (scans down from y_from).
	func _top_y(name: String, x: float, y_from: float) -> float:
		var rings: Array = surf[name].rings
		var y := y_from
		var y_end := float(rings[rings.size() - 1][0])
		while y > y_end:
			var r := _ring_at(rings, y)
			if float(r[1]) >= x:
				return y
			y -= 0.002
		return y_from

	## Cross-section of everything built on the head so far, cut by the plane at height y:
	## segments (pairs of Vector2(x, z)) from every triangle the plane crosses.
	func _section(head: Node3D, y: float, skip: Array = []) -> PackedVector2Array:
		var out := PackedVector2Array()
		for c in head.get_children():
			if not c is MeshInstance3D or c in skip or (c as MeshInstance3D).mesh == null:
				continue
			var mi := c as MeshInstance3D
			var xf := mi.transform
			for si in mi.mesh.get_surface_count():
				var arr := mi.mesh.surface_get_arrays(si)
				var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var ix = arr[Mesh.ARRAY_INDEX]
				var idx: PackedInt32Array = ix if ix != null else PackedInt32Array(range(vs.size()))
				for t in range(0, idx.size() - 2, 3):
					var pts := PackedVector2Array()
					for e in 3:
						var p0 := xf * vs[idx[t + e]]
						var p1 := xf * vs[idx[t + (e + 1) % 3]]
						if (p0.y - y) * (p1.y - y) <= 0.0 and absf(p1.y - p0.y) > 0.0000001:
							var u := (y - p0.y) / (p1.y - p0.y)
							var pp := p0.lerp(p1, u)
							pts.append(Vector2(pp.x, pp.z))
					if pts.size() >= 2:
						out.append(pts[0])
						out.append(pts[1])
		return out

	## The outermost extent of everything on the head between y - band and y + band:
	## half-width, front z (most negative) and back z. Accessories sit on this, never inside it.
	func _ext(head: Node3D, y: float, band: float, skip: Array = []) -> Dictionary:
		var xm := 0.0
		var zf := 0.0
		var zb := 0.0
		for yy in [y - band, y, y + band]:
			for p in _section(head, yy, skip):
				xm = maxf(xm, absf(p.x))
				zf = minf(zf, p.y)
				zb = maxf(zb, p.y)
		return {"x": xm, "zf": zf, "zb": zb}

	## Front z of the outermost surface at (x, y).
	func _front_at(head: Node3D, x: float, y: float, r: float) -> float:
		var zf := 0.0
		var sec := _section(head, y)
		for i in range(0, sec.size() - 1, 2):
			var a := sec[i]
			var b := sec[i + 1]
			if (a.x - x) * (b.x - x) <= 0.0:
				var z := a.y if absf(b.x - a.x) < 0.000001 else lerpf(a.y, b.y, (x - a.x) / (b.x - a.x))
				zf = minf(zf, z)
		return zf

	## A band round the head at [y0, y1] that hugs whatever is outermost there (bandanas, straps).
	func _band(head: Node3D, y0: float, y1: float, pad: float, colr: Color, mat: Material = null) -> void:
		var e := _ext(head, (y0 + y1) * 0.5, (y1 - y0) * 0.5 + 0.0012)
		var nb := int(st.head_sides) + 2
		var fac := 1.0 / cos(PI / float(nb))      # the band's flat faces must clear the extent too
		var hw := float(e.x) * fac + pad
		var hd := (float(e.zb) - float(e.zf)) * 0.5 * fac + pad
		var cz := (float(e.zb) + float(e.zf)) * 0.5
		loft(head, [[y1, hw, hd, cz, colr], [y0, hw, hd, cz, colr]], mat if mat else plain(), nb, Vector2(0, 1), false)

	## Ears on the outermost surface at ear height (over short hair), hidden under long hair and afros.
	func _ears(head: Node3D, q: float) -> void:
		var hair: String = s.get("hair", "short")
		var hat: String = s.get("hat", "")
		var e0 := _ext(head, 0.13 * q, 0.02 * q)
		_ear_lobe = 0.105 * q
		_ear_x = float(e0.x)
		if hair in ["long", "long_wavy", "medium", "afro", "afro_big"] or hat in ["headscarf", "helmet"]:
			# Covered: the lobe still shows under the hair for earrings.
			var eh := _ext(head, 0.10 * q, 0.012 * q)
			_ear_x = float(eh.x)
			_ear_lobe = 0.10 * q
			return
		var cz := 0.005 * q
		for sd in [-1.0, 1.0]:
			box(head, Vector3(sd * (float(e0.x) + 0.006 * q), 0.13 * q, cz), Vector3(0.014, 0.05, 0.034) * q, skin.darkened(0.08))
		_ear_x = float(e0.x) + 0.006 * q
		_ear_lobe = 0.106 * q

	func _face6() -> Texture2D:
		var t := PeopleTex.face_v6(self, 256)
		t.set_meta("v6", true)
		return t

	func _face_v5(head: Node3D, q: float) -> void:
		var fem2 := fem
		var age := float(s.get("age", 0.3))
		var hair: Color = col("hair_col", Color(0.08, 0.06, 0.05))
		var hs2: String = s.get("hair", "short")
		var brow_c := skin.darkened(0.22).lerp(hair, 0.0 if hs2 in ["bald", "none"] else 0.35)
		if age > 0.75:
			brow_c = skin.darkened(0.1).lerp(Color(0.72, 0.71, 0.69), 0.55)
		var frown: bool = s.get("frown", false)
		var smile: bool = s.get("smile", false)
		var sock_c := skin.darkened(0.30 if not fem2 else 0.24)
		var eye_c := skin.darkened(0.78).lerp(Color(0.05, 0.035, 0.03), 0.5)
		var ey := 0.134 * q
		var ex := 0.034 * q
		var sname := shape_name()
		if sname == "long":
			ey -= 0.004 * q
		for sd: float in [-1.0, 1.0]:
			var x: float = sd * ex
			# Socket: a recessed-looking darker plane the brow casts down onto.
			_on("head", head, x, ey + 0.002 * q, 0.044 * q, 0.026 * q, 0.003 * q, sock_c)
			# The eye itself: one hard slit, lower and inner half of the socket.
			# v6: a bigger, darker slot (v4's read at distance) with a lit lower lid under it, so the
			# eye still reads on dark skin.
			var eb := _on("head", head, x + sd * 0.002 * q, ey - 0.002 * q, (0.031 if fem2 else 0.029) * q, (0.011 if fem2 else 0.0095) * q, 0.005 * q, eye_c)
			eb.rotation_degrees.z += sd * (-4.0 if frown else 3.0)
			var lid := _on("head", head, x + sd * 0.002 * q, ey - 0.0095 * q, 0.026 * q, 0.004 * q, 0.0035 * q, skin.lightened(0.16 if skin.get_luminance() < 0.35 else 0.07))
			lid.rotation_degrees.z += sd * (-4.0 if frown else 3.0)
			if fem2:
				# Lashes / liner: a dark wedge off the outer corner.
				var lw := _on("head", head, x + sd * 0.015 * q, ey + 0.001 * q, 0.012 * q, 0.004 * q, 0.006 * q, Color(0.04, 0.03, 0.03))
				lw.rotation_degrees.z += sd * 18.0
				var shadow: Color = s.get("shadow_col", Color(0, 0, 0, 0))
				if shadow.a > 0.0:
					_on("head", head, x, ey + 0.010 * q, 0.036 * q, 0.008 * q, 0.0035 * q, skin.lerp(shadow, 0.6))
			# Brow: a hard block over each socket. Frown: inner end down. Women: thinner, arched.
			var bw := 0.046 * q
			var bh := (0.012 if fem2 else 0.017) * q
			var bb := _on("head", head, x + sd * 0.002 * q, ey + 0.019 * q, bw, bh, (0.008 if fem2 else 0.012) * q, brow_c)
			var tilt := 0.0
			if frown:
				tilt = -14.0
			elif fem2:
				tilt = 9.0
			elif smile:
				tilt = 5.0
			bb.rotation_degrees.z += sd * tilt
			# Cheekbone: a plane a shade lighter under the outer eye (catches the key light).
			# Age: a hard crease from the nose wing to the mouth corner.
			if age > 0.45 and not fem2:
				var cr := _on("head", head, sd * 0.024 * q, 0.080 * q, 0.004 * q, 0.030 * q, 0.003 * q, skin.darkened(0.22))
				cr.rotation_degrees.z += sd * 16.0
		# Mouth: a dark slot; lips for women (upper darker, lower catching light).
		var my := 0.062 * q
		var mw := 0.040 * q
		if fem2:
			# v6: v4's full lipstick read (red by default), bigger.
			var lip: Color = s.get("lip_col", Color(0.62, 0.16, 0.16))
			# One mouth shape: a wide upper lip and a fuller, lit lower lip meeting on a short dark line.
			_on("head", head, 0.0, my + 0.0045 * q, mw * 0.98, 0.010 * q, 0.005 * q, lip.darkened(0.12))
			_on("head", head, 0.0, my - 0.0055 * q, mw * 0.80, 0.012 * q, 0.0058 * q, lip)
			_on("head", head, 0.0, my - 0.0005 * q, mw * 0.55, 0.0018 * q, 0.0064 * q, lip.darkened(0.6))
		else:
			var mc := skin.darkened(0.55)
			_on("head", head, 0.0, my, mw * 0.6, 0.0045 * q, 0.005 * q, mc)
			for sd: float in [-1.0, 1.0]:
				var corner := _on("head", head, sd * mw * 0.36, my + (0.0015 if smile else -0.0015) * q, mw * 0.24, 0.004 * q, 0.005 * q, mc)
				corner.rotation_degrees.z += sd * (10.0 if smile else (-8.0 if frown else 0.0))
			# Lower lip: a warmer, lit plane (reads on every skin tone).
			_on("head", head, 0.0, my - 0.0075 * q, mw * 0.55, 0.0075 * q, 0.003 * q, skin.lerp(Color(0.55, 0.25, 0.22), 0.3).lightened(0.08))
		# Stubble: a darker jaw shell (one planar band, no dither).
		if not fem2 and (s.get("stubble", false)) and s.get("facial", "") != "beard":
			var hr: Array = surf["head"].rings
			var band := _over(hr, 1.012, 0.0005 * q, skin.darkened(0.10).lerp(hair, 0.10), 0.074 * q, -1.0)
			if band.size() >= 2:
				loft(head, band, plain(), int(st.head_sides), Vector2(0.18, 0.82), false)

