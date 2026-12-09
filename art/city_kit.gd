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
	Color(0.60, 0.36, 0.26), Color(0.78, 0.70, 0.56),
	# Seafront slabs (2026-12-09, Daniel approved Rio reference doc enrichment 4): white, cream,
	# beige and grey walls; colour lives only in awnings, tile panels and signs. Index >=
	# SEAFRONT_FROM paints the native-resolution slab page (_slab): venetian blinds, pastilha
	# panels, aluminium frames, AC boxes.
	Color(0.93, 0.91, 0.86), Color(0.89, 0.85, 0.75), Color(0.82, 0.77, 0.66), Color(0.76, 0.76, 0.74),
	Color(0.86, 0.86, 0.84)]
const WORN_FROM := 7
const BRICK := 11
const SEAFRONT_FROM := 13
## Pastilha (small glazed tile) colours for slab spandrels and pilotis, 1950s-70s Copacabana.
const PASTILHA := [Color(0.55, 0.70, 0.78), Color(0.40, 0.58, 0.55), Color(0.80, 0.74, 0.62), Color(0.92, 0.90, 0.86),
	Color(0.62, 0.62, 0.70), Color(0.30, 0.42, 0.55), Color(0.78, 0.55, 0.40)]
## Hotel names on the rooftop neon frames (invented).
const HOTELS := ["HOTEL BRISAMAR", "HOTEL ONDINA", "ESPLANADA HOTEL", "HOTEL SOLMAR", "HOTEL MARAJÓ", "PRAIANO HOTEL",
	"HOTEL ATALAIA", "HOTEL CORAL"]
const FONT_PAINT := "res://art/fonts/AlfaSlabOne-Regular.ttf"      ## sign painters' bold slab (abridores de letras)
const FONT_SCRIPT := "res://art/fonts/KaushanScript-Regular.ttf"   ## brush script for bars, lanches, neon
const FONT_COND := "res://art/fonts/SairaCondensed-Bold.ttf"
const WORN_SHUTTERS := [Color(0.34, 0.40, 0.30), Color(0.40, 0.30, 0.22), Color(0.36, 0.40, 0.44), Color(0.55, 0.50, 0.40), Color(0.28, 0.26, 0.24)]
const SHUTTERS := [Color(0.92, 0.92, 0.88), Color(0.30, 0.45, 0.32), Color(0.45, 0.30, 0.20), Color(0.35, 0.45, 0.62), Color(0.80, 0.62, 0.30)]
const SHOPS := ["FARMÁCIA", "LANCHES", "CHOPP", "BOUTIQUE", "LOTERIA", "SAPATOS", "PADARIA", "BAR", "RELÓGIOS", "DISCOS",
	"ÓTICA", "SORVETES", "AÇOUGUE", "BAZAR", "CAFÉ", "MODAS", "BILHAR", "HOTEL"]
const DOCKS := ["ARMAZÉM", "CAIS", "DEPÓSITO", "CARGAS", "ESTIVA", "FRIGORÍFICO", "CAFÉ E AÇÚCAR", "TRANSPORTES"]
const WORLD_METRES := {"asphalt": Vector2(6, 6), "cobble": Vector2(2.4, 2.4), "paving": Vector2(2.0, 2.0), "waves": Vector2(4.0, 4.0),
	"mosaic": Vector2(4.0, 4.0), "grass": Vector2(5, 5), "sand": Vector2(4, 4), "sea": Vector2(14, 14), "concrete": Vector2(3, 3),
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


func slab_key(wall_i: int) -> String:
	return "slab_%d_%d" % [wall_i, rng.randi() % 3]


func neon_key() -> String:
	return "neon_%d" % (rng.randi() % HOTELS.size())


func picha_key(wall_i: int) -> String:
	return "picha_%d_%d" % [wall_i, rng.randi() % 6]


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
		"slab":
			t = _slab(WALLS[int(parts[1])], r)
		"neon":
			t = _neon(int(parts[1]), r)
		"picha":
			t = _picha(WALLS[int(parts[1])], int(parts[2]), r)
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
			t = _sand()
		"wetsand":
			t = _wet_sand()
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
	var worn := wi >= WORN_FROM and wi < SEAFRONT_FROM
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
	var worn := WALLS.find(wall) >= WORN_FROM and WALLS.find(wall) < SEAFRONT_FROM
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


# ---------------------------------------------------------------- native-resolution pages
# Lettering pass 2026-12-09 (Daniel's no-pixel rule of 2026-12-07, Rio reference doc enrichment 5):
# signs, warehouse names and slab fronts are painted at their final resolution, `k` texels per
# page unit, with straight-edged boards and real-type hand-painted lettering (bold slab caps or a
# brush script, a drop shadow in a second tone), the way the abridores de letras did them.

static func _page(w: int, h: int, k: int, col: Color) -> Image:
	var img := Image.create(w * k, h * k, false, Image.FORMAT_RGBA8)
	img.fill(Color(col.r, col.g, col.b, 1.0))
	return img


## Fill page units x0..x1, y0..y1 (inclusive, fractions allowed). id < 0.5 glows at night.
static func _r(img: Image, k: int, x0: float, y0: float, x1: float, y1: float, col: Color, id := 1.0) -> void:
	var a := Vector2i(roundi(x0 * k), roundi(y0 * k))
	var b := Vector2i(roundi((x1 + 1.0) * k), roundi((y1 + 1.0) * k))
	a = a.clamp(Vector2i.ZERO, Vector2i(img.get_width(), img.get_height()))
	b = b.clamp(Vector2i.ZERO, Vector2i(img.get_width(), img.get_height()))
	if b.x > a.x and b.y > a.y:
		img.fill_rect(Rect2i(a, b - a), Color(col.r, col.g, col.b, id))


## Hand-painted lettering: centred on cx, cap block h page units tall from y, squeezed to max_w,
## with a drop shadow offset down-right in a second tone.
static func _letters(img: Image, k: int, cx: float, y: float, h: float, text: String, col: Color, shadow: Color,
		font := FONT_PAINT, max_w := 0.0, id := 1.0, off := 0.0) -> void:
	var o := h * 0.09 if off == 0.0 else off
	if shadow.a > 0.0:
		PixelPaint._stamp(img, {"cx": cx + o, "y": y + o, "h": h, "s": text, "c": shadow, "id": id, "max_w": max_w, "font": font, "flip": false}, float(k))
	PixelPaint._stamp(img, {"cx": cx, "y": y, "h": h, "s": text, "c": col, "id": id, "max_w": max_w, "font": font, "flip": false}, float(k))


static func _finish(img: Image) -> ImageTexture:
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Dock warehouse front: corrugated sheet, a roll door, the company name painted big across the
## sheet (or on a board), its number, rust runs. 128 x 48 units at 8 texels each.
static func _warehouse(col_i: int, r: RandomNumberGenerator) -> ImageTexture:
	var cols := [Color(0.55, 0.30, 0.20), Color(0.45, 0.47, 0.48), Color(0.62, 0.58, 0.48), Color(0.30, 0.38, 0.45), Color(0.70, 0.62, 0.40)]
	var base: Color = cols[col_i % cols.size()]
	var k := 8
	var img := _page(128, 48, k, base)
	for x in 128:                                                                       # corrugation: a rib every unit
		_r(img, k, x, 0, x + 0.25, 47, base.darkened(0.18))
		_r(img, k, x + 0.5, 0, x + 0.62, 47, base.lightened(0.06))
	var dx := r.randi_range(20, 80)
	_r(img, k, dx, 18, dx + 30, 47, Color(0.32, 0.32, 0.30))
	for y in range(18, 48):
		_r(img, k, dx, y + 0.7, dx + 30, y + 0.85, Color(0.22, 0.22, 0.21))
	var name: String = DOCKS[r.randi() % DOCKS.size()]
	var num := str(r.randi_range(1, 18))
	if r.randf() < 0.5:
		# A white board with black slab caps and a red number.
		_r(img, k, 22, 2.5, 106, 15.5, Color(0.92, 0.90, 0.84))
		_r(img, k, 23, 3.2, 105, 3.6, Color(0.10, 0.10, 0.10))
		_r(img, k, 23, 14.4, 105, 14.8, Color(0.10, 0.10, 0.10))
		_letters(img, k, 58.0, 5.5, 7.0, name, Color(0.08, 0.08, 0.08), Color(0, 0, 0, 0), FONT_PAINT, 66.0)
		_letters(img, k, 98.0, 5.0, 8.0, num, Color(0.72, 0.12, 0.10), Color(0, 0, 0, 0), FONT_PAINT)
	else:
		# Painted straight onto the sheet, white with a dark shadow, the number in a ring.
		_letters(img, k, 60.0, 3.5, 9.0, name, Color(0.93, 0.91, 0.85), base.darkened(0.6), FONT_PAINT, 92.0)
		_letters(img, k, 115.0, 4.0, 8.0, num, Color(0.93, 0.91, 0.85), base.darkened(0.6), FONT_PAINT)
	for n in 46:                                                                        # rust runs and grime
		var x := r.randf_range(0.0, 127.0)
		var y0 := r.randf_range(0.0, 30.0)
		var y1 := minf(47.0, y0 + r.randf_range(4.0, 20.0))
		var w := r.randf_range(0.2, 0.6)
		for yy in range(int(y0 * k), int(y1 * k)):
			var fade := 1.0 - float(yy - y0 * k) / maxf((y1 - y0) * k, 1.0)
			for xx in range(int(x * k), int((x + w) * k)):
				var c := img.get_pixel(xx, yy)
				img.set_pixel(xx, yy, Color(c.r, c.g, c.b, c.a).lerp(Color(0.42, 0.22, 0.12, c.a), 0.35 * fade))
	return _finish(img)


## Ground-floor shop strip, 8 bays of 32 x 32 units at 8 texels each: painted sign boards (lit at
## night), glass fronts with goods, steel roll doors.
static func _shops(r: RandomNumberGenerator) -> ImageTexture:
	var k := 8
	var W := 8 * 32
	var img := _page(W, 32, k, Color(0.25, 0.24, 0.22))
	var x := 0
	var script := ["BAR", "CAFÉ", "LANCHES", "SORVETES", "BOUTIQUE", "MODAS", "CHOPP", "DISCOS"]
	while x < W:
		var sw := mini(r.randi_range(2, 3) * 16, W - x)
		var name: String = SHOPS[r.randi() % SHOPS.size()]
		var style := r.randi() % 4
		var board: Color = [Color(0.93, 0.90, 0.80), Color(0.72, 0.14, 0.10), Color(0.12, 0.38, 0.26), Color(0.16, 0.28, 0.58),
			Color(0.95, 0.76, 0.18), Color(0.10, 0.10, 0.10)][r.randi() % 6]
		var light := board.get_luminance() > 0.55
		var ink := Color(0.70, 0.10, 0.08) if light else Color(0.97, 0.95, 0.88)
		if light and r.randf() < 0.4:
			ink = Color(0.08, 0.08, 0.10)
		var shade := Color(0.08, 0.08, 0.08) if not light else Color(0.0, 0.0, 0.0, 0.0) if r.randf() < 0.4 else Color(0.35, 0.32, 0.28)
		var font := FONT_SCRIPT if name in script and r.randf() < 0.65 else FONT_PAINT
		_r(img, k, x + 0.6, 1.0, x + sw - 1.6, 10.0, board, 0.25)
		# A painted border line inside the board.
		var line := ink.lerp(board, 0.35)
		_r(img, k, x + 1.2, 1.6, x + sw - 2.2, 1.85, line, 0.25)
		_r(img, k, x + 1.2, 9.15, x + sw - 2.2, 9.4, line, 0.25)
		var h := 4.8 if font == FONT_PAINT else 5.6
		_letters(img, k, x + sw * 0.5, 3.1 if font == FONT_PAINT else 2.4, h, name, ink, shade, font, sw - 6.0, 0.25)
		if style == 0 and sw >= 32:
			# A small second line: a phone number or a slogan.
			var sub: String = ["TEL. 37-%04d" % r.randi_range(1000, 9999), "DESDE 1958", "PREÇOS POPULARES", "ABERTO ATÉ TARDE"][r.randi() % 4]
			_letters(img, k, x + sw * 0.5, 8.0, 1.3, sub, ink.lerp(board, 0.2), Color(0, 0, 0, 0), FONT_COND, sw - 8.0, 0.25)
		if r.randf() < 0.25:
			# Steel roll door, pulled down.
			for y in range(11, 31):
				_r(img, k, x + 1, y, x + sw - 2, y + 0.55, Color(0.56, 0.56, 0.53))
				_r(img, k, x + 1, y + 0.55, x + sw - 2, y + 0.99, Color(0.40, 0.40, 0.38))
		else:
			_r(img, k, x + 2, 12, x + sw - 3, 30, Color(0.22, 0.25, 0.28).lerp(Color(1.0, 0.85, 0.55), 0.18), 0.25)
			for g in r.randi_range(3, 8):                                       # goods on the shelves
				var gx := x + r.randf_range(3.0, maxf(4.0, sw - 6.0))
				var gy := r.randf_range(19.0, 26.0)
				_r(img, k, gx, gy, gx + r.randf_range(0.8, 2.2), 29.0, Color.from_hsv(r.randf(), 0.5, 0.75), 0.25)
			_r(img, k, x + 2, 20.5, x + sw - 3, 20.8, Color(0.55, 0.55, 0.55), 0.25)  # shelf
			_r(img, k, x + sw / 2.0 - 3, 14, x + sw / 2.0 + 3, 31, Color(0.12, 0.10, 0.08))   # door
			_r(img, k, x + sw / 2.0 - 2.4, 14.6, x + sw / 2.0 + 2.4, 24, Color(0.20, 0.22, 0.24).lerp(Color(1.0, 0.85, 0.55), 0.15), 0.25)
		_r(img, k, x, 0, x + 0.4, 31, Color(0.55, 0.52, 0.48))
		x += sw
	return _finish(img)


## Copacabana seafront slab (2026-12-09): 4 bays x 4 floors of 32 units at 4 texels each, painted
## at native size. Neutral render, a band of pastilha tile under each window row, aluminium strip
## windows with venetian blinds at different drops, a few curtains, AC boxes, white washing on a
## line; lit flats warm at night. No toy colour squares.
static func _slab(wall: Color, r: RandomNumberGenerator) -> ImageTexture:
	var k := 4
	var img := _page(128, 128, k, wall)
	var tile: Color = PASTILHA[r.randi() % PASTILHA.size()]
	var alu := Color(0.72, 0.73, 0.72)
	var blind := Color(0.90, 0.89, 0.84) if r.randf() < 0.6 else Color(0.80, 0.78, 0.70)
	for f in 4:
		for b in 4:
			var x0 := b * 32
			var y0 := f * 32
			# Slab edge and the tiled spandrel under the window.
			_r(img, k, x0, y0, x0 + 31, y0 + 1, wall.darkened(0.30))
			_r(img, k, x0, y0 + 25, x0 + 31, y0 + 31, tile)
			for ty in range(25, 32):
				_r(img, k, x0, y0 + ty, x0 + 31, y0 + ty + 0.12, tile.darkened(0.18))
			for tx in range(0, 32):
				_r(img, k, x0 + tx, y0 + 25, x0 + tx + 0.12, y0 + 31, tile.darkened(0.18))
			# Strip window: aluminium frame, dark glass or a lit room, mullions.
			var lit := r.randf() < 0.22
			var glass := Color(1.0, 0.80, 0.50) if lit else Color(0.15, 0.18, 0.21)
			var gid := 0.25 if lit else 1.0
			_r(img, k, x0 + 1, y0 + 4, x0 + 30, y0 + 23, alu)
			_r(img, k, x0 + 1.6, y0 + 4.6, x0 + 29.4, y0 + 22.4, glass, gid)
			if lit and r.randf() < 0.5:
				_r(img, k, x0 + 1.6, y0 + 4.6, x0 + 6, y0 + 22.4, Color(0.95, 0.88, 0.70), 0.25)    # a pale curtain against the light
			# Venetian blinds, each pane at its own drop.
			for pane in 2:
				var px0 := x0 + 1.6 + pane * 14.0
				var drop := r.randf_range(0.0, 17.8) if r.randf() < 0.8 else 17.8
				var y := y0 + 4.6
				while y < y0 + 4.6 + drop:
					_r(img, k, px0, y, px0 + 13.8, y + 0.5, blind)
					_r(img, k, px0, y + 0.5, px0 + 13.8, y + 0.74, blind.darkened(0.25))
					y += 0.75
			_r(img, k, x0 + 15.4, y0 + 4.6, x0 + 15.9, y0 + 22.4, alu)
			if r.randf() < 0.28:
				var ax := x0 + r.randf_range(4.0, 20.0)                                   # AC box in the spandrel
				_r(img, k, ax, y0 + 23.5, ax + 7, y0 + 29, Color(0.80, 0.80, 0.76))
				for g in 5:
					_r(img, k, ax + 0.6, y0 + 24.3 + g, ax + 6.4, y0 + 24.6 + g, Color(0.45, 0.45, 0.43))
			if r.randf() < 0.08:
				_r(img, k, x0 + 2, y0 + 9, x0 + 29, y0 + 9.2, Color(0.35, 0.35, 0.35))   # washing line, white and pale
				for w in 4:
					var wc: Color = [Color(0.95, 0.95, 0.92), Color(0.85, 0.88, 0.92), Color(0.92, 0.90, 0.82)][r.randi() % 3]
					_r(img, k, x0 + 3 + w * 6.5, y0 + 9.2, x0 + 6 + w * 6.5, y0 + 13 + r.randf() * 2.0, wc)
	# Soft weathering: rain streaks down from the slab edges.
	for n in 60:
		var x := r.randf_range(0.0, 127.0)
		var y := float(r.randi_range(0, 3) * 32 + 2)
		var l := r.randf_range(3.0, 20.0)
		_r(img, k, x, y, x + 0.25, minf(y + l, 127.0), wall.darkened(0.06))
	return _finish(img)


## Inner-street walls (Rio reference doc enrichment 10, Env Bible Cidade de Deus decay): a strip
## of the building's own wall, grimy, with brush-painted slogans in plain caps (invented, period in
## tone, no real party or person) or layers of torn lambe-lambe posters. 64 x 16 units, 8 texels.
const SLOGANS := ["ABAIXO A CARESTIA", "O POVO NÃO ESQUECE", "LIBERDADE JÁ", "ANISTIA", "CHEGA DE MEDO", "VOTE NULO",
	"QUEREMOS ÔNIBUS", "A RUA É NOSSA", "BLACK RIO", "O MORRO DESCE", "SAMBA NO PÉ", "PAZ E AMOR"]
const POSTERS := ["BAILE", "SHOW", "SAMBA", "FORRÓ", "CINEMA", "LUTA LIVRE", "SOUL", "GAFIEIRA"]


static func _picha(wall: Color, n: int, r: RandomNumberGenerator) -> ImageTexture:
	var k := 8
	var img := _page(64, 16, k, wall)
	for i in 40:                                              # grime runs and damp at the foot
		var x := r.randf_range(0.0, 63.0)
		_r(img, k, x, r.randf_range(0.0, 8.0), x + r.randf_range(0.2, 0.8), 15.99, wall.darkened(r.randf_range(0.04, 0.12)))
	_r(img, k, 0, 12.5, 63.99, 15.99, wall.darkened(0.18))
	if n < 3:
		# Lambe-lambe posters, pasted over each other, corners torn off.
		var x := r.randf_range(1.0, 6.0)
		while x < 58.0:
			var w := r.randf_range(7.0, 11.0)
			var paper: Color = [Color(0.95, 0.88, 0.35), Color(0.92, 0.90, 0.84), Color(0.92, 0.55, 0.62), Color(0.60, 0.80, 0.62),
				Color(0.95, 0.62, 0.22)][r.randi() % 5]
			var y0 := r.randf_range(0.8, 3.0)
			var y1 := y0 + r.randf_range(9.0, 11.5)
			_r(img, k, x, y0, x + w, y1, paper)
			var ink := Color(0.08, 0.08, 0.10) if paper.get_luminance() > 0.5 else Color(0.95, 0.94, 0.90)
			_letters(img, k, x + w * 0.5, y0 + 1.0, 2.6, POSTERS[r.randi() % POSTERS.size()], ink, Color(0, 0, 0, 0), FONT_PAINT, w - 1.0)
			_r(img, k, x + 1.0, y0 + 4.6, x + w - 1.0, y0 + 7.4, ink.lerp(paper, 0.4))           # the printed photo block
			_letters(img, k, x + w * 0.5, y0 + 8.0, 1.2, "SÁBADO 22H", ink, Color(0, 0, 0, 0), FONT_COND, w - 1.5)
			if r.randf() < 0.6:                                                            # a torn corner shows the wall
				var tx := x + (0.0 if r.randf() < 0.5 else w - 3.0)
				_r(img, k, tx, y1 - r.randf_range(2.0, 4.0), tx + 3.0, y1, wall.darkened(0.08))
			x += w * r.randf_range(0.7, 1.05)
	else:
		# Brush-painted slogan: plain caps, one coat, black or red, a drip or two.
		var col := Color(0.08, 0.08, 0.08) if r.randf() < 0.6 else Color(0.62, 0.10, 0.08)
		var txt: String = SLOGANS[r.randi() % SLOGANS.size()]
		_letters(img, k, 32.0 + r.randf_range(-4.0, 4.0), r.randf_range(2.5, 5.0), 5.2, txt, col, Color(0, 0, 0, 0), FONT_COND, 58.0)
		for d in 6:
			var dx := r.randf_range(6.0, 58.0)
			_r(img, k, dx, 8.0, dx + 0.15, 8.0 + r.randf_range(0.8, 3.0), col)
	return _finish(img)


## Rooftop hotel name in neon tubes on a dark frame (Copacabana night, Rio reference doc): the
## tubes read as painted letters by day and glow at night.
static func _neon(i: int, r: RandomNumberGenerator) -> ImageTexture:
	var k := 8
	var img := _page(64, 12, k, Color(0.16, 0.16, 0.17))
	var col: Color = [Color(1.0, 0.30, 0.25), Color(0.40, 0.70, 1.0), Color(0.45, 1.0, 0.65), Color(1.0, 0.45, 0.75), Color(1.0, 0.78, 0.35)][i % 5]
	_r(img, k, 0, 0, 63, 0.4, Color(0.30, 0.30, 0.30))
	_r(img, k, 0, 11.6, 63, 11.99, Color(0.30, 0.30, 0.30))
	var name: String = HOTELS[i % HOTELS.size()]
	var font := FONT_SCRIPT if i % 2 == 0 else FONT_PAINT
	_letters(img, k, 32.0, 2.0 if font == FONT_SCRIPT else 2.8, 6.4 if font == FONT_SCRIPT else 5.6, name, col, col.darkened(0.6), font, 60.0, 0.25, 0.25)
	return _finish(img)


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


## Copacabana sand (rebuilt 2026-12-09, Rio reference doc: pale fine quartz, not ochre): a
## native-resolution page with wind ripples, scuffs and footprints, mipmapped. 6 m per page.
const SAND := Color(0.76, 0.72, 0.62)
const SAND_WET := Color(0.52, 0.47, 0.38)


static func _vnoise(x: float, y: float, period: int) -> float:
	var xi := floori(x)
	var yi := floori(y)
	var fx := x - xi
	var fy := y - yi
	fx = fx * fx * (3.0 - 2.0 * fx)
	fy = fy * fy * (3.0 - 2.0 * fy)
	var x0 := posmod(xi, period) * 127
	var x1 := posmod(xi + 1, period) * 127
	var y0 := posmod(yi, period) * 311
	var y1 := posmod(yi + 1, period) * 311
	var a := fposmod(sin(float(x0 + y0)) * 43758.5453, 1.0)
	var b := fposmod(sin(float(x1 + y0)) * 43758.5453, 1.0)
	var c := fposmod(sin(float(x0 + y1)) * 43758.5453, 1.0)
	var d := fposmod(sin(float(x1 + y1)) * 43758.5453, 1.0)
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy)


static func _sand() -> ImageTexture:
	var s := 256
	var img := Image.create(s, s, false, Image.FORMAT_RGB8)
	for y in s:
		for x in s:
			var fx := float(x) / s
			var fy := float(y) / s
			# Wind ripples: long soft crests bent by low noise, faint.
			var warp := _vnoise(fx * 4.0, fy * 4.0, 4) * 3.0
			var rip := sin((fx * 10.0 + fy * 4.0) * PI + warp * 2.0) * 0.5 + 0.5
			var tone := 1.0 + (rip - 0.5) * 0.02
			tone += (_vnoise(fx * 8.0, fy * 8.0, 8) - 0.5) * 0.07
			tone += (_vnoise(fx * 32.0, fy * 32.0, 32) - 0.5) * 0.05
			var grain := fposmod(sin(float(x * 13 + y * 71)) * 9631.7, 1.0)
			tone += (grain - 0.5) * 0.06
			var c := SAND * tone
			if grain > 0.985:
				c = c.lerp(Color(0.96, 0.94, 0.88), 0.6)          # shell grit
			elif grain < 0.012:
				c = c.darkened(0.25)                               # dark grains
			img.set_pixel(x, y, c)
	# Footprints and scuffs: soft dimples with a raised rim, wrapped so the page tiles.
	var pr := RandomNumberGenerator.new()
	pr.seed = 1974
	for i in 40:
		var cx := pr.randf() * s
		var cy := pr.randf() * s
		var a := pr.randf() * TAU
		var dir := Vector2(cos(a), sin(a))
		var rad := pr.randf_range(4.5, 7.0)
		var ext := int(rad * 1.7)
		for dy in range(-ext, ext + 1):
			for dx in range(-ext, ext + 1):
				var d := Vector2(dx, dy)
				var u := d.dot(dir) / (rad * 1.6)
				var v := d.dot(Vector2(-dir.y, dir.x)) / rad
				var r2 := u * u + v * v
				if r2 >= 1.0:
					continue
				var px := posmod(int(cx) + dx, s)
				var py := posmod(int(cy) + dy, s)
				var c := img.get_pixel(px, py).darkened(0.07 * (1.0 - r2))
				if r2 > 0.7:
					c = c.lightened(0.04)
				img.set_pixel(px, py, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## The wet band at the waterline: u along the beach (6 m), v across it, dry sand at v = 0 to
## the dark glossy wet sand at v = 1, with a ragged line of tide wrack at the dry edge.
static func _wet_sand() -> ImageTexture:
	var s := 256
	return _bytes_tex(s, func(x: int, y: int) -> Color:
		var fx := float(x) / s
		var fy := float(y) / s
		var edge := 0.22 + (_vnoise(fx * 6.0, 0.5, 6) - 0.5) * 0.18 + (_vnoise(fx * 24.0, 3.5, 24) - 0.5) * 0.05
		var wet := smoothstep(edge, edge + 0.20, fy)
		var c := SAND.lerp(SAND_WET, wet * 0.75 + 0.25 * smoothstep(0.6, 1.0, fy))
		var grain := fposmod(sin(float(x * 13 + y * 71)) * 9631.7, 1.0)
		c *= 1.0 + (grain - 0.5) * 0.05 + (_vnoise(fx * 16.0, fy * 8.0, 16) - 0.5) * 0.06
		# Tide wrack: a thin dark line of weed and shell bits just above the wet line.
		var wrack := 1.0 - smoothstep(0.0, 0.012, absf(fy - edge + 0.015))
		if wrack > 0.0 and _vnoise(fx * 60.0, 1.5, 60) > 0.45:
			c = c.lerp(Color(0.36, 0.33, 0.26), wrack * 0.6)
		# Backwash streaks running down the slope in the wettest part.
		c = c.darkened(0.05 * smoothstep(0.5, 1.0, fy) * _vnoise(fx * 40.0, fy * 2.0, 40))
		return c)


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
