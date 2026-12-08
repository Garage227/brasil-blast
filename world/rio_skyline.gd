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


func _ready() -> void:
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


var _caps: Array = []      ## [centre, radius, thickness] of each cloud cap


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


## The continuous ring of hills on the horizon: a ridge line of value noise, high inland and
## sinking to the water on the sea side.
func _ring(c: Vector3) -> void:
	var seg := 96
	# 2026-12-07: the ring was 3.2 km from the route's centre, so from either end of a long route
	# it stood ~1 km away as a flat green wall filling the sky. Keep it at least ~2.8 km from
	# every point of the route and scale its heights with the distance.
	var span := 0.0
	for s: float in [0.0, district.length * 0.25, district.length * 0.5, district.length * 0.75, district.length]:
		span = maxf(span, district.point_at(s).distance_to(c))
	var r0 := maxf(3200.0, span + 2800.0)
	var r1 := r0 + 1100.0
	var hk := r0 / 3200.0
	var heights := []
	var n := FastNoiseLite.new()
	n.seed = _rng.randi()
	n.frequency = 3.0
	for i in seg + 1:
		var a := TAU * i / seg
		var dir := Vector3(cos(a), 0, sin(a))
		var k := _inland(dir)
		var h := (140.0 + 360.0 * (0.5 + 0.5 * n.get_noise_1d(float(i % seg) / seg))) * k * hk
		heights.append(maxf(h, 4.0))
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var h0: float = heights[i]
		var h1: float = heights[i + 1]
		var front0 := c + d0 * r0 + Vector3.DOWN * 5.0
		var front1 := c + d1 * r0 + Vector3.DOWN * 5.0
		var crest0 := c + d0 * lerpf(r0, r1, 0.55) + Vector3.UP * h0
		var crest1 := c + d1 * lerpf(r0, r1, 0.55) + Vector3.UP * h1
		var back0 := c + d0 * r1 + Vector3.DOWN * 5.0
		var back1 := c + d1 * r1 + Vector3.DOWN * 5.0
		var slope := absf(h0 - h1) / 200.0 + (h0 + h1) / 1400.0
		# Far range: aerial perspective, a blue-green that sits back behind the morros.
		var far := _col(FOREST, slope, 0.0).lerp(Color(0.36, 0.44, 0.46), 0.55)
		_quad(front0, front1, crest1, crest0, far)
		_quad(crest0, crest1, back1, back0, far.darkened(0.15))


## A granite dome rock: a superellipse profile (squareness > 2 = sheer sides, rounded cap),
## lathed with a lean so it reads differently from each side.
func _rock(p: Vector3, radius: float, height: float, square: float, lean: float) -> void:
	# 2026-12-07: finer facets and smooth colour (granite streaks by angle) instead of a random
	# shade per quad, which read as blocky stretched pixels on the ultrawide.
	var seg := 40
	var rings := 14
	var ph := _rng.randf() * TAU
	var prof := []
	for j in rings + 1:
		var y := float(j) / rings
		var r := pow(maxf(1.0 - pow(y, square), 0.0), 1.0 / square)
		prof.append([y * height, r * radius])
	var lean_dir := Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)).normalized() * radius * 0.25 * lean
	for j in rings:
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			var y0: float = prof[j][0]
			var y1: float = prof[j + 1][0]
			var r0: float = prof[j][1] * (1.0 + 0.06 * sin(a0 * 3.0 + j))
			var r1: float = prof[j + 1][1] * (1.0 + 0.06 * sin(a0 * 3.0 + j + 1))
			var o0 := lean_dir * (y0 / height)
			var o1 := lean_dir * (y1 / height)
			var q0 := p + o0 + Vector3(cos(a0) * r0, y0, sin(a0) * r0)
			var q1 := p + o0 + Vector3(cos(a1) * r0, y0, sin(a1) * r0)
			var q2 := p + o1 + Vector3(cos(a1) * r1, y1, sin(a1) * r1)
			var q3 := p + o1 + Vector3(cos(a0) * r1, y1, sin(a0) * r1)
			var slope := (y1 - y0) / maxf(absf(r0 - r1), 1.0)
			# Forest skirts the foot and caps the top; the sheer middle is granite.
			var am := (a0 + a1) * 0.5
			var streak := 0.5 + 0.22 * sin(am * 7.0 + ph) + 0.12 * sin(am * 17.0 + ph * 2.0 + float(j) * 0.25)
			var col := GRANITE.lerp(GRANITE_DARK, clampf(streak, 0.1, 0.9))
			if j == 0 or (j >= rings - 1 and slope < 0.5):
				col = FOREST.lerp(FOREST_LIT, 0.25 + 0.2 * sin(am * 5.0 + ph))
			_quad(q0, q1, q2, q3, col)


## A steep forested peak with a granite crown.
func _peak(p: Vector3, radius: float, height: float, sharp: float) -> void:
	var seg := 28
	var rings := 6
	for j in rings:
		var y0 := float(j) / rings
		var y1 := float(j + 1) / rings
		var r0 := pow(1.0 - y0, sharp) * radius
		var r1 := pow(1.0 - y1, sharp) * radius * (1.0 if j < rings - 1 else 0.0) + (8.0 if j == rings - 1 else 0.0)
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			var w0 := 1.0 + 0.18 * sin(a0 * 2.0 + p.x)
			var w1 := 1.0 + 0.18 * sin(a1 * 2.0 + p.x)
			_quad(p + Vector3(cos(a0) * r0 * w0, y0 * height, sin(a0) * r0 * w0),
				p + Vector3(cos(a1) * r0 * w1, y0 * height, sin(a1) * r0 * w1),
				p + Vector3(cos(a1) * r1 * w1, y1 * height, sin(a1) * r1 * w1),
				p + Vector3(cos(a0) * r1 * w0, y1 * height, sin(a0) * r1 * w0),
				_col(FOREST, 0.0 if j < 3 else 1.0, y1))


## A morro's favela (art pass 2026-12-05): a few hundred small brick and painted houses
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
		var bw := _rng.randf_range(5.0, 9.0)
		var bh := _rng.randf_range(4.0, 8.0) * (1.5 if _rng.randf() < 0.2 else 1.0)
		var col: Color = cols[_rng.randi() % cols.size()]
		col.a = 0.5
		_box(c + Vector3.UP * (bh * 0.5 - 1.5), Vector3(bw, bh, _rng.randf_range(5.0, 8.0)), col)
		if _rng.randf() < 0.3:
			var tank := Color(0.30, 0.42, 0.55)
			_box(c + Vector3.UP * (bh - 0.6), Vector3(1.6, 1.4, 1.6), tank)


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


## The statue on the steep peak: arms open, readable only as a silhouette against the sky.
## Cityscape pass 2026-12-08: a proper figure (pedestal, robe widening to the feet, head, arms
## with hands) and floodlit at night (alpha 0.25 faces glow in render/skyline.gdshader).
func _statue(top: Vector3, k: float) -> void:
	var white := Color(0.90, 0.90, 0.86, 0.25)
	_box(top + Vector3.UP * 4.0 * k, Vector3(9, 8, 9) * k, white)            # pedestal
	_box(top + Vector3.UP * 13.0 * k, Vector3(7.0, 10, 5.0) * k, white)      # robe, lower
	_box(top + Vector3.UP * 22.0 * k, Vector3(5.6, 8, 4.2) * k, white)       # robe, upper
	_box(top + Vector3.UP * 27.5 * k, Vector3(28, 3.0, 3.2) * k, white)      # arms
	_box(top + Vector3.UP * 28.0 * k, Vector3(4.4, 4, 3.6) * k, white)       # shoulders
	_box(top + Vector3.UP * 32.0 * k, Vector3(2.6, 3.6, 2.8) * k, white)     # head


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
				_statue(p + Vector3.UP * 710.0 * l[3], 1.6 * l[3])
			"irmaos":
				_peak(p, 260.0, 530.0, 0.5)
				_peak(p + (district.right_at(district.route_length * 0.5) * 380.0), 230.0, 470.0, 0.5)
			"gavea":
				_rock(p, 420.0, 840.0, 4.0, 0.35)
			"niteroi":
				_ridge(p, 2600.0, 240.0)
			"morro":
				_hill(p, 360.0 * l[3], 260.0 * l[3])
				_favela(p, 360.0 * l[3], 260.0 * l[3], 1.6)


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
}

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
const COMPRESS := 0.5          ## game distance = real distance x this (landmarks come in)
const MAX_DIST := 4300.0       ## and never further than this (inside the hill ring)
## Silhouette scale: keep each landmark at least this many degrees tall from the route
## (research doc section 4: hero landmarks >= 8 deg). Clamped so nothing turns cartoonish.
const TARGET_DEG := {"pao": 12.0, "urca": 7.0, "corcovado": 13.0, "irmaos": 10.0, "gavea": 9.0, "morro": 6.0, "tijuca": 7.0}
const REAL_H := {"pao": 396.0, "urca": 220.0, "corcovado": 710.0, "irmaos": 533.0, "gavea": 844.0, "morro": 230.0, "tijuca": 500.0}
const STATUE_DEG := 2.2        ## the statue alone, so the cross reads at any distance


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
		var mirror := -1.0 if a.size() > 2 and a[2] else 1.0
		var dir := (f * v.dot(head) + r * v.dot(rgt) * mirror).normalized()
		var game_d := minf(real_d * COMPRESS, MAX_DIST)
		var min_clear := 420.0 if kind == "morro" else 900.0
		var p := c + dir * game_d
		p.y = 0.0
		# Push out until clear of the route (long routes pass close to the centre's ring).
		for i in 30:
			if _clear_of_route(p, min_clear):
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
		"urca":
			_rock(p, 230.0 * k, 220.0 * k, 1.7, 0.5)
		"corcovado":
			_peak(p, 470.0 * k, 710.0 * k, 0.62)
			var sk := clampf(STATUE_DEG / rad_to_deg(atan(38.0 / view_d)), 1.0, 4.0)
			_statue(p + Vector3.UP * 708.0 * k, sk)
			_caps.append([p + Vector3.UP * 600.0 * k, 260.0 * k, 90.0 * k])
		"irmaos":
			var side := toward.cross(Vector3.UP)
			_peak(p - side * 210.0 * k, 240.0 * k, 533.0 * k, 0.45)
			_peak(p + side * 210.0 * k, 220.0 * k, 470.0 * k, 0.45)
			_favela(p - side * 260.0 * k, 360.0 * k, 260.0 * k, 1.6)     # Vidigal climbing the slope
		"gavea":
			_tabletop(p, 520.0 * k, 844.0 * k)
			_caps.append([p + Vector3.UP * 760.0 * k, 380.0 * k, 110.0 * k])
		"morro":
			_hill(p, 380.0 * k, 230.0 * k)
			_favela(p, 380.0 * k, 230.0 * k, 1.6)
		"tijuca":
			_hill(p, 900.0 * k, 500.0 * k)
			_caps.append([p + Vector3.UP * 440.0 * k, 700.0 * k, 120.0 * k])
		"niteroi":
			_ridge(p, 3400.0, 260.0)
		"icarai":
			_slab_front(p, toward)
		"ponte_far":
			_far_bridge(p, toward)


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

