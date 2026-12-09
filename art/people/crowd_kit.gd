class_name CrowdKit
extends RefCounted
## Crowds in the character-bible look. Near the road: real people (PeopleKit.merged, crowd detail),
## a handful of variants in MultiMeshes. Further back: a blocky low-poly figure (~110 triangles) whose
## shirt, skin and trousers come from per-instance custom data, so thousands cost a single draw call.

const SKINS := [Color(0.86, 0.68, 0.55), Color(0.72, 0.50, 0.36), Color(0.60, 0.40, 0.27),
	Color(0.40, 0.25, 0.17), Color(0.28, 0.17, 0.12), Color(0.78, 0.60, 0.44)]
const TROUSERS := [Color(0.20, 0.27, 0.45), Color(0.18, 0.18, 0.20), Color(0.92, 0.90, 0.84), Color(0.45, 0.38, 0.28)]
## Street crowd cells: metres per MultiMesh and how far the figures draw.
const STREET_CELL := 120.0
const STREET_VIS := 220.0
const VARIANTS := 6
const _GPU := preload("res://art/people/people_gpu.gd")
## What near crowds do (2026-12-08, GPU clips from people_gpu.gd): clip -> weight.
const MOODS := {
	"street": {"idle": 5.0, "talk": 3.0, "smoke": 2.0},
	"stadium": {"cheer": 6.0, "idle": 2.0, "talk": 2.0},
	"party": {"dance": 5.0, "cheer": 3.0, "talk": 2.0},
}

static var _sil: ArrayMesh


## far: positions for silhouettes, near: positions for full people. colours: the crowd's shirts.
## mood: "street" (idle, talk, smoke), "stadium" (cheering) or "party" (dancing); see MOODS.
## cell > 0 (street crowds, perf 2026-12-09): each variant is cut into cell x cell m MultiMeshes that
## stop drawing past vis_end, so the renderer skips the people behind and far from the camera
## instead of skinning every pavement figure of the district every frame.
static func populate(parent: Node3D, near: Array[Vector3], far: Array[Vector3], colours: Array, night: bool, seed := 7, mood := "street", cell := 0.0, vis_end := 0.0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	if not far.is_empty():
		var fm := _far(far, colours, night, rng)
		if mood != "street":
			(fm.material_override as ShaderMaterial).set_shader_parameter("bounce", 1.0 if mood == "stadium" else 0.6)
		parent.add_child(fm)
	if near.is_empty():
		return
	var street: Array = PeopleCast.street()
	var groups := []
	for v in VARIANTS:
		groups.append([])
	for i in near.size():
		(groups[i % VARIANTS] as Array).append(near[i])
	for v in VARIANTS:
		var pts: Array = groups[v]
		if pts.is_empty():
			continue
		var spec: Dictionary = (street[rng.randi() % street.size()] as Dictionary).duplicate()
		spec.erase("prop")
		spec["name"] = "crowd_%d_%d" % [seed, v]
		spec["top_col"] = colours[rng.randi() % colours.size()]
		if str(spec.get("top", "")) in ["bikini", "apron", "overalls"]:
			spec["top"] = "tshirt"
		spec["skin"] = SKINS[rng.randi() % SKINS.size()]
		spec["height"] = rng.randf_range(1.58, 1.84)
		# Skinned on the GPU: each person plays a clip from custom data (people_gpu.gd); civilians.gd
		# switches it to dive / knocked when a car comes through.
		var mesh := _GPU.mesh(spec, "stand", true, _GPU.CROWD)
		var weights: Dictionary = MOODS.get(mood, MOODS.street)
		var cells := {}
		for p: Vector3 in pts:
			var key := Vector2i(floori(p.x / cell), floori(p.z / cell)) if cell > 0.0 else Vector2i.ZERO
			if not cells.has(key):
				cells[key] = []
			(cells[key] as Array).append(p)
		for key: Vector2i in cells:
			var cp: Array = cells[key]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.use_colors = true          # the compatibility renderer multiplies by the instance colour
			mm.mesh = mesh
			mm.instance_count = cp.size()
			for i in cp.size():
				var p: Vector3 = cp[i]
				mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p))
				mm.set_instance_color(i, Color.WHITE)
				var clip := _pick(weights, rng)
				mm.set_instance_custom_data(i, _GPU.clip_data(mesh, clip, rng.randf() * 9.0, rng.randf_range(0.9, 1.1)))
			var mi := MultiMeshInstance3D.new()
			mi.name = "CrowdNear%d" % v if cell <= 0.0 else "CrowdNear%d_%d_%d" % [v, key.x, key.y]
			mi.multimesh = mm
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if vis_end > 0.0:
				mi.visibility_range_end = vis_end
				mi.visibility_range_end_margin = 20.0
				mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			parent.add_child(mi)


static func _pick(weights: Dictionary, rng: RandomNumberGenerator) -> String:
	var total := 0.0
	for k in weights:
		total += float(weights[k])
	var r := rng.randf() * total
	for k in weights:
		r -= float(weights[k])
		if r <= 0.0:
			return k
	return weights.keys()[0]


## The clip a near crowd figure idles in, as custom data (civilians.gd restores it after a dive).
static func idle_data(mesh: Mesh, rng: RandomNumberGenerator) -> Color:
	return _GPU.clip_data(mesh as ArrayMesh, _pick(MOODS.street, rng), rng.randf() * 9.0, rng.randf_range(0.9, 1.1))


static func _far(spots: Array[Vector3], colours: Array, night: bool, rng: RandomNumberGenerator) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = silhouette()
	mm.instance_count = spots.size()
	for i in spots.size():
		var h := rng.randf_range(0.92, 1.06)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(h, h, h)), spots[i]))
		# Custom data: rgb = shirt; alpha packs the skin (6) and trouser (4) picks for the shader's lists.
		var shirt: Color = colours[rng.randi() % colours.size()]
		var pick := rng.randi() % SKINS.size() * TROUSERS.size() + rng.randi() % TROUSERS.size()
		mm.set_instance_custom_data(i, Color(shirt.r, shirt.g, shirt.b, (float(pick) + 0.5) / float(SKINS.size() * TROUSERS.size())))
	var mi := MultiMeshInstance3D.new()
	mi.name = "CrowdFar"
	mi.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = load("res://render/crowd.gdshader")
	m.set_shader_parameter("self_light", 0.22 if night else 0.0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## A Bloco+ figure in eleven boxes: shoes, shins, thighs, hips, torso, shoulders, arms, neck, head, hair.
## Vertex colour red = part: 0 shirt, 0.5 skin, 1 trousers; green 1 = fixed dark (shoes, hair).
static func silhouette() -> ArrayMesh:
	if _sil:
		return _sil
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var SH := Color(0, 0, 0)
	var SK := Color(0.5, 0, 0)
	var TR := Color(1, 0, 0)
	var DK := Color(0, 1, 0)
	for sd: float in [-1.0, 1.0]:
		_box(st, Vector3(sd * 0.09, 0.04, -0.04), Vector3(0.10, 0.08, 0.24), DK)
		_box(st, Vector3(sd * 0.09, 0.30, 0.0), Vector3(0.11, 0.46, 0.12), TR)
		_box(st, Vector3(sd * 0.09, 0.72, 0.0), Vector3(0.14, 0.40, 0.16), TR)
		_box(st, Vector3(sd * 0.23, 1.18, 0.0), Vector3(0.09, 0.30, 0.10), SH, Vector3(0, 0, sd * 6.0))
		_box(st, Vector3(sd * 0.25, 0.90, 0.01), Vector3(0.075, 0.30, 0.085), SK, Vector3(0, 0, sd * 4.0))
	_box(st, Vector3(0, 0.98, 0.0), Vector3(0.34, 0.16, 0.20), TR)
	_box(st, Vector3(0, 1.22, 0.0), Vector3(0.38, 0.36, 0.22), SH)
	_box(st, Vector3(0, 1.44, 0.0), Vector3(0.44, 0.10, 0.22), SH)
	_box(st, Vector3(0, 1.52, 0.0), Vector3(0.09, 0.08, 0.09), SK)
	_box(st, Vector3(0, 1.64, -0.01), Vector3(0.17, 0.21, 0.20), SK, Vector3(0, 0, 0))
	_box(st, Vector3(0, 1.73, 0.015), Vector3(0.18, 0.06, 0.19), DK)
	st.generate_normals()
	_sil = st.commit()
	return _sil


static func _box(st: SurfaceTool, c: Vector3, s: Vector3, col: Color, rot := Vector3.ZERO) -> void:
	var b := Basis.from_euler(Vector3(deg_to_rad(rot.x), deg_to_rad(rot.y), deg_to_rad(rot.z)))
	var h := s * 0.5
	var faces := [
		[Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)], [Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)],
		[Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0)], [Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)],
		[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)], [Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)]]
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
		st.set_color(col)
		for idx in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(w[idx])
