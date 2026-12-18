extends RefCounted
## Broadleaf street trees to the kit-palm standard (launch review Phase 1, approved 2026-12-18):
## the faceted "mushroom" clumps and cube canopies are replaced by trees built like the palms,
## a bark trunk and branches plus a crown of crossed alpha-cut leaf cards (art/kit/trees/*.png,
## made by tools/make_tree_textures.py), drawn with the kit's foliage shader (hard cut, sway,
## lit from above). Each species keeps its Rio silhouette from the old builders:
##   amendoeira   straight trunk, horizontal tiers of flat leaf pads, a few red leaves
##   flamboyant   short trunk forking low into a wide flat umbrella of scarlet and fern green
##   ipe          slender crooked trunk, an open round crown that is all flowers (yellow / purple)
##   generic      a figueira-like round dark crown on a leaning trunk
## Meshes are unit height (scaled per instance) and cached; District/Zone place them through
## EnvKit as chunked MultiMeshes, so a street of trees is a handful of draws.
## No class_name: preload("res://art/tree_kit.gd").

const DIR := "res://art/kit/trees/"
const VARIANTS := 3
const FOLIAGE := preload("res://art/foliage.gdshader")

static var _meshes := {}
static var _mats := {}


static func _mat(tex: String, sway: float, cut := 0.5) -> ShaderMaterial:
	var key := "%s/%.2f" % [tex, sway]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = FOLIAGE
		m.set_shader_parameter("tex", load(DIR + tex + ".png"))
		m.set_shader_parameter("sway", sway)
		m.set_shader_parameter("cut", cut)
		m.set_shader_parameter("tint", Color(1, 1, 1))
		_mats[key] = m
	return _mats[key]


## Unit-height tree mesh for a species ("amendoeira", "flamboyant", "ipe_amarelo", "ipe_roxo", "generic").
static func mesh(species: String, variant: int) -> ArrayMesh:
	var key := "%s/%d" % [species, variant]
	if _meshes.has(key):
		return _meshes[key]
	var r := RandomNumberGenerator.new()
	r.seed = hash(key)
	var bark := SurfaceTool.new()
	bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaves := {}                           # texture -> SurfaceTool
	match species:
		"amendoeira":
			_trunk(bark, Vector3.ZERO, Vector3(0, 1.0, 0), 0.030, 0.016)
			for t in 4:
				var y := 0.42 + 0.17 * t
				var spread := 0.55 - 0.09 * t
				var arms := 4 if t < 2 else 3
				for k in arms:
					var a := TAU * k / arms + t * 0.7 + r.randf() * 0.5
					var dir := Vector3(cos(a), 0.12, sin(a))
					var base := Vector3(0, y, 0)
					var tip := base + dir * spread
					_trunk(bark, base, tip, 0.012, 0.006)
					_pad(_leaf(leaves, "amendoeira"), tip - dir * spread * 0.2 + Vector3.UP * 0.03, Vector3(spread * 0.62, 0.07, spread * 0.62), r, 5, 0.35)
			_pad(_leaf(leaves, "amendoeira"), Vector3(0, 1.02, 0), Vector3(0.18, 0.08, 0.18), r, 3, 0.4)
		"flamboyant":
			var fork := Vector3(0, 0.38, 0)
			_trunk(bark, Vector3.ZERO, fork, 0.04, 0.03)
			for k in 4:
				var a := TAU * k / 4.0 + r.randf() * 0.6
				_trunk(bark, fork, fork + Vector3(cos(a) * 0.45, 0.36, sin(a) * 0.45), 0.02, 0.008)
			for i in 11:
				var a := r.randf() * TAU
				var d := sqrt(r.randf()) * 0.6
				var c := Vector3(cos(a) * d, 0.80 + r.randf_range(-0.04, 0.07), sin(a) * d)
				var tex := "flamboyant_flor" if r.randf() < 0.6 else "flamboyant_folha"
				_pad(_leaf(leaves, tex), c, Vector3(0.26, 0.08, 0.26), r, 3, 0.25)
		"ipe_amarelo", "ipe_roxo":
			var mid := Vector3(r.randf_range(-0.05, 0.05), 0.45, r.randf_range(-0.05, 0.05))
			var top := Vector3(r.randf_range(-0.07, 0.07), 0.78, r.randf_range(-0.07, 0.07))
			_trunk(bark, Vector3.ZERO, mid, 0.026, 0.02)
			_trunk(bark, mid, top, 0.02, 0.012)
			for k in 3:
				var a := TAU * k / 3.0 + r.randf()
				_trunk(bark, mid, top + Vector3(cos(a), 0.1, sin(a)) * 0.25, 0.01, 0.005)
			_crown(_leaf(leaves, species), top + Vector3.UP * 0.08, Vector3(0.46, 0.30, 0.46), r, 9)
		_:
			var lean := Vector3(r.randf_range(-0.05, 0.05), 0, r.randf_range(-0.05, 0.05))
			var top := Vector3(0, 0.62, 0) + lean
			_trunk(bark, Vector3.ZERO, top, 0.032, 0.02)
			for k in 3:
				var a := TAU * k / 3.0 + r.randf()
				_trunk(bark, top, top + Vector3(cos(a), 0.9, sin(a)) * 0.2, 0.014, 0.008)
			_crown(_leaf(leaves, "figueira"), top + Vector3.UP * 0.22, Vector3(0.56, 0.34, 0.56), r, 12)
	var m := ArrayMesh.new()
	bark.commit(m)
	m.surface_set_material(0, _mat("casca", 0.0, 0.05))
	for tex in leaves:
		(leaves[tex] as SurfaceTool).commit(m)
		m.surface_set_material(m.get_surface_count() - 1, _mat(tex, 0.25))
	_meshes[key] = m
	return m


static func _leaf(leaves: Dictionary, tex: String) -> SurfaceTool:
	if not leaves.has(tex):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		leaves[tex] = st
	return leaves[tex]


## A tapered six-sided limb, bark UVs running along it.
static func _trunk(st: SurfaceTool, a: Vector3, b: Vector3, r0: float, r1: float) -> void:
	var ax := b - a
	var w := ax.normalized()
	var u := w.cross(Vector3.UP if absf(w.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := w.cross(u).normalized()
	var n := 6
	var vlen := ax.length() * 4.0
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var e0 := u * cos(a0) + v * sin(a0)
		var e1 := u * cos(a1) + v * sin(a1)
		var p := [a + e0 * r0, a + e1 * r0, b + e1 * r1, b + e0 * r1]
		var uv := [Vector2(float(i) / n, 0), Vector2(float(i + 1) / n, 0), Vector2(float(i + 1) / n, vlen), Vector2(float(i) / n, vlen)]
		var nn := [e0, e1, e1, e0]
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_normal(nn[k])
			st.set_uv(uv[k])
			st.add_vertex(p[k])


static func _quad(s: SurfaceTool, c: Vector3, bx: Vector3, by: Vector3, crown: Vector3) -> void:
	var p := [c - bx - by, c + bx - by, c + bx + by, c - bx + by]
	var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
	for k in [0, 1, 2, 0, 2, 3]:
		var nrm: Vector3 = (p[k] - crown).normalized() if (p[k] - crown).length() > 0.001 else Vector3.UP
		s.set_normal(nrm)
		s.set_uv(uv[k])
		s.add_vertex(p[k])


## A flat pad of leaves (amendoeira tiers, flamboyant umbrella): mostly level cards, a couple
## tilted, so it reads layered from the street and solid from above.
static func _pad(s: SurfaceTool, c: Vector3, rad: Vector3, r: RandomNumberGenerator, n: int, tilt: float) -> void:
	for i in n:
		var a := r.randf() * TAU
		var off := Vector3(r.randf_range(-0.4, 0.4) * rad.x, r.randf_range(-0.5, 0.5) * rad.y, r.randf_range(-0.4, 0.4) * rad.z)
		var b := Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, PI * 0.5 - r.randf_range(0.3, 0.3 + maxf(tilt, 0.5)) * (1.0 if i % 2 == 0 else -1.0))   # never flat: edge-on cards read as streaks
		var sz := rad.x * r.randf_range(0.8, 1.15)
		_quad(s, c + off, b.x * sz, b.y * sz, c - Vector3.UP * rad.x * 0.6)
	# One upright cross through the middle so the pad has an edge from the side.
	for k in 2:
		var b := Basis(Vector3.UP, r.randf() * TAU + k * PI * 0.5)
		_quad(s, c, b.x * rad.x * 0.8, Vector3.UP * maxf(rad.y * 2.2, rad.x * 0.35), c - Vector3.UP * rad.x * 0.6)


## A round crown: clumps of three crossed cards scattered through an ellipsoid.
static func _crown(s: SurfaceTool, c: Vector3, ext: Vector3, r: RandomNumberGenerator, clumps: int) -> void:
	for i in clumps:
		var off := Vector3(r.randf_range(-0.5, 0.5) * ext.x, r.randf_range(-0.35, 0.5) * ext.y, r.randf_range(-0.5, 0.5) * ext.z)
		var cc := c + off
		var sz := ext.x * r.randf_range(0.38, 0.55)
		var yaw := r.randf() * TAU
		for k in 3:
			var b := Basis(Vector3.UP, yaw + k * PI / 3.0) * Basis(Vector3.RIGHT, r.randf_range(-0.4, 0.4))
			_quad(s, cc, b.x * sz, b.y * sz, c)
		var lb := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, PI * 0.5)
		_quad(s, cc + Vector3.UP * sz * 0.2, lb.x * sz, lb.y * sz, c)
