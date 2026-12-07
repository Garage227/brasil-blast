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
	_far_city(c)
	_st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = _st.commit()
	var m := ShaderMaterial.new()
	m.shader = load("res://render/skyline.gdshader")
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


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
	var sea_side: bool = district.district_id in ["aterro", "copacabana", "porto"]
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
func _statue(top: Vector3, k: float) -> void:
	var white := Color(0.88, 0.88, 0.84)
	_box(top + Vector3.UP * 10.0 * k, Vector3(7, 20, 7) * k, white)       # pedestal
	_box(top + Vector3.UP * 32.0 * k, Vector3(5, 24, 5) * k, white)       # figure
	_box(top + Vector3.UP * 40.0 * k, Vector3(30, 3.5, 3.5) * k, white)   # arms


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


func _near_path(p: Vector3, dist: float) -> bool:
	var s := district.offset_of(p)
	return district.point_at(s).distance_to(p) < dist
