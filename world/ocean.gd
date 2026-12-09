class_name Ocean
extends MeshInstance3D
## The sea beside a district (cityscape pass 2026-12-08): a strip that follows the route from
## the shoreline out to the horizon, dense near the sand for the swell and the surf, and run on
## past both ends of the route so the water never stops in view. UV.x carries metres from the
## shore to the shader (render/ocean.gdshader). Opaque, so overlapping far quads on a curve
## are harmless. Replaces the flat "sea" strips, which sat under the ground plane and never showed.

## Water presets (rebuilt 2026-12-09 against the Rio references: the Atlantic is deep blue-green
## with white breaker rows, not Caribbean turquoise; Guanabara Bay is greener, flat and calm).
const ATLANTIC := {"shallow": Color(0.17, 0.36, 0.33), "mid": Color(0.06, 0.27, 0.31), "deep": Color(0.03, 0.15, 0.24),
	"shallow_m": 160.0, "swell": 0.55, "surf": 1.0, "break_out": 52.0, "wavelength": 13.0}
## A narrower surf on a short, steeper beach (Niemeyer coves, Niterói's Icaraí faces the bay mouth).
const COVE := {"shallow": Color(0.15, 0.34, 0.32), "mid": Color(0.06, 0.26, 0.30), "deep": Color(0.03, 0.15, 0.24),
	"shallow_m": 120.0, "swell": 0.45, "surf": 0.75, "break_out": 26.0, "wavelength": 9.0}
const BAY := {"shallow": Color(0.16, 0.30, 0.25), "mid": Color(0.10, 0.27, 0.25), "deep": Color(0.07, 0.22, 0.24),
	"shallow_m": 260.0, "swell": 0.20, "surf": 0.1, "break_out": 10.0, "wavelength": 6.0}
## Metres out from the mean waterline. The first rows lie on the sand: the swash runs up there
## (the shader discards what it does not reach, so the beach's wet band shows through).
const OUT := [-5.0, -3.0, -1.5, 0.0, 1.5, 3.0, 5.0, 8.0, 12.0, 16.0, 21.0, 27.0, 34.0, 42.0, 52.0, 65.0, 85.0, 120.0,
	170.0, 250.0, 380.0, 600.0, 950.0, 1500.0, 2400.0, 3800.0, 6000.0]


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
		rows.append([p, d.right_at(cs) * side, s])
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
			var sa: float = a[2]
			var sb: float = b[2]
			_v(st, p00, o0, sa); _v(st, p10, o0, sb); _v(st, p11, o1, sb)
			_v(st, p00, o0, sa); _v(st, p11, o1, sb); _v(st, p01, o1, sa)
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
				_v(st, Vector3(p.x, y, p.z), 400.0, p.x)
	o.mesh = st.commit()
	o.material_override = material(preset)
	o.material_override.set_shader_parameter("open_grid", true)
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


static func _v(st: SurfaceTool, p: Vector3, out: float, along := 0.0) -> void:
	st.set_uv(Vector2(out, along))
	st.add_vertex(p)


static func material(preset: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://render/ocean.gdshader")
	for k in preset:
		m.set_shader_parameter(k, preset[k])
	return m
