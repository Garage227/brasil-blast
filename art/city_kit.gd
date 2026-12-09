class_name CityKit
extends RefCounted
## The shared building kit for every district: a library of small painted textures (modern
## facades, colonial sobrados, warehouses, shop strips, asphalt, cobbles, stone paving, the
## wave and mosaic pavements, grass, sand, sea) and a builder that merges every textured
## surface into one mesh per texture, so a district stays a handful of draw calls.
## Texture alpha below 0.5 marks pixels that glow at night (lit windows, signs).

const SHADER := preload("res://art/world_tex.gdshader")
const TILE := 32

## Wall colours shared with District.FACADES, so the textures match the building boxes.
const WALLS := [Color(0.90, 0.85, 0.70), Color(0.85, 0.62, 0.35), Color(0.62, 0.74, 0.80), Color(0.80, 0.45, 0.35),
	Color(0.92, 0.92, 0.88), Color(0.70, 0.78, 0.55), Color(0.95, 0.80, 0.45),
	# Inner-city walls (look revision 2026-12-06, Cidade de Deus target): grimy cement render, dirty
	# off-white, faded ochre, bare concrete, raw brick, sooted cream. Index >= WORN_FROM paints worn:
	# heavy peeling, grime runs, grey trim, faded shutters.
	Color(0.60, 0.58, 0.54), Color(0.74, 0.71, 0.64), Color(0.70, 0.58, 0.38), Color(0.54, 0.53, 0.50),
	Color(0.60, 0.36, 0.26), Color(0.78, 0.70, 0.56)]
const WORN_FROM := 7
const BRICK := 11
const WORN_SHUTTERS := [Color(0.34, 0.40, 0.30), Color(0.40, 0.30, 0.22), Color(0.36, 0.40, 0.44), Color(0.55, 0.50, 0.40), Color(0.28, 0.26, 0.24)]
const SHUTTERS := [Color(0.92, 0.92, 0.88), Color(0.30, 0.45, 0.32), Color(0.45, 0.30, 0.20), Color(0.35, 0.45, 0.62), Color(0.80, 0.62, 0.30)]
const SHOPS := ["FARMÁCIA", "LANCHES", "CHOPP", "BOUTIQUE", "LOTERIA", "SAPATOS", "PADARIA", "BAR", "RELÓGIOS", "DISCOS",
	"ÓTICA", "SORVETES", "AÇOUGUE", "BAZAR", "CAFÉ", "MODAS", "BILHAR", "HOTEL"]
const DOCKS := ["ARMAZÉM", "CAIS", "DEPÓSITO", "CARGAS", "OFICINA", "ESTIVA"]
const WORLD_METRES := {"asphalt": Vector2(6, 6), "cobble": Vector2(2.4, 2.4), "paving": Vector2(2.0, 2.0), "waves": Vector2(4.0, 4.0),
	"mosaic": Vector2(4.0, 4.0), "grass": Vector2(5, 5), "sand": Vector2(6, 6), "sea": Vector2(14, 14), "concrete": Vector2(3, 3),
	"lawn": Vector2(5, 5)}

static var _lib := {}            ## texture cache shared by every district and run

var rng := RandomNumberGenerator.new()
var _buckets := {}               ## key@cell -> [SurfaceTool, ShaderMaterial, key]
var _mat_of := {}                ## texture key -> its ShaderMaterial (one per texture, shared by every cell)
## Perf 2026-12-09: buckets were one mesh per texture over the whole 4 km district, so none of them was
## ever culled. Each texture now gets one mesh per CELL x CELL m, still sharing one material.
const CELL := 180.0
var _mats: Array[ShaderMaterial] = []


func _init(seed_ := 1) -> void:
	rng.seed = seed_


# ---------------------------------------------------------------- building geometry

func _bucket(key: String, at: Vector3) -> SurfaceTool:
	var bk := "%s@%d_%d" % [key, floori(at.x / CELL), floori(at.z / CELL)]
	if not _buckets.has(bk):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var m: ShaderMaterial = _mat_of.get(key)
		if m == null:
			m = ShaderMaterial.new()
			m.shader = SHADER
			m.set_shader_parameter("tex", texture(key))
			if WORLD_METRES.has(key):
				m.set_shader_parameter("world_map", true)
				m.set_shader_parameter("metres", WORLD_METRES[key])
			_mats.append(m)
			_mat_of[key] = m
		_buckets[bk] = [st, m, key]
	return _buckets[bk][0]


## A world-mapped quad (ground, pavement, road): texture follows world metres.
func quad(key: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var st := _bucket(key, (a + c) * 0.5)
	for p in [a, b, c, a, c, d]:
		st.set_uv(Vector2.ZERO)
		st.add_vertex(p)


## A quad with its own UVs (in tiles): pavements whose pattern follows the road's curve.
func quad_uv(key: String, pts: Array, uvs: Array) -> void:
	var st := _bucket(key, (pts[0] + pts[2]) * 0.5)
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_uv(uvs[i])
		st.add_vertex(pts[i])


## A vertical panel on a facade: centre-bottom `base`, across `right`, `w` x `h` metres, the
## texture spanning uv0..uv1 (in tiles; textures repeat).
func panel(key: String, base: Vector3, right: Vector3, w: float, h: float, uv0: Vector2, uv1: Vector2) -> void:
	var st := _bucket(key, base)
	var a := base - right * (w * 0.5)
	var b := base + right * (w * 0.5)
	var up := Vector3.UP * h
	var pts := [[a + up, Vector2(uv0.x, uv0.y)], [b + up, Vector2(uv1.x, uv0.y)], [b, Vector2(uv1.x, uv1.y)], [a, Vector2(uv0.x, uv1.y)]]
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_uv(pts[i][1])
		st.add_vertex(pts[i][0])


func finish(parent: Node3D) -> void:
	for key in _buckets:
		var st: SurfaceTool = _buckets[key][0]
		st.generate_normals()
		var mi := MeshInstance3D.new()
		mi.name = "Kit_" + key.replace("@", "_at_")
		mi.mesh = st.commit()
		mi.material_override = _buckets[key][1]
		parent.add_child(mi)


## Lit windows and signs glow: 0 by day, about 1.6 at night.
func set_glow(g: float) -> void:
	for m in _mats:
		m.set_shader_parameter("glow", g)


# ---------------------------------------------------------------- facade helpers for District

## Key for a modern slab facade in this wall colour (two variants each).
func modern_key(wall_i: int) -> String:
	return "modern_%d_%d" % [wall_i, rng.randi() % 2]


func colonial_key(wall_i: int) -> String:
	return "colonial_%d_%d" % [wall_i, rng.randi() % 2]


func shops_key() -> String:
	return "shops_%d" % (rng.randi() % 4)


static func wall_index(col: Color) -> int:
	var best := 0
	var bd := 9.0
	for i in WALLS.size():
		var c: Color = WALLS[i]
		var d := absf(c.r - col.r) + absf(c.g - col.g) + absf(c.b - col.b)
		if d < bd:
			bd = d
			best = i
	return best


# ---------------------------------------------------------------- texture library

static func texture(key: String) -> ImageTexture:
	if _lib.has(key):
		return _lib[key]
	var parts := key.split("_")
	var r := RandomNumberGenerator.new()
	r.seed = hash(key)
	var t: ImageTexture
	match parts[0]:
		"modern":
			t = _modern(WALLS[int(parts[1])], r)
		"colonial":
			t = _colonial(WALLS[int(parts[1])], r)
		"warehouse":
			t = _warehouse(int(parts[1]), r)
		"shops":
			t = _shops(r)
		"asphalt":
			t = _asphalt(r)
		"cobble":
			t = _cobble(r)
		"paving":
			t = _paving(r)
		"waves":
			t = _waves()
		"mosaic":
			t = _mosaic()
		"grass", "lawn":
			t = _noise_tex(Color(0.28, 0.46, 0.20) if parts[0] == "lawn" else Color(0.30, 0.40, 0.22), 0.10, r)
		"sand":
			t = _noise_tex(Color(0.84, 0.72, 0.50), 0.08, r)
		"concrete":
			t = _noise_tex(Color(0.62, 0.60, 0.56), 0.10, r)
		"sea":
			t = _sea()
		_:
			t = PixelPaint.new(2, 2, Color(1, 0, 1)).texture()
	_lib[key] = t
	return t


## Modern slab: 4 bays x 4 floors, one 32 px tile per bay and floor, every window different:
## shutters at different drops, curtains, AC boxes, plants, washing, a few lit flats.
static func _modern(wall: Color, r: RandomNumberGenerator) -> ImageTexture:
	var bays := 4
	var floors := 4
	var wi := WALLS.find(wall)
	var worn := wi >= WORN_FROM
	var shutters: Array = WORN_SHUTTERS if worn else SHUTTERS
	var pp := PixelPaint.new(bays * TILE, floors * TILE, wall, 1.0, r.randi())
	if wi == BRICK:
		_brick_fill(pp, wall, r)
	var brise := r.randf() < 0.4
	for f in floors:
		for b in bays:
			var x0 := b * TILE
			var y0 := f * TILE
			pp.hline(x0, x0 + 31, y0, wall.darkened(0.35))
			pp.hline(x0, x0 + 31, y0 + 1, wall.darkened(0.18))
			var lit := r.randf() < 0.22
			var glass := Color(1.0, 0.78, 0.45) if lit else Color(0.16, 0.19, 0.22)
			var gid := 0.25 if lit else 1.0
			pp.rect(x0 + 4, y0 + 6, x0 + 27, y0 + 25, wall.darkened(0.45))
			pp.rect(x0 + 5, y0 + 7, x0 + 26, y0 + 24, glass, gid)
			if lit and r.randf() < 0.5:
				pp.rect(x0 + 5, y0 + 7, x0 + 9, y0 + 24, Color(0.85, 0.45, 0.30), 0.25)
			elif not lit and r.randf() < 0.4:
				pp.rect(x0 + 5, y0 + 7, x0 + 12, y0 + 24, Color(0.75, 0.72, 0.62))
			var sh: Color = shutters[r.randi() % shutters.size()]
			var drop := r.randi_range(0, 17)
			for y in range(y0 + 7, y0 + 7 + drop):
				pp.hline(x0 + 5, x0 + 26, y, sh if (y - y0) % 2 == 0 else sh.darkened(0.25))
			pp.vline(x0 + 15, y0 + 7, y0 + 24, wall.darkened(0.45))
			if brise:                                   # concrete sun-breakers in front
				for x in range(x0 + 2, x0 + 31, 5):
					pp.vline(x, y0 + 3, y0 + 30, wall.lightened(0.12))
			if r.randf() < 0.30:
				var ax := x0 + r.randi_range(6, 18)
				pp.rect(ax, y0 + 24, ax + 7, y0 + 29, Color(0.72, 0.72, 0.68))
				for k in 3:
					pp.hline(ax + 1, ax + 6, y0 + 25 + k * 2, Color(0.35, 0.35, 0.33))
			if r.randf() < 0.15:
				for k in 3:
					pp.rect(x0 + 6 + k * 4, y0 + 26, x0 + 8 + k * 4, y0 + 29, Color(0.65, 0.30, 0.18))
					pp.rect(x0 + 5 + k * 4, y0 + 22, x0 + 9 + k * 4, y0 + 26, Color(0.22, 0.45, 0.20))
			if r.randf() < 0.12:
				pp.hline(x0 + 3, x0 + 28, y0 + 10, Color(0.3, 0.3, 0.3))
				for k in 4:
					var cc: Color = [Color(0.9, 0.9, 0.9), Color(0.8, 0.2, 0.2), Color(0.2, 0.4, 0.8), Color(0.95, 0.8, 0.2)][k]
					pp.rect(x0 + 5 + k * 6, y0 + 11, x0 + 8 + k * 6, y0 + 15, cc)
			if wi == BRICK:
				# Auto-construção: the concrete frame shows, a slab line and a column every bay.
				pp.rect(x0, y0, x0 + 31, y0 + 2, Color(0.58, 0.57, 0.54))
				pp.rect(x0, y0, x0 + 2, y0 + 31, Color(0.56, 0.55, 0.52))
	if worn:
		_grime(pp, wall, r)
	_weather(pp, r)
	return pp.texture_hi()


## Raw brick laid in courses over the whole page, mortar lines a shade lighter.
static func _brick_fill(pp: PixelPaint, wall: Color, r: RandomNumberGenerator) -> void:
	for y in pp.h():
		for x in pp.w():
			var row := floori(y / 3.0)
			var mortar := y % 3 == 2 or (x + (row % 2) * 3) % 6 == 5
			var c := Color(0.66, 0.62, 0.56) if mortar else wall.darkened(r.randf() * 0.18).lightened(0.05 * float((floori(x / 6.0) + row) % 3 == 0))
			pp.px(x, y, c)


## Decay for the inner city: soot runs under sills, damp at the foot, blotches of bare render.
static func _grime(pp: PixelPaint, wall: Color, r: RandomNumberGenerator) -> void:
	for x in pp.w():
		if r.randf() < 0.16:
			var y := r.randi_range(0, pp.h() - 1)
			for k in r.randi_range(6, 22):
				if y + k < pp.h():
					pp.px(x, y + k, pp.img.get_pixel(x, y + k).darkened(0.16 + 0.10 * r.randf()))
	for y in range(maxi(0, pp.h() - 10), pp.h()):
		for x in pp.w():
			if r.randf() < 0.5:
				pp.px(x, y, pp.img.get_pixel(x, y).darkened(0.12))
	for k in r.randi_range(3, 7):
		var cx := r.randi_range(0, pp.w() - 1)
		var cy := r.randi_range(0, pp.h() - 1)
		var rad := r.randi_range(3, 8)
		for i in rad * rad * 2:
			var x := cx + r.randi_range(-rad, rad)
			var y := cy + r.randi_range(-floori(rad / 2.0), floori(rad / 2.0))
			if x >= 0 and y >= 0 and x < pp.w() and y < pp.h() and absf(pp.img.get_pixel(x, y).r - wall.r) < 0.06:
				pp.px(x, y, Color(0.56, 0.55, 0.52) if r.randf() < 0.6 else Color(0.58, 0.36, 0.27))


## Colonial sobrado: 2 bays x 2 floors, tall shuttered windows in white trim, iron balcony
## rails, a few open with lit interiors; peeling plaster.
static func _colonial(wall: Color, r: RandomNumberGenerator) -> ImageTexture:
	var tw := 32
	var th := 40
	var pp := PixelPaint.new(tw * 2, th * 2, wall, 1.0, r.randi())
	var worn := WALLS.find(wall) >= WORN_FROM
	var trim := Color(0.72, 0.70, 0.64) if worn else Color(0.96, 0.95, 0.90)
	var sh: Color = WORN_SHUTTERS[r.randi() % WORN_SHUTTERS.size()] if worn else SHUTTERS[1 + r.randi() % (SHUTTERS.size() - 1)]
	for f in 2:
		for b in 2:
			var x0 := b * tw
			var y0 := f * th
			pp.rect(x0 + 7, y0 + 5, x0 + 24, y0 + 36, trim)                         # surround
			pp.rect(x0 + 6, y0 + 4, x0 + 25, y0 + 6, trim.darkened(0.08))           # lintel
			var lit := r.randf() < 0.25
			var open := r.randf()
			if open < 0.45:                                                           # shutters closed
				for y in range(y0 + 7, y0 + 35):
					pp.hline(x0 + 9, x0 + 22, y, sh if y % 2 == 0 else sh.darkened(0.25))
				pp.vline(x0 + 15, y0 + 7, y0 + 34, sh.darkened(0.5))
			else:                                                                     # open: glass or dark room
				pp.rect(x0 + 9, y0 + 7, x0 + 22, y0 + 34, Color(1.0, 0.75, 0.42) if lit else Color(0.10, 0.09, 0.09), 0.25 if lit else 1.0)
				for y in range(y0 + 7, y0 + 34):
					pp.hline(x0 + 9, x0 + 10, y, sh)
					pp.hline(x0 + 21, x0 + 22, y, sh)
			for x in range(x0 + 6, x0 + 26, 2):                                      # iron rail
				pp.vline(x, y0 + 27, y0 + 35, Color(0.08, 0.08, 0.08))
			pp.hline(x0 + 5, x0 + 26, y0 + 27, Color(0.08, 0.08, 0.08))
			pp.hline(x0 + 4, x0 + 27, y0 + 36, Color(0.55, 0.55, 0.52))             # balcony slab edge
			if r.randf() < 0.35:                                                      # plants on the balcony
				pp.rect(x0 + 8, y0 + 30, x0 + 12, y0 + 35, Color(0.22, 0.48, 0.20))
	# Peeling plaster: patches of raw brick.
	for k in r.randi_range(2, 5):
		var cx := r.randi_range(0, pp.w() - 1)
		var cy := r.randi_range(0, pp.h() - 1)
		for i in 10:
			var x := cx + r.randi_range(-4, 4)
			var y := cy + r.randi_range(-3, 3)
			if x >= 0 and y >= 0 and x < pp.w() and y < pp.h() and absf(pp.img.get_pixel(x, y).r - wall.r) < 0.01:
				pp.px(x, y, Color(0.62, 0.36, 0.26) if (x + y) % 3 else Color(0.50, 0.28, 0.20))
	if worn:
		_grime(pp, wall, r)
	_weather(pp, r)
	return pp.texture_hi()


## Dock warehouse front: corrugated sheet, a roll door, painted name and number.
static func _warehouse(col_i: int, r: RandomNumberGenerator) -> ImageTexture:
	var cols := [Color(0.55, 0.30, 0.20), Color(0.45, 0.47, 0.48), Color(0.62, 0.58, 0.48), Color(0.30, 0.38, 0.45), Color(0.70, 0.62, 0.40)]
	var base: Color = cols[col_i % cols.size()]
	var pp := PixelPaint.new(128, 48, base, 1.0, r.randi())
	for x in 128:
		var c := base.darkened(0.15) if x % 3 == 0 else base.lightened(0.04 * float(x % 3 == 1))
		pp.vline(x, 0, 47, c)
	var dx := r.randi_range(20, 80)
	pp.rect(dx, 18, dx + 30, 47, Color(0.32, 0.32, 0.30))
	for y in range(18, 48, 2):
		pp.hline(dx, dx + 30, y, Color(0.25, 0.25, 0.24))
	var name: String = DOCKS[r.randi() % DOCKS.size()] + " " + str(r.randi_range(1, 18))
	var tw := mini(int(ceil(PixelPaint.text_hi_width(name, 8.0))), 110)
	pp.rect(64 - tw / 2 - 4, 3, 64 + tw / 2 + 4, 15, Color(0.92, 0.90, 0.84))
	pp.text_hi(64.0, 5.0, 8.0, name, Color(0.10, 0.10, 0.10), 1.0, 112.0)
	for k in 40:                                                                      # rust runs
		var x := r.randi_range(0, 127)
		for y in range(r.randi_range(0, 30), mini(47, r.randi_range(20, 48))):
			if y <= 15 and absi(x - 64) <= tw / 2 + 4:
				continue                                                              # keep the sign board clean
			pp.px(x, y, pp.img.get_pixel(x, y).lerp(Color(0.45, 0.22, 0.12), 0.35))
	return pp.texture_hi()


## Ground-floor shop strip, 8 bays: signs (glow at night), glass fronts, roll shutters.
static func _shops(r: RandomNumberGenerator) -> ImageTexture:
	var bays := 8
	var pp := PixelPaint.new(bays * 32, 32, Color(0.25, 0.24, 0.22), 1.0, r.randi())
	var x := 0
	while x < bays * 32:
		var sw := mini(r.randi_range(2, 3) * 16, bays * 32 - x)
		var sign_c: Color = [Color(0.85, 0.20, 0.15), Color(0.15, 0.45, 0.30), Color(0.95, 0.75, 0.15), Color(0.20, 0.35, 0.70), Color(0.95, 0.95, 0.90)][r.randi() % 5]
		pp.rect(x + 1, 2, x + sw - 2, 9, sign_c, 0.25)
		var name: String = SHOPS[r.randi() % SHOPS.size()]
		pp.text_hi(x + sw * 0.5, 3.6, 4.6, name, Color(0.05, 0.05, 0.05) if sign_c.v > 0.7 else Color(1, 1, 0.92), 0.25, sw - 6.0)
		if r.randf() < 0.25:
			for y in range(11, 31):
				pp.hline(x + 1, x + sw - 2, y, Color(0.55, 0.55, 0.52) if y % 2 == 0 else Color(0.40, 0.40, 0.38))
		else:
			pp.rect(x + 2, 12, x + sw - 3, 30, Color(1.0, 0.85, 0.55), 0.25)
			pp.rect(x + 2, 12, x + sw - 3, 30, Color(0.20, 0.24, 0.27).lerp(Color(1.0, 0.85, 0.55), 0.15), 0.25)
			for k in r.randi_range(2, 6):
				var gx := x + r.randi_range(3, maxi(4, sw - 6))
				pp.rect(gx, r.randi_range(20, 26), gx + 2, 29, Color.from_hsv(r.randf(), 0.6, 0.8), 0.25)
			pp.rect(x + sw / 2 - 3, 14, x + sw / 2 + 3, 31, Color(0.12, 0.10, 0.08))
		pp.vline(x, 0, 31, Color(0.55, 0.52, 0.48))
		x += sw
	return pp.texture_hi()


static func _weather(pp: PixelPaint, r: RandomNumberGenerator) -> void:
	for x in pp.w():
		if r.randf() < 0.07:
			var y := r.randi_range(0, pp.h() - 1)
			for k in r.randi_range(3, 10):
				if y + k < pp.h() and absf(pp.get_id(x, y + k) - 1.0) < 0.05:
					pp.px(x, y + k, pp.img.get_pixel(x, y + k).darkened(0.12))


static func _asphalt(r: RandomNumberGenerator) -> ImageTexture:
	var base := Color(0.17, 0.17, 0.18)
	var pp := PixelPaint.new(64, 64, base, 1.0, 9)
	for y in 64:
		for x in 64:
			var n := float((x * 73 + y * 151 + (x * y) % 7) % 11) / 10.0
			var c := base.lightened(n * 0.03)
			pp.px(x, y, c)
	for k in 3:
		pp.disc(r.randf_range(8, 56), r.randf_range(8, 56), 2.5, Color(0.13, 0.12, 0.13))
	pp.line(Vector2i(r.randi_range(0, 30), 0), Vector2i(r.randi_range(30, 63), 63), Color(0.12, 0.12, 0.12))   # tar seam
	return pp.texture_hi(true)


## Paralelepípedos: grey-brown granite setts in running bond.
static func _cobble(r: RandomNumberGenerator) -> ImageTexture:
	var pp := PixelPaint.new(32, 32, Color(0.22, 0.20, 0.18), 1.0, 13)
	for row in 8:
		var off := 2 if row % 2 else 0
		for k in 5:
			var x0 := k * 7 - off
			var c := Color(0.46, 0.42, 0.37).lightened(r.randf_range(-0.12, 0.10))
			pp.rect(x0 + 1, row * 4 + 1, x0 + 6, row * 4 + 3, c)
			pp.hline(x0 + 1, x0 + 5, row * 4 + 1, c.lightened(0.10))
	return pp.texture_hi()


## Square stone paving slabs with dark joints and a few stains.
## Pavement pages (rebuilt 2026-12-08 after playtest: blotchy, streaky, stair-stepped). All drawn
## at native size with antialiased edges, tileable, mipmapped: no pixel upscale. The stones are
## a per-cell tone wobble with a soft joint, which mipmaps average away instead of banding.
static func _bytes_tex(s: int, fn: Callable) -> ImageTexture:
	var data := PackedByteArray()
	data.resize(s * s * 3)
	var k := 0
	for y in s:
		for x in s:
			var c: Color = fn.call(x, y)
			data[k] = clampi(int(c.r * 255.0), 0, 255)
			data[k + 1] = clampi(int(c.g * 255.0), 0, 255)
			data[k + 2] = clampi(int(c.b * 255.0), 0, 255)
			k += 3
	var img := Image.create_from_data(s, s, false, Image.FORMAT_RGB8, data)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Hand-laid stone: tone of the cell (x, y) sits in, darker towards its joints.
static func _stone(x: int, y: int, cell: int) -> float:
	var cx := x / cell
	var cy := y / cell
	var h := fposmod(sin(float(cx * 127 + cy * 311)) * 43758.5453, 1.0)
	var fx := float(x % cell) / cell - 0.5
	var fy := float(y % cell) / cell - 0.5
	var edge := smoothstep(0.34, 0.5, maxf(absf(fx), absf(fy)))
	return 1.0 + (h - 0.5) * 0.09 - edge * 0.07


## Slab paving: 1 m slabs (2 per 2 m page), a soft grout joint, each slab a shade off.
static func _paving(_r: RandomNumberGenerator) -> ImageTexture:
	var s := 256
	var base := Color(0.66, 0.64, 0.60)
	return _bytes_tex(s, func(x: int, y: int) -> Color:
		var sx := x / 128
		var sy := y / 128
		var tone := 1.0 + (fposmod(sin(float(sx * 17 + sy * 59 + 3)) * 43758.5453, 1.0) - 0.5) * 0.08
		var fx := absf(float(x % 128) - 63.5)
		var fy := absf(float(y % 128) - 63.5)
		var joint := smoothstep(61.0, 63.5, maxf(fx, fy))
		var speck := 1.0 + (fposmod(sin(float(x * 13 + y * 71)) * 9631.7, 1.0) - 0.5) * 0.035
		return (base * tone * speck).lerp(Color(0.44, 0.42, 0.39), joint * 0.8))


## Copacabana's calçadão: black and white bands running along the walk, undulating like
## waves. Page = 4 m across x 4 m along, mapped along the path (u across, v along).
static func _waves() -> ImageTexture:
	var s := 512
	var white := Color(0.92, 0.90, 0.84)
	var black := Color(0.11, 0.11, 0.12)
	var bw := 128.0                     # 1 m bands
	var amp := 44.0                     # 0.35 m swing
	return _bytes_tex(s, func(x: int, y: int) -> Color:
		var ph := TAU * float(y) / float(s)
		var xx := float(x) - amp * sin(ph)
		var t := fposmod(xx, bw)
		var slope := sqrt(1.0 + pow(amp * TAU / float(s) * cos(ph), 2.0))
		var dist := minf(t, bw - t) / slope
		var band := int(floor(xx / bw)) % 2
		var c := white if band == 0 else black
		c = c.lerp((white + black) * 0.5, 0.5 - 0.5 * clampf(dist / 1.2, 0.0, 1.0))
		return c * _stone(x, y, 8))


## The building-side promenade (playtest 2026-12-08: the round blotches read as noise): a crisp
## abstract pattern of interlocking blocks in black, white and brown-red Portuguese stone, after
## the 1970s Copacabana promenades (invented layout, not a copy). 0.5 m cells, 4 m tile along
## the path, straight edges on the pixel grid so it stays sharp at native resolution.
const MOSAIC := [
	"00111000", "00111022", "00000022", "22000000",
	"22001110", "00001110", "01100000", "01100022"]


static func _mosaic() -> ImageTexture:
	var s := 512
	var cols := [Color(0.90, 0.88, 0.82), Color(0.11, 0.11, 0.12), Color(0.52, 0.22, 0.16)]
	return _bytes_tex(s, func(x: int, y: int) -> Color:
		var cx := x / 64
		var cy := y / 64
		var c: Color = cols[int(MOSAIC[cy][cx])]
		# A thin joint of mortar where two colours meet, so the blocks read as laid stone.
		var lx := x % 64
		var ly := y % 64
		if (lx == 0 and MOSAIC[cy][cx] != MOSAIC[cy][(cx + 7) % 8]) or (ly == 0 and MOSAIC[cy][cx] != MOSAIC[(cy + 7) % 8][cx]):
			c = c.lerp(Color(0.55, 0.54, 0.50), 0.5)
		return c * _stone(x, y, 8))


static func _noise_tex(base: Color, amount: float, r: RandomNumberGenerator) -> ImageTexture:
	var pp := PixelPaint.new(32, 32, base, 1.0, 15)
	for y in 32:
		for x in 32:
			pp.px(x, y, base.lightened(r.randf_range(-amount, amount)))
	return pp.texture_hi(true)


static func _sea() -> ImageTexture:
	var pp := PixelPaint.new(64, 64, Color(0.12, 0.36, 0.44), 1.0, 12)
	for y in 64:
		for x in 64:
			var w := sin(float(x) / 64.0 * TAU * 2.0 + float(y) * 0.6)
			var c := Color(0.12, 0.36, 0.44).lightened(0.06 * w)
			if w > 0.93 and (x + y) % 3 == 0:
				c = Color(0.80, 0.88, 0.88)
			pp.px(x, y, c)
	return pp.texture_hi(true)
