class_name InteriorPaint
extends RefCounted
## Hand-painted textures for the cockpit: vinyl grain, tuck-and-roll pleats, wood veneer,
## engine-turned aluminium, loop carpet, perforated headliner, numbered gauge dials and a
## radio faceplate. Plus a trim theme per car, so each car's cabin has its own character.
## Greyscale tiles are tinted per material (one material per texture and colour); wood,
## aluminium and dials carry their own colour and take a white tint.

const SHADER := preload("res://art/interior.gdshader")

static var _mats := {}
static var _tex := {}


## Interior colours and textures per car model.
static func theme(kind: String, paint: Color) -> Dictionary:
	var t := {
		"vinyl": Color(0.17, 0.155, 0.14), "pad": Color(0.21, 0.19, 0.17), "seat": Color(0.18, 0.165, 0.15),
		"trim": Color(0.20, 0.18, 0.16), "headliner": Color(0.70, 0.66, 0.58), "carpet": Color(0.24, 0.20, 0.17),
		"strip": "wood", "dash_paint": false,
		# Body colour on the inside of the pillars, but in shade and dulled toward the trim: at 0.30
		# the orange A-pillars framed every cockpit shot brighter than the road (ch1 assessment).
		"pillar": paint.darkened(0.55).lerp(Color(0.20, 0.18, 0.16), 0.35),
	}
	match kind:
		"rival", "cometa", "furacao", "viuva":         # cognac vinyl, turned-aluminium strip
			t.merge({"seat": Color(0.45, 0.24, 0.12), "trim": Color(0.38, 0.20, 0.10), "carpet": Color(0.22, 0.13, 0.08), "strip": "alu"}, true)
		"besouro", "beetle", "besouro_civ":   # painted steel dash, grey cloth, no veneer
			t.merge({"vinyl": paint.darkened(0.25), "pad": paint.darkened(0.35), "seat": Color(0.30, 0.30, 0.29),
				"trim": Color(0.26, 0.26, 0.25), "headliner": Color(0.78, 0.75, 0.66), "strip": "paint", "dash_paint": true}, true)
		"sedan", "cab", "police_sedan":       # blue-grey cloth, wood
			t.merge({"seat": Color(0.22, 0.26, 0.32), "trim": Color(0.20, 0.24, 0.30), "carpet": Color(0.12, 0.14, 0.18)}, true)
		"wagon":
			t.merge({"seat": Color(0.36, 0.25, 0.15), "trim": Color(0.30, 0.20, 0.12), "carpet": Color(0.20, 0.14, 0.09)}, true)
	return t


## Material for one texture key in one colour, cached.
static func material(key: String, tint := Color(1, 1, 1)) -> ShaderMaterial:
	var id := key + "|" + tint.to_html(false)
	if _mats.has(id):
		return _mats[id]
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("tex", texture(key))
	m.set_shader_parameter("tint", tint)
	var metres := {"vinyl": Vector2(0.30, 0.30), "pleats": Vector2(0.40, 0.40), "wood": Vector2(0.60, 0.12),
		"alu": Vector2(0.12, 0.12), "carpet": Vector2(0.25, 0.25), "headliner": Vector2(0.12, 0.12), "flat": Vector2(1, 1)}
	m.set_shader_parameter("metres", metres.get(key, Vector2(0.3, 0.3)))
	m.set_shader_parameter("roughness", 0.35 if key in ["alu", "wood"] else 0.85)
	_mats[id] = m
	return m


static func texture(key: String) -> ImageTexture:
	if _tex.has(key):
		return _tex[key]
	var pp: PixelPaint
	match key:
		"vinyl":                          # leather-grain: soft mottling
			pp = PixelPaint.new(32, 32, Color(1, 1, 1), PixelPaint.PAINT, 3)
			for y in 32:
				for x in 32:
					var v := 0.95 + 0.05 * pp.rng.randf()
					if PixelPaint.bayer(x, y) < 0.12:
						v -= 0.03
					pp.px(x, y, Color(v, v, v))
		"pleats":                         # tuck-and-roll: vertical rolls with dark seams
			pp = PixelPaint.new(32, 32, Color(1, 1, 1), PixelPaint.PAINT, 4)
			for x in 32:
				var k := x % 8
				var v := 0.70 + 0.30 * sin(PI * float(k) / 8.0)
				if k == 0:
					v = 0.40
				for y in 32:
					var w := v - 0.05 * pp.rng.randf()
					pp.px(x, y, Color(w, w, w))
		"wood":                           # walnut veneer
			pp = PixelPaint.new(64, 16, Color(0.42, 0.24, 0.12), PixelPaint.PAINT, 5)
			for y in 16:
				for x in 64:
					var g := sin(float(x) * 0.18 + sin(float(y) * 0.9 + float(x) * 0.05) * 2.2)
					var c := Color(0.42, 0.24, 0.12).darkened(0.25 * (0.5 + 0.5 * g)).lightened(0.06 * pp.rng.randf())
					pp.px(x, y, c)
		"alu":                            # engine-turned swirls
			pp = PixelPaint.new(16, 16, Color(0.62, 0.62, 0.60), PixelPaint.PAINT, 6)
			for cy in [4.0, 12.0]:
				for cx in [4.0, 12.0]:
					pp.ring(cx, cy, 3.5, 1.0, Color(0.78, 0.78, 0.75))
					pp.disc(cx, cy, 1.0, Color(0.70, 0.70, 0.68))
		"carpet":
			pp = PixelPaint.new(16, 16, Color(1, 1, 1), PixelPaint.PAINT, 7)
			for y in 16:
				for x in 16:
					var v := 0.75 + 0.25 * pp.rng.randf()
					pp.px(x, y, Color(v, v, v))
		"headliner":                      # perforated vinyl: fine staggered pinholes on a soft grain
			pp = PixelPaint.new(16, 16, Color(1, 1, 1), PixelPaint.PAINT, 8)
			for y in 16:
				for x in 16:
					var v := 0.94 + 0.06 * pp.rng.randf()
					if y % 4 == 1 and (x + (y / 4) * 2) % 4 == 1:
						v = 0.80
					pp.px(x, y, Color(v, v, v))
		"speedo", "tacho":
			pp = _dial(key == "speedo")
		"radio":
			pp = _radio()
		_:
			pp = PixelPaint.new(2, 2, Color(1, 1, 1))
	# Native-resolution pages (Daniel 2026-12-07): grain tiles scale smoothly, the dials and
	# radio edge-aware, with the dial numbers set in real type at the final size.
	var t := pp.texture_native() if key in ["speedo", "tacho"] else pp.texture_hi(key in ["vinyl", "pleats", "wood", "carpet", "headliner"])
	_tex[key] = t
	return t


## Cream dial, black ticks and numbers round a 270° sweep, red zone on the tacho. Drawn as
## vector shapes at 512 px (antialiased), numbers in real type: it fills the cockpit view.
static func _dial(speedo: bool) -> PixelPaint:
	var s := 512
	var k := 8.0                                       # design units are the old 64 px page
	var pp := PixelPaint.new(s, s, Color(0, 0, 0), PixelPaint.PAINT, 9)
	var c := s * 0.5
	var cream := Color(0.93, 0.89, 0.74)
	var bezel := Color(0.06, 0.06, 0.06)
	var red_c := Color(0.75, 0.06, 0.04)
	for y in s:
		for x in s:
			var r := Vector2(x + 0.5 - c, y + 0.5 - c).length()
			var face := clampf(29.5 * k - r + 0.5, 0.0, 1.0)
			var col := bezel.lerp(cream, face)
			if not speedo and r > 27.2 * k and r < 29.0 * k:   # red zone band
				var ang := fposmod(rad_to_deg(atan2(-(y + 0.5 - c), x + 0.5 - c)), 360.0)
				var f := (225.0 - (ang if ang <= 225.0 else ang - 360.0)) / 270.0
				if f >= 0.78 and f <= 1.0:
					col = col.lerp(red_c, clampf(minf(r - 27.2 * k, 29.0 * k - r), 0.0, 1.0))
			pp.img.set_pixel(x, y, Color(col.r, col.g, col.b, PixelPaint.PAINT))
	var n := 21
	for i in n:
		var f := float(i) / float(n - 1)
		var ang := deg_to_rad(225.0 - 270.0 * f)
		var d := Vector2(cos(ang), -sin(ang))
		var red := not speedo and f >= 0.78
		var col := red_c if red else Color(0.06, 0.06, 0.07)
		var major := i % 2 == 0
		var l0 := 22.0 if major else 25.0
		pp.seg_aa(Vector2(c, c) + d * l0 * k, Vector2(c, c) + d * 28.0 * k, (1.6 if major else 1.0) * k, col)
		if i % 4 == 0:
			var label := str(i * 10) if speedo else str(i / 4)
			pp.text_hi(c + d.x * 15.5 * k, c + d.y * 15.5 * k - 2.4 * k, 4.8 * k, label, col)
	pp.text_hi(c, 43.0 * k, 3.6 * k, "KM/H" if speedo else "RPM", Color(0.30, 0.28, 0.24))
	return pp


## Push-button AM radio: chrome bezel, tuning window with a frequency scale, two knobs.
static func _radio() -> PixelPaint:
	var pp := PixelPaint.new(64, 16, Color(0.72, 0.72, 0.68), PixelPaint.CHROME, 10)
	pp.rect(1, 1, 62, 14, Color(0.55, 0.55, 0.52))
	pp.disc(6.5, 7.5, 4.0, Color(0.10, 0.10, 0.10))
	pp.disc(57.5, 7.5, 4.0, Color(0.10, 0.10, 0.10))
	pp.rect(13, 3, 50, 8, Color(0.20, 0.16, 0.08))
	for x in range(15, 49, 3):
		pp.px(x, 4, Color(0.95, 0.80, 0.45))
	pp.vline(31, 3, 8, Color(0.85, 0.12, 0.06))
	for k in 5:
		pp.rect(14 + k * 7, 10, 18 + k * 7, 13, Color(0.12, 0.12, 0.12))
	return pp
