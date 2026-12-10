class_name RioSkyline
extends Node3D
## The Rio around every district, far beyond the playable street: a ring of forested morros with
## bare granite faces, the city's far blocks at their feet (windows lit at night), and the
## landmark rocks placed where each district would see them: the sugarloaf and its smaller
## neighbour across the bay, the steep peak with the statue, the twin peaks and the flat-topped
## rock at the end of the beaches. Shapes are invented silhouettes, built from a few profiles.
## One mesh, one material (render/skyline.gdshader: flat shading, haze by distance, no fog).

var district: District
var _st: SurfaceTool
var _rng := RandomNumberGenerator.new()

const FOREST := Color(0.20, 0.30, 0.17)
const FOREST_LIT := Color(0.28, 0.38, 0.20)
const GRANITE := Color(0.50, 0.46, 0.44)
const GRANITE_DARK := Color(0.36, 0.33, 0.33)
## Favela timber (2026-12-09, Daniel approved the Rio reference doc's call): in the early 70s the
## hillside favelas were still largely wooden shacks, brick taking over lower down. Weathered
## planks, a few painted and faded, tarred or rusty corrugated roofs.
const WOOD := [Color(0.48, 0.42, 0.34), Color(0.55, 0.48, 0.38), Color(0.42, 0.38, 0.33), Color(0.50, 0.58, 0.60),
	Color(0.64, 0.52, 0.48), Color(0.54, 0.60, 0.46), Color(0.60, 0.54, 0.44)]
const WOOD_ROOF := [Color(0.30, 0.28, 0.27), Color(0.44, 0.32, 0.24), Color(0.52, 0.51, 0.48)]
const CITY := [Color(0.82, 0.78, 0.68), Color(0.74, 0.66, 0.55), Color(0.66, 0.70, 0.72), Color(0.86, 0.84, 0.80), Color(0.70, 0.60, 0.50)]

## Landmarks per district, placed in the path's own frame: [fraction along the path,
## lateral metres (+ = the sea side), kind, scale]. Morros ring the rest.
const LANDMARKS := {
	"aterro": [[1.05, 1800.0, "pao", 1.0], [1.0, 1450.0, "urca", 1.0], [0.4, -2600.0, "corcovado", 1.0], [0.9, 3600.0, "niteroi", 1.0]],
	"copacabana": [[1.15, 900.0, "pao", 0.9], [1.1, 600.0, "urca", 0.9], [-0.35, 300.0, "irmaos", 1.0], [-0.6, -400.0, "gavea", 1.0], [0.5, -2400.0, "corcovado", 0.9], [0.35, -1100.0, "morro", 0.65]],
	"lapa": [[0.6, -1500.0, "corcovado", 1.0], [1.2, 1700.0, "pao", 0.8], [0.2, -700.0, "morro", 0.7]],
	"porto": [[0.5, 2600.0, "niteroi", 1.2], [0.2, -500.0, "morro", 0.6], [1.0, -1900.0, "corcovado", 0.9]],
	"ponte": [[-0.3, 2600.0, "pao", 1.0], [-0.25, 2250.0, "urca", 1.0], [-0.6, -1800.0, "corcovado", 1.0], [1.25, 300.0, "niteroi", 1.3], [1.1, -1500.0, "morro", 1.0]],
	"santa_teresa": [[0.8, -1100.0, "corcovado", 1.0], [1.3, 2000.0, "pao", 0.8], [0.5, 2900.0, "niteroi", 1.0], [0.25, 900.0, "morro", 0.6]],
}


var _built := false


func _ready() -> void:
	if not _built:
		build()


## Also called on a worker thread before the district enters the tree (District.build_detached).
func build() -> void:
	_built = true
	name = "RioSkyline"
	_rng.seed = hash(district.district_id) + 1968
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := _centre()
	_ring(c)
	if ANCHORS.has(district.district_id):
		_shared_map(c)
	else:
		_legacy_landmarks()
	_far_city(c)
	if district.district_id == "niteroi":
		_far_shore(c, 2300.0, 3600.0, 260)
	_st.generate_normals()
	_build_caps()
	var mi := MeshInstance3D.new()
	mi.mesh = _st.commit()
	var m := ShaderMaterial.new()
	m.shader = load("res://render/skyline.gdshader")
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	if _ridges:
		add_child(_ridges)
	_cable_car()
	for sm in _statues:
		add_child(sm)


var _caps: Array = []      ## [centre, radius, thickness] of each cloud cap
const _CRISTO := preload("res://world/cristo.gd")
var _statues: Array = []   ## the statue's MeshInstance3D, added after the skyline mesh
var cristo_top := Vector3.ZERO   ## the statue's feet (vista_shots frames it)
var cristo_size := 30.0          ## the statue's height in metres, as built


## Cloud caps: a ring of flattened puffs around each listed peak, one transparent mesh.
func _build_caps() -> void:
	if _caps.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = 1965
	for cap in _caps:
		var c: Vector3 = cap[0]
		var rad: float = cap[1]
		var th: float = cap[2]
		for i in 14:
			var a := TAU * i / 14.0 + r.randf() * 0.3
			var d := rad * r.randf_range(0.55, 1.05)
			var pc := c + Vector3(cos(a) * d, r.randf_range(-0.4, 0.5) * th, sin(a) * d)
			_puff(st, pc, Vector3(rad * r.randf_range(0.35, 0.55), th * r.randf_range(0.6, 1.0), rad * r.randf_range(0.35, 0.55)))
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "CloudCaps"
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = load("res://render/cloud_cap.gdshader")
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _puff(st: SurfaceTool, c: Vector3, rad: Vector3) -> void:
	var nu := 10
	var nv := 6
	var pts := []
	for j in nv + 1:
		var row := []
		var t := PI * float(j) / nv
		for i in nu:
			var ph := TAU * float(i) / nu
			row.append(c + Vector3(sin(t) * cos(ph) * rad.x, cos(t) * rad.y, sin(t) * sin(ph) * rad.z))
		pts.append(row)
	st.set_color(Color(1, 1, 1, 1))
	for j in nv:
		for i in nu:
			var i1 := (i + 1) % nu
			for v in [pts[j][i], pts[j][i1], pts[j + 1][i1], pts[j][i], pts[j + 1][i1], pts[j + 1][i]]:
				st.add_vertex(v)


func _centre() -> Vector3:
	var a := district.point_at(0.0)
	var b := district.point_at(district.length)
	var m := district.point_at(district.route_length * 0.5)
	return (a + b + m * 2.0) / 4.0


## A point in the path's frame: fraction along it (may run past either end) and a lateral offset.
func _place(frac: float, lat: float) -> Vector3:
	var s := clampf(frac, 0.0, 1.0) * district.length
	var f := district.forward_at(s)
	var over := (frac - clampf(frac, 0.0, 1.0)) * district.length
	var p := district.point_at(s, 0.0) + f * over + district.right_at(s) * lat
	p.y = 0.0
	return p


## Inland means away from the sea side: the morros stand there, the bay opens on the other.
func _inland(dir: Vector3) -> float:
	var r := district.right_at(district.route_length * 0.5)
	if district.district_id == "ponte":
		return 0.6                     # the bay is ringed by hills on every side
	var sea_side: bool = district.district_id in ["aterro", "copacabana", "porto", "niemeyer", "niteroi"]
	var d := -dir.dot(r) if sea_side else 1.0
	return clampf(0.35 + 0.65 * d, 0.0, 1.0) if sea_side else 0.85


func _col(base: Color, slope: float, h: float) -> Color:
	# Bare granite where the face is steep or high, forest elsewhere; a little variation per face.
	var c := base
	if slope > 0.75 or h > 0.82:
		c = GRANITE.lerp(GRANITE_DARK, 0.45 + 0.2 * sin(h * 9.0 + slope * 3.0))   # smooth, no per-face noise (2026-12-07)
	else:
		c = FOREST.lerp(FOREST_LIT, 0.3 + 0.15 * sin(h * 7.0 + slope * 2.0))
	return c


func _tri(a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	_st.set_color(col)
	_st.add_vertex(a); _st.add_vertex(b); _st.add_vertex(c)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	_tri(a, b, c, col)
	_tri(a, c, d, col)


## The hills on the horizon, rebuilt 2026-12-09 as stacked ridges (Rio reference doc enrichment 1,
## "the single strongest this-is-Rio cue"): four ridge lines one behind the other, each taller in
## angle and paler and bluer with distance (render/ridge.gdshader does the haze per layer, so dusk
## turns them into stacked silhouettes). High inland, sinking to the water on the sea side; none
## over the open Atlantic, where the horizon is clear but for a few islands.
const RIDGE_ELEV := [4.2, 5.6, 7.0, 8.2]       ## peak elevation of each layer, degrees from the centre
const RIDGE_STEP := [0.0, 1300.0, 2700.0, 4300.0]
const OPEN_SEA := ["copacabana", "niemeyer"]


func _ring(c: Vector3) -> void:
	# 2026-12-07: keep the first ridge at least ~2.8 km from every point of the route.
	var span := 0.0
	for s: float in [0.0, district.length * 0.25, district.length * 0.5, district.length * 0.75, district.length]:
		span = maxf(span, district.point_at(s).distance_to(c))
	var r0 := maxf(3200.0, span + 2800.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var open_sea: bool = district.district_id in OPEN_SEA
	for layer in RIDGE_STEP.size():
		var rad: float = r0 + float(RIDGE_STEP[layer])
		if rad > 8600.0:
			continue                         # past the camera's far plane
		var seg := 200 + layer * 40
		var n := FastNoiseLite.new()
		n.seed = _rng.randi()
		n.frequency = 2.2 + layer * 0.6
		n.fractal_octaves = 4
		var peak := tan(deg_to_rad(float(RIDGE_ELEV[layer]))) * rad
		var hs := []
		for i in seg + 1:
			var a := TAU * i / seg
			var dir := Vector3(cos(a), 0, sin(a))
			var k := _inland(dir)
			# Ridged noise: sharp crests and saddles, like the Tijuca massif and the serras behind.
			var v := 1.0 - absf(n.get_noise_1d(float(i % seg) / seg * 3.0))
			var h := peak * (0.30 + 0.70 * v * v) * k
			hs.append(h)
		var depth := 900.0 + layer * 300.0
		for i in seg:
			var h0: float = hs[i]
			var h1: float = hs[i + 1]
			if open_sea and h0 < 12.0 and h1 < 12.0:
				continue
			h0 = maxf(h0, 3.0)
			h1 = maxf(h1, 3.0)
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			var d0 := Vector3(cos(a0), 0, sin(a0))
			var d1 := Vector3(cos(a1), 0, sin(a1))
			var f0 := c + d0 * rad + Vector3.DOWN * 6.0
			var f1 := c + d1 * rad + Vector3.DOWN * 6.0
			var k0 := c + d0 * (rad + depth * 0.5) + Vector3.UP * h0
			var k1 := c + d1 * (rad + depth * 0.5) + Vector3.UP * h1
			var b0 := c + d0 * (rad + depth) + Vector3.DOWN * 6.0
			var b1 := c + d1 * (rad + depth) + Vector3.DOWN * 6.0
			var lay := float(layer) / 3.0
			# The nearest ridge: forest with granite where it is steep, the foot darker (forest skirt).
			var top := FOREST_LIT if layer == 0 else FOREST
			var steep := absf(h0 - h1) / maxf(depth * 0.1, 1.0)
			if layer == 0 and steep > 0.35:
				top = GRANITE.lerp(GRANITE_DARK, 0.4)
			_rv(st, f0, FOREST.darkened(0.25), lay); _rv(st, f1, FOREST.darkened(0.25), lay); _rv(st, k1, top, lay)
			_rv(st, f0, FOREST.darkened(0.25), lay); _rv(st, k1, top, lay); _rv(st, k0, top, lay)
			_rv(st, k0, top.darkened(0.12), lay); _rv(st, k1, top.darkened(0.12), lay); _rv(st, b1, FOREST.darkened(0.3), lay)
			_rv(st, k0, top.darkened(0.12), lay); _rv(st, b1, FOREST.darkened(0.3), lay); _rv(st, b0, FOREST.darkened(0.3), lay)
	if open_sea:
		_islands(c, st)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Ridges"
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = load("res://render/ridge.gdshader")
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ridges = mi


var _ridges: MeshInstance3D


func _rv(st: SurfaceTool, p: Vector3, col: Color, layer: float) -> void:
	st.set_color(col)
	st.set_uv(Vector2(layer, 0.0))
	st.add_vertex(p)


## The islands off the ocean beaches: three or four green-capped granite humps a few kilometres
## out, breaking the open horizon (Rio reference doc enrichment 2; invented shapes).
func _islands(c: Vector3, st: SurfaceTool) -> void:
	var sm := district.route_length * 0.5
	var r := district.right_at(sm)
	var f := district.forward_at(sm)
	var mirror := -1.0 if district.district_id == "niemeyer" else 1.0
	var spots := [[0.10, 4200.0, 150.0, 95.0], [-0.05, 4500.0, 230.0, 70.0], [-0.22, 4700.0, 120.0, 55.0], [0.32, 5200.0, 90.0, 40.0]]
	for sp: Array in spots:
		var dir := (r + f * float(sp[0]) * mirror).normalized()
		var p := c + dir * float(sp[1])
		p.y = 0.0
		var rad: float = sp[2]
		var h: float = sp[3]
		var seg := 16
		var rings := 5
		var prev := []
		for j in rings + 1:
			var t := float(j) / rings
			var row := []
			for i in seg:
				var a := TAU * i / seg
				var w := sqrt(maxf(1.0 - t * t, 0.0)) * (1.0 + 0.12 * sin(a * 3.0 + h))
				row.append(p + Vector3(cos(a) * rad * w * 1.6, t * h - 3.0, sin(a) * rad * w))
			if j > 0:
				for i in seg:
					var i1 := (i + 1) % seg
					var col := GRANITE_DARK if t < 0.5 else FOREST
					_rv(st, prev[i], col, 0.55); _rv(st, prev[i1], col, 0.55); _rv(st, row[i1], col, 0.55)
					_rv(st, prev[i], col, 0.55); _rv(st, row[i1], col, 0.55); _rv(st, row[i], col, 0.55)
			prev = row


## A granite dome rock: a superellipse profile (squareness > 2 = sheer sides, rounded cap),
## lathed with a lean so it reads differently from each side.
func _rock(p: Vector3, radius: float, height: float, square: float, lean: float) -> void:
	# 2026-12-08: per-vertex colour so the facets blend (the per-quad shades read as a blocky,
	# pixelated rock on the cold open's Urca).
	var seg := 44
	var rings := 16
	var ph := _rng.randf() * TAU
	var lean_dir := Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)).normalized() * radius * 0.25 * lean
	var grid := []
	var cols := []
	for j in rings + 1:
		var t := float(j) / rings
		var r := pow(maxf(1.0 - pow(t, square), 0.0), 1.0 / square)
		var row := []
		var crow := []
		for i in seg:
			var a := TAU * i / seg
			var rr := r * radius * (1.0 + 0.06 * sin(a * 3.0 + t * 6.0))
			row.append(p + lean_dir * t + Vector3(cos(a) * rr, t * height, sin(a) * rr))
			var streak := 0.5 + 0.18 * sin(a * 5.0 + ph) * smoothstep(0.15, 0.6, t) + 0.07 * sin(a * 13.0 + ph * 2.0)
			var c := GRANITE.lerp(GRANITE_DARK, clampf(streak, 0.15, 0.85))
			var veg := 0.18 - t + 0.08 * sin(a * 4.0 + ph)
			var cap := t - 0.9 + 0.05 * sin(a * 3.0)
			if veg > 0.0 or cap > 0.0:
				c = c.lerp(FOREST.lerp(FOREST_LIT, 0.35), clampf(maxf(veg, cap) * 10.0, 0.0, 1.0))
			crow.append(c)
		grid.append(row)
		cols.append(crow)
	for j in rings:
		for i in seg:
			var i1 := (i + 1) % seg
			_quadc(grid[j][i], grid[j][i1], grid[j + 1][i1], grid[j + 1][i], cols[j][i], cols[j][i1], cols[j + 1][i1], cols[j + 1][i])


## A steep forested peak with a granite crown.
func _peak(p: Vector3, radius: float, height: float, sharp: float) -> void:
	# 2026-12-08 playtest pass: 28 segments read as melon stripes in low sun. Finer facets and
	# per-vertex colour so the forest blends from face to face.
	var seg := 64
	var rings := 12
	var grid := []
	var cols := []
	for j in rings + 1:
		var y := float(j) / rings
		var r := pow(maxf(1.0 - y, 0.0), sharp) * radius + (8.0 if j == rings else 0.0)
		var row := []
		var crow := []
		for i in seg:
			var a := TAU * i / seg
			var w := 1.0 + 0.18 * sin(a * 2.0 + p.x)
			row.append(p + Vector3(cos(a) * r * w, y * height, sin(a) * r * w))
			crow.append(_col(FOREST, 0.0 if y < 0.5 else 1.0, y))
		grid.append(row)
		cols.append(crow)
	for j in rings:
		for i in seg:
			var i1 := (i + 1) % seg
			_quadc(grid[j][i], grid[j][i1], grid[j + 1][i1], grid[j + 1][i], cols[j][i], cols[j][i1], cols[j + 1][i1], cols[j + 1][i])


## A morro's favela (art pass 2026-12-05; wood and brick mix 2026-12-09): a few hundred small houses
## stepping up the slope that faces the street, with lit windows at night (alpha 0.5 faces).
func _favela(p: Vector3, radius: float, height: float, sharp: float) -> void:
	var toward := (_centre() - p)
	toward.y = 0.0
	toward = toward.normalized()
	var base_a := atan2(toward.z, toward.x)
	var cols := [Color(0.72, 0.42, 0.28), Color(0.78, 0.50, 0.34), Color(0.86, 0.82, 0.70), Color(0.62, 0.74, 0.80),
		Color(0.90, 0.72, 0.45), Color(0.80, 0.55, 0.60), Color(0.70, 0.78, 0.55), Color(0.92, 0.90, 0.86)]
	for i in 320:
		var a := base_a + _rng.randf_range(-1.25, 1.25)
		var w := 1.0 + 0.18 * sin(a * 2.0 + p.x)
		var rf := _rng.randf_range(0.30, 0.97)
		var y := 1.0 - pow(rf, 1.0 / sharp)
		if y > 0.62:
			continue
		var r := rf * radius * w
		var c := p + Vector3(cos(a) * r, y * height, sin(a) * r)
		var wood := _rng.randf() < lerpf(0.35, 0.85, y / 0.62)      # timber shacks higher up the slope
		var bw := _rng.randf_range(4.0, 6.0) if wood else _rng.randf_range(5.0, 9.0)
		var bh := _rng.randf_range(3.5, 4.5) if wood else _rng.randf_range(4.0, 8.0) * (1.5 if _rng.randf() < 0.2 else 1.0)
		var col: Color = WOOD[_rng.randi() % WOOD.size()] if wood else cols[_rng.randi() % cols.size()]
		col.a = 0.5
		_box(c + Vector3.UP * (bh * 0.5 - 1.5), Vector3(bw, bh, _rng.randf_range(5.0, 8.0)), col)
		if _rng.randf() < 0.3:
			var tank := Color(0.30, 0.42, 0.55)
			_box(c + Vector3.UP * (bh - 0.6), Vector3(1.6, 1.4, 1.6), tank)


## A morro (rebuilt 2026-12-08 after playtest: "morro precisa melhorar"). Environment bible /
## Cidade de Deus target: an irregular, lumpy silhouette with a main hump and shoulders, granite
## faces breaking through the forest on the steep upper slopes, and a favela of raw brick and
## grey block climbing the street-facing side in clusters along the contours, slab roofs and blue
## water tanks, a scatter of lit windows at night. Smooth per-vertex colour, no blocky facets.
var _m := {}


func _morro(p: Vector3, radius: float, height: float) -> void:
	var toward := _centre() - p
	toward.y = 0.0
	toward = toward.normalized()
	var nz := FastNoiseLite.new()
	nz.seed = _rng.randi()
	nz.frequency = 0.3              # 0.9 x 5 octaves rippled the outline every facet: melon stripes in low sun
	nz.fractal_octaves = 2
	_m = {"p": p, "r": radius, "h": height, "n": nz, "ph": _rng.randf() * TAU}
	var seg := 56
	var rings := 16
	var grid := []
	var cols := []
	for j in rings + 1:
		var t := float(j) / rings
		var row := []
		var crow := []
		for i in seg:
			var a := TAU * i / seg
			var v := _msurf(a, t)
			row.append(v)
			# Granite where the slope is steep and high and the noise says rock; forest elsewhere,
			# darker in the folds; a scrubby pale band at the foot.
			var rock := nz.get_noise_2d(cos(a) * 9.0 + 7.0, t * 12.0)
			var steep := smoothstep(0.30, 0.65, t)
			var c := FOREST.lerp(FOREST_LIT, 0.5 + 0.5 * nz.get_noise_2d(cos(a) * 15.0, sin(a) * 15.0 + t * 9.0))
			c = c.darkened(0.10 * (0.5 + 0.5 * nz.get_noise_2d(cos(a) * 18.0 + 40.0, sin(a) * 18.0 + t * 6.0)))
			if rock > 0.12 - 0.25 * steep and t > 0.25:
				c = c.lerp(GRANITE.lerp(GRANITE_DARK, 0.5 + 0.4 * rock), clampf((rock - 0.05) * 5.0, 0.0, 1.0) * steep)
			if t < 0.06:
				c = c.lerp(Color(0.42, 0.44, 0.30), 0.5)
			crow.append(c)
		grid.append(row)
		cols.append(crow)
	for j in rings:
		for i in seg:
			var i1 := (i + 1) % seg
			_quadc(grid[j][i], grid[j][i1], grid[j + 1][i1], grid[j + 1][i], cols[j][i], cols[j][i1], cols[j + 1][i1], cols[j + 1][i])
	_favela_clusters(atan2(toward.z, toward.x), 1.25, 0.03, 0.55, 30)


## A point on the current morro: angle a around it, t = 0 at the foot to 1 at the crest.
func _msurf(a: float, t: float) -> Vector3:
	var nz: FastNoiseLite = _m.n
	var p: Vector3 = _m.p
	var rad: float = _m.r
	var h: float = _m.h
	var lobe := 1.0 + 0.22 * nz.get_noise_2d(cos(a) * 2.0, sin(a) * 2.0)            # lumpy outline
	var crest := 1.0 + 0.18 * nz.get_noise_2d(cos(a) * 1.3 + 20.0, sin(a) * 1.3)     # a main hump and shoulders
	# Rio morros: steep flanks, a rounded top (not a cone). Height rises fast at the foot and
	# flattens towards the crest; the outline pulls in a little faster near the top.
	var w := pow(maxf(1.0 - t, 0.0), 0.75)
	var y := h * (1.0 - pow(1.0 - t, 2.2)) * lerpf(1.0, crest, smoothstep(0.3, 1.0, t)) + 5.0 * nz.get_noise_2d(cos(a) * 2.5 + 60.0, sin(a) * 2.5 + t * 3.0) * t
	return p + Vector3(cos(a), 0, sin(a)) * rad * w * lobe + Vector3.UP * maxf(y, 0.0)


## Favela clusters on the current morro: n clusters spread over +-spread radians around angle
## a0, between heights t0 and t1. Houses step along the contours, alleys left between rows.
func _favela_clusters(a0: float, spread: float, t0: float, t1: float, n: int) -> void:
	# Mostly unrendered grey block and cement, some raw brick, a few painted fronts.
	var walls := [Color(0.56, 0.36, 0.28), Color(0.58, 0.57, 0.54), Color(0.66, 0.65, 0.60), Color(0.50, 0.49, 0.46),
		Color(0.62, 0.42, 0.33), Color(0.74, 0.71, 0.64), Color(0.70, 0.60, 0.50), Color(0.58, 0.66, 0.70),
		Color(0.80, 0.74, 0.56), Color(0.60, 0.59, 0.55), Color(0.72, 0.56, 0.52)]
	var rad: float = _m.r
	for c in n:
		var ca := a0 + _rng.randf_range(-spread, spread)
		var ct := lerpf(t0, t1, pow(_rng.randf(), 1.4))
		var rows := _rng.randi_range(2, 4)
		var per := _rng.randi_range(4, 9)
		for rr in rows:
			var t := ct + rr * 0.025
			if t > t1 + 0.05:
				break
			var a := ca - per * 0.5 * (7.0 / (rad * (1.0 - t) + 30.0))
			for k in per:
				# Wood or brick: timber shacks take over toward the steep top of the hill.
				var wood := _rng.randf() < lerpf(0.30, 0.85, clampf((t - t0) / maxf(t1 - t0, 0.01), 0.0, 1.0))
				var bw := _rng.randf_range(3.5, 5.5) if wood else _rng.randf_range(4.5, 7.5)
				a += (bw + _rng.randf_range(0.3, 1.5)) / (rad * (1.0 - t) * 1.05 + 30.0)
				var base := _msurf(a, t)
				var out := Vector3(cos(a), 0, sin(a))
				var bh := 2.6 if wood else 2.9 * _rng.randi_range(1, 3)
				var col: Color = WOOD[_rng.randi() % WOOD.size()] if wood else walls[_rng.randi() % walls.size()]
				col.a = 0.5 if _rng.randf() < 0.7 else 1.0
				var b := Basis(Vector3.UP, -a + _rng.randf_range(-0.15, 0.15))
				var cxf := Transform3D(b, base + Vector3.UP * (bh * 0.5 - 2.0) + out * 1.0)
				_obox_t(cxf, Vector3(bw, bh + 4.0, _rng.randf_range(3.5, 5.0) if wood else _rng.randf_range(4.5, 7.0)), col)
				var roof: Color = WOOD_ROOF[_rng.randi() % WOOD_ROOF.size()] if wood else (Color(0.52, 0.51, 0.48) if _rng.randf() < 0.7 else Color(0.66, 0.66, 0.62))
				_obox_t(Transform3D(b, base + Vector3.UP * (bh + 0.05) + out * 1.0), Vector3(bw + 0.3, 0.2, 6.0), roof)
				if _rng.randf() < 0.3:
					_obox_t(Transform3D(b, base + Vector3.UP * (bh + 0.8) + out * 1.0), Vector3(1.3, 1.2, 1.3), Color(0.22, 0.36, 0.56))


func _obox_t(xf: Transform3D, size: Vector3, col: Color) -> void:
	var h := size * 0.5
	var v := []
	for corner in [Vector3(-1, -1, -1), Vector3(1, -1, -1), Vector3(1, 1, -1), Vector3(-1, 1, -1),
			Vector3(-1, -1, 1), Vector3(1, -1, 1), Vector3(1, 1, 1), Vector3(-1, 1, 1)]:
		v.append(xf * (corner * h))
	for f in [[0, 1, 2, 3], [5, 4, 7, 6], [4, 0, 3, 7], [1, 5, 6, 2], [3, 2, 6, 7]]:
		var cc := col
		if f[0] == 3:
			cc = col.darkened(0.2)
			cc.a = 1.0
		_quad(v[f[0]], v[f[1]], v[f[2]], v[f[3]], cc)


func _hill(p: Vector3, radius: float, height: float) -> void:
	_peak(p, radius, height, 1.6)


## A long low ridge across the water (the far shore).
func _ridge(p: Vector3, span: float, height: float) -> void:
	var f := district.forward_at(district.route_length * 0.5)
	var n := FastNoiseLite.new()
	n.seed = _rng.randi()
	n.frequency = 4.0
	var steps := 24
	var away := (p - _centre()).normalized() * 300.0
	for i in steps:
		var t0 := float(i) / steps - 0.5
		var t1 := float(i + 1) / steps - 0.5
		var h0 := height * (0.5 + 0.5 * n.get_noise_1d(t0)) * (1.0 - absf(t0) * 1.4)
		var h1 := height * (0.5 + 0.5 * n.get_noise_1d(t1)) * (1.0 - absf(t1) * 1.4)
		var a := p + f * t0 * span
		var b := p + f * t1 * span
		_quad(a - away, b - away, b + Vector3.UP * maxf(h1, 2.0), a + Vector3.UP * maxf(h0, 2.0), _col(FOREST, 0.0, 0.0))
		_quad(a + Vector3.UP * maxf(h0, 2.0), b + Vector3.UP * maxf(h1, 2.0), b + away, a + away, FOREST.darkened(0.25))


## The statue on the peak (2026-12-08, Daniel: "one of the 7 modern wonders"): its own mesh and
## material (world/cristo.gd, render/cristo.gdshader), real proportions, facing the city below,
## floodlit from the terrace at night. k scales it up so the figure reads at distance.
func _statue(top: Vector3, k: float, toward: Vector3) -> void:
	cristo_top = top
	cristo_size = _CRISTO.H * k
	var mi := MeshInstance3D.new()
	mi.name = "Cristo"
	mi.mesh = _CRISTO.build(k)
	var face := Vector3(toward.x, 0.0, toward.z).normalized()
	if face.length() < 0.5:
		face = Vector3.BACK
	mi.transform = Transform3D(Basis.looking_at(-face, Vector3.UP), top)    # local +Z faces the city
	var m := ShaderMaterial.new()
	m.shader = load("res://render/cristo.gdshader")
	m.set_shader_parameter("height", _CRISTO.H * k)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 64.0
	_statues.append(mi)


## The Corcovado: a steep granite peak, not a cone. Concave forested flanks flaring at the foot,
## the upper third bare rock on the faces turned to the city (the sheer face), leaning a little
## toward the viewer, a small summit terrace for the statue, and the Tijuca ridge running away
## to one side in lower forested shoulders. Smooth per-vertex colour.
func _corcovado(p: Vector3, k: float, toward: Vector3) -> Vector3:
	var nz := FastNoiseLite.new()
	nz.seed = 710
	nz.frequency = 0.35
	nz.fractal_octaves = 2
	var h := 710.0 * k
	var rad := 400.0 * k
	var side := toward.cross(Vector3.UP).normalized()
	var ta := atan2(toward.z, toward.x)
	var seg := 72
	var rings := 28
	var grid := []
	var cols := []
	for j in rings + 1:
		var t := float(j) / rings
		var row := []
		var crow := []
		# Convex shoulders and a steep crown (a concave profile read as a circus tent).
		var w := pow(maxf(1.0 - pow(t, 2.0), 0.0), 0.85) * (1.0 + 0.25 * pow(1.0 - t, 3.0)) + 0.045 * t
		var lean := toward * rad * 0.22 * t * t                  # the head of the peak hangs toward the city
		for i in seg:
			var a := TAU * i / seg
			var dir := Vector3(cos(a), 0, sin(a))
			var face := cos(a - ta)                              # 1 = turned to the viewer
			var lobe := 1.0 + 0.16 * nz.get_noise_2d(cos(a) * 2.0, sin(a) * 2.0 + t * 1.5)
			# The ridge: one side runs out long and low.
			var ridge := 0.65 * pow(maxf(dir.dot(side), 0.0), 3.0) * pow(1.0 - t, 2.0)
			var r := rad * w * lobe * (1.0 + ridge) * (0.92 if face > 0.3 else 1.0)
			var y := t * h + 8.0 * nz.get_noise_2d(cos(a) * 3.0 + 30.0, t * 6.0) * t * (1.0 - t)
			row.append(p + lean + dir * r + Vector3.UP * y)
			var rock := nz.get_noise_2d(cos(a) * 6.0 + 11.0, sin(a) * 6.0 + t * 5.0)
			var c := FOREST.lerp(FOREST_LIT, 0.5 + 0.5 * nz.get_noise_2d(cos(a) * 9.0, sin(a) * 9.0 + t * 7.0))
			var bare := smoothstep(0.62, 0.88, t) * (0.45 + 0.55 * face) + 0.30 * rock - 0.12
			if t > 0.95:
				bare = 1.0
			# Weathered, dark-streaked granite: pale rock vanished into the haze at dusk and noon.
			c = c.lerp(Color(0.30, 0.29, 0.28).lerp(Color(0.19, 0.18, 0.19), 0.5 + 0.5 * rock), clampf(bare * 2.2, 0.0, 1.0))
			if t < 0.05:
				c = c.lerp(Color(0.30, 0.34, 0.22), 0.4)
			crow.append(c)
		grid.append(row)
		cols.append(crow)
	for j in rings:
		for i in seg:
			var i1 := (i + 1) % seg
			_quadc(grid[j][i], grid[j][i1], grid[j + 1][i1], grid[j + 1][i], cols[j][i], cols[j][i1], cols[j + 1][i1], cols[j + 1][i])
	# The summit: close the top ring with a flat terrace.
	var top: Array = grid[rings]
	var tc := Vector3.ZERO
	for v in top:
		tc += v
	tc /= top.size()
	for i in seg:
		_quadc(top[i], top[(i + 1) % seg], tc, tc, GRANITE_DARK, GRANITE_DARK, GRANITE_DARK, GRANITE_DARK)
	# The Tijuca massif behind and to the side: lower forested shoulders.
	_peak(p + side * 820.0 * k - toward * 260.0 * k, 560.0 * k, 450.0 * k, 0.75)
	_peak(p + side * 1500.0 * k - toward * 520.0 * k, 650.0 * k, 390.0 * k, 0.8)
	_peak(p - side * 640.0 * k - toward * 380.0 * k, 460.0 * k, 320.0 * k, 0.75)
	return tc


func _box(c: Vector3, s: Vector3, col: Color) -> void:
	var h := s * 0.5
	var v := [c + Vector3(-h.x, -h.y, -h.z), c + Vector3(h.x, -h.y, -h.z), c + Vector3(h.x, h.y, -h.z), c + Vector3(-h.x, h.y, -h.z),
		c + Vector3(-h.x, -h.y, h.z), c + Vector3(h.x, -h.y, h.z), c + Vector3(h.x, h.y, h.z), c + Vector3(-h.x, h.y, h.z)]
	for f in [[0, 1, 2, 3], [5, 4, 7, 6], [4, 0, 3, 7], [1, 5, 6, 2], [3, 2, 6, 7], [4, 5, 1, 0]]:
		_quad(v[f[0]], v[f[1]], v[f[2]], v[f[3]], col)


## The rest of the city between the street and the hills: low blocks of flats and towers
## (alpha 0.5 marks faces whose windows light up at night).
func _far_city(c: Vector3) -> void:
	for i in 260:
		var a := _rng.randf() * TAU
		var dir := Vector3(cos(a), 0, sin(a))
		var k := _inland(dir)
		if _rng.randf() > k:
			continue
		var r := _rng.randf_range(2300.0 if district.district_id == "ponte" else 650.0, 2900.0)
		var p := c + dir * r
		if _near_path(p, 220.0):
			continue
		if _over_sea(p):
			continue
		var w := _rng.randf_range(18.0, 40.0)
		var d := _rng.randf_range(14.0, 30.0)
		var h := _rng.randf_range(12.0, 70.0) * (1.4 if _rng.randf() < 0.15 else 1.0)
		var col: Color = CITY[_rng.randi() % CITY.size()]
		col.a = 0.5
		var b := Basis(Vector3.UP, _rng.randf() * PI)
		var bx := Transform3D(b, p + Vector3.UP * h * 0.5)
		var hs := Vector3(w, h, d) * 0.5
		var v := []
		for corner in [Vector3(-1, -1, -1), Vector3(1, -1, -1), Vector3(1, 1, -1), Vector3(-1, 1, -1),
				Vector3(-1, -1, 1), Vector3(1, -1, 1), Vector3(1, 1, 1), Vector3(-1, 1, 1)]:
			v.append(bx * (corner * hs))
		for f in [[0, 1, 2, 3], [5, 4, 7, 6], [4, 0, 3, 7], [1, 5, 6, 2]]:
			_quad(v[f[0]], v[f[1]], v[f[2]], v[f[3]], col)
		var roof := col.darkened(0.25)
		roof.a = 1.0
		_quad(v[3], v[2], v[6], v[7], roof)


## The city across the water (Rio seen from Niterói): low towers along the far shore, window
## faces lit at night, so the bay reads as a ring of lights after dark.
func _far_shore(c: Vector3, d0: float, d1: float, n: int) -> void:
	var sm := district.route_length * 0.5
	var r := district.right_at(sm)
	var f := district.forward_at(sm)
	for i in n:
		var a := _rng.randf_range(-1.1, 1.1)
		var dir := (r * cos(a) + f * sin(a)).normalized()
		var p := c + dir * _rng.randf_range(d0, d1)
		p.y = 0.0
		var w := _rng.randf_range(20.0, 40.0)
		var h := _rng.randf_range(15.0, 60.0)
		var col: Color = CITY[_rng.randi() % CITY.size()]
		col.a = 0.5
		_box(p + Vector3.UP * h * 0.5, Vector3(w, h, _rng.randf_range(14.0, 26.0)), col)


## Aterro and Copacabana have real water on the right of the route (world/ocean.gd): no towers in it.
func _over_sea(p: Vector3) -> bool:
	if not district.district_id in ["aterro", "copacabana", "niemeyer", "niteroi"]:
		return false
	var s := district.offset_of(p)
	var lat := district.lateral_of(p, s)
	return lat > 40.0 and lat < 1800.0        # past that it is the far shore (Rio from Niterói, Niterói from the Aterro)


func _near_path(p: Vector3, dist: float) -> bool:
	var s := district.offset_of(p)
	return district.point_at(s).distance_to(p) < dist

## The old per-district placements, kept for any district without an anchor on the shared map.
func _legacy_landmarks() -> void:
	for l in LANDMARKS.get(district.district_id, LANDMARKS["aterro"]):
		var p := _place(l[0], l[1])
		match str(l[2]):
			"pao":
				_rock(p, 260.0 * l[3], 395.0 * l[3], 2.6, 0.92)
			"urca":
				_rock(p, 200.0 * l[3], 220.0 * l[3], 1.8, 0.6)
			"corcovado":
				_peak(p, 520.0 * l[3], 710.0 * l[3], 0.55)
				_statue(p + Vector3.UP * 710.0 * l[3], 1.6 * l[3], (_centre() - p).normalized())
			"irmaos":
				_peak(p, 260.0, 530.0, 0.5)
				_peak(p + (district.right_at(district.route_length * 0.5) * 380.0), 230.0, 470.0, 0.5)
			"gavea":
				_rock(p, 420.0, 840.0, 4.0, 0.35)
			"niteroi":
				_ridge(p, 2600.0, 240.0)
			"morro":
				_morro(p, 360.0 * l[3], 260.0 * l[3])


# ---------------------------------------------------------------- the shared Rio map

## Cityscape pass 2026-12-08 (research doc "Rio cityscape and level design", approved by Daniel):
## every district samples ONE map of Rio, so the statue, the sugarloaf and the twin peaks sit
## in the same compass direction from every street. Real positions in km (x east, y north,
## origin Praça XV, approximate). Kinds: rock profiles, the statue peak, favela morros, the far
## Niterói shore with its slab skyline and the saucer museum (invented, not a copy), the bridge.
const RIO := {
	"pao": [Vector2(1.2, -5.4), "pao"],
	"urca": [Vector2(0.55, -5.05), "urca"],
	"corcovado": [Vector2(-3.6, -5.0), "corcovado"],
	"irmaos": [Vector2(-9.0, -10.6), "irmaos"],
	"gavea": [Vector2(-12.0, -11.5), "gavea"],
	"babilonia": [Vector2(-0.3, -6.6), "morro"],
	"dona_marta": [Vector2(-2.6, -5.6), "morro"],
	"cantagalo": [Vector2(-3.3, -8.6), "morro"],
	"santa_teresa": [Vector2(-2.3, -2.3), "morro"],
	"providencia": [Vector2(-0.9, 0.5), "morro"],
	"sao_carlos": [Vector2(-2.4, -0.5), "morro"],
	"sumare": [Vector2(-5.2, -3.4), "tijuca"],
	"niteroi": [Vector2(6.2, 0.4), "niteroi"],
	"icarai": [Vector2(5.9, -1.4), "icarai"],
	"ponte": [Vector2(1.3, 3.0), "ponte_far"],
	# The centre's two 1970s brutalist landmarks behind the Lapa arches (Rio reference doc
	# enrichment 7; both finished under the fictional timeline): the cathedral's cone and the
	# state oil company's tower with its open floors.
	"catedral": [Vector2(-1.05, -0.55), "cone"],
	"torre": [Vector2(-0.85, -0.42), "hq_tower"],
}
## Who sees the centre's towers over the rooftops (none from the ocean roads).
const CENTRO_VIEW := ["lapa", "santa_teresa", "aterro", "porto"]

## Each district's place on the map: route midpoint (km) and the compass heading of the route
## there (degrees, 0 north, 90 east), chosen so the side the sea is on in the game matches Rio.
const ANCHORS := {
	"aterro": [Vector2(-0.7, -3.3), 355.0],
	"copacabana": [Vector2(-1.2, -8.7), 25.0],
	"lapa": [Vector2(-0.9, -1.0), 190.0],
	"porto": [Vector2(-0.8, 1.2), 310.0],
	"santa_teresa": [Vector2(-1.8, -1.8), 225.0],
	"ponte": [Vector2(1.0, 3.5), 80.0],
	# Mirrored (third entry): the corridor keeps its sea on the right, the real Atlantic is on the
	# left driving west, so the map is flipped across the road. Dois Irmãos and the Gávea are built
	# by the district itself (overhead / over the tunnel), so the map skips them.
	"niemeyer": [Vector2(-9.9, -11.0), 250.0, true],
	"niteroi": [Vector2(5.9, -1.3), 160.0],
}

const LOCAL := {"niemeyer": ["irmaos", "gavea"], "niteroi": ["icarai"]}   ## landmarks a district builds itself
## Where the Rio-Niteroi bridge can be seen (Daniel 2026-12-09: "Cristo + Bridge from our ocean
## roads? weird is weird"). The bridge crosses Guanabara Bay north of the centre; Copacabana,
## Niemeyer and the Atlantic face have the Leme, Urca and Corcovado massifs between them and it, so
## only bay-side districts get it. The Ponte district builds its own deck. Cristo stays everywhere.
const BRIDGE_VIEW := ["aterro", "porto", "niteroi", "santa_teresa"]
const LAND_ONLY := ["morro", "corcovado", "tijuca", "irmaos", "gavea"]
const SEA_RIGHT := ["aterro", "copacabana", "porto", "niemeyer", "niteroi"]   ## districts whose water is on the right
const COMPRESS := 0.5          ## game distance = real distance x this (landmarks come in)
const MAX_DIST := 4300.0       ## and never further than this (inside the hill ring)
## Silhouette scale: keep each landmark at least this many degrees tall from the route
## (research doc section 4: hero landmarks >= 8 deg). Clamped so nothing turns cartoonish.
const TARGET_DEG := {"pao": 12.0, "urca": 7.0, "corcovado": 13.0, "irmaos": 10.0, "gavea": 9.0, "morro": 6.0, "tijuca": 7.0}
const REAL_H := {"pao": 396.0, "urca": 220.0, "corcovado": 710.0, "irmaos": 533.0, "gavea": 844.0, "morro": 230.0, "tijuca": 500.0}
const STATUE_DEG := 2.3        ## the statue alone (real ~0.5 deg at 4 km): big enough that robe, arms and head read, small enough to stay a statue on a mountain
## Forced perspective (research doc: move landmarks a little): [degrees off the route's forward
## direction (- = left, inland), fraction of the route the bearing is taken from, distance m].
## The real Corcovado is behind the cold open. The street's buildings hide anything off the
## road's axis, so it is moved to stand 2 km past the end of the avenue, a touch left, over the
## city: it fills the vanishing point the whole run, inland, never over the water (playtest
## 2026-12-08). Fraction 1.0 = the bearing and distance are taken from the route's end.
const NUDGE := {"aterro": {"corcovado": [-8.0, 1.0, 2000.0]}}


func _shared_map(c: Vector3) -> void:
	var a: Array = ANCHORS[district.district_id]
	var mid: Vector2 = a[0]
	var th := deg_to_rad(float(a[1]))
	var head := Vector2(sin(th), cos(th))          # real forward (east, north)
	var rgt := Vector2(cos(th), -sin(th))           # real right
	var sm := district.route_length * 0.5
	var f := district.forward_at(sm)
	var r := district.right_at(sm)
	for key in RIO:
		var e: Array = RIO[key]
		var kind: String = e[1]
		var v: Vector2 = (e[0] as Vector2) - mid
		var real_d := v.length() * 1000.0
		if real_d < 300.0:
			continue                               # we are standing in it (the district's own morro is built by the street)
		if key in LOCAL.get(district.district_id, []):
			continue
		if kind in ["cone", "hq_tower"] and not district.district_id in CENTRO_VIEW:
			continue
		if kind == "ponte_far" and not district.district_id in BRIDGE_VIEW:
			continue                               # the bridge stands inside the bay: no view of it from the ocean roads
		var mirror := -1.0 if a.size() > 2 and a[2] else 1.0
		var dir := (f * v.dot(head) + r * v.dot(rgt) * mirror).normalized()
		var game_d := minf(real_d * COMPRESS, MAX_DIST)
		var min_clear := 900.0       # 2026-12-08 playtest: at 420 m a morro filled half the screen
		var p := c + dir * game_d
		if NUDGE.get(district.district_id, {}).has(key):
			var nd: Array = NUDGE[district.district_id][key]
			var s0 := minf(district.route_length * float(nd[1]), district.length)
			var f0 := district.forward_at(s0).rotated(Vector3.DOWN, deg_to_rad(float(nd[0])))
			p = district.point_at(s0) + f0 * float(nd[2])
			dir = (p - c).normalized()
			if OS.has_environment("BB_SKY_DEBUG"):
				print("nudge ", key, " start ", district.point_at(s0), " fwd ", f0, " p ", p, " len ", district.length, " end ", district.point_at(district.length), " c ", c)
		p.y = 0.0
		# Mountains and morros stand inland, never between the road and the water (Daniel,
		# playtest 2026-12-08: "não tem morro na frente do mar"). The sea is on the right.
		var nudged: bool = NUDGE.get(district.district_id, {}).has(key)
		if kind in LAND_ONLY and district.district_id in SEA_RIGHT and not nudged:    # a nudge is placed inland by hand
			var so := district.offset_of(p)
			var lat := district.lateral_of(p, so)
			if lat > -min_clear:
				p -= district.right_at(so) * (lat + maxf(absf(lat), min_clear))
				dir = (p - c).normalized()
		# Push out until clear of the route (long routes pass close to the centre's ring).
		for i in 30:
			if min_clear <= 0.0 or _clear_of_route(p, min_clear):
				break
			p += dir * 120.0
		var view_d := _view_dist(p)
		var k := 1.0
		if TARGET_DEG.has(kind):
			var real_deg := rad_to_deg(atan(float(REAL_H[kind]) / view_d))
			k = clampf(float(TARGET_DEG[kind]) / real_deg, 0.75, 1.6)
		if OS.has_environment("BB_SKY_DEBUG"):
			print("sky %s %s d=%.0f view=%.0f k=%.2f rel=%.0f deg" % [district.district_id, key, c.distance_to(p), view_d, k, rad_to_deg(f.signed_angle_to(dir, Vector3.DOWN))])
		_build(kind, p, k, view_d, c)


func _clear_of_route(p: Vector3, dist: float) -> bool:
	var s := 0.0
	while s <= district.length:
		var q := district.point_at(s)
		if Vector2(q.x - p.x, q.z - p.z).length() < dist:
			return false
		s += 60.0
	return true


## Where a player typically stands: the mean of five points along the route.
func _view_point() -> Vector3:
	var t := Vector3.ZERO
	for i in 5:
		t += district.point_at(district.route_length * (0.1 + 0.2 * i))
	return t / 5.0


## Typical distance a player sees it from: the mean over five points along the route.
func _view_dist(p: Vector3) -> float:
	var t := 0.0
	for i in 5:
		var q := district.point_at(district.route_length * (0.1 + 0.2 * i))
		t += Vector2(q.x - p.x, q.z - p.z).length()
	return maxf(t / 5.0, 400.0)


func _build(kind: String, p: Vector3, k: float, view_d: float, c: Vector3) -> void:
	var toward := c - p
	toward.y = 0.0
	toward = toward.normalized()
	match kind:
		"pao":
			_sugarloaf(p, k, toward)
			_tops["pao"] = p + Vector3.UP * 396.0 * k * 0.97
		"urca":
			_rock(p, 230.0 * k, 220.0 * k, 1.7, 0.5)
			_tops["urca"] = p + Vector3.UP * 220.0 * k * 0.98
		"corcovado":
			var summit := _corcovado(p, k, toward)
			var sk := clampf(STATUE_DEG / rad_to_deg(atan(38.0 / view_d)), 1.0, 4.0)
			_statue(summit + Vector3.UP * 1.0, sk, _view_point() - summit)
		"irmaos":
			var side := toward.cross(Vector3.UP)
			_peak(p - side * 210.0 * k, 240.0 * k, 533.0 * k, 0.45)
			_peak(p + side * 210.0 * k, 220.0 * k, 470.0 * k, 0.45)
			_favela(p - side * 260.0 * k, 360.0 * k, 260.0 * k, 1.6)     # Vidigal climbing the slope
		"gavea":
			_tabletop(p, 520.0 * k, 844.0 * k)
			_caps.append([p + Vector3.UP * 760.0 * k, 380.0 * k, 110.0 * k])
		"morro":
			_morro(p, 380.0 * k, 230.0 * k)
		"tijuca":
			_hill(p, 900.0 * k, 500.0 * k)
			_caps.append([p + Vector3.UP * 440.0 * k, 700.0 * k, 120.0 * k])
		"niteroi":
			_ridge(p, 3400.0, 260.0)
		"icarai":
			_slab_front(p, toward)
		"ponte_far":
			_far_bridge(p, toward)
		"cone":
			_cone_cathedral(p, toward)
		"hq_tower":
			_hq_tower(p, toward)


## The sugarloaf: a tall granite bullet, sheer on the sea side and leaning toward it, forest
## only at its foot. Narrow for its height, so it reads as that one rock and not a dome.
func _sugarloaf(p: Vector3, k: float, toward: Vector3) -> void:
	# Cityscape pass 2 (2026-12-08): the striped bullet read as an onion. Now a smooth granite
	# dome (per-vertex colour so the faces blend), flared at the foot, forest clinging to the
	# lower slopes and the land-side saddle, a few soft rain streaks down the sea face.
	var seg := 48
	var rings := 22
	var h := 396.0 * k
	var rad := 175.0 * k
	var lean := -toward * rad * 0.35          # leans away from the viewer, toward the sea
	var grid := []
	var cols := []
	for j in rings + 1:
		var yy := float(j) / rings
		var row := []
		var crow := []
		for i in seg:
			var aa := TAU * i / seg
			var w := pow(maxf(1.0 - pow(yy, 2.0), 0.0), 0.5) + 0.35 * pow(1.0 - yy, 4.0)
			var wob := 1.0 + 0.04 * sin(aa * 3.0 + yy * 4.0) + 0.02 * sin(aa * 7.0 - yy * 3.0)
			var dir := Vector3(cos(aa), 0, sin(aa))
			var flat := 1.0 - 0.22 * maxf(dir.dot(toward), 0.0)
			row.append(p + lean * yy * yy + dir * rad * w * wob * flat + Vector3.UP * yy * h)
			var streak := 0.5 + 0.18 * sin(aa * 5.0 + 1.3) * smoothstep(0.2, 0.7, yy) + 0.08 * sin(aa * 13.0)
			var c := GRANITE.lerp(GRANITE_DARK, clampf(streak, 0.15, 0.85))
			var land := maxf(-dir.dot(toward), 0.0)
			var veg := 0.30 + 0.25 * land + 0.06 * sin(aa * 6.0) - yy
			if veg > 0.0:
				c = c.lerp(FOREST.lerp(FOREST_LIT, 0.35), clampf(veg * 8.0, 0.0, 1.0))
			crow.append(c)
		grid.append(row)
		cols.append(crow)
	for j in rings:
		for i in seg:
			var i1 := (i + 1) % seg
			_quadc(grid[j][i], grid[j][i1], grid[j + 1][i1], grid[j + 1][i], cols[j][i], cols[j][i1], cols[j + 1][i1], cols[j + 1][i])


func _quadc(a: Vector3, b: Vector3, c: Vector3, d: Vector3, ca: Color, cb: Color, cc: Color, cd: Color) -> void:
	for v in [[a, ca], [b, cb], [c, cc], [a, ca], [c, cc], [d, cd]]:
		_st.set_color(v[1])
		_st.add_vertex(v[0])


## A flat-topped block of granite (the table rock at the end of the beaches).
func _tabletop(p: Vector3, radius: float, height: float) -> void:
	_rock(p, radius, height * 0.78, 5.0, 0.2)
	_rock(p + Vector3.UP * height * 0.70, radius * 0.72, height * 0.30, 7.0, 0.1)


## Niterói's beach front facing Rio: a line of white slab towers on the far shore, and the
## saucer museum on its headland. Lit windows at night (alpha 0.5 faces).
func _slab_front(p: Vector3, toward: Vector3) -> void:
	var along := toward.cross(Vector3.UP)
	for i in 34:
		var t := (float(i) / 33.0 - 0.5) * 1600.0
		var q := p + along * t + toward * _rng.randf_range(-40.0, 40.0)
		var w := _rng.randf_range(22.0, 34.0)
		var h := _rng.randf_range(35.0, 75.0)
		var col: Color = [Color(0.92, 0.90, 0.84), Color(0.86, 0.84, 0.78), Color(0.84, 0.80, 0.70)][_rng.randi() % 3]
		col.a = 0.5
		_box(q + Vector3.UP * h * 0.5, Vector3(w, h, 18.0), col)
	# The saucer on its headland, at one end of the front.
	var m := p + along * 1000.0 + toward * 120.0
	var white := Color(0.95, 0.95, 0.92)
	_box(m + Vector3.UP * 25.0, Vector3(30.0, 50.0, 30.0), white.darkened(0.1))          # rock + stem
	for j in 6:
		var y := 50.0 + j * 4.0
		var rr := 55.0 + 22.0 * sin(PI * (float(j) + 0.5) / 6.0)
		_disc(m + Vector3.UP * y, rr, 4.0, white)


func _disc(c: Vector3, r: float, h: float, col: Color) -> void:
	var seg := 24
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var p0 := c + Vector3(cos(a0) * r, 0, sin(a0) * r)
		var p1 := c + Vector3(cos(a1) * r, 0, sin(a1) * r)
		_quad(p0, p1, p1 + Vector3.UP * h, p0 + Vector3.UP * h, col)
		_tri(c + Vector3.UP * h, p0 + Vector3.UP * h, p1 + Vector3.UP * h, col)


## The bridge seen from far off: a long dark deck line on piers, rising to the hump of the
## steel central span (72 m), lamps along it at night.
func _far_bridge(p: Vector3, toward: Vector3) -> void:
	var along := toward.cross(Vector3.UP)
	var n := 40
	var span := 5200.0
	var deck := Color(0.62, 0.62, 0.60)
	for i in n:
		var t0 := float(i) / n - 0.5
		var t1 := float(i + 1) / n - 0.5
		var h0 := 18.0 + 54.0 * exp(-pow(t0 * 9.0, 2.0))
		var h1 := 18.0 + 54.0 * exp(-pow(t1 * 9.0, 2.0))
		var a := p + along * t0 * span
		var b := p + along * t1 * span
		var up := Vector3.UP
		_quad(a + up * h0, b + up * h1, b + up * (h1 - 7.0), a + up * (h0 - 7.0), deck.darkened(0.35))
		_quad(a + up * h0 + toward * 6.0, b + up * h1 + toward * 6.0, b + up * h1, a + up * h0, deck)
		var lamp := Color(0.95, 0.85, 0.6, 0.25)
		_box(a + up * (h0 + 4.0), Vector3(6, 8, 6), lamp)
		_box(a + up * (h0 - 7.0) * 0.5, Vector3(10, h0 - 7.0, 10), deck.darkened(0.2))



## The cathedral (invented detail, real silhouette): a truncated concrete cone 75 m tall, 106 m
## across at the foot, ribbed in grey bands with four tall dark glass strips running up it.
func _cone_cathedral(p: Vector3, toward: Vector3) -> void:
	var seg := 32
	var tiers := 8
	var h := 75.0
	var r0 := 53.0
	var r1 := 32.0
	var concrete := Color(0.62, 0.61, 0.58)
	for j in tiers:
		var y0 := h * j / tiers
		var y1 := h * (j + 1) / tiers
		var ra := lerpf(r0, r1, float(j) / tiers)
		var rb := lerpf(r0, r1, float(j + 1) / tiers)
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			var strip := (i % 8 == 0)
			var col := Color(0.20, 0.26, 0.34, 0.5) if strip else (concrete if j % 2 == 0 else concrete.darkened(0.08))
			_quad(p + Vector3(cos(a0) * ra, y0, sin(a0) * ra), p + Vector3(cos(a1) * ra, y0, sin(a1) * ra),
				p + Vector3(cos(a1) * rb, y1, sin(a1) * rb), p + Vector3(cos(a0) * rb, y1, sin(a0) * rb), col)
	# The flat roof with its cross-shaped skylight.
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		_tri(p + Vector3.UP * h, p + Vector3(cos(a1) * r1, h, sin(a1) * r1), p + Vector3(cos(a0) * r1, h, sin(a0) * r1), concrete.darkened(0.15))
	_box(p + Vector3.UP * (h + 1.0), Vector3(48.0, 2.0, 6.0), Color(0.30, 0.34, 0.40))
	_box(p + Vector3.UP * (h + 1.0), Vector3(6.0, 2.0, 48.0), Color(0.30, 0.34, 0.40))


## The oil company tower (invented detail, real massing): a 108 m brutalist block of stacked
## floor plates with dark window bands, cut through by open voids where whole floors are missing.
func _hq_tower(p: Vector3, toward: Vector3) -> void:
	var w := 64.0
	var h := 108.0
	var concrete := Color(0.58, 0.57, 0.54)
	var floors := 26
	var fh := h / floors
	for f in floors:
		var y := f * fh
		var void_floor := f in [6, 7, 13, 14, 20, 21]
		if void_floor:
			# Open floor: four cores carry the plates above; the sky shows through.
			for cx in [-1.0, 1.0]:
				for cz in [-1.0, 1.0]:
					_box(p + Vector3(cx * w * 0.32, y + fh * 0.5, cz * w * 0.32), Vector3(8.0, fh, 8.0), concrete.darkened(0.1))
			continue
		_box(p + Vector3.UP * (y + fh * 0.18), Vector3(w + 1.5, fh * 0.36, w + 1.5), concrete)
		var glass := Color(0.18, 0.21, 0.24, 0.5)
		_box(p + Vector3.UP * (y + fh * 0.68), Vector3(w - 1.0, fh * 0.64, w - 1.0), glass)
	_box(p + Vector3.UP * (h + 2.0), Vector3(w * 0.5, 4.0, w * 0.5), concrete.darkened(0.15))


# ---------------------------------------------------------------- the cable car over the skyline

var _tops := {}              ## summit points of the rocks the cable car links
var _cabin: MeshInstance3D
var _cable_a := Vector3.ZERO
var _cable_b := Vector3.ZERO
var _cable_t := 0.0


## The cable car crossing between the small rock and the sugarloaf (Rio reference doc enrichment
## 13): a moving landmark that sells the scale. Two cables, a station box on each summit and one
## cabin shuttling across (invented cabin, a little over life size so it reads at kilometres).
func _cable_car() -> void:
	if not (_tops.has("pao") and _tops.has("urca")):
		return
	_cable_a = _tops["urca"]
	_cable_b = _tops["pao"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var keep := _st
	_st = st
	var steel := Color(0.22, 0.22, 0.22)
	var side := (_cable_b - _cable_a).cross(Vector3.UP).normalized()
	for w: float in [-2.5, 2.5]:
		var prev := _cable_a + side * w
		for i in range(1, 17):
			var t := float(i) / 16.0
			var q := _cable_a.lerp(_cable_b, t) + side * w + Vector3.DOWN * 40.0 * 4.0 * t * (1.0 - t)
			_beam_sky(prev, q, 0.9, steel)
			prev = q
	for top: Vector3 in [_cable_a, _cable_b]:
		_box(top + Vector3.UP * 4.0, Vector3(22.0, 9.0, 16.0), Color(0.86, 0.84, 0.78))
	_st = keep
	var lines := MeshInstance3D.new()
	lines.name = "CableLines"
	st.generate_normals()
	lines.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = load("res://render/skyline.gdshader")
	lines.material_override = m
	lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lines)
	var cab := BoxMesh.new()
	cab.size = Vector3(9.0, 6.0, 7.0)
	_cabin = MeshInstance3D.new()
	_cabin.name = "CableCabin"
	_cabin.mesh = cab
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color(0.95, 0.62, 0.15)
	cm.roughness = 0.8
	_cabin.material_override = cm
	_cabin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_cabin)
	set_process(true)


func _beam_sky(a: Vector3, b: Vector3, thick: float, col: Color) -> void:
	var d := b - a
	var side := d.cross(Vector3.UP).normalized() * thick * 0.5
	var up := Vector3.UP * thick * 0.5
	_quad(a - side + up, b - side + up, b + side + up, a + side + up, col)
	_quad(a - side - up, b - side - up, b - side + up, a - side + up, col)


func _process(delta: float) -> void:
	if _cabin == null:
		return
	# Out and back every 90 s, a pause in each station.
	_cable_t = fmod(_cable_t + delta / 90.0, 1.0)
	var k := clampf((absf(_cable_t * 2.0 - 1.0) - 0.06) / 0.88, 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	_cabin.position = _cable_a.lerp(_cable_b, k) + Vector3.DOWN * (40.0 * 4.0 * k * (1.0 - k) + 8.0)
