class_name EnvKit
extends RefCounted
## Environment pieces adapted from Fab Standard-licence packs (Daniel's licence, via his
## VietnamPOC art library): meshes baked to plain .res in art/kit/ (tools: see README "Env kit"),
## textures cut down to 128-256 px and quantised to 48 colours so they sit with the
## hand-painted Kodachrome world. Placement is collected and drawn as MultiMeshes in chunks, so
## each chunk can drop out with distance.

const FOLIAGE := preload("res://art/foliage.gdshader")
const PALMS := ["res://art/kit/palm_01.res", "res://art/kit/palm_02.res", "res://art/kit/palm_03.res", "res://art/kit/palm_04.res"]
const CHUNK := 220.0
const DRAW_RANGE := 520.0

static var _mats := {}


static func material(kind: String) -> ShaderMaterial:
	if _mats.has(kind):
		return _mats[kind]
	var m := ShaderMaterial.new()
	m.shader = FOLIAGE
	match kind:
		"fronds":
			m.set_shader_parameter("tex", load("res://art/kit/palm_fronds.png"))
			m.set_shader_parameter("sway", 0.35)
			m.set_shader_parameter("tint", Color(1.0, 1.02, 0.92))
		"trunk":
			m.set_shader_parameter("tex", load("res://art/kit/palm_trunk.png"))
			m.set_shader_parameter("sway", 0.0)
			m.set_shader_parameter("cut", 0.05)
	_mats[kind] = m
	return m


static func palm_mesh(i: int) -> Mesh:
	var key := "palm_%d" % i
	if _mats.has(key):
		return _mats[key]
	var m: ArrayMesh = (load(PALMS[i]) as ArrayMesh).duplicate()
	for s in m.get_surface_count():
		m.surface_set_material(s, material("trunk" if m.surface_get_name(s) == "trunk" else "fronds"))
	_mats[key] = m
	return m


## Collects instances: {mesh index: {chunk index: [Transform3D]}}.
var _items := {}


func add_palm(variant: int, xf: Transform3D, along: float) -> void:
	var c := int(along / CHUNK)
	if not _items.has(variant):
		_items[variant] = {}
	if not _items[variant].has(c):
		_items[variant][c] = []
	_items[variant][c].append(xf)


func count() -> int:
	var n := 0
	for v in _items:
		for c in _items[v]:
			n += (_items[v][c] as Array).size()
	return n


func finish(parent: Node3D) -> void:
	for v in _items:
		var mesh := palm_mesh(int(v))
		for c in _items[v]:
			var arr: Array = _items[v][c]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh
			mm.instance_count = arr.size()
			for i in arr.size():
				mm.set_instance_transform(i, arr[i])
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "Palms_%d_%d" % [v, c]
			mmi.multimesh = mm
			mmi.visibility_range_end = DRAW_RANGE
			mmi.visibility_range_end_margin = 40.0
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			parent.add_child(mmi)
