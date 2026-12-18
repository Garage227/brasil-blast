class_name PixelPaint
extends RefCounted
## LOOK-DEV SAMPLE: tiny helpers for painting low-res texture pages in code, the way a
## late-90s artist painted a 256 px car skin: flat fills, 1 px lines, dithered gradients,
## grime and a 3x5 pixel font for plates, door lettering and signs.

const PAINT := 1.0
const CHROME := 0.75
const GLASS := 0.5
const LAMP := 0.25

const FONT := {
	"A": "010101111101101", "B": "110101110101110", "C": "011100100100011", "D": "110101101101110",
	"E": "111100110100111", "F": "111100110100100", "G": "011100101101011", "H": "101101111101101",
	"I": "111010010010111", "J": "001001001101010", "K": "101101110101101", "L": "100100100100111",
	"M": "101111111101101", "N": "110101101101101", "O": "010101101101010", "P": "110101110100100",
	"Q": "010101101110011", "R": "110101110101101", "S": "011100010001110", "T": "111010010010010",
	"U": "101101101101111", "V": "101101101101010", "W": "101101111111101", "X": "101101010101101",
	"Y": "101101010010010", "Z": "111001010100111", "0": "111101101101111", "1": "010110010010111",
	"2": "110001010100111", "3": "110001010001110", "4": "101101111001001", "5": "111100110001110",
	"6": "011100110101010", "7": "111001010010010", "8": "010101010101010", "9": "010101011001110",
	"-": "000000111000000", " ": "000000000000000", "Á": "001010101111101", "Ã": "011110010101111",
	"Ç": "011100100011010", "Ó": "001010101101010", "É": "001111110100111", ".": "000000000000010",
	"Í": "001010010010010", "/": "001001010100100",
}

var img: Image
var rng := RandomNumberGenerator.new()
## Lettering set in a real typeface, stamped after the page is scaled up (texture_hi).
var _labels: Array = []
static var _font_cache := {}
static var _font_lock := Mutex.new()   ## districts paint signs on a worker thread (BgBuild)

const SIGN_FONT := "res://art/fonts/SairaCondensed-Bold.ttf"


func _init(w: int, h: int, base := Color(0.5, 0.5, 0.5), id := PAINT, seed_ := 1) -> void:
	img = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(base.r, base.g, base.b, id))
	rng.seed = seed_


func w() -> int:
	return img.get_width()


func h() -> int:
	return img.get_height()


func px(x: int, y: int, c: Color, id := PAINT) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, Color(c.r, c.g, c.b, id))


func get_id(x: int, y: int) -> float:
	return img.get_pixel(clampi(x, 0, w() - 1), clampi(y, 0, h() - 1)).a


func rect(x0: int, y0: int, x1: int, y1: int, c: Color, id := PAINT) -> void:
	for y in range(mini(y0, y1), maxi(y0, y1) + 1):
		for x in range(mini(x0, x1), maxi(x0, x1) + 1):
			px(x, y, c, id)


func hline(x0: int, x1: int, y: int, c: Color, id := PAINT) -> void:
	rect(x0, y, x1, y, c, id)


func vline(x: int, y0: int, y1: int, c: Color, id := PAINT) -> void:
	rect(x, y0, x, y1, c, id)


func line(a: Vector2i, b: Vector2i, c: Color, id := PAINT) -> void:
	var n := maxi(absi(b.x - a.x), absi(b.y - a.y))
	for i in n + 1:
		var t := float(i) / maxf(1.0, float(n))
		px(roundi(lerpf(a.x, b.x, t)), roundi(lerpf(a.y, b.y, t)), c, id)


func disc(cx: float, cy: float, r: float, c: Color, id := PAINT) -> void:
	for y in range(floori(cy - r), ceili(cy + r) + 1):
		for x in range(floori(cx - r), ceili(cx + r) + 1):
			if Vector2(x + 0.5 - cx, y + 0.5 - cy).length() <= r:
				px(x, y, c, id)


func ring(cx: float, cy: float, r: float, thick: float, c: Color, id := PAINT) -> void:
	for y in range(floori(cy - r), ceili(cy + r) + 1):
		for x in range(floori(cx - r), ceili(cx + r) + 1):
			var d := Vector2(x + 0.5 - cx, y + 0.5 - cy).length()
			if d <= r and d > r - thick:
				px(x, y, c, id)


## Only pixels whose material id is `only_id` (e.g. paint) are touched.
func shade(x0: int, y0: int, x1: int, y1: int, f: Callable, only_id := -1.0) -> void:
	for y in range(maxi(0, y0), mini(h() - 1, y1) + 1):
		for x in range(maxi(0, x0), mini(w() - 1, x1) + 1):
			var c := img.get_pixel(x, y)
			if only_id >= 0.0 and absf(c.a - only_id) > 0.05:
				continue
			var nc: Color = f.call(x, y, c)
			img.set_pixel(x, y, Color(nc.r, nc.g, nc.b, c.a))


## Ordered 4x4 dither threshold (0..1) for gradients without banding.
static func bayer(x: int, y: int) -> float:
	var m := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
	return (float(m[(y % 4) * 4 + (x % 4)]) + 0.5) / 16.0


## Road dirt and paint wear: darker and browner toward the bottom, speckled.
func grime(y_from: int, y_to: int, amount: float, only_id := PAINT) -> void:
	var dirt := Color(0.30, 0.24, 0.18)
	shade(0, y_from, w() - 1, y_to, func(x: int, y: int, c: Color) -> Color:
		var t := clampf(float(y - y_from) / maxf(1.0, float(y_to - y_from)), 0.0, 1.0)
		var k := t * t * amount
		# 2026-12-07: a smooth road-dirt gradient, no dither dots (read as pixel noise at 3440x1440).
		return c.lerp(dirt, clampf(k * 0.6, 0.0, 0.45)), only_id)


func rust_spots(n: int, x0: int, y0: int, x1: int, y1: int) -> void:
	for i in n:
		var cx := rng.randi_range(x0, x1)
		var cy := rng.randi_range(y0, y1)
		var r := rng.randf_range(1.0, 2.6)
		for y in range(cy - 3, cy + 4):
			for x in range(cx - 3, cx + 4):
				var d := Vector2(x - cx, y - cy).length()
				if d < r and absf(get_id(x, y) - PAINT) < 0.05:
					px(x, y, Color(0.42, 0.22, 0.10).lerp(Color(0.25, 0.13, 0.07), rng.randf()))


## Text in the 3x5 font, `s` pixels per font pixel. Returns the width drawn.
func text(x: int, y: int, s: String, c: Color, scale := 1, id := PAINT) -> int:
	var cx := x
	for ch in s.to_upper():
		var g: String = FONT.get(ch, FONT[" "])
		for gy in 5:
			for gx in 3:
				if g[gy * 3 + gx] == "1":
					rect(cx + gx * scale, y + gy * scale, cx + gx * scale + scale - 1, y + gy * scale + scale - 1, c, id)
		cx += 4 * scale
	return cx - x


## The same text drawn mirrored, for the right-hand flank (its texture runs nose to tail
## the other way round as seen by the viewer).
func text_flipped(x: int, y: int, s: String, c: Color, scale := 1, id := PAINT) -> void:
	var tw := text_width(s, scale)
	var tmp := PixelPaint.new(tw, 5 * scale, Color(0, 0, 0), 0.0)
	tmp.text(0, 0, s, Color(1, 1, 1), scale, 1.0)
	tmp.img.flip_x()
	for yy in 5 * scale:
		for xx in tw:
			if tmp.img.get_pixel(xx, yy).a > 0.5:
				px(x + xx, y + yy, c, id)


func duplicate_paint() -> PixelPaint:
	var p := PixelPaint.new(1, 1)
	p.img = img.duplicate() as Image
	p.rng.seed = rng.seed
	return p


## Sign lettering in a real typeface: centred on `cx`, cap block `height` page pixels tall
## starting at `y`, squeezed to `max_w` if given. Drawn at the final (scaled-up) resolution
## by texture_hi(), so it stays sharp at 3440x1440. texture() ignores it.
func text_hi(cx: float, y: float, height: float, s: String, c: Color, id := PAINT, max_w := 0.0, font := SIGN_FONT, flip := false) -> void:
	_labels.append({"cx": cx, "y": y, "h": height, "s": s.to_upper(), "c": c, "id": id, "max_w": max_w, "font": font, "flip": flip})


## Car pages at native resolution: edge-aware x4 (EPX copies texels, never blends, so the
## alpha material ids stay exact), real-type lettering, no mipmaps (car paint reads ids per texel).
func texture_car() -> ImageTexture:
	var m := epx2(epx2(img.duplicate() as Image))
	var k := float(m.get_width()) / float(w())
	for l in _labels:
		_stamp(m, l, k)
	return ImageTexture.create_from_image(m)


## Width in page pixels that text_hi would use for `s` at `height` (before any squeeze).
static func text_hi_width(s: String, height: float, font := SIGN_FONT) -> float:
	var k := 8.0
	var run := _shape(s.to_upper(), int(round(height * k / 0.72)), font)
	return float(run["w"]) / k


static func _font_rid(path: String) -> RID:
	_font_lock.lock()
	if not _font_cache.has(path):
		var f: FontFile = load(path) as FontFile if ResourceLoader.exists(path) else null
		if f == null:
			# Not imported yet (a fresh git pull launched without the editor): read the TTF itself,
			# and fall back to the sign font if even that fails.
			f = FontFile.new()
			if f.load_dynamic_font(path) != OK:
				f = load(SIGN_FONT) as FontFile
		f.get_height(16)            # creates the font's cache entry 0 in the text server
		_font_cache[path + "#f"] = f
		var rids: Array[RID] = f.get_rids()
		_font_cache[path] = rids[0]
	var rid: RID = _font_cache[path]
	_font_lock.unlock()
	return rid


## Glyph run at `px` em size: indices, pen positions, width, ascent.
static func _shape(s: String, px: int, font: String) -> Dictionary:
	var ts := TextServerManager.get_primary_interface()
	var rid := _font_rid(font)
	var gl := PackedInt32Array()
	var xs := PackedFloat32Array()
	var pen := 0.0
	for i in s.length():
		var g := ts.font_get_glyph_index(rid, px, s.unicode_at(i), 0)
		gl.append(g)
		xs.append(pen)
		pen += ts.font_get_glyph_advance(rid, px, g).x
	return {"g": gl, "x": xs, "w": pen, "asc": ts.font_get_ascent(rid, px), "px": px, "rid": rid}


static func _stamp(m: Image, l: Dictionary, k: float) -> void:
	var ts := TextServerManager.get_primary_interface()
	var cap_px: float = l["h"] * k
	var px := maxi(6, int(round(cap_px / 0.72)))            # Saira caps are ~0.72 em
	var run := _shape(l["s"], px, l["font"])
	var mw: float = l["max_w"] * k
	if mw > 0.0 and run["w"] > mw:
		px = maxi(6, int(px * mw / run["w"]))
		run = _shape(l["s"], px, l["font"])
	var rid: RID = run["rid"]
	var size := Vector2i(px, 0)
	var x0: float = l["cx"] * k - run["w"] * 0.5
	var base: float = l["y"] * k + px * 0.72
	var col: Color = l["c"]
	var id: float = l["id"]
	var flip: bool = l.get("flip", false)
	var fx := int(round(l["cx"] * k * 2.0)) - 1
	var mw_i := m.get_width()
	var mh_i := m.get_height()
	var gl: PackedInt32Array = run["g"]
	var xs: PackedFloat32Array = run["x"]
	for i in gl.size():
		var g := gl[i]
		ts.font_render_glyph(rid, size, g)
		var ti := ts.font_get_glyph_texture_idx(rid, size, g)
		if ti < 0:
			continue
		var uv := ts.font_get_glyph_uv_rect(rid, size, g)
		if uv.size.x < 1.0:
			continue
		var off := ts.font_get_glyph_offset(rid, size, g)
		var gi := ts.font_get_texture_image(rid, size, ti)
		var ox := int(round(x0 + xs[i] + off.x))
		var oy := int(round(base + off.y))
		for yy in int(uv.size.y):
			var ty := oy + yy
			if ty < 0 or ty >= mh_i:
				continue
			for xx in int(uv.size.x):
				var tx := ox + xx
				if flip:
					tx = fx - tx
				if tx < 0 or tx >= mw_i:
					continue
				var cov := gi.get_pixel(int(uv.position.x) + xx, int(uv.position.y) + yy).a
				if cov <= 0.0:
					continue
				var d := m.get_pixel(tx, ty)
				var o := Color(lerpf(d.r, col.r, cov), lerpf(d.g, col.g, cov), lerpf(d.b, col.b, cov), id if cov > 0.5 else d.a)
				m.set_pixel(tx, ty, o)


static func text_width(s: String, scale := 1) -> int:
	return s.length() * 4 * scale - scale


## Period private plate: yellow, black characters, two letters and four digits.
## `hire` = the red plate with white characters of hired vehicles (taxis, buses, lorries) in the
## same 1969-90 system (Rio reference doc enrichment 15).
## Look-dev (car_lab): plate width in page pixels; 0 = sized by the text (the game today).
static var plate_px := 0


func plate(cx: int, cy: int, reg := "GB-7412", hire := false) -> void:
	var tw := text_width(reg) if plate_px <= 0 else plate_px - 4
	rect(cx - tw / 2 - 2, cy - 4, cx + tw / 2 + 2, cy + 4, Color(0.15, 0.15, 0.13))
	rect(cx - tw / 2 - 1, cy - 3, cx + tw / 2 + 1, cy + 3, Color(0.78, 0.12, 0.10) if hire else Color(0.96, 0.80, 0.18))
	text_hi(float(cx), cy - 2.4, 4.8, reg, Color(0.96, 0.95, 0.92) if hire else Color(0.08, 0.08, 0.08), PAINT, tw + 2.0)


## With mipmaps: world and cockpit shaders sample them (nearest texel, mipmapped) so distant
## ground and walls average out instead of shimmering into a dither-like speckle. Car paint
## samples without mipmaps, because its alpha is a material id that must not blend.
func texture() -> ImageTexture:
	var m := img.duplicate() as Image
	m.generate_mipmaps()
	return ImageTexture.create_from_image(m)


## World pages at native resolution (Daniel 2026-12-07: no stretched or stair-stepped texels at
## 3440x1440). The page is painted at its design size, then scaled up x4 with two passes of an
## edge-aware 2x (EPX / Scale2x): straight edges stay crisp, diagonals and dot clusters round
## off instead of stair-stepping. `soft` pages (grain, noise, water) are scaled smoothly.
## Material detail finer than the page comes from the world shader's own grain.
func texture_hi(soft := false) -> ImageTexture:
	var m := img.duplicate() as Image
	if soft:
		m.resize(w() * 4, h() * 4, Image.INTERPOLATE_CUBIC)
	else:
		m = epx2(epx2(m))
		if maxi(w(), h()) <= 160:
			m = epx2(m)          # small pages (paving, cobbles, colonial bays) go to x8
	var k := float(m.get_width()) / float(w())
	for l in _labels:
		_stamp(m, l, k)
	m.generate_mipmaps()
	return ImageTexture.create_from_image(m)


## A page painted at its final size already (vector-drawn dials and the like): no upscale,
## real-type labels stamped 1:1, mipmapped.
func texture_native() -> ImageTexture:
	var m := img.duplicate() as Image
	for l in _labels:
		_stamp(m, l, 1.0)
	m.generate_mipmaps()
	return ImageTexture.create_from_image(m)


## Antialiased thick segment (round caps), for vector-drawn pages.
func seg_aa(a: Vector2, b: Vector2, width: float, c: Color, id := PAINT) -> void:
	var r := width * 0.5
	var x0 := maxi(0, floori(minf(a.x, b.x) - r - 1.0))
	var x1 := mini(w() - 1, ceili(maxf(a.x, b.x) + r + 1.0))
	var y0 := maxi(0, floori(minf(a.y, b.y) - r - 1.0))
	var y1 := mini(h() - 1, ceili(maxf(a.y, b.y) + r + 1.0))
	var ab := b - a
	var l2 := maxf(ab.length_squared(), 1e-6)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var p := Vector2(x + 0.5, y + 0.5)
			var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
			var cov := clampf(r - p.distance_to(a + ab * t) + 0.5, 0.0, 1.0)
			if cov > 0.0:
				var d := img.get_pixel(x, y)
				img.set_pixel(x, y, Color(lerpf(d.r, c.r, cov), lerpf(d.g, c.g, cov), lerpf(d.b, c.b, cov), id if cov > 0.5 else d.a))


## Scale2x on an RGBA8 image (tiles: edges wrap so repeats stay seamless).
static func epx2(src: Image) -> Image:
	var sw := src.get_width()
	var sh := src.get_height()
	if src.get_format() != Image.FORMAT_RGBA8:
		src = src.duplicate() as Image
		src.convert(Image.FORMAT_RGBA8)
	var px32 := src.get_data().to_int32_array()
	var ow := sw * 2
	var o32 := PackedInt32Array()
	o32.resize(ow * sh * 2)
	for y in sh:
		var yu := ((y - 1 + sh) % sh) * sw
		var yd := ((y + 1) % sh) * sw
		var yc := y * sw
		var r0 := y * 2 * ow
		var r1 := r0 + ow
		for x in sw:
			var p := px32[yc + x]
			var a := px32[yu + x]
			var b := px32[yc + (x + 1) % sw]
			var c := px32[yc + (x - 1 + sw) % sw]
			var dd := px32[yd + x]
			var x2 := x * 2
			if a == dd or b == c:              # no edge through this texel (the common case)
				o32[r0 + x2] = p
				o32[r0 + x2 + 1] = p
				o32[r1 + x2] = p
				o32[r1 + x2 + 1] = p
				continue
			o32[r0 + x2] = a if c == a else p
			o32[r0 + x2 + 1] = b if a == b else p
			o32[r1 + x2] = c if dd == c else p
			o32[r1 + x2 + 1] = dd if b == dd else p
	return Image.create_from_data(ow, sh * 2, false, Image.FORMAT_RGBA8, o32.to_byte_array())
