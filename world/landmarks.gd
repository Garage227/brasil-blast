class_name Landmarks
extends Node3D
## Set pieces for the landmark jobs, built in code next to a District like the rest of the city:
## "maua": the white art-deco tower over Praça Mauá, its square and statue, a liner at the quay.
## "arcos": a yellow bonde crossing the top of the Lapa arches, back and forth.
## "corcovado": the rack railway crossing the Santa Teresa road on a steel trestle, train included.
## "bondinho": a cable car from a station beside the Aterro over the road to a granite morro.
## "maracana": a stadium bowl on match night, floodlights, a full crowd and its roar.
## "reveillon": New Year's Eve on Copacabana: the beach full of people in white, candles on
##   the sand, fireworks from barges out at sea with the bangs arriving late over the water.
## "pedra_do_sal": the granite rock of Saúde with steps cut up its flank and a roda de samba on
##   top under string lights (a zone set piece: it fills one block of porto_saude).
## Generic low-poly shapes; nothing is copied from any other game.

var district: District
var id := ""
var night := false
var player: Node3D                    ## the crowd bed follows the player along the beach

var _st: SurfaceTool
var _glow: SurfaceTool                ## lit windows, floodlight banks, candles
var _rng := RandomNumberGenerator.new()
var _movers: Array = []               ## {node, a, b, period, phase, sound}
var _fw_timer := 1.0
var _fw_barges: Array[Vector3] = []
var _crowd_bed: AudioStreamPlayer3D
var _shells: Array = []               ## live firework shells: {mi, vel, at, age, col}
var _t := 0.0
var anchor: Variant = null            ## Transform3D: in a zone, the road frame the set piece is laid out from


func _ready() -> void:
	name = "Landmarks"
	_rng.seed = hash(id) + 1968
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_glow = SurfaceTool.new()
	_glow.begin(Mesh.PRIMITIVE_TRIANGLES)
	match id:
		"maua":
			_maua()
		"arcos":
			_arcos()
		"corcovado":
			_corcovado()
		"bondinho":
			_bondinho()
		"maracana":
			_maracana()
		"reveillon":
			_reveillon()
		"pedra_do_sal":
			_pedra_do_sal()
	_st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "SetPiece"
	mi.mesh = _st.commit()
	mi.material_override = RetroMaterials.vertex_colour()
	add_child(mi)
	var g := MeshInstance3D.new()
	g.name = "SetPieceGlow"
	g.mesh = _glow.commit()
	g.material_override = Effects.glow(Color.WHITE)
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(g)
	g.visible = night or id == "maracana"


func _process(delta: float) -> void:
	_t += delta
	for m in _movers:
		# Back and forth along a straight line with eased ends (a cabin or a tram slowing at the stops).
		var u: float = fmod(_t / m.period + m.phase, 1.0)
		var k := 0.5 - 0.5 * cos(u * TAU)
		var was: float = m.get("k", k)
		m.k = k
		if m.has("path"):
			m.node.global_position = _along(m.path, k)
		else:
			m.node.global_position = m.a.lerp(m.b, k)
		if m.get("face", false):
			var dir: Vector3 = (m.b - m.a).normalized() * (1.0 if k >= was else -1.0)
			m.node.global_basis = Basis.looking_at(Vector3(dir.x, 0.0, dir.z).normalized(), Vector3.UP)
		if m.has("sound") and ((was < 0.08 and k >= 0.08) or (was > 0.92 and k <= 0.92)):
			Sfx.at(m.sound, m.node.global_position, m.get("vol", 0.0), 0.04)
	if id == "reveillon":
		_fireworks(delta)
	if _crowd_bed and player and is_instance_valid(player):
		# One crowd voice that walks along the beach with the player.
		var s := district.offset_of(player.global_position)
		_crowd_bed.global_position = district.point_at(s, District.ROAD_HALF + District.WALK + 22.0) + Vector3.UP * 2.0


func _along(pts: Array, k: float) -> Vector3:
	var f := clampf(k, 0.0, 1.0) * (pts.size() - 1)
	var i := mini(int(f), pts.size() - 2)
	return (pts[i] as Vector3).lerp(pts[i + 1], f - i)


# ---------------------------------------------------------------- geometry helpers

func _box(st: SurfaceTool, xf: Transform3D, size: Vector3, col: Color) -> void:
	var h := size * 0.5
	var c := [Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z),
		Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]
	st.set_color(col)
	for f in [[0, 3, 2, 1], [4, 5, 6, 7], [0, 4, 7, 3], [1, 2, 6, 5], [3, 7, 6, 2], [0, 1, 5, 4]]:
		for i in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(xf * c[f[i]])


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	st.set_color(col)
	for p in [a, b, c, a, c, d]:
		st.add_vertex(p)


## A box stretched between two points (cables, girders, struts).
func _beam(st: SurfaceTool, a: Vector3, b: Vector3, thick: float, col: Color) -> void:
	var d := b - a
	if d.length() < 0.01:
		return
	var up := Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.RIGHT
	_box(st, Transform3D(Basis.looking_at(d, up), (a + b) * 0.5), Vector3(thick, thick, d.length()), col)


func _frame_basis(s: float) -> Basis:
	if anchor != null:
		return (anchor as Transform3D).basis
	return Basis.looking_at(district.forward_at(s), Vector3.UP)


## district.point_at, or the anchor frame (s along it from 0, lateral to its right).
func _pt(s: float, lat: float) -> Vector3:
	if anchor != null:
		var a: Transform3D = anchor
		return a.origin - a.basis.z * s + a.basis.x * lat
	return district.point_at(s, lat)


## A granite morro: a rough dome of stacked, shrinking, slightly turned slabs, greenery on the shoulders.
func _morro(p: Vector3, r: float, h: float) -> void:
	var seg := 40          # 2026-12-07: finer facets, smooth colour (no random shade per quad)
	var rings := 14
	var ph := _rng.randf() * TAU
	var granite := Color(0.48, 0.45, 0.42)
	var forest := Color(0.20, 0.34, 0.16)
	for j in rings:
		var y0 := float(j) / rings
		var y1 := float(j + 1) / rings
		# Steep granite flanks, a rounded crown: a squared superellipse profile.
		var r0 := pow(maxf(1.0 - pow(y0, 2.2), 0.0), 1.0 / 2.2) * r
		var r1 := pow(maxf(1.0 - pow(y1, 2.2), 0.0), 1.0 / 2.2) * r
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			var w0 := 1.0 + 0.07 * sin(a0 * 3.0 + j * 0.7)
			var w1 := 1.0 + 0.07 * sin(a1 * 3.0 + j * 0.7)
			var q0 := p + Vector3(cos(a0) * r0 * w0, y0 * h, sin(a0) * r0 * w0)
			var q1 := p + Vector3(cos(a1) * r0 * w1, y0 * h, sin(a1) * r0 * w1)
			var q2 := p + Vector3(cos(a1) * r1 * w1, y1 * h, sin(a1) * r1 * w1)
			var q3 := p + Vector3(cos(a0) * r1 * w0, y1 * h, sin(a0) * r1 * w0)
			var am := (a0 + a1) * 0.5
			var col := granite.darkened(clampf(0.08 + 0.06 * sin(am * 7.0 + ph) + 0.03 * sin(am * 17.0 + float(j) * 0.3), 0.0, 0.2))
			if j < 2 or j >= rings - 2:
				col = forest.lerp(Color(0.30, 0.44, 0.22), 0.3 + 0.2 * sin(am * 5.0 + ph))
			_quad(_st, q0, q1, q2, q3, col)


# ---------------------------------------------------------------- Praça Mauá

func _maua() -> void:
	var s := 0.0 if anchor != null else district.route_length * 0.07
	var b := _frame_basis(s)
	var white := Color(0.93, 0.91, 0.85)
	var band := Color(0.22, 0.26, 0.30)
	# The square: pale paving, a plinth with a bronze figure, a ring of benches and palms.
	var sq := _pt(s, -(District.ROAD_HALF + District.WALK + 22.0))
	_box(_st, Transform3D(b, sq + Vector3.UP * 0.05), Vector3(40.0, 0.1, 40.0), Color(0.78, 0.76, 0.70))
	_box(_st, Transform3D(b, sq + Vector3.UP * 1.6), Vector3(3.0, 3.2, 3.0), Color(0.70, 0.68, 0.62))
	_box(_st, Transform3D(b, sq + Vector3.UP * 4.2), Vector3(0.9, 2.2, 0.7), Color(0.22, 0.25, 0.20))
	_box(_st, Transform3D(b, sq + Vector3.UP * 5.6), Vector3(0.5, 0.6, 0.5), Color(0.22, 0.25, 0.20))
	for i in 8:
		var a := i * TAU / 8.0
		var q := sq + b * Vector3(cos(a) * 13.0, 0.0, sin(a) * 13.0)
		_box(_st, Transform3D(b.rotated(Vector3.UP, a), q + Vector3.UP * 0.4), Vector3(2.4, 0.15, 0.6), Color(0.45, 0.30, 0.18))
	# The tower: 22 floors of white slab with dark window bands, a stepped crown and a radio mast.
	var tp := _pt(s, -(District.ROAD_HALF + District.WALK + 56.0))
	var floors := 22
	var fh := 3.6
	_box(_st, Transform3D(b, tp + Vector3.UP * (floors * fh * 0.5 - 10.0)), Vector3(26.0, floors * fh + 20.0, 26.0), white)
	for i in range(1, floors):
		var y := i * fh + 1.6
		_box(_st, Transform3D(b, tp + Vector3.UP * y), Vector3(26.2, 1.3, 26.2), band)
		if night and _rng.randf() < 0.55:
			# Lit offices: a few windows on the road face.
			for k in 3:
				var lat := _rng.randf_range(-11.0, 11.0)
				var c := tp + Vector3.UP * y + b.x * 13.15      # the face towards the road
				_box(_glow, Transform3D(b, c + b.z * lat), Vector3(0.1, 1.0, 1.8), Color(1.0, 0.86, 0.55))
	var top := floors * fh
	_box(_st, Transform3D(b, tp + Vector3.UP * (top + 3.0)), Vector3(20.0, 6.0, 20.0), white)
	_box(_st, Transform3D(b, tp + Vector3.UP * (top + 8.0)), Vector3(13.0, 4.0, 13.0), white.darkened(0.03))
	_box(_st, Transform3D(b, tp + Vector3.UP * (top + 11.5)), Vector3(7.0, 3.0, 7.0), white.darkened(0.06))
	_box(_st, Transform3D(b, tp + Vector3.UP * (top + 24.0)), Vector3(0.5, 22.0, 0.5), Color(0.75, 0.20, 0.15))
	for f: float in [-1.0, 1.0]:
		_box(_st, Transform3D(b, tp + b.z * f * 13.2 + Vector3.UP * (top * 0.5)), Vector3(1.0, top, 1.6), white.darkened(0.08))   # fins
	# Art-deco piers running the full height on the two faces you see from the road.
	for k in range(-4, 5):
		_box(_st, Transform3D(b, tp + b.x * 13.25 + b.z * (k * 2.7) + Vector3.UP * (top * 0.5 + 0.8)), Vector3(0.45, top + 1.6, 0.55), white.lightened(0.03))
		_box(_st, Transform3D(b, tp + b.z * -13.25 + b.x * (k * 2.7) + Vector3.UP * (top * 0.5 + 0.8)), Vector3(0.55, top + 1.6, 0.45), white.lightened(0.03))
	# Ground-floor arcade and the name band over the entrance (invented name).
	_box(_st, Transform3D(b, tp + b.x * 13.4 + Vector3.UP * 3.0), Vector3(0.6, 6.0, 22.0), Color(0.20, 0.20, 0.22))
	_box(_glow if night else _st, Transform3D(b, tp + b.x * 13.75 + Vector3.UP * 6.8), Vector3(0.1, 1.1, 12.0), Color(0.95, 0.85, 0.55))
	if night:
		_box(_glow, Transform3D(b, tp + Vector3.UP * (top + 35.2)), Vector3(0.9, 0.9, 0.9), Color(1.0, 0.2, 0.15))
	# A white liner tied up at the quay across the road (a zone has its own ship at its quay).
	if anchor != null:
		return
	var lp := _pt(s + 40.0, District.ROAD_HALF + District.WALK + 75.0)
	var hull := Color(0.94, 0.94, 0.92)
	_box(_st, Transform3D(b, lp + Vector3.UP * 5.0), Vector3(20.0, 14.0, 150.0), Color(0.10, 0.12, 0.16))
	_box(_st, Transform3D(b, lp + Vector3.UP * 13.0), Vector3(20.2, 3.0, 150.2), hull)
	_box(_st, Transform3D(b, lp + Vector3.UP * 17.5), Vector3(16.0, 6.0, 100.0), hull)
	_box(_st, Transform3D(b, lp + Vector3.UP * 22.5 + b.z * 8.0), Vector3(12.0, 4.0, 46.0), hull.darkened(0.04))
	_box(_st, Transform3D(b, lp + Vector3.UP * 29.0 + b.z * 4.0), Vector3(7.0, 10.0, 11.0), Color(0.85, 0.30, 0.12))
	_box(_st, Transform3D(b, lp + Vector3.UP * 34.5 + b.z * 4.0), Vector3(7.1, 1.4, 11.1), Color(0.10, 0.10, 0.10))
	for k in 12:
		_box(_glow if night else _st, Transform3D(b, lp + Vector3(0, 17.5, 0) + b.z * (-45.0 + k * 8.0) + b.x * -8.05),
			Vector3(0.1, 1.2, 4.0), Color(1.0, 0.85, 0.55) if night else Color(0.15, 0.20, 0.26))


# ---------------------------------------------------------------- Arcos da Lapa: the bonde on top

func _arcos() -> void:
	var sa := district.route_length * 0.42
	var across := district.right_at(sa) if anchor == null else (anchor as Transform3D).basis.x
	var centre := district.point_at(sa) if anchor == null else (anchor as Transform3D).origin
	var along := district.forward_at(sa) if anchor == null else -(anchor as Transform3D).basis.z
	var top := centre + Vector3.UP * 18.3
	# Rails on the deck.
	for g: float in [-0.7, 0.7]:
		var off := along * g
		_beam(_st, top - across * 88.0 + off, top + across * 88.0 + off, 0.12, Color(0.25, 0.24, 0.22))
	# Overhead wire on little masts.
	for i in range(-8, 9):
		var p := top + across * (i * 10.0) + along * 1.3
		_box(_st, Transform3D(Basis(), p + Vector3.UP * 2.4), Vector3(0.12, 4.8, 0.12), Color(0.30, 0.30, 0.28))
	_beam(_st, top - across * 85.0 + Vector3.UP * 4.6, top + across * 85.0 + Vector3.UP * 4.6, 0.05, Color(0.15, 0.15, 0.15))
	var tram := _bonde(Color(0.95, 0.75, 0.15))
	if night:
		var tl := OmniLight3D.new()
		tl.light_color = Color(1.0, 0.85, 0.55)
		tl.light_energy = 2.5
		tl.omni_range = 16.0
		tl.position = Vector3(0, 2.6, 0)
		tram.add_child(tl)
		var lamp := MeshInstance3D.new()
		var lb := BoxMesh.new()
		lb.size = Vector3(2.2, 0.15, 8.0)
		lamp.mesh = lb
		lamp.material_override = Effects.glow(Color(1.0, 0.88, 0.6))
		lamp.position = Vector3(0, 3.0, 0)
		tram.add_child(lamp)
	_movers.append({"node": tram, "a": top - across * 80.0, "b": top + across * 80.0, "period": 46.0, "phase": 0.15,
		"face": true, "sound": "tram_pass", "vol": 6.0})


## An open-sided tram: yellow body on a dark frame, a roof, bench rows, a trolley pole.
func _bonde(col: Color) -> Node3D:
	var n := Node3D.new()
	n.name = "Bonde"
	add_child(n)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Transform3D(Basis(), Vector3(0, 0.55, 0)), Vector3(2.4, 0.5, 9.0), Color(0.12, 0.12, 0.12))
	_box(st, Transform3D(Basis(), Vector3(0, 1.1, 0)), Vector3(2.5, 0.6, 9.2), col)
	for z: float in [-4.3, 4.3]:
		_box(st, Transform3D(Basis(), Vector3(0, 2.0, z)), Vector3(2.5, 2.0, 0.5), col)
	for z in range(-3, 4):
		_box(st, Transform3D(Basis(), Vector3(0, 1.6, z * 1.15)), Vector3(2.2, 0.5, 0.25), Color(0.45, 0.28, 0.15))
		for x: float in [-1.2, 1.2]:
			_box(st, Transform3D(Basis(), Vector3(x, 2.2, z * 1.3)), Vector3(0.08, 1.8, 0.08), Color(0.2, 0.2, 0.2))
	_box(st, Transform3D(Basis(), Vector3(0, 3.15, 0)), Vector3(2.7, 0.2, 9.6), Color(0.82, 0.80, 0.74))
	_box(st, Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(0, 4.0, 1.0)), Vector3(0.06, 0.06, 3.2), Color(0.15, 0.15, 0.15))
	# Passengers hanging off the side, as the bonde always carried them.
	for i in 5:
		_box(st, Transform3D(Basis(), Vector3(1.35, 1.9, -3.0 + i * 1.4)), Vector3(0.4, 1.5, 0.35),
			[Color(0.9, 0.9, 0.86), Color(0.2, 0.3, 0.6), Color(0.7, 0.2, 0.15)][i % 3])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = RetroMaterials.vertex_colour()
	n.add_child(mi)
	return n


# ---------------------------------------------------------------- Corcovado: the rack railway

func _corcovado() -> void:
	var s := district.route_length * 0.47
	var across := district.right_at(s)
	var c := district.point_at(s)
	var deck := c.y + 11.0
	var steel := Color(0.42, 0.20, 0.14)
	# A long steel trestle across the road and down the hillside on both sides, climbing to the right.
	var a := c - across * 160.0
	var b := c + across * 160.0
	a.y = deck - 22.0
	b.y = deck + 22.0
	var n := 16
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		if absf((p - c).dot(across)) < District.ROAD_HALF + District.WALK + 1.0:
			continue
		var hgt := p.y + 60.0
		for f: float in [-1.6, 1.6]:
			var q := p + district.forward_at(s) * f
			_beam(_st, q + Vector3.DOWN * hgt, q, 0.5, steel)
		_beam(_st, p + Vector3.DOWN * 8.0 - district.forward_at(s) * 1.6, p + district.forward_at(s) * 1.6, 0.25, steel.darkened(0.2))
	for f: float in [-1.4, 1.4]:
		var off := district.forward_at(s) * f
		_beam(_st, a + off, b + off, 1.1, steel)
	_beam(_st, a + Vector3.UP * 0.6, b + Vector3.UP * 0.6, 0.2, Color(0.2, 0.2, 0.2))   # rack
	# Over the road the span is a plate girder with a little rust and a painted band.
	var g0 := c - across * (District.ROAD_HALF + District.WALK + 2.0)
	var g1 := c + across * (District.ROAD_HALF + District.WALK + 2.0)
	g0.y = deck - 22.0 * (District.ROAD_HALF + District.WALK + 2.0) / 160.0 - 1.4
	g1.y = deck + 22.0 * (District.ROAD_HALF + District.WALK + 2.0) / 160.0 - 1.4
	for f: float in [-1.5, 1.5]:
		_beam(_st, g0 + district.forward_at(s) * f, g1 + district.forward_at(s) * f, 2.2, Color(0.20, 0.36, 0.26))
	var train := _rack_train()
	_movers.append({"node": train, "a": a + Vector3.UP * 0.9, "b": b + Vector3.UP * 0.9, "period": 70.0, "phase": 0.3,
		"face": true, "sound": "tram_pass", "vol": 4.0})


## The little red rack train: two cars, a pantograph, tilted so it sits level on the climb.
func _rack_train() -> Node3D:
	var n := Node3D.new()
	n.name = "TremCorcovado"
	add_child(n)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var red := Color(0.70, 0.14, 0.10)
	for z: float in [-5.6, 5.6]:
		_box(st, Transform3D(Basis(), Vector3(0, 1.6, z)), Vector3(2.6, 2.6, 10.6), red)
		_box(st, Transform3D(Basis(), Vector3(0, 2.0, z)), Vector3(2.65, 0.8, 9.4), Color(0.75, 0.82, 0.86))
		_box(st, Transform3D(Basis(), Vector3(0, 3.0, z)), Vector3(2.4, 0.2, 10.8), Color(0.85, 0.84, 0.80))
	_box(st, Transform3D(Basis(Vector3.RIGHT, 0.6), Vector3(0, 3.9, 0)), Vector3(1.4, 0.06, 1.8), Color(0.15, 0.15, 0.15))
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = RetroMaterials.vertex_colour()
	n.add_child(mi)
	return n


# ---------------------------------------------------------------- Urca: the cable car

func _bondinho() -> void:
	var s := district.route_length * 0.72
	var across := district.right_at(s)
	var fwd := district.forward_at(s)
	# Lower station on the city side: a concrete tower block with the bull-wheel house on top.
	var st0 := district.point_at(s, -(District.ROAD_HALF + District.WALK + 18.0))
	var b := _frame_basis(s)
	var concrete := Color(0.80, 0.78, 0.72)
	_box(_st, Transform3D(b, st0 + Vector3.UP * 14.0), Vector3(16.0, 28.0, 14.0), concrete)
	_box(_st, Transform3D(b, st0 + Vector3.UP * 30.0), Vector3(18.0, 4.0, 16.0), Color(0.45, 0.47, 0.48))
	_box(_st, Transform3D(b, st0 + Vector3.UP * 32.5), Vector3(19.0, 0.8, 17.0), Color(0.75, 0.25, 0.15))
	for k in 6:
		_box(_st, Transform3D(b, st0 + Vector3.UP * (4.0 + k * 4.2) - across * 0.0 + b.x * 8.05), Vector3(0.1, 1.4, 12.0), Color(0.20, 0.26, 0.30))
	# The morro across the bay side, with the upper station on its shoulder.
	var mp := district.point_at(s + 140.0, District.ROAD_HALF + District.WALK + 300.0)
	var mh := 190.0
	_morro(mp, 150.0, mh)
	var st1 := mp + Vector3.UP * (mh - 12.0) - across * 45.0
	_box(_st, Transform3D(b, st1 + Vector3.UP * 6.0), Vector3(22.0, 12.0, 18.0), concrete)
	_box(_st, Transform3D(b, st1 + Vector3.UP * 12.5), Vector3(23.0, 1.0, 19.0), Color(0.75, 0.25, 0.15))
	# Two track ropes and a haul rope with a sag, the cabins running on the near one and the far one.
	var top0 := st0 + Vector3.UP * 26.0
	var top1 := st1 + Vector3.UP * 8.0
	var ropes: Array = []
	for g: float in [-2.2, 2.2]:
		var off := fwd * g
		var pts := _catenary(top0 + off, top1 + off, 14.0, 24)
		for i in pts.size() - 1:
			_beam(_st, pts[i], pts[i + 1], 0.12, Color(0.12, 0.12, 0.12))
		ropes.append(pts)
	for k in 2:
		var cab := _cabin(Color(0.95, 0.95, 0.92) if k == 0 else Color(0.85, 0.65, 0.20))
		_movers.append({"node": cab, "path": ropes[k], "period": 54.0, "phase": 0.5 * k, "a": top0, "b": top1})
	# A morro this close is also a wall of rock along the far side of the bay road.


func _catenary(a: Vector3, b: Vector3, sag: float, n: int) -> Array:
	var out := []
	for i in n + 1:
		var t := float(i) / n
		out.append(a.lerp(b, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t))
	return out


## A glass box cabin hanging from its carriage, the period's red roof and a white body.
func _cabin(col: Color) -> Node3D:
	var n := Node3D.new()
	n.name = "Cabine"
	add_child(n)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Transform3D(Basis(), Vector3(0, -0.4, 0)), Vector3(0.25, 3.2, 0.25), Color(0.2, 0.2, 0.2))
	_box(st, Transform3D(Basis(), Vector3(0, 0.6, 0)), Vector3(0.6, 0.5, 2.2), Color(0.2, 0.2, 0.2))
	_box(st, Transform3D(Basis(), Vector3(0, -3.6, 0)), Vector3(3.2, 3.0, 4.6), col)
	_box(st, Transform3D(Basis(), Vector3(0, -3.3, 0)), Vector3(3.25, 1.3, 4.3), Color(0.35, 0.50, 0.58))
	_box(st, Transform3D(Basis(), Vector3(0, -2.0, 0)), Vector3(3.4, 0.3, 4.8), Color(0.75, 0.22, 0.14))
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = RetroMaterials.vertex_colour()
	n.add_child(mi)
	return n


# ---------------------------------------------------------------- Maracanã on match night

func _maracana() -> void:
	var s := district.route_length * 0.56
	var b := _frame_basis(s)
	var c := district.point_at(s, -(District.ROAD_HALF + District.WALK + 175.0))
	c.y = district.point_at(s).y
	var ra := 150.0          # outer radii of the ellipse
	var rb := 125.0
	var hgt := 32.0
	var n := 64
	var concrete := Color(0.80, 0.78, 0.72)
	var shirts := [Color(0.95, 0.95, 0.92), Color(0.15, 0.55, 0.25), Color(0.95, 0.80, 0.15), Color(0.80, 0.15, 0.15),
		Color(0.15, 0.25, 0.60), Color(0.10, 0.10, 0.10)]
	for i in n:
		var a0 := i * TAU / n
		var a1 := (i + 1) * TAU / n
		var o0 := c + b * Vector3(cos(a0) * ra, 0, sin(a0) * rb)
		var o1 := c + b * Vector3(cos(a1) * ra, 0, sin(a1) * rb)
		# Outer wall with its ramps' diagonal ribs.
		_quad(_st, o0 + Vector3.DOWN * 6.0, o1 + Vector3.DOWN * 6.0, o1 + Vector3.UP * hgt, o0 + Vector3.UP * hgt,
			concrete.darkened(0.04 * (i % 2)))
		if i % 4 == 0:
			var m0 := (o0 - c).normalized()
			_beam(_st, o0 + m0 * 1.2 + Vector3.UP * 2.0, o0 + m0 * 1.2 + Vector3.UP * hgt, 1.6, concrete.darkened(0.12))
		# Stands: rows stepping down towards the pitch, each row a speckle of shirts.
		var rows := 9
		for r in rows:
			var f0 := 1.0 - 0.04 - r * 0.042
			var f1 := f0 - 0.042
			var y0 := hgt - 2.0 - r * 2.9
			var y1 := y0 - 2.9
			var p00 := c + b * Vector3(cos(a0) * ra * f0, 0, sin(a0) * rb * f0) + Vector3.UP * y0
			var p01 := c + b * Vector3(cos(a1) * ra * f0, 0, sin(a1) * rb * f0) + Vector3.UP * y0
			var p10 := c + b * Vector3(cos(a0) * ra * f1, 0, sin(a0) * rb * f1) + Vector3.UP * y1
			var p11 := c + b * Vector3(cos(a1) * ra * f1, 0, sin(a1) * rb * f1) + Vector3.UP * y1
			var col: Color = shirts[_rng.randi() % shirts.size()].lerp(Color(0.5, 0.45, 0.4), 0.35)
			_quad(_st, p00, p01, p11, p10, col)
		# The roof ring: a cantilevered lip over the upper stand.
		var i0 := c + b * Vector3(cos(a0) * ra * 0.84, 0, sin(a0) * rb * 0.84) + Vector3.UP * (hgt + 1.0)
		var i1 := c + b * Vector3(cos(a1) * ra * 0.84, 0, sin(a1) * rb * 0.84) + Vector3.UP * (hgt + 1.0)
		_quad(_st, o0 + Vector3.UP * hgt, o1 + Vector3.UP * hgt, i1, i0, Color(0.72, 0.70, 0.66))
	# The pitch, bright under the lights.
	var pr := 0.58
	for i in 32:
		var a0 := i * TAU / 32.0
		var a1 := (i + 1) * TAU / 32.0
		_quad(_glow, c + Vector3.UP * 4.0, c + Vector3.UP * 4.0, c + b * Vector3(cos(a1) * ra * pr, 0, sin(a1) * rb * pr) + Vector3.UP * 4.0,
			c + b * Vector3(cos(a0) * ra * pr, 0, sin(a0) * rb * pr) + Vector3.UP * 4.0, Color(0.30, 0.62, 0.25))
	# Floodlight masts on the rim, banks of white lamps and real light into the bowl.
	for k in 6:
		var a := k * TAU / 6.0 + 0.3
		var p := c + b * Vector3(cos(a) * ra * 0.9, 0, sin(a) * rb * 0.9)
		_box(_st, Transform3D(Basis(), p + Vector3.UP * (hgt + 12.0)), Vector3(1.2, 24.0, 1.2), Color(0.55, 0.55, 0.55))
		var bank := Transform3D(Basis.looking_at((c - p).normalized() + Vector3.DOWN * 0.4, Vector3.UP), p + Vector3.UP * (hgt + 25.0))
		_box(_st, bank.translated_local(Vector3(0, -2.4, 0)), Vector3(7.0, 0.5, 0.8), Color(0.3, 0.3, 0.3))
		_box(_glow, bank, Vector3(10.0, 5.0, 0.6), Color(1.0, 0.98, 0.90))
		if night:
			var l := OmniLight3D.new()
			l.light_color = Color(0.95, 0.97, 1.0)
			l.light_energy = 3.0
			l.omni_range = 230.0
			l.omni_attenuation = 0.9
			add_child(l)
			l.global_position = p + Vector3.UP * (hgt + 24.0) + (c - p) * 0.15
	if night:
		# The glow the lights throw up over the bowl, seen from miles away on match night.
		for k in 3:
			var halo := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = ra * (0.75 - k * 0.12)
			cyl.bottom_radius = ra * (0.95 - k * 0.12)
			cyl.height = 14.0
			cyl.radial_segments = 24
			cyl.cap_top = false
			cyl.cap_bottom = false
			halo.mesh = cyl
			halo.material_override = _sky_glow(Color(1.0, 0.95, 0.80, 0.09))
			halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(halo)
			halo.global_transform = Transform3D(b.scaled(Vector3(1.0, 1.0, rb / ra)), c + Vector3.UP * (hgt + 6.0 + k * 10.0))
		# Gate lamps along the outer wall on the avenue side.
		for k in 5:
			var a := PI * 0.5 + (k - 2) * 0.35
			var gp := c + b * Vector3(cos(a) * (ra + 6.0), 0, sin(a) * (rb + 6.0))
			var gl := OmniLight3D.new()
			gl.light_color = Color(1.0, 0.78, 0.45)
			gl.light_energy = 2.0
			gl.omni_range = 45.0
			gl.distance_fade_enabled = true
			gl.distance_fade_begin = 180.0
			gl.distance_fade_length = 40.0
			add_child(gl)
			gl.global_position = gp + Vector3.UP * 8.0
	# Fans outside the gates and along the far side of the wall: flags and shirts.
	var spots: Array[Vector3] = []
	var near: Array[Vector3] = []
	for i in 900:
		var off := _rng.randf_range(2.0, 30.0)
		var p := district.point_at(s + _rng.randf_range(-260.0, 260.0), -(District.ROAD_HALF + District.WALK + off))
		if off < 7.0:
			near.append(p)
		else:
			spots.append(p)
	CrowdKit.populate(self, near, spots, shirts, night, 11, "stadium")
	var bed := Sfx.loop_player(self, "crowd", 10.0)
	bed.unit_size = 70.0
	bed.max_distance = 1200.0
	bed.global_position = c + Vector3.UP * 20.0
	_crowd_cheers(c + Vector3.UP * 20.0)


func _crowd_cheers(p: Vector3) -> void:
	# A goal or a near miss every so often: the bowl roars over the whole district.
	var t := Timer.new()
	t.wait_time = 14.0
	t.autostart = true
	add_child(t)
	t.timeout.connect(_cheer.bind(t, p))


func _cheer(t: Timer, p: Vector3) -> void:
	t.wait_time = _rng.randf_range(10.0, 26.0)
	var cheer := Sfx.loop_player(self, "crowd", 14.0)
	cheer.unit_size = 90.0
	cheer.max_distance = 1400.0
	cheer.global_position = p
	cheer.play(_rng.randf_range(0.0, 18.0))
	var tw := create_tween()
	tw.tween_interval(3.0)
	tw.tween_property(cheer, "volume_db", -40.0, 2.5)
	tw.tween_callback(cheer.queue_free)


## Standing people: one multimesh of slim boxes, each in its own colour.
func _figures(spots: Array[Vector3], colours: Array) -> MultiMeshInstance3D:
	var count := spots.size()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var bm := BoxMesh.new()
	bm.size = Vector3(0.5, 1.7, 0.32)
	mm.mesh = bm
	mm.instance_count = count
	for i in count:
		var p: Vector3 = spots[i]
		var h := _rng.randf_range(0.85, 1.1)
		var xf := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(1.0, h, 1.0)), p + Vector3.UP * 0.85 * h)
		mm.set_instance_transform(i, xf)
		mm.set_instance_color(i, colours[_rng.randi() % colours.size()])
	var mi := MultiMeshInstance3D.new()
	mi.name = "Figures"
	mi.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = load("res://render/figures.gdshader")
	m.set_shader_parameter("self_light", 0.22 if night else 0.0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


# ---------------------------------------------------------------- Pedra do Sal (Saúde)

func _pedra_do_sal() -> void:
	var o := _pt(0.0, 0.0)
	var b := _frame_basis(0.0)
	# The rock: a granite whaleback filling the block, its crown well above the sobrados' roofs.
	_morro(o + Vector3.DOWN * 2.0, 24.0, 26.0)
	# Steps cut into the east flank (towards the street at +x), with an iron handrail.
	var stone := Color(0.62, 0.58, 0.52)
	var rail := Color(0.12, 0.12, 0.13)
	for k in 34:
		var f := float(k) / 33.0
		var lat := 23.0 - f * 15.0
		var y := f * 21.5
		_box(_st, Transform3D(b, o + b.x * lat + b.z * 4.0 + Vector3.UP * (y - 0.6)), Vector3(0.9, 1.4, 3.2), stone.darkened(0.04 * (k % 2)))
	var r0 := o + b.x * 23.0 + b.z * 2.2 + Vector3.UP * 1.0
	var r1 := o + b.x * 8.0 + b.z * 2.2 + Vector3.UP * 22.5
	_beam(_st, r0, r1, 0.08, rail)
	for k in 6:
		var q := r0.lerp(r1, k / 5.0)
		_beam(_st, q, q + Vector3.DOWN * 1.0, 0.06, rail)
	# The roda on the crown: a table, chairs, the players and a ring of people round them.
	var top := o + Vector3.UP * 23.6
	_box(_st, Transform3D(b, top + Vector3.UP * 0.4), Vector3(3.0, 0.1, 1.2), Color(0.85, 0.82, 0.74))
	for k in 4:
		_box(_st, Transform3D(b, top + b.x * (k - 1.5) * 0.9 + b.z * 1.1 + Vector3.UP * 0.25), Vector3(0.45, 0.5, 0.45), Color(0.70, 0.18, 0.12))
	var spots: Array[Vector3] = []
	for i in 34:
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(3.0, 7.5)
		spots.append(top + b * Vector3(cos(a) * r, 0.0, sin(a) * r))
	_figures(spots, [Color(0.95, 0.95, 0.92), Color(0.85, 0.25, 0.20), Color(0.20, 0.35, 0.60), Color(0.95, 0.80, 0.25), Color(0.25, 0.55, 0.30)])
	# String lights from four poles over the roda (lit at night).
	var poles: Array[Vector3] = []
	for k in 4:
		var a := k * TAU / 4.0 + 0.4
		var pp := top + b * Vector3(cos(a) * 9.0, 0.0, sin(a) * 9.0)
		_box(_st, Transform3D(b, pp + Vector3.UP * 2.0), Vector3(0.15, 4.0, 0.15), Color(0.30, 0.22, 0.14))
		poles.append(pp + Vector3.UP * 4.0)
	for k in 4:
		var pts := _catenary(poles[k], poles[(k + 2) % 4] if k < 2 else poles[(k + 1) % 4], 1.2, 10)
		for q in pts:
			_box(_glow if night else _st, Transform3D(b, q), Vector3(0.22, 0.22, 0.22), Color(1.0, 0.82, 0.45))


# ---------------------------------------------------------------- Réveillon on Copacabana

func _reveillon() -> void:
	var beach0 := District.ROAD_HALF + District.WALK + 3.0
	var whites := [Color(0.97, 0.97, 0.95), Color(0.95, 0.95, 0.92), Color(0.92, 0.93, 0.95), Color(0.98, 0.96, 0.90),
		Color(0.97, 0.97, 0.95), Color(0.30, 0.55, 0.80), Color(0.95, 0.80, 0.25)]
	var L := district.length
	var spots: Array[Vector3] = []
	var near: Array[Vector3] = []
	for i in 2600:
		# Thicker near the sea, where the offerings go into the water.
		var off := pow(_rng.randf(), 0.6) * 66.0
		var p := district.point_at(_rng.randf_range(40.0, L - 100.0), beach0 + off)
		if off < 9.0:
			near.append(p)
		else:
			spots.append(p)
	CrowdKit.populate(self, near, spots, whites, night, 23, "party")
	# Candles in the sand and little boats of flowers at the surf line.
	var s := 30.0
	while s < L - 100.0:
		var p := district.point_at(s, beach0 + 64.0 + _rng.randf_range(0.0, 6.0))
		_box(_glow, Transform3D(Basis(), p + Vector3.UP * 0.15), Vector3(0.18, 0.3, 0.18), Color(1.0, 0.85, 0.45))
		if _rng.randf() < 0.3:
			var q := district.point_at(s, beach0 + 74.0 + _rng.randf_range(0.0, 12.0))
			_box(_st, Transform3D(_frame_basis(s), q + Vector3.UP * 0.1), Vector3(0.6, 0.3, 1.4), Color(0.95, 0.95, 0.92))
			_box(_st, Transform3D(_frame_basis(s), q + Vector3.UP * 0.4), Vector3(0.5, 0.3, 0.6), [Color(0.9, 0.3, 0.5), Color(0.95, 0.9, 0.9)][_rng.randi() % 2])
		s += _rng.randf_range(3.0, 9.0)
	# Barges out at sea that the fireworks go up from.
	for k in 11:
		var bp := district.point_at(L * (0.05 + 0.09 * k), beach0 + 260.0 + _rng.randf_range(-40.0, 80.0))
		bp.y = -0.3
		_box(_st, Transform3D(_frame_basis(L * 0.5), bp + Vector3.UP * 0.8), Vector3(12.0, 2.0, 30.0), Color(0.12, 0.12, 0.14))
		_fw_barges.append(bp)
	_crowd_bed = Sfx.loop_player(self, "crowd", 4.0)
	_crowd_bed.unit_size = 30.0
	_crowd_bed.max_distance = 500.0
	var far := AudioStreamPlayer.new()
	far.bus = "World"
	far.stream = Sfx.stream("fireworks_far")
	far.volume_db = -12.0
	add_child(far)
	far.play(_rng.randf() * 20.0)


func _fireworks(delta: float) -> void:
	_shell_step(delta)
	_fw_timer -= delta
	if _fw_timer > 0.0 or _fw_barges.is_empty():
		return
	_fw_timer = _rng.randf_range(0.15, 0.6)
	var base: Vector3 = _fw_barges[_rng.randi() % _fw_barges.size()]
	if player and is_instance_valid(player) and _rng.randf() < 0.75:
		# Most shells go up from the barges the player is driving towards, so the show is always on.
		var ahead := district.point_at(minf(district.offset_of(player.global_position) + 180.0, district.length))
		var best := INF
		for bp in _fw_barges:
			var dd := Vector2(bp.x - ahead.x, bp.z - ahead.z).length() + _rng.randf_range(0.0, 500.0)
			if dd < best:
				best = dd
				base = bp
	var pos := base + Vector3(_rng.randf_range(-40.0, 40.0), _rng.randf_range(110.0, 220.0), _rng.randf_range(-40.0, 40.0))
	var cols := [Color(1.0, 0.85, 0.35), Color(1.0, 0.35, 0.25), Color(0.45, 0.75, 1.0), Color(0.55, 1.0, 0.5),
		Color(1.0, 0.95, 0.95), Color(0.95, 0.45, 1.0)]
	var col: Color = cols[_rng.randi() % cols.size()]
	# The sparks: one multimesh per shell, moved by hand (drag and a little gravity).
	var n := 140
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * 3.0
	mm.mesh = bm
	mm.instance_count = n
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _sky_glow(Color.WHITE)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-200, -200, -200), Vector3(400, 400, 400))
	add_child(mi)
	mi.global_position = pos
	var vel := PackedVector3Array()
	var at := PackedVector3Array()
	for i in n:
		var d := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)).normalized()
		vel.append(d * _rng.randf_range(52.0, 66.0))
		at.append(Vector3.ZERO)
		mm.set_instance_transform(i, Transform3D())
		mm.set_instance_color(i, col)
	_shells.append({"mi": mi, "vel": vel, "at": at, "age": 0.0, "col": col})
	# The core flash: a bright ball for a blink.
	var core := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 9.0
	sm.height = 18.0
	sm.radial_segments = 8
	sm.rings = 4
	core.mesh = sm
	core.material_override = _sky_glow(col.lightened(0.5))
	add_child(core)
	core.global_position = pos
	var tc := create_tween()
	tc.tween_property(core, "scale", Vector3.ONE * 0.05, 0.25)
	tc.tween_callback(core.queue_free)
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = 4.0
	l.omni_range = 520.0
	l.omni_attenuation = 1.4
	add_child(l)
	l.global_position = pos
	var tw := create_tween()
	tw.tween_property(l, "light_energy", 0.0, 1.4)
	tw.tween_callback(l.queue_free)
	# The bang reaches the beach a second or so after the flash.
	var dist := 400.0
	if player and is_instance_valid(player):
		dist = player.global_position.distance_to(pos)
	get_tree().create_timer(dist / 343.0).timeout.connect(func(): _bang(pos))


## Unshaded light that the night haze does not swallow: fireworks and the glow over the stadium.
var _sky_mats := {}
func _sky_glow(col: Color) -> StandardMaterial3D:
	var key := col.to_html()
	if not _sky_mats.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = col
		m.vertex_color_use_as_albedo = true
		m.disable_fog = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if col.a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_sky_mats[key] = m
	return _sky_mats[key]


const SHELL_LIFE := 2.8


func _shell_step(delta: float) -> void:
	for sh in _shells.duplicate():
		sh.age += delta
		var mi: MultiMeshInstance3D = sh.mi
		if sh.age > SHELL_LIFE:
			mi.queue_free()
			_shells.erase(sh)
			continue
		var f: float = sh.age / SHELL_LIFE
		var drag := exp(-1.6 * delta)
		var vel: PackedVector3Array = sh.vel
		var at: PackedVector3Array = sh.at
		var col: Color = sh.col
		var c := col.lerp(Color(col.r * 0.35, col.g * 0.15, col.b * 0.05), f)
		var sc := lerpf(1.0, 0.25, f)
		var mm := mi.multimesh
		for i in vel.size():
			vel[i] = vel[i] * drag + Vector3.DOWN * 7.0 * delta
			at[i] += vel[i] * delta
			mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * sc), at[i]))
			mm.set_instance_color(i, c)
		sh.vel = vel
		sh.at = at


func _bang(pos: Vector3) -> void:
	var a := AudioStreamPlayer3D.new()
	a.bus = "World"
	a.unit_size = 120.0
	a.max_distance = 3000.0
	a.stream = Sfx.stream(["firework", "firework_2", "firework_3"][_rng.randi() % 3])
	a.pitch_scale = _rng.randf_range(0.85, 1.1)
	a.volume_db = 4.0
	add_child(a)
	a.global_position = pos
	a.play()
	a.finished.connect(a.queue_free)
