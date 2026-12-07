class_name CrowdKit
extends RefCounted
## Crowds in the character-bible look. Near the road: real people (PeopleKit.merged, crowd detail),
## a handful of variants in MultiMeshes. Further back: a blocky low-poly figure (~110 triangles) whose
## shirt, skin and trousers come from per-instance custom data, so thousands cost a single draw call.

const SKINS := [Color(0.86, 0.68, 0.55), Color(0.72, 0.50, 0.36), Color(0.60, 0.40, 0.27),
	Color(0.40, 0.25, 0.17), Color(0.28, 0.17, 0.12), Color(0.78, 0.60, 0.44)]
const TROUSERS := [Color(0.20, 0.27, 0.45), Color(0.18, 0.18, 0.20), Color(0.92, 0.90, 0.84), Color(0.45, 0.38, 0.28)]
const VARIANTS := 6

static var _sil: ArrayMesh


## far: positions for silhouettes, near: positions for full people. colours: the crowd's shirts.
static func populate(parent: Node3D, near: Array[Vector3], far: Array[Vector3], colours: Array, night: bool, seed := 7) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	if not far.is_empty():
		parent.add_child(_far(far, colours, night, rng))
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
		var mesh := PeopleKit.merged(spec, "D", "stand", true)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = pts.size()
		for i in pts.size():
			var p: Vector3 = pts[i]
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p))
		var mi := MultiMeshInstance3D.new()
		mi.name = "CrowdNear%d" % v
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)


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
