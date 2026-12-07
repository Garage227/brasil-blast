extends Node3D
## ART DIRECTION SAMPLE, not game content: one block of Avenida Atlântica, 1974, built to the
## proposed asset direction so Daniel can judge it before anything is made for real:
##   small hand-painted textures (64 px, nearest) on modular buildings, the wave-pattern
##   calçadão, period signage and kiosks, Pão de Açúcar and the Cristo on the horizon at their
##   bearings, and the existing cars parked and driving through it.
## tools/art_samples.gd renders it from three angles in each candidate look.

var tod := "dusk"
var cams: Array[Transform3D] = []
var cam: Camera3D
var _rng := RandomNumberGenerator.new()
const TEX := 64


func _ready() -> void:
	_rng.seed = 1974
	_environment()
	_ground()
	for i in 9:
		_block(-150.0 + i * 34.0)
	_beach()
	_landmarks()
	_cars()
	cam = Camera3D.new()
	cam.fov = 62.0
	cam.far = 4000.0
	add_child(cam)
	cam.current = true
	cams = [
		Transform3D(Basis.looking_at(Vector3(0.25, -0.03, -1).normalized()), Vector3(2.0, 2.1, 60.0)),
		Transform3D(Basis.looking_at(Vector3(-0.85, 0.06, -0.5).normalized()), Vector3(14.5, 1.0, 10.0)),
		Transform3D(Basis.looking_at(Vector3(0.45, -0.32, -1).normalized()), Vector3(-6.0, 26.0, 95.0)),
	]
	show_angle(0)


func show_angle(i: int) -> void:
	cam.global_transform = cams[i % cams.size()]


func _environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = ProceduralSkyMaterial.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 200.0
	add_child(sun)
	Atmosphere.apply(env, sun, tod)
	env.fog_density *= 0.45


# ---------------------------------------------------------------- textures (64 px, painted in code)

func _img() -> Image:
	return Image.create(TEX, TEX, false, Image.FORMAT_RGBA8)


func _tex(img: Image) -> ImageTexture:
	return ImageTexture.create_from_image(img)


## One bay of a modernist block: wall, a window with frame and curtains, a balcony slab and rail.
func _facade_tex(wall: Color, glass: Color, lit: bool) -> ImageTexture:
	var im := _img()
	for y in TEX:
		for x in TEX:
			var c := wall
			# Plaster: soft blotches and a darker band at the floor slab.
			c = c.darkened(0.04 * float((x * 7 + y * 13) % 5) / 4.0)
			if y >= 58:
				c = wall.darkened(0.25)
			# Window
			if x >= 10 and x < 54 and y >= 10 and y < 44:
				c = glass
				if lit:
					c = Color(1.0, 0.78, 0.45).lerp(glass, 0.25 if (x + y) % 9 else 0.5)
				if x == 31 or x == 32 or y == 26:
					c = wall.lightened(0.35)          # mullions
				elif y < 18 and not lit:
					c = Color(0.85, 0.80, 0.65)       # curtain
			if (x == 9 or x == 54) and y >= 9 and y < 45:
				c = wall.lightened(0.4)
			# Balcony slab and rail
			if y >= 46 and y < 50:
				c = Color(0.88, 0.86, 0.80)
			if y >= 50 and y < 58 and (x % 6 == 0 or y == 50):
				c = Color(0.25, 0.25, 0.25)
			im.set_pixel(x, y, c)
	return _tex(im)


## Ground floor: a shopfront with an awning stripe and a glass door.
func _shop_tex(awning: Color) -> ImageTexture:
	var im := _img()
	for y in TEX:
		for x in TEX:
			var c := Color(0.82, 0.80, 0.74)
			if y < 14:
				c = awning if (x / 8) % 2 == 0 else Color(0.95, 0.93, 0.88)
			elif y < 18:
				c = awning.darkened(0.35)
			elif x >= 6 and x < 58 and y >= 22 and y < 60:
				c = Color(0.20, 0.28, 0.30).lerp(Color(0.95, 0.75, 0.40), 0.25 if y > 40 else 0.0)
				if x == 32 or x == 33:
					c = Color(0.6, 0.6, 0.58)
			im.set_pixel(x, y, c)
	return _tex(im)


## The calçadão: black and white waves running along the beach.
func _waves_tex() -> ImageTexture:
	var im := _img()
	for y in TEX:
		for x in TEX:
			var w := sin(float(x) / TEX * TAU) * 9.0
			var band := int(floor((float(y) + w) / 16.0)) % 2
			var c := Color(0.92, 0.90, 0.84) if band == 0 else Color(0.12, 0.12, 0.13)
			if (x * 31 + y * 17) % 23 == 0:
				c = c.darkened(0.15)             # stones
			im.set_pixel(x, y, c)
	return _tex(im)


func _asphalt_tex() -> ImageTexture:
	var im := _img()
	for y in TEX:
		for x in TEX:
			var n := float((x * 73 + y * 151 + (x * y) % 7) % 11) / 10.0
			var c := Color(0.20, 0.20, 0.22).lightened(n * 0.08)
			if (x / 16 + y / 16) % 5 == 0 and n > 0.6:
				c = c.darkened(0.2)              # patches
			im.set_pixel(x, y, c)
	return _tex(im)


func _sand_tex() -> ImageTexture:
	var im := _img()
	for y in TEX:
		for x in TEX:
			var n := float((x * 37 + y * 91) % 13) / 12.0
			im.set_pixel(x, y, Color(0.93, 0.84, 0.64).darkened(n * 0.08))
	return _tex(im)


func _mat(t: Texture2D, metres := Vector2(3.2, 3.2), tint := Color.WHITE, emission := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://render/retro_tex.gdshader")
	m.set_shader_parameter("tex", t)
	m.set_shader_parameter("metres", metres)
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("emission_strength", emission)
	return m


func _box(pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi


# ---------------------------------------------------------------- the block

## Road runs along -Z. x < -7: buildings side; x > 7: calçadão, sand, sea.
func _ground() -> void:
	_box(Vector3(0, -0.05, -100), Vector3(16, 0.1, 600), _mat(_asphalt_tex(), Vector2(6, 6)))
	for side in [-1.0, 1.0]:
		for z in range(-390, 200, 6):
			_box(Vector3(side * 0.12, 0.01, z), Vector3(0.15, 0.02, 3.0), RetroMaterials.solid(Color(0.95, 0.85, 0.3)))
	_box(Vector3(-11.5, 0.08, -100), Vector3(7, 0.16, 600), _mat(_waves_tex(), Vector2(4, 4), Color(1.0, 0.93, 0.8)))
	_box(Vector3(12.5, 0.08, -100), Vector3(9, 0.16, 600), _mat(_waves_tex(), Vector2(3.5, 3.5), Color(1.0, 0.93, 0.8)))
	for side in [-8.05, 8.05]:
		_box(Vector3(side, 0.09, -100), Vector3(0.3, 0.18, 600), RetroMaterials.solid(Color(0.75, 0.74, 0.70)))


func _block(z: float) -> void:
	var walls := [Color(0.94, 0.90, 0.78), Color(0.80, 0.86, 0.88), Color(0.95, 0.78, 0.62), Color(0.88, 0.88, 0.84), Color(0.92, 0.84, 0.55)]
	var wall: Color = walls[_rng.randi() % walls.size()]
	var floors := _rng.randi_range(8, 12)
	var w := 30.0
	var h := floors * 3.2
	var lit := tod != "noon"
	var fac := _mat(_facade_tex(wall, Color(0.22, 0.32, 0.38), false), Vector2(3.2, 3.2))
	var fac_lit := _mat(_facade_tex(wall, Color(0.22, 0.32, 0.38), true), Vector2(3.2, 3.2), Color.WHITE, 0.6)
	# Tower on pilotis-like ground floor of shops.
	_box(Vector3(-19.0, 4.8 + h * 0.5, z), Vector3(14, h, w), fac)
	if lit:
		# A few lit flats: thin emissive slabs just proud of the facade.
		for k in 6:
			var fy := 4.8 + 1.6 + 3.2 * _rng.randi_range(0, floors - 1)
			var fz := z - w * 0.5 + 1.6 + 3.2 * _rng.randi_range(0, 8)
			_box(Vector3(-11.98, fy, fz), Vector3(0.05, 3.2, 3.2), fac_lit)
	var awn: Color = [Color(0.85, 0.2, 0.15), Color(0.15, 0.45, 0.3), Color(0.2, 0.35, 0.7), Color(0.95, 0.6, 0.1)][_rng.randi() % 4]
	_box(Vector3(-17.0, 2.4, z), Vector3(10, 4.8, w), _mat(_shop_tex(awn), Vector2(4.8, 4.8)))
	# Roof: water tank and a period sign.
	_box(Vector3(-20.0, 4.8 + h + 1.2, z + 6.0), Vector3(3, 2.4, 3), RetroMaterials.solid(Color(0.55, 0.55, 0.52)))
	if _rng.randf() < 0.5:
		var sign_col: Color = [Color(1.0, 0.3, 0.2), Color(0.3, 0.9, 1.0), Color(1.0, 0.85, 0.3)][_rng.randi() % 3]
		_box(Vector3(-12.4, 4.8 + h + 1.8, z), Vector3(0.3, 2.2, 12.0), RetroMaterials.solid(sign_col, 1.4 if lit else 0.0))
	# Pavement life: a tree, a phone hood, a bench.
	_box(Vector3(-9.2, 1.4, z + 8.0), Vector3(0.12, 2.8, 0.12), RetroMaterials.solid(Color(0.2, 0.2, 0.2)))
	_box(Vector3(-9.2, 2.9, z + 8.0), Vector3(0.7, 0.6, 0.7), RetroMaterials.solid(Color(0.95, 0.5, 0.1)))


func _beach() -> void:
	_box(Vector3(60, -0.08, -100), Vector3(86, 0.2, 600), _mat(_sand_tex(), Vector2(5, 5), Color(1.2, 0.98, 0.72)))
	var sea := _box(Vector3(260, -0.5, -100), Vector3(320, 0.2, 1400), RetroMaterials.solid(Color(0.10, 0.32, 0.42)))
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 8:
		var z := -280.0 + i * 55.0 + _rng.randf_range(-8, 8)
		_palm(Vector3(18.5, 0, z))
		if i % 3 == 0:
			_kiosk(Vector3(24.0, 0, z + 20.0))
		# Beach umbrellas
		for k in 3:
			var p := Vector3(_rng.randf_range(32, 70), 0, z + _rng.randf_range(-20, 20))
			_box(p + Vector3.UP * 1.1, Vector3(0.06, 2.2, 0.06), RetroMaterials.solid(Color(0.9, 0.9, 0.9)))
			var c: Color = [Color(0.95, 0.3, 0.2), Color(0.2, 0.5, 0.9), Color(1.0, 0.8, 0.2)][k]
			var u := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.05
			cm.bottom_radius = 1.4
			cm.height = 0.5
			cm.radial_segments = 8
			u.mesh = cm
			u.material_override = RetroMaterials.solid(c)
			u.position = p + Vector3.UP * 2.3
			add_child(u)


func _palm(p: Vector3) -> void:
	var h := _rng.randf_range(7.0, 10.0)
	var lean := Basis(Vector3(0, 0, 1), _rng.randf_range(-0.15, 0.05))
	var trunk := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.16
	tm.bottom_radius = 0.24
	tm.height = h
	tm.radial_segments = 6
	trunk.mesh = tm
	trunk.material_override = RetroMaterials.solid(Color(0.52, 0.42, 0.30))
	trunk.transform = Transform3D(lean, p + lean * Vector3.UP * h * 0.5)
	add_child(trunk)
	var top := p + lean * Vector3.UP * h
	for k in 7:
		var yaw := TAU * k / 7.0 + _rng.randf() * 0.4
		var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -0.5)
		_box(top + b * Vector3(0, 0, -1.8), Vector3(0.7, 0.06, 3.8), RetroMaterials.solid(Color(0.20, 0.50, 0.18).lightened(_rng.randf() * 0.12))).basis = b


func _kiosk(p: Vector3) -> void:
	_box(p + Vector3.UP * 1.2, Vector3(3, 2.4, 3), RetroMaterials.solid(Color(0.95, 0.93, 0.86)))
	_box(p + Vector3.UP * 2.6, Vector3(4.2, 0.4, 4.2), RetroMaterials.solid(Color(0.15, 0.45, 0.3)))
	_box(p + Vector3(0, 3.1, 0), Vector3(2.0, 0.6, 0.15), RetroMaterials.solid(Color(1.0, 0.85, 0.2), 0.8))


## Pão de Açúcar at the north end of the beach, the Cristo on its peak inland. Low-poly
## silhouettes; fog does the rest.
func _landmarks() -> void:
	var rock := RetroMaterials.solid(Color(0.34, 0.36, 0.32))
	var green := RetroMaterials.solid(Color(0.22, 0.34, 0.20))
	_hump(Vector3(380, 0, -1500), 140.0, 395.0, rock)       # Pão de Açúcar
	_hump(Vector3(250, 0, -1380), 110.0, 220.0, green)      # Urca
	_hump(Vector3(-900, 0, -1700), 260.0, 700.0, green)     # Corcovado
	var top := Vector3(-900, 700, -1700)
	_box(top + Vector3.UP * 18, Vector3(7, 36, 7), RetroMaterials.solid(Color(0.92, 0.92, 0.88)))
	_box(top + Vector3.UP * 30, Vector3(34, 5, 5), RetroMaterials.solid(Color(0.92, 0.92, 0.88)))
	# Cable car line between the two hills.
	var a := Vector3(250, 220, -1380)
	var b := Vector3(380, 395, -1500)
	var mid := (a + b) * 0.5
	var line := _box(mid, Vector3(0.6, 0.6, a.distance_to(b)), RetroMaterials.solid(Color(0.15, 0.15, 0.15)))
	line.look_at(b, Vector3.UP)


func _hump(p: Vector3, r: float, h: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = h * 2.0
	sm.radial_segments = 9
	sm.rings = 6
	mi.mesh = sm
	mi.material_override = mat
	mi.position = p
	mi.scale = Vector3(1.0, 1.0, 0.8)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _cars() -> void:
	var specs := [["hero", Color(0.86, 0.40, 0.07), Vector3(-2.0, 0, 50.0), 0.0],
		["sedan", Color(0.58, 0.12, 0.10), Vector3(2.0, 0, 20.0), 0.0],
		["beetle", Color(0.16, 0.32, 0.68), Vector3(-5.5, 0, -10.0), 0.0],
		["wagon", Color(0.82, 0.75, 0.55), Vector3(5.6, 0, -40.0), PI],
		["cab", Color(0.95, 0.78, 0.15), Vector3(-6.3, 0, -70.0), 0.0]]
	for s in specs:
		var kind: String = s[0]
		var car := CarArt.display("coupe" if kind == "hero" else kind, s[1])
		car.position = s[2]
		car.rotation.y = s[3]
		add_child(car)
