extends RefCounted
## The item language (launch review Phase 1, approved 2026-12-18): every pickup in the game is a
## real object, not a glowing cube. Four things cover them all (Pillar 2, "every wreck is a
## part", made visible):
##   crate      a slatted wooden caixote, stencilled (cargo, coleta pickups)
##   cash_bag   a canvas malote with a drawstring neck and a bank tag (money)
##   parts_box  a steel parts box, lid ajar, a piston and a gear inside (salvage parts)
##   fuel_can   a pressed-steel jerrican (nitro / fuel)
## plus the set dressing that marks a place without a beacon: pallet, work_lamp (caged bulb on a
## cord, the one practical light per set of the Environment Art Bible), flare (a burning road
## flare with its smoke; red = closed, green = go) and the sawhorse barrier.
## Hard planes, matte (cars stay the shiniest thing on screen, Env Art Bible). Meshes are built
## once and cached; the nodes share them. Load by preload (grey-screen rule).

const _GA := preload("res://art/gun_art.gd")
const WOOD := Color(0.56, 0.41, 0.25)
const WOOD_DK := Color(0.40, 0.29, 0.18)
const CANVAS := Color(0.62, 0.56, 0.42)
const STEEL := Color(0.36, 0.40, 0.36)
const OLIVE := Color(0.33, 0.36, 0.22)
const RED := Color(0.62, 0.14, 0.10)
const INK := Color(0.08, 0.08, 0.08)

static var _mats := {}
static var _meshes := {}


static func mat(c: Color, rough := 0.85, metal := 0.0) -> StandardMaterial3D:
	var key := "%s/%.2f/%.2f" % [c.to_html(), rough, metal]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rough
		m.metallic = metal
		_mats[key] = m
	return _mats[key]


static func _mesh(key: String, build: Callable) -> ArrayMesh:
	if not _meshes.has(key):
		var mb := CarParts.MB.new()
		build.call(mb)
		_meshes[key] = mb.commit()
	return _meshes[key]


## Wooden crate, size ~0.62 x 0.46 x 0.50 m, origin at the bottom centre.
static func crate_mesh(big := false) -> ArrayMesh:
	var k := 1.35 if big else 1.0
	return _mesh("crate%d" % int(big), func(mb: CarParts.MB) -> void:
		var s := Vector3(0.62, 0.46, 0.50) * k
		_GA.box(mb, mat(WOOD_DK), Vector3(0, s.y * 0.5, 0), s - Vector3(0.03, 0.03, 0.03))
		# Three slats a side, proud of the core, each a slightly different plank.
		for i in 3:
			var y := s.y * (0.18 + 0.32 * i)
			var c := WOOD.darkened(0.06 * ((i * 7) % 3))
			for sz in [-1.0, 1.0]:
				_GA.box(mb, mat(c), Vector3(0, y, sz * s.z * 0.5), Vector3(s.x - 0.02, s.y * 0.24, 0.025))
			for sx in [-1.0, 1.0]:
				_GA.box(mb, mat(c.lightened(0.04)), Vector3(sx * s.x * 0.5, y, 0), Vector3(0.025, s.y * 0.24, s.z - 0.02))
		# Corner posts and a lid of two boards.
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				_GA.box(mb, mat(WOOD.darkened(0.15)), Vector3(sx * (s.x * 0.5 - 0.02), s.y * 0.5, sz * (s.z * 0.5 - 0.02)), Vector3(0.05, s.y, 0.05))
		for i in 2:
			_GA.box(mb, mat(WOOD.lightened(0.05 * i)), Vector3(0, s.y + 0.012, (i - 0.5) * s.z * 0.5), Vector3(s.x, 0.024, s.z * 0.48))
		# Stencil bar (black band) on both long faces.
		for sz in [-1.0, 1.0]:
			_GA.box(mb, mat(INK, 0.95), Vector3(0, s.y * 0.5, sz * (s.z * 0.5 + 0.014)), Vector3(s.x * 0.52, s.y * 0.10, 0.004)))


## Canvas money bag (malote), ~0.5 m tall, origin at the bottom.
static func cash_bag_mesh() -> ArrayMesh:
	return _mesh("cash_bag", func(mb: CarParts.MB) -> void:
		var cv := mat(CANVAS, 0.95)
		_GA.tube(mb, cv, Vector3(0, 0.0, 0), Vector3(0, 0.16, 0), 0.17, 0.22, 9)
		_GA.tube(mb, cv, Vector3(0, 0.16, 0), Vector3(0, 0.34, 0), 0.22, 0.16, 9)
		_GA.tube(mb, cv, Vector3(0, 0.34, 0), Vector3(0, 0.40, 0), 0.16, 0.05, 9)
		_GA.tube(mb, mat(WOOD_DK), Vector3(0, 0.40, 0), Vector3(0, 0.43, 0), 0.055, 0.055, 8)     # the drawstring knot
		_GA.tube(mb, cv, Vector3(0, 0.43, 0), Vector3(0, 0.50, 0), 0.05, 0.09, 8)
		# Painted bank band and the brass tag.
		_GA.tube(mb, mat(Color(0.20, 0.30, 0.48), 0.9), Vector3(0, 0.20, 0), Vector3(0, 0.26, 0), 0.226, 0.214, 9, false)
		_GA.box(mb, mat(Color(0.79, 0.63, 0.21), 0.5, 0.6), Vector3(0.07, 0.36, 0.13), Vector3(0.07, 0.05, 0.01)))


## Steel parts box with the lid ajar: a piston and a gear show inside. Origin at the bottom.
static func parts_box_mesh(band := Color(0.85, 0.62, 0.12)) -> ArrayMesh:
	return _mesh("parts_box/" + band.to_html(), func(mb: CarParts.MB) -> void:
		var st := mat(STEEL, 0.55, 0.35)
		var s := Vector3(0.62, 0.34, 0.40)
		_GA.box(mb, st, Vector3(0, s.y * 0.5, 0), s)
		_GA.box(mb, mat(band, 0.7), Vector3(0, s.y * 0.62, 0), s + Vector3(0.008, -s.y + 0.07, 0.008))     # maker's band
		_GA.obox(mb, mat(STEEL.lightened(0.08), 0.5, 0.35), Vector3(0, s.y + 0.09, -s.z * 0.5 + 0.02), Vector3(s.x, 0.02, s.z), Vector3(-1.15, 0, 0))   # lid up
		for sx in [-1.0, 1.0]:
			_GA.tube(mb, mat(Color(0.2, 0.2, 0.2), 0.4, 0.6), Vector3(sx * (s.x * 0.5 + 0.015), s.y * 0.72, -0.08), Vector3(sx * (s.x * 0.5 + 0.015), s.y * 0.72, 0.08), 0.012, 0.012, 6)
		var chrome := mat(Color(0.78, 0.78, 0.76), 0.3, 0.8)
		_GA.tube(mb, chrome, Vector3(-0.12, s.y - 0.06, 0.02), Vector3(-0.12, s.y + 0.10, 0.02), 0.06, 0.06, 10)       # piston
		_GA.tube(mb, chrome, Vector3(-0.12, s.y + 0.10, 0.02), Vector3(-0.12, s.y + 0.20, 0.06), 0.018, 0.018, 6)      # its rod
		_GA.tube(mb, mat(Color(0.3, 0.3, 0.3), 0.5, 0.7), Vector3(0.12, s.y + 0.02, 0.0), Vector3(0.12, s.y + 0.06, 0.0), 0.11, 0.11, 12))   # gear


## Pressed-steel jerrican, ~0.47 m tall. Origin at the bottom.
static func fuel_can_mesh(c := RED) -> ArrayMesh:
	return _mesh("fuel_can/" + c.to_html(), func(mb: CarParts.MB) -> void:
		var m := mat(c, 0.6, 0.25)
		_GA.box(mb, m, Vector3(0, 0.22, 0), Vector3(0.34, 0.44, 0.16))
		for sz in [-1.0, 1.0]:
			_GA.obox(mb, mat(c.darkened(0.12), 0.6, 0.25), Vector3(0, 0.22, sz * 0.082), Vector3(0.36, 0.035, 0.01), Vector3(0, 0, 0.9))   # the pressed X
			_GA.obox(mb, mat(c.darkened(0.12), 0.6, 0.25), Vector3(0, 0.22, sz * 0.082), Vector3(0.36, 0.035, 0.01), Vector3(0, 0, -0.9))
		for i in 3:
			_GA.box(mb, mat(c.darkened(0.2)), Vector3(-0.08 + i * 0.08, 0.47, 0), Vector3(0.022, 0.05, 0.03))           # handles
		_GA.tube(mb, mat(Color(0.25, 0.25, 0.25), 0.5, 0.6), Vector3(0.12, 0.44, 0), Vector3(0.15, 0.51, 0), 0.03, 0.03, 8))


## Pallet, 1.2 x 0.14 x 1.0 m.
static func pallet_mesh() -> ArrayMesh:
	return _mesh("pallet", func(mb: CarParts.MB) -> void:
		for i in 5:
			_GA.box(mb, mat(WOOD.lightened(0.05 * (i % 2))), Vector3(-0.48 + i * 0.24, 0.13, 0), Vector3(0.16, 0.022, 1.0))
		for i in 3:
			_GA.box(mb, mat(WOOD_DK), Vector3(0, 0.06, -0.42 + i * 0.42), Vector3(1.2, 0.10, 0.10)))


## Sawhorse barrier (police cancela), 2.2 m wide, red and white boards.
static func sawhorse_mesh() -> ArrayMesh:
	return _mesh("sawhorse", func(mb: CarParts.MB) -> void:
		for i in 4:
			_GA.box(mb, mat(RED if i % 2 == 0 else Color(0.9, 0.88, 0.82)), Vector3(-0.825 + i * 0.55, 0.95, 0), Vector3(0.55, 0.18, 0.04))
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				_GA.obox(mb, mat(Color(0.5, 0.5, 0.48)), Vector3(sx * 1.0, 0.5, sz * 0.16), Vector3(0.05, 1.05, 0.05), Vector3(sz * 0.32, 0, 0)))


# ---------------------------------------------------------------- nodes

static func node(mesh: Mesh, name := "Item", shadows := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 260.0
	return mi


## A stack of `n` crates on a pallet, origin at the pallet's bottom centre.
static func crate_stack(n: int, seed := 0) -> Node3D:
	var root := Node3D.new()
	root.name = "CrateStack"
	root.add_child(node(pallet_mesh(), "Pallet"))
	var r := RandomNumberGenerator.new()
	r.seed = seed
	var spots := [Vector3(-0.32, 0.14, -0.24), Vector3(0.32, 0.14, -0.24), Vector3(-0.32, 0.14, 0.27), Vector3(0.32, 0.14, 0.27),
		Vector3(0.0, 0.60, -0.24), Vector3(0.0, 0.60, 0.27)]
	for i in mini(n, spots.size()):
		var c := node(crate_mesh(), "Crate%d" % i)
		c.position = spots[i]
		c.rotation.y = r.randf_range(-0.12, 0.12)
		root.add_child(c)
	return root


## A caged work lamp hanging on its cord from `drop` metres above the origin (the set's light).
static func work_lamp(drop := 1.2, energy := 2.4, rng := 11.0, col := Color(1.0, 0.80, 0.52)) -> Node3D:
	var root := Node3D.new()
	root.name = "WorkLamp"
	var cord := node(_mesh("lamp_cord", func(mb: CarParts.MB) -> void:
		_GA.tube(mb, mat(INK), Vector3.ZERO, Vector3(0, -1.0, 0), 0.008, 0.008, 5, false)), "Cord", false)
	cord.scale = Vector3(1, drop, 1)
	root.add_child(cord)
	var cage := node(_mesh("lamp_cage", func(mb: CarParts.MB) -> void:
		_GA.tube(mb, mat(Color(0.15, 0.15, 0.14), 0.6, 0.5), Vector3(0, 0.0, 0), Vector3(0, -0.06, 0), 0.03, 0.09, 8)
		for i in 4:
			var a := TAU * i / 4.0
			_GA.tube(mb, mat(Color(0.15, 0.15, 0.14), 0.6, 0.5), Vector3(cos(a) * 0.09, -0.06, sin(a) * 0.09), Vector3(cos(a) * 0.06, -0.22, sin(a) * 0.06), 0.006, 0.006, 4, false)), "Cage", false)
	cage.position.y = -drop
	root.add_child(cage)
	var bulb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.05
	sm.height = 0.1
	sm.radial_segments = 8
	sm.rings = 4
	bulb.mesh = sm
	bulb.material_override = Effects.glow(col.lightened(0.3))
	bulb.position.y = -drop - 0.11
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(bulb)
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.position.y = -drop - 0.16
	l.distance_fade_enabled = true
	l.distance_fade_begin = 90.0
	l.distance_fade_length = 40.0
	root.add_child(l)
	return root


## A burning road flare lying on the ground: hot core, a small light, a lazy smoke trail you can
## pick out over the rooftops. red = closed / danger, green = go here.
static func flare(col: Color, smoke_h := 14.0) -> Node3D:
	var root := Node3D.new()
	root.name = "Flare"
	var stick := node(_mesh("flare_stick/" + col.to_html(), func(mb: CarParts.MB) -> void:
		_GA.tube(mb, mat(col.darkened(0.35), 0.8), Vector3(-0.14, 0.03, 0), Vector3(0.14, 0.03, 0), 0.025, 0.025, 6)), "Stick", false)
	root.add_child(stick)
	var core := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.06
	sm.height = 0.12
	sm.radial_segments = 6
	sm.rings = 3
	core.mesh = sm
	core.material_override = Effects.glow(col.lightened(0.5))
	core.position = Vector3(0.16, 0.04, 0)
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(core)
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = 1.6
	l.omni_range = 6.0
	l.position = Vector3(0.16, 0.3, 0)
	l.distance_fade_enabled = true
	l.distance_fade_begin = 70.0
	l.distance_fade_length = 30.0
	root.add_child(l)
	root.add_child(smoke_plume(col.lerp(Color(0.85, 0.85, 0.82), 0.55), smoke_h, 0.9))
	return root


## A slow column of smoke `h` metres high: the long-range "it's over there" mark that replaces
## the old 30 m light beam (Markers in the world, not on it).
static func smoke_plume(col: Color, h := 16.0, width := 1.2) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Plume"
	p.amount = 18
	p.lifetime = 5.5
	p.preprocess = 5.5
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 8.0
	p.gravity = Vector3(0.35, 0.0, 0.1)        # a sea breeze leans it
	p.initial_velocity_min = h / 5.5 * 0.8
	p.initial_velocity_max = h / 5.5 * 1.1
	p.scale_amount_min = width
	p.scale_amount_max = width * 1.4
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.4))
	curve.add_point(Vector2(1.0, 2.6))
	p.scale_amount_curve = curve
	var grad := Gradient.new()
	grad.set_color(0, Color(col, 0.55))
	grad.set_color(1, Color(col, 0.0))
	p.color_ramp = grad
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_texture = puff_texture()
	m.disable_fog = false
	q.material = m
	p.mesh = q
	p.visibility_aabb = AABB(Vector3(-6, -1, -6), Vector3(12, h + 8, 12))
	return p


static var _puff: Texture2D
## Soft round puff with a little lumpy edge (64 px, made once).
static func puff_texture() -> Texture2D:
	if _puff:
		return _puff
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.09
	for y in n:
		for x in n:
			var d := Vector2(x - n * 0.5 + 0.5, y - n * 0.5 + 0.5).length() / (n * 0.5)
			var lump := noise.get_noise_2d(x, y) * 0.35
			var a := clampf(1.0 - smoothstep(0.35, 1.0, d + lump * 0.5), 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a))
	_puff = ImageTexture.create_from_image(img)
	return _puff
