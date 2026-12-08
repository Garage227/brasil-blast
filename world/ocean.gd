class_name Ocean
extends MeshInstance3D
## The sea beside a district (cityscape pass 2026-12-08): a strip that follows the route from
## the shoreline out to the horizon, dense near the sand for the swell and the surf, and run on
## past both ends of the route so the water never stops in view. UV.x carries metres from the
## shore to the shader (render/ocean.gdshader). Opaque, so overlapping far quads on a curve
## are harmless. Replaces the flat "sea" strips, which sat under the ground plane and never showed.

const ATLANTIC := {"shallow": Color(0.16, 0.60, 0.62), "deep": Color(0.04, 0.22, 0.42), "shallow_m": 180.0, "swell": 0.55, "surf": 1.0}
const BAY := {"shallow": Color(0.20, 0.44, 0.40), "deep": Color(0.08, 0.30, 0.36), "shallow_m": 260.0, "swell": 0.22, "surf": 0.15}
const OUT := [0.0, 2.0, 5.0, 9.0, 14.0, 21.0, 30.0, 42.0, 60.0, 85.0, 120.0, 170.0, 250.0, 380.0, 600.0, 950.0, 1500.0, 2400.0, 3800.0, 6000.0]


## shore_lat: lateral metres from the path to the waterline (+ = right). y: water height.
static func along(d: District, shore_lat: float, y: float, preset: Dictionary, step := 10.0, run_on := 2500.0) -> MeshInstance3D:
	var o: MeshInstance3D = load("res://world/ocean.gd").new()   # no bare class name: stale class caches
	o.name = "Ocean"
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side := signf(shore_lat)
	var rows: Array = []     # each row: [base point, right vector] along the path
	var s := -run_on
	while s <= d.length + run_on:
		var cs := clampf(s, 0.0, d.length)
		var f := d.forward_at(cs)
		var p := d.point_at(cs) + f * (s - cs)
		p.y = y
		rows.append([p, d.right_at(cs) * side])
		s += step if (s >= -60.0 and s <= d.length + 60.0) else step * 4.0
	for i in rows.size() - 1:
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		for j in OUT.size() - 1:
			var o0: float = OUT[j]
			var o1: float = OUT[j + 1]
			var l0 := absf(shore_lat) + o0
			var l1 := absf(shore_lat) + o1
			var p00: Vector3 = a[0] + a[1] * l0
			var p01: Vector3 = a[0] + a[1] * l1
			var p10: Vector3 = b[0] + b[1] * l0
			var p11: Vector3 = b[0] + b[1] * l1
			_v(st, p00, o0); _v(st, p10, o0); _v(st, p11, o1)
			_v(st, p00, o0); _v(st, p11, o1); _v(st, p01, o1)
	o.mesh = st.commit()
	o.material_override = material(preset)
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return o


## Open water on every side (the bay under the bridge): a grid, dense at the middle.
static func plane(centre: Vector3, half: Vector2, y: float, preset: Dictionary) -> MeshInstance3D:
	var o: MeshInstance3D = load("res://world/ocean.gd").new()   # no bare class name: stale class caches
	o.name = "Ocean"
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var xs := _ticks(half.x)
	var zs := _ticks(half.y)
	for i in xs.size() - 1:
		for j in zs.size() - 1:
			var a := centre + Vector3(xs[i], 0, zs[j])
			var b := centre + Vector3(xs[i + 1], 0, zs[j])
			var c := centre + Vector3(xs[i + 1], 0, zs[j + 1])
			var e := centre + Vector3(xs[i], 0, zs[j + 1])
			for p in [a, b, c, a, c, e]:
				_v(st, Vector3(p.x, y, p.z), 400.0)
	o.mesh = st.commit()
	o.material_override = material(preset)
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return o


static func _ticks(h: float) -> PackedFloat32Array:
	var t := PackedFloat32Array()
	var x := -h
	while x < h:
		t.append(x)
		var k := absf(x) / h
		x += lerpf(20.0, 400.0, k * k)
	t.append(h)
	return t


static func _v(st: SurfaceTool, p: Vector3, out: float) -> void:
	st.set_uv(Vector2(out, 0.0))
	st.add_vertex(p)


static func material(preset: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://render/ocean.gdshader")
	for k in preset:
		m.set_shader_parameter(k, preset[k])
	return m
