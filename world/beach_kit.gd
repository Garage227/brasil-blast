extends RefCounted
## Beach life (2026-12-09, Rio reference doc enrichment 6; Daniel: "our beach and ocean is UGLY").
## 1970s Copacabana from the 1978 colour beach photos: a packed band of canvas umbrellas and towels,
## people lying, sitting and standing in swimwear, mate sellers with their two metal tanks,
## frescobol pairs at the waterline and beach football. All MultiMeshes in 150 m cells that stop
## drawing past a distance, one shader (render/beach.gdshader), colours per instance.
## No class_name: preloaded by District (a .bat launch with a stale class cache does not know new
## class names; grey-screen rule 2026-12-07).

const CELL := 150.0
## Per-instance colours. Canvas in faded period stripes; towels loud; swimwear in the Kodachrome set.
const CANVAS := [Color(0.80, 0.22, 0.16), Color(0.16, 0.36, 0.62), Color(0.95, 0.70, 0.16), Color(0.18, 0.48, 0.34),
	Color(0.92, 0.48, 0.18), Color(0.86, 0.84, 0.78), Color(0.55, 0.22, 0.38), Color(0.12, 0.55, 0.62)]
const TOWELS := [Color(0.85, 0.20, 0.20), Color(0.95, 0.75, 0.20), Color(0.20, 0.40, 0.75), Color(0.95, 0.92, 0.86),
	Color(0.30, 0.62, 0.40), Color(0.90, 0.45, 0.62), Color(0.95, 0.55, 0.15), Color(0.40, 0.25, 0.55)]
const SWIM := [Color(0.10, 0.10, 0.12), Color(0.75, 0.12, 0.12), Color(0.12, 0.25, 0.60), Color(0.95, 0.70, 0.15),
	Color(0.20, 0.50, 0.30), Color(0.92, 0.90, 0.85), Color(0.85, 0.40, 0.55), Color(0.55, 0.30, 0.15)]
const SKINS := 6     # render/beach.gdshader holds the skin list (the CrowdKit tones)
const SECOND := 8    # and the secondary list (umbrella stripes, towel bands)

static var _meshes := {}


## Fill the sand between lateral l0 (the walk side) and the waterline l_shore, from s0 to s1.
## Returns a node with two children: Day (everything) and Night (a few strollers); District's
## set_night switches them.
static func dress(d: District, s0: float, s1: float, l0: float, l_shore: float, density: float, seed: int) -> Node3D:
	var root := Node3D.new()
	root.name = "BeachLife"
	var day := Node3D.new()
	day.name = "Day"
	var night := Node3D.new()
	night.name = "Night"
	night.visible = false
	root.add_child(day)
	root.add_child(night)
	var r := RandomNumberGenerator.new()
	r.seed = seed
	var sets := {"umbrella": [], "towel": [], "lying": [], "sitting": [], "standing": [], "vendor": []}
	var stroll: Array = []
	var width := l_shore - l0
	var s := s0
	while s < s1:
		# Busy and quiet stretches (people cluster around the posts and the street ends).
		var busy := clampf(0.35 + 0.9 * _n(s * 0.004 + seed * 0.1), 0.15, 1.0) * density
		if d.special_at(s, 6.0):
			s += 8.0
			continue
		# "Families": an umbrella, one to three towels, people lying and sitting around it. The 1978
		# photos show the band between the walk and the hard sand packed solid at noon.
		for fam in 2:
			if r.randf() >= busy:
				continue
			var lat := l0 + width * lerpf(0.10, 0.88, r.randf())
			var p := d._ground_at(s + r.randf_range(-2.0, 2.0), lat)
			var f := d.forward_at(s)
			var rt := d.right_at(s)
			var yaw := atan2(f.x, f.z)
			if r.randf() < 0.75:
				var tilt := Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3.RIGHT, r.randf_range(-0.22, 0.05))
				sets.umbrella.append([Transform3D(Basis(Vector3.UP, yaw) * tilt, p), _pick(CANVAS, r), r.randi() % SECOND, 0])
			for k in r.randi_range(1, 3):
				var q := p + f * r.randf_range(-2.2, 2.2) + rt * r.randf_range(-1.0, 2.6)
				var b := Basis(Vector3.UP, yaw + PI * 0.5 + r.randf_range(-0.35, 0.35))   # heads up the beach
				sets.towel.append([Transform3D(b, q), _pick(TOWELS, r), r.randi() % SECOND, 0])
				if r.randf() < 0.85:
					sets.lying.append([Transform3D(b, q + Vector3.UP * 0.02), _pick(SWIM, r), 0, r.randi() % SKINS])
			for k in r.randi_range(0, 2):
				var q := p + f * r.randf_range(-2.0, 2.0) + rt * r.randf_range(-1.5, 1.5)
				sets.sitting.append([Transform3D(Basis(Vector3.UP, yaw + PI * 0.5 + r.randf_range(-0.6, 0.6)), q), _pick(SWIM, r), 0, r.randi() % SKINS])
			if r.randf() < 0.35:
				var q := p + f * r.randf_range(-3.0, 3.0) + rt * r.randf_range(-2.0, 2.0)
				sets.standing.append([Transform3D(Basis(Vector3.UP, r.randf() * TAU), q), _pick(SWIM, r), 0, r.randi() % SKINS])
		# People standing at the waterline, and the frescobol pairs knocking a ball along it.
		if r.randf() < busy * 0.45:
			var lat := l_shore - r.randf_range(-3.0, 9.0)
			var p := d._ground_at(s, lat)
			if r.randf() < 0.3:
				var f := d.forward_at(s)
				var b := Basis(Vector3.UP, atan2(f.x, f.z))
				sets.standing.append([Transform3D(b, p), _pick(SWIM, r), 0, r.randi() % SKINS])
				sets.standing.append([Transform3D(b.rotated(Vector3.UP, PI), p + f * r.randf_range(6.0, 9.0)), _pick(SWIM, r), 0, r.randi() % SKINS])
			else:
				sets.standing.append([Transform3D(Basis(Vector3.UP, r.randf() * TAU), p), _pick(SWIM, r), 0, r.randi() % SKINS])
		# Mate sellers walk the sand with two metal tanks on a shoulder strap.
		if r.randf() < 0.05 * density:
			var p := d._ground_at(s, l0 + width * r.randf_range(0.1, 0.9))
			sets.vendor.append([Transform3D(Basis(Vector3.UP, r.randf() * TAU), p), Color(0.93, 0.92, 0.88), 0, r.randi() % SKINS])
		if r.randf() < 0.08:
			stroll.append([Transform3D(Basis(Vector3.UP, r.randf() * TAU), d._ground_at(s, l_shore - r.randf_range(2.0, 12.0))), _pick(SWIM, r), 0, r.randi() % SKINS])
		s += r.randf_range(1.2, 2.2)
	var vis := {"umbrella": 1100.0, "towel": 320.0, "lying": 380.0, "sitting": 400.0, "standing": 450.0, "vendor": 420.0}
	for kind in sets:
		_emit(day, kind, sets[kind], vis[kind])
	_emit(night, "standing", stroll, 260.0)
	return root


## Beach football: two goals of timber posts and a match on the hard sand near the water.
static func football(d: District, s: float, lat: float, r: RandomNumberGenerator) -> Array:
	var out: Array = []
	var f := d.forward_at(s)
	for k in 10:
		var p := d._ground_at(s + r.randf_range(-12.0, 12.0), lat + r.randf_range(-6.0, 6.0))
		out.append([Transform3D(Basis(Vector3.UP, r.randf() * TAU), p), [Color(0.92, 0.90, 0.85), Color(0.75, 0.12, 0.12)][k % 2], 0, r.randi() % SKINS])
	return out


static func _n(x: float) -> float:
	return (sin(x * 6.1) * 0.5 + sin(x * 2.3 + 1.7) * 0.35 + sin(x * 13.7 + 0.4) * 0.15) * 0.5 + 0.5


static func _pick(a: Array, r: RandomNumberGenerator) -> Color:
	return a[r.randi() % a.size()]


static func _emit(parent: Node3D, kind: String, items: Array, vis_end: float) -> void:
	if items.is_empty():
		return
	var cells := {}
	for it: Array in items:
		var o: Vector3 = (it[0] as Transform3D).origin
		var key := Vector2i(floori(o.x / CELL), floori(o.z / CELL))
		if not cells.has(key):
			cells[key] = []
		(cells[key] as Array).append(it)
	var mesh := mesh_for(kind)
	var mat := material()
	for key: Vector2i in cells:
		var list: Array = cells[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.use_colors = true          # white: the compatibility renderer multiplies vertex colour by it
		mm.mesh = mesh
		mm.instance_count = list.size()
		for i in list.size():
			var it: Array = list[i]
			mm.set_instance_transform(i, it[0])
			mm.set_instance_color(i, Color.WHITE)
			var c: Color = it[1]
			var pick := int(it[3]) * SECOND + int(it[2])
			mm.set_instance_custom_data(i, Color(c.r, c.g, c.b, (float(pick) + 0.5) / float(SKINS * SECOND)))
		var mi := MultiMeshInstance3D.new()
		mi.name = "Beach_%s_%d_%d" % [kind, key.x, key.y]
		mi.multimesh = mm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if kind != "umbrella" else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mi.visibility_range_end = vis_end
		mi.visibility_range_end_margin = 30.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		parent.add_child(mi)


static var _mat: ShaderMaterial


static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://render/beach.gdshader")
	return _mat


# ---------------------------------------------------------------- meshes
# Vertex colour alpha tags the part: 0 = the instance colour, 0.33 = skin, 0.66 = the secondary
# colour, 1 = the vertex colour itself (poles, hair, tanks).
const PRIMARY := 0.0
const SKIN := 0.33
const SECONDARY := 0.66


static func mesh_for(kind: String) -> ArrayMesh:
	if _meshes.has(kind):
		return _meshes[kind]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pole := Color(0.88, 0.87, 0.82, 1.0)
	var hair := Color(0.08, 0.06, 0.05, 1.0)
	var skin := Color(1, 1, 1, SKIN)
	var prim := Color(1, 1, 1, PRIMARY)
	match kind:
		"umbrella":
			# Eight canvas panels in two alternating colours, a little valance, a pole into the sand.
			var top := Vector3(0, 2.20, 0)
			var seg := 8
			for i in seg:
				var a0 := TAU * i / seg
				var a1 := TAU * (i + 1) / seg
				var p0 := Vector3(cos(a0) * 1.10, 1.86, sin(a0) * 1.10)
				var p1 := Vector3(cos(a1) * 1.10, 1.86, sin(a1) * 1.10)
				var col := Color(1, 1, 1, PRIMARY if i % 2 == 0 else SECONDARY)
				_tri(st, top, p0, p1, col)
				_tri(st, p0, p0 + Vector3.DOWN * 0.12, p1 + Vector3.DOWN * 0.12, col)
				_tri(st, p0, p1 + Vector3.DOWN * 0.12, p1, col)
			_box(st, Vector3(0, 1.0, 0), Vector3(0.05, 2.25, 0.05), pole)
		"towel":
			_box(st, Vector3(0, 0.012, 0), Vector3(0.80, 0.02, 1.70), prim)
			_box(st, Vector3(0, 0.024, 0.68), Vector3(0.80, 0.01, 0.16), Color(1, 1, 1, SECONDARY))
			_box(st, Vector3(0, 0.024, -0.68), Vector3(0.80, 0.01, 0.16), Color(1, 1, 1, SECONDARY))
		"lying":
			# Face down or up on the towel, head toward +z (up the beach).
			for sd: float in [-1.0, 1.0]:
				_box(st, Vector3(sd * 0.09, 0.08, -0.55), Vector3(0.12, 0.12, 0.80), skin)       # legs
				_box(st, Vector3(sd * 0.25, 0.07, 0.30), Vector3(0.09, 0.09, 0.50), skin, Vector3(0, sd * 12.0, 0))   # arms
			_box(st, Vector3(0, 0.10, -0.08), Vector3(0.32, 0.15, 0.22), prim)                  # swimwear
			_box(st, Vector3(0, 0.11, 0.25), Vector3(0.36, 0.17, 0.46), skin)                   # torso
			_box(st, Vector3(0, 0.12, 0.62), Vector3(0.18, 0.18, 0.22), skin)                   # head
			_box(st, Vector3(0, 0.17, 0.66), Vector3(0.19, 0.08, 0.20), hair)
		"sitting":
			for sd: float in [-1.0, 1.0]:
				_box(st, Vector3(sd * 0.10, 0.12, 0.22), Vector3(0.13, 0.13, 0.44), skin)         # thighs
				_box(st, Vector3(sd * 0.10, 0.20, 0.48), Vector3(0.11, 0.36, 0.11), skin, Vector3(-25.0, 0, 0))   # shins, knees up
				_box(st, Vector3(sd * 0.22, 0.42, 0.10), Vector3(0.08, 0.42, 0.09), skin, Vector3(-30.0, 0, sd * 8.0))   # arms on the knees
			_box(st, Vector3(0, 0.12, -0.02), Vector3(0.32, 0.16, 0.22), prim)
			_box(st, Vector3(0, 0.46, -0.04), Vector3(0.34, 0.48, 0.20), skin, Vector3(-8.0, 0, 0))
			_box(st, Vector3(0, 0.82, -0.02), Vector3(0.17, 0.21, 0.19), skin)
			_box(st, Vector3(0, 0.92, -0.03), Vector3(0.18, 0.07, 0.19), hair)
		"standing", "vendor":
			for sd: float in [-1.0, 1.0]:
				_box(st, Vector3(sd * 0.09, 0.42, 0.0), Vector3(0.12, 0.84, 0.13), skin)
				_box(st, Vector3(sd * 0.24, 1.17, 0.0), Vector3(0.08, 0.58, 0.09), skin, Vector3(0, 0, sd * 5.0))
			_box(st, Vector3(0, 0.92, 0.0), Vector3(0.32, 0.18, 0.20), prim)                   # trunks / bikini
			_box(st, Vector3(0, 1.22, 0.0), Vector3(0.36, 0.44, 0.21), prim if kind == "vendor" else skin)
			_box(st, Vector3(0, 1.38, 0.0), Vector3(0.20, 0.10, 0.20), Color(1, 1, 1, SECONDARY) if kind == "standing" else prim)   # a bikini top or a collar
			_box(st, Vector3(0, 1.52, 0.0), Vector3(0.09, 0.08, 0.09), skin)
			_box(st, Vector3(0, 1.64, -0.01), Vector3(0.17, 0.21, 0.20), skin)
			_box(st, Vector3(0, 1.74, 0.0), Vector3(0.18, 0.06, 0.20), hair)
			if kind == "vendor":
				var tin := Color(0.78, 0.78, 0.76, 1.0)
				for sd: float in [-1.0, 1.0]:
					_box(st, Vector3(sd * 0.34, 0.95, 0.06), Vector3(0.24, 0.52, 0.24), tin)     # the two mate tanks
					_box(st, Vector3(sd * 0.34, 1.23, 0.06), Vector3(0.16, 0.05, 0.16), Color(0.45, 0.45, 0.44, 1.0))
				_box(st, Vector3(0, 1.80, 0.0), Vector3(0.30, 0.05, 0.30), Color(0.92, 0.88, 0.70, 1.0))   # straw hat
	st.generate_normals()
	var m := st.commit()
	_meshes[kind] = m
	return m


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	st.set_color(Color(col.r, col.g, col.b, 1.0))
	st.set_uv(Vector2(col.a, 0.0))
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


static func _box(st: SurfaceTool, c: Vector3, s: Vector3, col: Color, rot := Vector3.ZERO) -> void:
	var b := Basis.from_euler(Vector3(deg_to_rad(rot.x), deg_to_rad(rot.y), deg_to_rad(rot.z)))
	var h := s * 0.5
	var faces := [
		[Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)], [Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)],
		[Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0)], [Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)],
		[Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)]]       # no bottom face: it lies on the sand
	for f: Array in faces:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var o := n * h
		var du := u * h
		var dv := v * h
		var q := [o - du - dv, o + du - dv, o + du + dv, o - du + dv]
		var w: Array[Vector3] = []
		for p: Vector3 in q:
			w.append(c + b * p)
		st.set_color(Color(col.r, col.g, col.b, 1.0))
		st.set_uv(Vector2(col.a, 0.0))        # the part tag rides in UV.x (vertex alpha is not safe in a MultiMesh)
		for idx in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(w[idx])
