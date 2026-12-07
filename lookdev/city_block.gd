extends Node3D
## LOOK-DEV SAMPLE, not game content: one block of Avenida Atlântica, Copacabana, 1974, built
## to the proposed "Kodachrome" world direction. Detail comes from silhouette (balconies,
## slab edges, pilotis, marquees, brise-soleil fins, rooftop clutter, signs) and from small
## painted textures with per-pixel glow for lit flats and neon, the way late-90s games got
## their richness from hand-painted texture pages on modest geometry.
## Layout (x across, z along the avenue): buildings face +x at x = -24; building-side
## mosaic pavement, two lanes, the planted median, two lanes, the wave calçadão, sand, sea.

const SHADER := preload("res://art/world_tex.gdshader")
const FLOOR_H := 3.0
const GROUND_H := 4.5
const FRONT := -24.0

var tod := "dusk"
var env: Environment
var sun: DirectionalLight3D
var cam: Camera3D
var rng := RandomNumberGenerator.new()
var glow_mats: Array[ShaderMaterial] = []
var lamps: Array[OmniLight3D] = []
var cars: Array[Node3D] = []


func _ready() -> void:
	rng.seed = 1974
	_environment()
	_ground()
	var z := -170.0
	var kinds := ["balcony", "brise", "balcony", "deco", "balcony", "brise", "balcony", "balcony", "deco", "balcony"]
	var i := 0
	while z < 170.0:
		var bays := rng.randi_range(5, 8)
		var w := bays * 3.2
		_building(kinds[i % kinds.size()], z + w * 0.5, bays, rng.randi_range(9, 13), i)
		z += w + 0.3
		i += 1
	_street_furniture()
	_beach()
	_backdrop()
	_cars()
	cam = Camera3D.new()
	cam.far = 3000.0
	add_child(cam)
	cam.current = true
	set_tod(tod)


# ---------------------------------------------------------------- materials

func mat(t: Texture2D, repeat := Vector2.ONE, tint := Color.WHITE) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("tex", t)
	m.set_shader_parameter("repeat", repeat)
	m.set_shader_parameter("tint", tint)
	glow_mats.append(m)
	return m


func wmat(t: Texture2D, metres := Vector2(3, 3), tint := Color.WHITE) -> ShaderMaterial:
	var m := mat(t, Vector2.ONE, tint)
	m.set_shader_parameter("world_map", true)
	m.set_shader_parameter("metres", metres)
	return m


var _flat := {}


func flat(c: Color, glowing := false) -> ShaderMaterial:
	var key := c.to_html() + str(glowing)
	if not _flat.has(key):
		var pp := PixelPaint.new(2, 2, c, 0.25 if glowing else 1.0)
		_flat[key] = mat(pp.texture())
	return _flat[key]


func box(pos: Vector3, size: Vector3, m: Material, rot_y := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	mi.rotation.y = rot_y
	add_child(mi)
	return mi


## A textured panel facing +x (u runs along -z to +z, v top to bottom).
func panel_x(centre: Vector3, w: float, h: float, m: Material, facing := 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(w, h)
	mi.mesh = qm
	mi.material_override = m
	mi.position = centre
	mi.rotation.y = PI * 0.5 * facing
	add_child(mi)
	return mi


func mesh_at(m: Mesh, pos: Vector3, mt: Material, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mt
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	add_child(mi)
	return mi


# ---------------------------------------------------------------- textures

const WALLS := [Color(0.93, 0.89, 0.78), Color(0.78, 0.86, 0.86), Color(0.94, 0.80, 0.64), Color(0.88, 0.88, 0.84),
	Color(0.93, 0.85, 0.58), Color(0.80, 0.80, 0.88), Color(0.95, 0.72, 0.62)]
const SHUTTERS := [Color(0.92, 0.92, 0.88), Color(0.30, 0.45, 0.32), Color(0.45, 0.30, 0.20), Color(0.35, 0.45, 0.62), Color(0.80, 0.62, 0.30)]


## The recessed wall behind the balconies, one 32 px tile per bay and floor, every window
## different: venetian shutters at different heights, curtains, air-conditioner boxes, plants,
## washing, a few lit flats (alpha 0.25 glows at dusk and night).
func facade_tex(bays: int, floors: int, wall: Color, lit_chance: float) -> ImageTexture:
	var pp := PixelPaint.new(bays * 32, floors * 32, wall, 1.0, rng.randi())
	for f in floors:
		for b in bays:
			var x0 := b * 32
			var y0 := f * 32
			pp.hline(x0, x0 + 31, y0, wall.darkened(0.35))                 # slab soffit shadow
			pp.hline(x0, x0 + 31, y0 + 1, wall.darkened(0.18))
			var lit := rng.randf() < lit_chance
			var glass := Color(1.0, 0.78, 0.45) if lit else Color(0.16, 0.19, 0.22)
			var gid := 0.25 if lit else 1.0
			# Window opening with a frame, glass, then a shutter pulled down partway.
			pp.rect(x0 + 4, y0 + 6, x0 + 27, y0 + 25, wall.darkened(0.45))
			pp.rect(x0 + 5, y0 + 7, x0 + 26, y0 + 24, glass, gid)
			if lit and rng.randf() < 0.5:
				pp.rect(x0 + 5, y0 + 7, x0 + 9, y0 + 24, Color(0.85, 0.45, 0.30), 0.25)      # curtain
			elif not lit and rng.randf() < 0.4:
				pp.rect(x0 + 5, y0 + 7, x0 + 12, y0 + 24, Color(0.75, 0.72, 0.62))           # net curtain
			var sh: Color = SHUTTERS[rng.randi() % SHUTTERS.size()]
			var drop := rng.randi_range(0, 17)
			for y in range(y0 + 7, y0 + 7 + drop):
				pp.hline(x0 + 5, x0 + 26, y, sh if (y - y0) % 2 == 0 else sh.darkened(0.25))
			pp.vline(x0 + 15, y0 + 7, y0 + 24, wall.darkened(0.45))           # mullion
			# Balcony door half of the bay sometimes stands open: dark interior.
			if rng.randf() < 0.25:
				pp.rect(x0 + 18, y0 + 9, x0 + 26, y0 + 31, Color(0.08, 0.07, 0.07) if not lit else Color(0.95, 0.65, 0.35), 0.25 if lit else 1.0)
			if rng.randf() < 0.30:                                               # air-conditioner box
				var ax := x0 + rng.randi_range(6, 18)
				pp.rect(ax, y0 + 24, ax + 7, y0 + 29, Color(0.72, 0.72, 0.68))
				for k in 3:
					pp.hline(ax + 1, ax + 6, y0 + 25 + k * 2, Color(0.35, 0.35, 0.33))
			if rng.randf() < 0.15:                                               # plant pots
				for k in 3:
					pp.rect(x0 + 6 + k * 4, y0 + 26, x0 + 8 + k * 4, y0 + 29, Color(0.65, 0.30, 0.18))
					pp.rect(x0 + 5 + k * 4, y0 + 22, x0 + 9 + k * 4, y0 + 26, Color(0.22, 0.45, 0.20))
			if rng.randf() < 0.12:                                               # washing on a line
				pp.hline(x0 + 3, x0 + 28, y0 + 10, Color(0.3, 0.3, 0.3))
				for k in 4:
					var cc: Color = [Color(0.9, 0.9, 0.9), Color(0.8, 0.2, 0.2), Color(0.2, 0.4, 0.8), Color(0.95, 0.8, 0.2)][k]
					pp.rect(x0 + 5 + k * 6, y0 + 11, x0 + 8 + k * 6, y0 + 15, cc)
	# Weathering: streaks under the slab edges and a darker band toward the street.
	for x in pp.w():
		if rng.randf() < 0.07:
			var y := rng.randi_range(0, pp.h() - 1)
			for k in rng.randi_range(3, 10):
				if y + k < pp.h() and absf(pp.get_id(x, y + k) - 1.0) < 0.05:
					var c := pp.img.get_pixel(x, y + k)
					pp.px(x, y + k, c.darkened(0.12))
	return pp.texture()


## Pastilhas: small glazed mosaic tiles on piers and columns.
func tile_tex(base: Color) -> ImageTexture:
	var pp := PixelPaint.new(16, 16, base.darkened(0.3), 1.0, rng.randi())
	for y in range(0, 16, 2):
		for x in range(0, 16, 2):
			var c := base.lightened(rng.randf_range(-0.12, 0.14))
			pp.px(x, y, c)
	return pp.texture()


## Balcony parapet: tiled lower half, painted railing bars with the sky-lit wall behind.
func parapet_tex(wall: Color, kind: int) -> ImageTexture:
	var pp := PixelPaint.new(32, 12, wall, 1.0, rng.randi())
	match kind:
		0:
			for x in range(0, 32, 3):
				pp.vline(x, 0, 11, Color(0.12, 0.12, 0.12))
			pp.hline(0, 31, 0, Color(0.15, 0.15, 0.15))
			pp.hline(0, 31, 11, wall.darkened(0.3))
		1:
			for y in 12:
				for x in 32:
					if (x + y) % 4 == 0:
						pp.px(x, y, wall.darkened(0.25))
		_:
			pp.rect(0, 6, 31, 11, wall.lightened(0.08))
			for x in range(0, 32, 4):
				pp.rect(x + 1, 1, x + 2, 5, Color(0.10, 0.10, 0.10))
	return pp.texture()


func cobogo_tex(c: Color) -> ImageTexture:
	var pp := PixelPaint.new(16, 16, c, 1.0)
	for y in range(0, 16, 8):
		for x in range(0, 16, 8):
			pp.disc(x + 4.0, y + 4.0, 2.6, Color(0.12, 0.11, 0.10))
			pp.rect(x + 3, y + 3, x + 4, y + 4, c.darkened(0.2))
	return pp.texture()


const SHOPS := ["FARMÁCIA", "LANCHES", "CHOPP", "BOUTIQUE", "LOTERIA", "SAPATOS", "PADARIA", "BAR", "RELÓGIOS", "DISCOS", "ÓTICA", "SORVETES"]


## Ground-floor shop strip: glass fronts, doors, roll shutters, signs over each shop.
func shops_tex(bays: int, lit: bool) -> ImageTexture:
	var pp := PixelPaint.new(bays * 32, 32, Color(0.25, 0.24, 0.22), 1.0, rng.randi())
	var x := 0
	while x < bays * 32:
		var sw := rng.randi_range(2, 3) * 16
		var sign_c: Color = [Color(0.85, 0.20, 0.15), Color(0.15, 0.45, 0.30), Color(0.95, 0.75, 0.15), Color(0.20, 0.35, 0.70), Color(0.95, 0.95, 0.90)][rng.randi() % 5]
		pp.rect(x + 1, 2, x + sw - 2, 9, sign_c, 0.25 if lit else 1.0)
		var name: String = SHOPS[rng.randi() % SHOPS.size()]
		if PixelPaint.text_width(name) < sw - 4:
			pp.text(x + (sw - PixelPaint.text_width(name)) / 2, 3, name, Color(0.05, 0.05, 0.05) if sign_c.v > 0.7 else Color(1, 1, 0.92), 1, 0.25 if lit else 1.0)
		if rng.randf() < 0.25:
			for y in range(11, 31):
				pp.hline(x + 1, x + sw - 2, y, Color(0.55, 0.55, 0.52) if y % 2 == 0 else Color(0.40, 0.40, 0.38))
		else:
			var win := Color(1.0, 0.85, 0.55) if lit else Color(0.20, 0.24, 0.27)
			pp.rect(x + 2, 12, x + sw - 3, 30, win, 0.25 if lit else 1.0)
			for k in rng.randi_range(2, 6):                                       # goods in the window
				var gx := x + rng.randi_range(3, sw - 6)
				pp.rect(gx, rng.randi_range(20, 26), gx + 2, 29, Color.from_hsv(rng.randf(), 0.6, 0.8))
			pp.rect(x + sw / 2 - 3, 14, x + sw / 2 + 3, 31, Color(0.12, 0.10, 0.08))
		pp.vline(x, 0, 31, Color(0.55, 0.52, 0.48))
		x += sw
	return pp.texture()


## Burle Marx's 1970 abstract mosaic on the building-side pavement and median: interlocking
## black, white and brick-red fields in Portuguese stone.
func mosaic_tex() -> ImageTexture:
	var s := 96
	var pp := PixelPaint.new(s, s, Color(0.90, 0.88, 0.82), 1.0, 1970)
	var noise := FastNoiseLite.new()
	noise.seed = 70
	noise.frequency = 0.045
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
	for y in s:
		for x in s:
			var v := noise.get_noise_2d(x, y)
			var c := Color(0.90, 0.88, 0.82)
			if v > 0.05:
				c = Color(0.10, 0.10, 0.11)
			elif v < -0.45:
				c = Color(0.62, 0.24, 0.16)
			if (x * 7 + y * 13) % 5 == 0:
				c = c.darkened(0.12)
			pp.px(x, y, c)
	return pp.texture()


func waves_tex() -> ImageTexture:
	var pp := PixelPaint.new(64, 64, Color(0.92, 0.90, 0.84), 1.0, 5)
	for y in 64:
		for x in 64:
			var w := sin(float(y) / 64.0 * TAU) * 8.0
			var band := int(floor((float(x) + w) / 16.0)) % 2
			var c := Color(0.92, 0.90, 0.84) if band == 0 else Color(0.11, 0.11, 0.12)
			if (x * 31 + y * 17) % 19 == 0:
				c = c.darkened(0.15)
			pp.px(x, y, c)
	return pp.texture()


func asphalt_tex() -> ImageTexture:
	var pp := PixelPaint.new(64, 64, Color(0.21, 0.20, 0.21), 1.0, 9)
	for y in 64:
		for x in 64:
			var n := float((x * 73 + y * 151 + (x * y) % 7) % 11) / 10.0
			var c := Color(0.21, 0.20, 0.21).lightened(n * 0.07)
			if (x / 16 + y / 16) % 7 == 0 and n > 0.5:
				c = c.darkened(0.15)
			pp.px(x, y, c)
	for k in 3:                                                                   # oil drips
		pp.disc(rng.randf_range(8, 56), rng.randf_range(8, 56), 2.5, Color(0.13, 0.12, 0.13))
	return pp.texture()


func sand_tex() -> ImageTexture:
	var pp := PixelPaint.new(64, 64, Color(0.95, 0.85, 0.64), 1.0, 11)
	for y in 64:
		for x in 64:
			var n := float((x * 37 + y * 91 + x * y) % 13) / 12.0
			pp.px(x, y, Color(0.95, 0.85, 0.64).darkened(n * 0.10))
	return pp.texture()


func sea_tex() -> ImageTexture:
	var pp := PixelPaint.new(64, 64, Color(0.12, 0.36, 0.44), 1.0, 12)
	for y in 64:
		for x in 64:
			var w := sin(float(x) / 64.0 * TAU * 2.0 + float(y) * 0.6)
			var c := Color(0.12, 0.36, 0.44).lightened(0.06 * w)
			if w > 0.93 and (x + y) % 3 == 0:
				c = Color(0.80, 0.88, 0.88)
			pp.px(x, y, c)
	return pp.texture()


func leaves_tex(base: Color) -> ImageTexture:
	var pp := PixelPaint.new(16, 16, base, 1.0, rng.randi())
	for k in 40:
		pp.px(rng.randi_range(0, 15), rng.randi_range(0, 15), base.lightened(rng.randf_range(0.05, 0.25)))
	for k in 30:
		pp.px(rng.randi_range(0, 15), rng.randi_range(0, 15), base.darkened(rng.randf_range(0.2, 0.45)))
	return pp.texture()


## A neon / painted sign: text on a panel; neon letters glow.
func sign_tex(text: String, bg: Color, fg: Color, neon: bool, scale := 1) -> ImageTexture:
	var tw := PixelPaint.text_width(text, scale)
	var pp := PixelPaint.new(tw + 6 * scale, 5 * scale + 6, bg, 1.0)
	pp.rect(0, 0, pp.w() - 1, 0, bg.darkened(0.4))
	pp.rect(0, pp.h() - 1, pp.w() - 1, pp.h() - 1, bg.darkened(0.4))
	pp.text(3 * scale, 3, text, fg, scale, 0.25 if neon else 1.0)
	return pp.texture()


# ---------------------------------------------------------------- buildings

func _building(kind: String, zc: float, bays: int, floors: int, idx: int) -> void:
	var w := bays * 3.2
	var depth := 16.0
	var wall: Color = WALLS[rng.randi() % WALLS.size()]
	var top_y := GROUND_H + floors * FLOOR_H
	var back_x := FRONT - depth
	var lit := 0.22 if idx % 3 else 0.32
	var body_m := wmat(tile_tex(wall.darkened(0.05)), Vector2(2.0, 2.0))
	# Main mass (behind the facade plane) and the plain side walls ("empenas").
	box(Vector3(back_x + depth * 0.5 - 0.7, GROUND_H + floors * FLOOR_H * 0.5, zc), Vector3(depth - 1.4, floors * FLOOR_H, w - 0.05), flat(wall.darkened(0.08)))
	box(Vector3(back_x + (depth - 2.7) * 0.5, GROUND_H * 0.5, zc), Vector3(depth - 2.7, GROUND_H, w - 0.05), flat(Color(0.22, 0.21, 0.20)))
	match kind:
		"balcony":
			var face_x := FRONT - 1.35
			panel_x(Vector3(face_x, GROUND_H + floors * FLOOR_H * 0.5, zc), w, floors * FLOOR_H, mat(facade_tex(bays, floors, wall, lit), Vector2.ONE))
			var par := mat(parapet_tex(wall, idx % 3), Vector2(bays, 1))
			var slab_m := flat(wall.lightened(0.06))
			for f in floors + 1:
				var y := GROUND_H + f * FLOOR_H
				box(Vector3(FRONT - 0.65, y - 0.11, zc), Vector3(1.35, 0.22, w), slab_m)
				if f < floors:
					var p := box(Vector3(FRONT - 0.03, y + 0.55, zc), Vector3(0.10, 0.95, w), par)
					p.rotation.y = 0.0
			# Piers every two bays, clad in pastilhas.
			var pier_m := wmat(tile_tex([Color(0.35, 0.55, 0.65), Color(0.30, 0.50, 0.40), Color(0.80, 0.70, 0.50)][idx % 3]), Vector2(0.8, 0.8))
			for b in range(0, bays + 1, 2):
				box(Vector3(FRONT - 0.6, GROUND_H + floors * FLOOR_H * 0.5, zc - w * 0.5 + b * 3.2), Vector3(1.3, floors * FLOOR_H, 0.35), pier_m)
		"brise":
			box(Vector3(FRONT - 1.2, GROUND_H + floors * FLOOR_H * 0.5, zc), Vector3(0.4, floors * FLOOR_H, w - 0.05), flat(wall.darkened(0.08)))
			var face_x2 := FRONT - 0.98
			panel_x(Vector3(face_x2, GROUND_H + floors * FLOOR_H * 0.5, zc), w, floors * FLOOR_H, mat(facade_tex(bays, floors, wall.lightened(0.05), lit), Vector2.ONE))
			var fin_c: Color = [Color(0.85, 0.45, 0.20), Color(0.92, 0.92, 0.88), Color(0.30, 0.55, 0.62)][idx % 3]
			var fin_m := flat(fin_c)
			var n := int(w / 1.0)
			for k in n + 1:
				box(Vector3(FRONT - 0.45, GROUND_H + floors * FLOOR_H * 0.5, zc - w * 0.5 + k * w / n), Vector3(0.9, floors * FLOOR_H, 0.08), fin_m)
			for f in floors + 1:
				box(Vector3(FRONT - 0.45, GROUND_H + f * FLOOR_H, zc), Vector3(0.95, 0.18, w), flat(wall))
			# A cobogó stair tower at one end.
			box(Vector3(FRONT - 0.5, GROUND_H + floors * FLOOR_H * 0.5, zc + w * 0.5 - 1.6), Vector3(1.0, floors * FLOOR_H, 3.0), wmat(cobogo_tex(wall.lightened(0.1)), Vector2(0.8, 0.8)))
		_:
			# Older art-deco block: flush facade with horizontal bands and a rounded corner tower.
			box(Vector3(FRONT - 0.75, GROUND_H + floors * FLOOR_H * 0.5, zc), Vector3(1.3, floors * FLOOR_H, w - 0.05), flat(wall.darkened(0.08)))
			panel_x(Vector3(FRONT - 0.08, GROUND_H + floors * FLOOR_H * 0.5, zc), w, floors * FLOOR_H, mat(facade_tex(bays, floors, wall, lit), Vector2.ONE))
			for f in floors + 1:
				box(Vector3(FRONT + 0.05, GROUND_H + f * FLOOR_H - 0.05, zc), Vector3(0.25, 0.30, w), flat(wall.lightened(0.1)))
			var cyl := CylinderMesh.new()
			cyl.top_radius = 2.6
			cyl.bottom_radius = 2.6
			cyl.height = floors * FLOOR_H + 2.0
			cyl.radial_segments = 14
			mesh_at(cyl, Vector3(FRONT - 1.6, GROUND_H + floors * FLOOR_H * 0.5 + 1.0, zc + w * 0.5 - 1.2), body_m)
			for f in floors + 1:
				var c2 := CylinderMesh.new()
				c2.top_radius = 2.78
				c2.bottom_radius = 2.78
				c2.height = 0.3
				c2.radial_segments = 14
				mesh_at(c2, Vector3(FRONT - 1.6, GROUND_H + f * FLOOR_H, zc + w * 0.5 - 1.2), flat(wall.lightened(0.12)))
	# Ground floor: shops behind pilotis, a concrete marquee over the pavement.
	panel_x(Vector3(FRONT - 2.6, GROUND_H * 0.5, zc), w, GROUND_H, mat(shops_tex(bays, tod != "noon"), Vector2.ONE))
	box(Vector3(FRONT - 2.7, GROUND_H * 0.5, zc), Vector3(0.1, GROUND_H, w), flat(Color(0.2, 0.2, 0.2)))
	for b in bays + 1:
		var col := box(Vector3(FRONT - 0.4, GROUND_H * 0.5, zc - w * 0.5 + b * 3.2), Vector3(0.45, GROUND_H, 0.45), wmat(tile_tex(Color(0.20, 0.22, 0.25)), Vector2(0.8, 0.8)))
		col.visible = true
	box(Vector3(FRONT + 1.0, GROUND_H - 0.35, zc), Vector3(3.2, 0.25, w), flat(Color(0.86, 0.85, 0.80)))
	box(Vector3(FRONT + 2.6, GROUND_H - 0.35, zc), Vector3(0.06, 0.45, w), flat(Color(0.30, 0.30, 0.30)))
	# Roof clutter: parapet, water tanks, lift room, TV aerials; some carry a big sign.
	box(Vector3(FRONT - depth * 0.5, top_y + 0.5, zc), Vector3(depth, 1.0, w), flat(wall.darkened(0.15)))
	box(Vector3(FRONT - 9.0, top_y + 2.3, zc + rng.randf_range(-3, 3)), Vector3(4.5, 3.6, 4.0), flat(wall.darkened(0.25)))
	for k in rng.randi_range(1, 3):
		box(Vector3(FRONT - rng.randf_range(4, 13), top_y + 1.6, zc + rng.randf_range(-w * 0.4, w * 0.4)), Vector3(2.0, 1.6, 2.0), flat(Color(0.55, 0.55, 0.52)))
	for k in rng.randi_range(3, 7):
		var ax := FRONT - rng.randf_range(2, 14)
		var az := zc + rng.randf_range(-w * 0.45, w * 0.45)
		box(Vector3(ax, top_y + 2.2, az), Vector3(0.05, 3.4, 0.05), flat(Color(0.2, 0.2, 0.2)))
		for j in 3:
			box(Vector3(ax, top_y + 2.6 + j * 0.45, az), Vector3(0.04, 0.04, 1.2 - j * 0.3), flat(Color(0.2, 0.2, 0.2)), rng.randf_range(-0.6, 0.6))
	if idx % 3 == 1:
		var names := ["HOTEL OCEANO", "CINE ATLÂNTICO", "TV TROPICAL", "REFRESCO JATOBÁ", "CASA AZUL"]
		var t: String = names[(idx / 3) % names.size()]
		var neon_c: Color = [Color(1.0, 0.25, 0.20), Color(0.30, 0.95, 1.0), Color(1.0, 0.80, 0.25)][idx % 3]
		var st := sign_tex(t, Color(0.10, 0.10, 0.12), neon_c, true, 1)
		var sw := float(PixelPaint.text_width(t)) * 0.55 + 3.0
		panel_x(Vector3(FRONT - 1.2, top_y + 3.6, zc), sw, 2.2, mat(st))
		box(Vector3(FRONT - 1.4, top_y + 2.0, zc), Vector3(0.2, 3.0, sw * 0.7), flat(Color(0.2, 0.2, 0.2)))
	if idx == 4:
		# A painted ad on an exposed side wall, the kind that faded for decades.
		var ad := sign_tex("REFRESCO JATOBÁ", Color(0.85, 0.20, 0.15), Color(1.0, 0.95, 0.80), false, 2)
		var adm := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(10.0, 3.5)
		adm.mesh = q
		adm.material_override = mat(ad)
		adm.position = Vector3(FRONT - 8.0, top_y - 5.0, zc - w * 0.5 - 0.06)
		adm.rotation.y = PI
		add_child(adm)


# ---------------------------------------------------------------- ground and street

func _ground() -> void:
	var road := wmat(asphalt_tex(), Vector2(5, 5))
	box(Vector3(-12.5, -0.05, 0), Vector3(7.0, 0.1, 500), road)          # building-side lanes
	box(Vector3(-3.0, -0.05, 0), Vector3(7.0, 0.1, 500), road)           # beach-side lanes
	var mos := wmat(mosaic_tex(), Vector2(6, 6))
	box(Vector3(-20.0, 0.08, 0), Vector3(8.0, 0.16, 500), mos)            # building-side pavement
	box(Vector3(-7.75, 0.08, 0), Vector3(2.5, 0.16, 500), mos)            # median
	box(Vector3(4.25, 0.08, 0), Vector3(8.5, 0.16, 500), wmat(waves_tex(), Vector2(2.4, 2.4), Color(0.93, 0.88, 0.80)))
	var kerb := flat(Color(0.78, 0.76, 0.72))
	for x in [-16.0, -9.0, -6.5, 0.5]:
		box(Vector3(x, 0.09, 0), Vector3(0.25, 0.18, 500), kerb)
	var paint := flat(Color(0.95, 0.92, 0.80))
	for z in range(-240, 240, 9):
		box(Vector3(-12.5, 0.005, z), Vector3(0.14, 0.02, 4.0), paint)
		box(Vector3(-3.0, 0.005, z), Vector3(0.14, 0.02, 4.0), paint)


func _street_furniture() -> void:
	var trunk := flat(Color(0.35, 0.28, 0.22))
	var leaf_m := wmat(leaves_tex(Color(0.20, 0.38, 0.18)), Vector2(1.5, 1.5))
	var leaf_m2 := wmat(leaves_tex(Color(0.30, 0.42, 0.16)), Vector2(1.5, 1.5))
	for z in range(-160, 160, 14):
		# Amendoeiras on the building side: layered, flattened canopies.
		var tz := float(z) + rng.randf_range(-2, 2)
		box(Vector3(-17.0, 1.6, tz), Vector3(0.3, 3.2, 0.3), trunk)
		for k in 3:
			var sm := SphereMesh.new()
			sm.radius = 1.0
			sm.height = 2.0
			sm.radial_segments = 7
			sm.rings = 4
			mesh_at(sm, Vector3(-17.0 + rng.randf_range(-0.8, 0.8), 3.4 + k * 0.7, tz + rng.randf_range(-0.8, 0.8)),
				leaf_m if k % 2 == 0 else leaf_m2, Vector3(0, rng.randf(), 0), Vector3(2.4 - k * 0.5, 0.75, 2.2 - k * 0.4))
	# Median lamp posts: tall poles with twin arms.
	var pole := flat(Color(0.32, 0.34, 0.33))
	var lamp_m := flat(Color(1.0, 0.85, 0.55), true)
	for z in range(-150, 160, 32):
		box(Vector3(-7.75, 4.5, z), Vector3(0.22, 9.0, 0.22), pole)
		for sx in [-1.0, 1.0]:
			box(Vector3(-7.75 + sx * 1.5, 8.9, z), Vector3(3.0, 0.12, 0.12), pole)
			box(Vector3(-7.75 + sx * 2.9, 8.75, z), Vector3(0.7, 0.22, 0.35), lamp_m)
			var l := OmniLight3D.new()
			l.position = Vector3(-7.75 + sx * 2.9, 8.2, z)
			l.light_color = Color(1.0, 0.78, 0.45)
			l.omni_range = 14.0
			l.light_energy = 0.0
			add_child(l)
			lamps.append(l)
	# Orelhões (the 1972 public phone hood), a news-stand and a bus stop on the building side.
	for z in [-34.0, 22.0, 70.0]:
		box(Vector3(-17.8, 1.0, z), Vector3(0.12, 2.0, 0.12), pole)
		var shell := SphereMesh.new()
		shell.radius = 0.55
		shell.height = 1.1
		shell.radial_segments = 8
		shell.rings = 4
		shell.is_hemisphere = false
		mesh_at(shell, Vector3(-17.55, 2.0, z), flat(Color(0.95, 0.50, 0.10)), Vector3.ZERO, Vector3(0.9, 1.3, 1.0))
		box(Vector3(-17.3, 1.55, z), Vector3(0.12, 0.35, 0.25), flat(Color(0.15, 0.15, 0.15)))
	for z in [-8.0, 48.0]:
		var bpp := PixelPaint.new(48, 20, Color(0.18, 0.42, 0.28), 1.0, rng.randi())
		for k in 30:
			var mx := rng.randi_range(2, 42)
			var my := rng.randi_range(7, 15)
			bpp.rect(mx, my, mx + 3, my + 4, Color.from_hsv(rng.randf(), 0.65, 0.9))
		bpp.text(4, 1, "JORNAIS", Color(0.95, 0.9, 0.3))
		box(Vector3(-18.6, 1.15, z), Vector3(2.2, 2.3, 3.0), flat(Color(0.18, 0.42, 0.28)))
		panel_x(Vector3(-17.48, 1.1, z), 2.9, 1.2, mat(bpp.texture()))
		box(Vector3(-17.2, 2.35, z), Vector3(0.9, 0.08, 3.3), flat(Color(0.18, 0.42, 0.28)), 0.0)
	box(Vector3(-17.4, 1.2, 100.0), Vector3(0.1, 2.4, 3.5), flat(Color(0.25, 0.30, 0.32)))
	box(Vector3(-17.0, 2.45, 100.0), Vector3(1.4, 0.1, 3.8), flat(Color(0.25, 0.30, 0.32)))
	# Palms and benches along the calçadão.
	for z in range(-160, 160, 22):
		_palm(Vector3(6.8, 0.1, float(z) + rng.randf_range(-3, 3)))
		box(Vector3(1.6, 0.45, float(z) + 11.0), Vector3(0.6, 0.12, 2.0), flat(Color(0.82, 0.80, 0.74)))


func _palm(p: Vector3) -> void:
	var h := rng.randf_range(7.5, 10.5)
	var lean := rng.randf_range(-0.12, 0.12)
	var trunk := flat(Color(0.52, 0.44, 0.34))
	var prev := p
	for s in 4:
		var t := float(s + 1) / 4.0
		var q := p + Vector3(lean * h * t * t, h * t, lean * 0.4 * h * t * t)
		var mid := (prev + q) * 0.5
		var seg := CylinderMesh.new()
		seg.top_radius = 0.17
		seg.bottom_radius = 0.22
		seg.height = (q - prev).length()
		seg.radial_segments = 6
		var mi := mesh_at(seg, mid, trunk)
		mi.look_at_from_position(mid, q, Vector3.FORWARD)
		mi.rotate_object_local(Vector3.RIGHT, PI * 0.5)
		prev = q
	var frond := flat(Color(0.22, 0.42, 0.16))
	var frond2 := flat(Color(0.30, 0.48, 0.18))
	for k in 9:
		var a := TAU * k / 9.0 + rng.randf() * 0.3
		var dir := Vector3(cos(a), 0, sin(a))
		var p0 := prev
		for j in 3:
			var droop := 0.15 + j * 0.45
			var p1 := p0 + dir * 1.1 + Vector3.DOWN * droop * 0.6
			var mid := (p0 + p1) * 0.5
			var leaf := box(mid, Vector3(0.9 - j * 0.2, 0.04, (p1 - p0).length()), frond if k % 2 == 0 else frond2)
			leaf.look_at(p1, Vector3.UP)
			p0 = p1


func _beach() -> void:
	box(Vector3(40.0, -0.02, 0), Vector3(63.0, 0.1, 500), wmat(sand_tex(), Vector2(4, 4), Color(1.0, 0.97, 0.90)))
	var sea := box(Vector3(330.0, -0.25, 0), Vector3(520.0, 0.1, 1600), wmat(sea_tex(), Vector2(9, 9)))
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for k in 3:                                                                    # foam lines
		box(Vector3(72.0 + k * 9.0, -0.15, 0), Vector3(1.2 - k * 0.3, 0.05, 1600), flat(Color(0.88, 0.92, 0.92)))
	# Beach umbrellas and a lifeguard post.
	var stripes := [Color(0.95, 0.30, 0.20), Color(0.20, 0.50, 0.90), Color(1.0, 0.82, 0.20), Color(0.20, 0.65, 0.40)]
	for i in 40:
		var p := Vector3(rng.randf_range(14, 60), 0, rng.randf_range(-150, 150))
		box(p + Vector3.UP * 1.1, Vector3(0.06, 2.2, 0.06), flat(Color(0.9, 0.9, 0.88)))
		var cone := CylinderMesh.new()
		cone.top_radius = 0.04
		cone.bottom_radius = 1.3
		cone.height = 0.45
		cone.radial_segments = 8
		mesh_at(cone, p + Vector3.UP * 2.3, flat(stripes[i % stripes.size()]), Vector3(0, rng.randf(), rng.randf_range(-0.12, 0.12)))
		if i % 3 == 0:
			box(p + Vector3(0.8, 0.12, 0.6), Vector3(0.7, 0.08, 1.7), flat(stripes[(i + 1) % stripes.size()]))
	box(Vector3(28.0, 2.5, 12.0), Vector3(3.0, 0.3, 3.0), flat(Color(0.92, 0.92, 0.90)))
	for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		box(Vector3(28.0 + c.x * 1.3, 1.25, 12.0 + c.y * 1.3), Vector3(0.15, 2.5, 0.15), flat(Color(0.92, 0.92, 0.90)))
	box(Vector3(28.0, 3.4, 12.0), Vector3(2.2, 1.5, 2.2), flat(Color(0.92, 0.92, 0.90)))
	box(Vector3(28.0, 3.55, 12.0), Vector3(2.25, 0.55, 2.25), flat(Color(0.15, 0.20, 0.24)))
	box(Vector3(28.0, 4.25, 12.0), Vector3(2.8, 0.15, 2.8), flat(Color(0.90, 0.25, 0.15)))
	box(Vector3(28.0, 5.4, 12.0), Vector3(0.05, 2.2, 0.05), flat(Color(0.3, 0.3, 0.3)))
	box(Vector3(28.0, 6.2, 12.45), Vector3(0.03, 0.5, 0.8), flat(Color(0.95, 0.80, 0.15)))
	panel_x(Vector3(26.88, 2.95, 12.0), 2.0, 0.6, mat(sign_tex("POSTO 6", Color(0.90, 0.25, 0.15), Color(1, 1, 0.95), false)), -1.0)


func _backdrop() -> void:
	# Pão de Açúcar beyond Leme, the morro behind the blocks with its hillside houses.
	var rock := flat(Color(0.48, 0.42, 0.40))
	var green := wmat(leaves_tex(Color(0.20, 0.34, 0.18)), Vector2(8, 8))
	for spec in [[Vector3(180, 0, -620), 120.0, 260.0], [Vector3(250, 0, -560), 70.0, 120.0], [Vector3(-60, 0, -420), 140.0, 110.0]]:
		var sm := SphereMesh.new()
		sm.radius = 1.0
		sm.height = 2.0
		sm.radial_segments = 9
		sm.rings = 6
		mesh_at(sm, spec[0], rock if spec[2] > 150.0 else green, Vector3.ZERO, Vector3(spec[1] * 0.5, spec[2], spec[1] * 0.45))
	var hill := SphereMesh.new()
	hill.radius = 1.0
	hill.height = 2.0
	hill.radial_segments = 10
	hill.rings = 6
	mesh_at(hill, Vector3(-175, -15, 20), green, Vector3.ZERO, Vector3(80, 75, 260))
	for i in 420:
		var a := rng.randf_range(-0.8, 0.8)
		var b := rng.randf_range(0.25, 0.75)
		var p := Vector3(-175 + 80 * cos(b) * cos(a), -15 + 75 * sin(b), 20 + 260 * sin(a) * cos(b))
		if p.x < -128.0 or p.y < 22.0:
			continue
		var c: Color = [Color(0.85, 0.55, 0.40), Color(0.92, 0.88, 0.80), Color(0.60, 0.70, 0.80), Color(0.85, 0.75, 0.45), Color(0.70, 0.40, 0.30)][i % 5]
		box(p, Vector3(rng.randf_range(1.6, 2.6), rng.randf_range(1.8, 2.6), rng.randf_range(1.6, 2.6)), flat(c))


func _cars() -> void:
	var traffic := [
		[CarSpecs.hero_spec(), Vector3(-1.8, 0, 30.0), 0.0],
		[CarSpecs.police_spec(), Vector3(-1.8, 0, 46.0), 0.0],
		[CarSpecs.beetle_spec(Color(0.80, 0.70, 0.50)), Vector3(-4.6, 0, 8.0), 0.0],
		[CarSpecs.sedan_spec(), Vector3(-11.0, 0, 18.0), PI],
		[CarSpecs.beetle_spec(), Vector3(-14.8, 0, 38.0), PI],
		[CarSpecs.sedan_spec(Color(0.20, 0.32, 0.55), Color(0.90, 0.90, 0.86)), Vector3(-14.8, 0, -6.0), PI],
		[CarSpecs.beetle_spec(Color(0.70, 0.15, 0.10)), Vector3(-14.8, 0, 60.0), PI],
		[CarSpecs.sedan_spec(Color(0.90, 0.85, 0.70), Color(0.30, 0.25, 0.20)), Vector3(-4.6, 0, -20.0), 0.0],
	]
	for t in traffic:
		var c := LoftCar.build(t[0])
		c.position = t[1]
		c.rotation.y = t[2]
		add_child(c)
		cars.append(c)


func _environment() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = ProceduralSkyMaterial.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 220.0
	add_child(sun)


func set_tod(name: String) -> void:
	tod = name
	var p: Dictionary = Atmosphere.apply(env, sun, name)
	# Explicit ambient: the sky radiance map updates lazily in the compatibility renderer.
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = (p.sky_top as Color).lerp(p.sky_horizon, 0.5)
	env.fog_density *= 0.5
	var g := {"noon": 0.0, "dusk": 0.9, "night": 2.2}.get(name, 0.0) as float
	for m in glow_mats:
		m.set_shader_parameter("glow", g)
	for l in lamps:
		l.light_energy = 2.5 if name == "night" else (0.8 if name == "dusk" else 0.0)
	var sky: Color = p.get("sky_top", Color(0.5, 0.6, 0.8))
	var hor: Color = p.get("sky_horizon", Color(0.9, 0.85, 0.7))
	for c in cars:
		LoftCar.set_env(c, sky, hor, Color(0.12, 0.11, 0.11), 1.5 if name == "night" else 0.3)


func look(from: Vector3, at: Vector3, fov := 55.0) -> void:
	cam.fov = fov
	cam.global_transform = Transform3D(Basis.looking_at((at - from).normalized()), from)
