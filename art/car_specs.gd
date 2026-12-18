class_name CarSpecs
extends RefCounted
## LOOK-DEV SAMPLE: four period cars built with LoftCar and painted like 256 px skins.
## Invented lookalikes only: shapes are generic to their class and era, badges and lettering
## are invented. Hero "Ventania SS" fastback, a beetle, a sedan, and a police wagon.

## Look-dev 2026-12-17: the Blender bodies cut door gaps and carry chrome strips as geometry, so
## the painted door lines and chrome rows (stair-stepped texels at 3440x1440) are skipped.
static var geo_trim := false
const GLASS_C := Color(0.17, 0.23, 0.28)
const CHROME_C := Color(0.86, 0.86, 0.82)
const SEAL_C := Color(0.045, 0.045, 0.045)     ## window rubber
const BLACK := Color(0.05, 0.05, 0.05)
const RUBBER := Color(0.09, 0.09, 0.09)


# ---------------------------------------------------------------- mapping helpers

static func zx(spec: Dictionary, pp: PixelPaint, z: float) -> int:
	return roundi((z - float(spec.z.x)) / (float(spec.z.y) - float(spec.z.x)) * pp.w() - 0.5)


static func yy(spec: Dictionary, pp: PixelPaint, y: float) -> int:
	return roundi((1.0 - y / float(spec.tex_h)) * pp.h() - 0.5)


static func z_of(spec: Dictionary, pp: PixelPaint, x: int) -> float:
	return float(spec.z.x) + (x + 0.5) / pp.w() * (float(spec.z.y) - float(spec.z.x))


static func y_of(spec: Dictionary, pp: PixelPaint, row: int) -> float:
	return (1.0 - (row + 0.5) / pp.h()) * float(spec.tex_h)


static func x_of_top(spec: Dictionary, pp: PixelPaint, row: int) -> float:
	return ((row + 0.5) / pp.h() - 0.5) * 2.0 * float(spec.tex_hw)


## Top-page row for a lateral offset x (m). Rows run across the car, so this scales by h().
## (Until 2026-12-07 it used w(), which put every row past the page: stripes, roof vinyl,
## spines and roof numbers on the top pages never rendered.)
static func xf(spec: Dictionary, pp: PixelPaint, x: float) -> int:
	return roundi((0.5 + x / (2.0 * float(spec.tex_hw))) * pp.h() - 0.5)


# ---------------------------------------------------------------- generic painting

## Paint with a soft vertical gradient (sun on the shoulder, shade toward the sills), a 1 px
## highlight under the beltline crease, dark wheel-well openings and a darker arch lip.
static func side_base(spec: Dictionary, pp: PixelPaint, paint: Color) -> void:
	for x in pp.w():
		var z := z_of(spec, pp, x)
		var belt := LoftCar.prof(spec.belt, z)
		var bot := LoftCar.bottom(spec, z)
		for row in pp.h():
			var y := y_of(spec, pp, row)
			var c := paint
			var t := clampf((belt - y) / maxf(0.2, belt - float(spec.clear)), 0.0, 1.0)
			c = c.lightened(0.10 * (1.0 - t)).darkened(0.22 * t * t)
			if PixelPaint.bayer(x, row) < 0.5 * t * t:
				c = c.darkened(0.06)
			if absf(y - (belt - 0.05)) < 0.009:
				c = c.lightened(0.18)
			if y < bot + 0.035 and bot > float(spec.clear) + 0.02 and not CarParts.detail:   # geometry cuts the arch when detailed
				c = c.darkened(0.45)
			if y < bot and not CarParts.detail:
				# Detailed cars cut the arch in geometry; black texels under the cut bled onto the
				# panel edge as a stair-stepped dark fringe at 3440x1440 (2026-12-07).
				c = Color(0.04, 0.04, 0.04)
			pp.px(x, row, c)


## Side glass between z0 and z1 wherever the cabin rises above the beltline, framed in chrome,
## with pillars (paint) at the given z positions.
static func side_glass(spec: Dictionary, pp: PixelPaint, z0: float, z1: float, pillars: Array, pillar_col: Color, frame := true) -> void:
	if not spec.has("_sw"):
		spec["_sw"] = []
	(spec["_sw"] as Array).append([z0, z1, pillars, frame])
	for x in range(zx(spec, pp, z0), zx(spec, pp, z1) + 1):
		var z := z_of(spec, pp, x)
		var belt := LoftCar.prof(spec.belt, z)
		var top := LoftCar.prof(spec.top, z)
		var y0 := belt + 0.05
		var y1 := top - 0.05
		if y1 - y0 < 0.06:
			continue
		var pd := 9.0
		for pz in pillars:
			pd = minf(pd, absf(z - float(pz)) - 0.045)
		for row in range(yy(spec, pp, y1) - 2, yy(spec, pp, y0) + 3):
			var y := y_of(spec, pp, row)
			var d := minf(minf(y - y0, y1 - y), minf(minf(z - z0, z1 - z), pd))
			if d > 0.03:
				var g := GLASS_C.lightened(0.12 * clampf((y - y0) / (y1 - y0), 0.0, 1.0))
				pp.px(x, row, g, PixelPaint.GLASS)
			elif pd < 0.03 and y > y0 - 0.03 and y < y1 + 0.03:
				pp.px(x, row, pillar_col)


static func top_base(spec: Dictionary, pp: PixelPaint, paint: Color) -> void:
	for x in pp.w():
		for row in pp.h():
			var xx := absf(x_of_top(spec, pp, row))
			var c := paint.lightened(0.14 - 0.12 * xx / float(spec.tex_hw))
			pp.px(x, row, c)


## Glass on the top texture (windscreens, rear windows) between z0 and z1, inset from the
## cabin edge by `inset` m; wiper lines optional. Car-surface pass 2 (2026-12-07): the window
## outline is no longer painted texel by texel (it stair-stepped into long dashes at 3440x1440).
## The window is recorded in spec._tw and drawn by the shader from a distance field
## (glass_sdf), so its edge and rubber seal are clean lines at any size. Only the glass well
## inside the outline is painted here, for its colour gradient.
static func top_glass(spec: Dictionary, pp: PixelPaint, z0: float, z1: float, wipers := false, defrost := false, inset := 0.07) -> void:
	if not spec.has("_tw"):
		spec["_tw"] = []
	(spec["_tw"] as Array).append([z0, z1, inset])
	var x0 := zx(spec, pp, z0)
	var x1 := zx(spec, pp, z1)
	for x in range(x0, x1 + 1):
		var z := z_of(spec, pp, x)
		var half := LoftCar.section(spec, z)[7].x - inset
		for row in pp.h():
			var d := minf(half - absf(x_of_top(spec, pp, row)), minf(z - z0, z1 - z))
			if d > 0.0:
				var g := GLASS_C.lightened(0.06 + 0.12 * float(x - x0) / maxf(1.0, float(x1 - x0)))
				if defrost and (x - x0) % 3 == 1 and x > x0 + 1 and x < x1 - 1:
					g = g.darkened(0.25)
				pp.px(x, row, g, PixelPaint.GLASS if d > 0.03 else PixelPaint.PAINT)
	# Wipers: diagonal texel lines stair-step at native res; left to geometry (none yet).
	if wipers:
		pass


## Signed distance (m, + inside glass) to the nearest window edge, sampled at each texel of a
## w x h page: the top page (windscreens, rear windows) or the side page (side glass, pillars).
## Stored as R8 around 0.5 over +-SDF_RANGE and sampled bilinear, so the edge is a smooth line.
const SDF_RANGE := 0.3

static func glass_sdf(spec: Dictionary, w: int, h: int, top: bool) -> ImageTexture:
	var img := Image.create(w, h, false, Image.FORMAT_R8)
	var zr: Vector2 = spec.z
	var wins: Array = spec.get("_tw" if top else "_sw", [])
	for x in w:
		var z := zr.x + (x + 0.5) / w * (zr.y - zr.x)
		var sec := LoftCar.section(spec, z)
		var belt := LoftCar.prof(spec.belt, z)
		var topy := LoftCar.prof(spec.top, z)
		for row in h:
			var d := -SDF_RANGE
			for wv in wins:
				var win: Array = wv
				var z0: float = win[0]
				var z1: float = win[1]
				var dz := minf(z - z0, z1 - z)
				var dd: float
				if top:
					var xx := ((row + 0.5) / h - 0.5) * 2.0 * float(spec.tex_hw)
					dd = minf(sec[7].x - float(win[2]) - absf(xx), dz)
				else:
					var y := (1.0 - (row + 0.5) / h) * float(spec.tex_h)
					dd = minf(minf(y - (belt + 0.05), (topy - 0.05) - y), dz)
					if topy - belt - 0.1 < 0.06:
						dd = minf(dd, -0.05)
					for pz in win[2]:
						dd = minf(dd, absf(z - float(pz)) - 0.045)
				d = maxf(d, dd)
			img.set_pixel(x, row, Color(clampf(0.5 + d / (2.0 * SDF_RANGE), 0.0, 1.0), 0, 0))
	return ImageTexture.create_from_image(img)


static func door_line(spec: Dictionary, pp: PixelPaint, z: float, y0: float, y1: float, col := Color(0.0, 0.0, 0.0)) -> void:
	if geo_trim:
		return
	var x := zx(spec, pp, z)
	for row in range(yy(spec, pp, y1), yy(spec, pp, y0) + 1):
		var c := pp.img.get_pixel(x, row)
		if absf(c.a - PixelPaint.PAINT) < 0.05:
			pp.px(x, row, c.darkened(0.55) if col == Color(0, 0, 0) else col)


static func handle(spec: Dictionary, pp: PixelPaint, z: float, y: float) -> void:
	var x := zx(spec, pp, z)
	var r := yy(spec, pp, y)
	pp.hline(x - 3, x + 3, r, CHROME_C, PixelPaint.CHROME)
	pp.hline(x - 2, x + 2, r + 1, BLACK)


## Chrome strip along the body between z0 and z1 at height y.
static func trim(spec: Dictionary, pp: PixelPaint, z0: float, z1: float, y: float, thick := 1) -> void:
	if geo_trim:
		return
	var r := yy(spec, pp, y)
	for x in range(zx(spec, pp, z0), zx(spec, pp, z1) + 1):
		var z := z_of(spec, pp, x)
		if y < LoftCar.bottom(spec, z) + 0.03:
			continue
		for k in thick:
			pp.px(x, r + k, CHROME_C.darkened(0.15 * k), PixelPaint.CHROME)


static func lamp(pp: PixelPaint, cx: float, cy: float, r: float, lens: Color) -> void:
	pp.disc(cx, cy, r + 1.0, CHROME_C, PixelPaint.CHROME)
	pp.disc(cx, cy, r, lens.darkened(0.15), PixelPaint.LAMP)
	pp.disc(cx - r * 0.3, cy - r * 0.3, maxf(0.8, r * 0.35), lens.lightened(0.5), PixelPaint.LAMP)


static func flanks(left: PixelPaint, lettering: Array) -> Dictionary:
	## lettering: [[x, y, text, colour, scale], ...] drawn readable on both flanks.
	if lettering.is_empty():                       # nothing to mirror: both flanks share one page
		var t := left.texture_car()
		return {"side": t, "side_r": t}
	var right := left.duplicate_paint()
	for l in lettering:
		var sc: int = l[4]
		var cx: float = float(l[0]) + PixelPaint.text_width(l[2], sc) * 0.5
		left.text_hi(cx, float(l[1]), 5.0 * sc, l[2], l[3])
		right.text_hi(cx, float(l[1]), 5.0 * sc, l[2], l[3], PixelPaint.PAINT, 0.0, PixelPaint.SIGN_FONT, true)
	return {"side": left.texture_car(), "side_r": right.texture_car()}


# ---------------------------------------------------------------- hero: Ventania SS fastback

static func hero_spec(paint := Color(0.70, 0.09, 0.06)) -> Dictionary:
	return {
		"name": "VentaniaSS", "paint": paint,
		"z": Vector2(-2.24, 2.56), "axles": Vector2(-1.22, 1.47), "wheel_r": 0.335, "wheel_w": 0.23,
		"track": 0.77, "clear": 0.22, "roof_hw": 0.72, "crown": 0.025, "tex_h": 1.45, "tex_hw": 0.95,
		"rim": "mag", "rim_col": Color(0.30, 0.30, 0.31),
		"hw": [Vector2(-2.24, 0.84), Vector2(-2.10, 0.89), Vector2(-1.6, 0.905), Vector2(0.9, 0.905), Vector2(1.45, 0.925), Vector2(2.3, 0.91), Vector2(2.56, 0.86)],
		"top": [Vector2(-2.24, 0.70), Vector2(-2.20, 0.86), Vector2(-2.05, 0.90), Vector2(-1.0, 0.93), Vector2(-0.95, 0.95),
			Vector2(-0.48, 1.30), Vector2(-0.30, 1.34), Vector2(0.45, 1.33), Vector2(1.05, 1.16), Vector2(1.70, 0.97), Vector2(2.40, 0.94), Vector2(2.50, 0.925), Vector2(2.56, 0.76)],
		"belt": [Vector2(-2.24, 0.64), Vector2(-2.16, 0.86), Vector2(-1.0, 0.90), Vector2(1.6, 0.92), Vector2(2.45, 0.91), Vector2(2.56, 0.76)],
		"painter": hero_paint, "extras": hero_extras,
	}.merged(CarParts.nose_spec() if geo_trim else {})


static func hero_paint(spec: Dictionary) -> Dictionary:
	var paint: Color = spec.paint
	var side := PixelPaint.new(256, 80, paint, PixelPaint.PAINT, 74)
	side_base(spec, side, paint)
	side_glass(spec, side, -0.90, 1.10, [0.30], paint)
	door_line(spec, side, -0.92, 0.32, 0.90)
	door_line(spec, side, 0.30, 0.32, 0.90)
	door_line(spec, side, -1.75, 0.55, 0.84)            # front fender seam
	handle(spec, side, 0.15, 0.82)
	trim(spec, side, -1.62, 1.08, 0.34, 2)               # rocker chrome between the arches
	trim(spec, side, -2.10, 2.40, 0.885)                 # beltline spear
	# Hockey-stick stripe: along the flank, kicking up ahead of the rear wheel. Look-dev
	# (geo_trim): a shorter kick that clears the rear arch, then on to the tail (Daniel 2026-12-17).
	var kick := 5 if geo_trim else 10
	if geo_trim:
		var xk := zx(spec, side, 0.95) + kick - 1
		for x in range(xk, zx(spec, side, 2.50)):
			for k in 3:
				side.px(x, yy(spec, side, 0.70) + k - kick + 1, BLACK if k != 1 else Color(0.95, 0.78, 0.2))
	for x in range(zx(spec, side, -1.95), zx(spec, side, 0.95)):
		for k in 3:
			side.px(x, yy(spec, side, 0.70) + k, BLACK if k != 1 else Color(0.95, 0.78, 0.2))
	for k in 3:
		var x0 := zx(spec, side, 0.95)
		for i in kick:
			side.px(x0 + i, yy(spec, side, 0.70) + k - i, BLACK if k != 1 else Color(0.95, 0.78, 0.2))
	# Fender side marker lamps.
	side.rect(zx(spec, side, -2.02), yy(spec, side, 0.66), zx(spec, side, -1.96), yy(spec, side, 0.62), Color(1.0, 0.55, 0.1), PixelPaint.LAMP)
	side.rect(zx(spec, side, 2.36), yy(spec, side, 0.66), zx(spec, side, 2.42), yy(spec, side, 0.62), Color(0.85, 0.08, 0.05), PixelPaint.LAMP)
	side.grime(yy(spec, side, 0.62), yy(spec, side, 0.2), 0.35)
	# SS badge on the front wing. Look-dev: moved ahead, clear of the wheel-arch lip.
	var fl := flanks(side, [[zx(spec, side, -1.98 if geo_trim else -1.70), yy(spec, side, 0.58), "SS", Color(0.95, 0.78, 0.2), 1]])
	# Top: twin stripes nose to tail, hood scoop opening, vinyl roof, glass.
	var top := PixelPaint.new(256, 64, paint, PixelPaint.PAINT, 75)
	top_base(spec, top, paint)
	if geo_trim and CarParts.nose_style == "opala":
		# Photos: two broad stripes either side of a narrow body-colour centre, each with a
		# pale pinstripe edge.
		for x in top.w():
			for sgn in [-1.0, 1.0]:
				var r0 := xf(spec, top, sgn * 0.05)
				var r1 := xf(spec, top, sgn * 0.34)
				for row in range(mini(r0, r1), maxi(r0, r1) + 1):
					top.px(x, row, Color(0.92, 0.90, 0.84) if row == r0 or row == r1 else BLACK)
	else:
		for x in top.w():
			for s in [-0.22, 0.22]:
				for row in range(xf(spec, top, s - 0.07), xf(spec, top, s + 0.07) + 1):
					top.px(x, row, BLACK)
	# No vinyl roof (2026-12-07): once the top page rendered, it read as a black square on the
	# roof. The roof stays body colour until hard points / weapons mount there.
	top_glass(spec, top, -0.95, -0.46, true)
	top_glass(spec, top, 0.55, 1.30, false, false, 0.17)   # 2026-12-06: was 0.50-1.62, read too big from the chase cam
	top.hline(zx(spec, top, -0.97), zx(spec, top, -0.93), xf(spec, top, 0.0), BLACK)   # cowl
	top.vline(zx(spec, top, -0.96), xf(spec, top, -0.55), xf(spec, top, 0.55), BLACK.lightened(0.08))   # cowl vent, solid
	# Front: black grille with chrome bars, quad lamps, centre badge, plate.
	var front := PixelPaint.new(64, 80, paint, PixelPaint.PAINT, 76)
	# (Look-dev v4 noses: the grille, lamps and parking lamps are all geometry in the nose
	# opening, so the page keeps only the paint and the plate.)
	if not (geo_trim and CarParts.nose_style != ""):
		front.rect(8 if geo_trim else 4, yy(spec, front, 0.73 if geo_trim else 0.76), 56 if geo_trim else 59, yy(spec, front, 0.47 if geo_trim else 0.50), BLACK)
		for y in [0.70, 0.64, 0.58, 0.53]:
			front.hline(16, 47, yy(spec, front, y), Color(0.55, 0.55, 0.52), PixelPaint.CHROME)
		for cx in ([11.8, 18.5, 45.5, 52.2] if geo_trim else [8.5, 16.5, 47.5, 55.5]):
			lamp(front, cx, yy(spec, front, 0.59 if geo_trim else 0.63), 3.0, Color(1.0, 0.95, 0.75))
		front.rect(29, yy(spec, front, 0.67), 34, yy(spec, front, 0.60), Color(0.9, 0.72, 0.2), PixelPaint.CHROME)
		front.px(31, yy(spec, front, 0.64), Color(0.8, 0.1, 0.05))
		front.px(32, yy(spec, front, 0.64), Color(0.8, 0.1, 0.05))
		for cx in [7, 56]:
			front.rect(cx - 3, yy(spec, front, 0.34), cx + 3, yy(spec, front, 0.31), Color(1.0, 0.55, 0.1), PixelPaint.LAMP)
	if geo_trim and CarParts.nose_style == "opala":
		front.rect(5, yy(spec, front, 0.375), 58, yy(spec, front, 0.20), BLACK)   # black valance under the bumper
	front.plate(32, yy(spec, front, 0.30), "VT-1974")
	# Back: tail panel, four lamps in chrome bezels, plate, fuel filler.
	var back := PixelPaint.new(64, 80, paint, PixelPaint.PAINT, 77)
	if not (geo_trim and CarParts.nose_style == "opala"):     # opala: round lamps are geometry
		back.rect(7 if geo_trim else 4, yy(spec, back, 0.74), 57 if geo_trim else 59, yy(spec, back, 0.54), BLACK)
		for cx in ([14, 24, 40, 50] if geo_trim else [9, 21, 42, 54]):
			back.rect(cx - 5, yy(spec, back, 0.71), cx + 5, yy(spec, back, 0.57), CHROME_C, PixelPaint.CHROME)
			back.rect(cx - 4, yy(spec, back, 0.70), cx + 4, yy(spec, back, 0.58), Color(0.78, 0.06, 0.04), PixelPaint.LAMP)
			back.hline(cx - 4, cx + 4, yy(spec, back, 0.64), Color(0.5, 0.03, 0.02), PixelPaint.LAMP)
		back.disc(31.5, yy(spec, back, 0.64), 3.0, CHROME_C, PixelPaint.CHROME)
	back.plate(32, yy(spec, back, 0.31), "VT-1974")
	return {"side": fl.side, "side_r": fl.side_r, "top": top.texture_car(), "front": front.texture_car(), "back": back.texture_car()}


static func hero_extras(root: Node3D, spec: Dictionary) -> void:
	var chrome := LoftCar.solid(CHROME_C, PixelPaint.CHROME)
	var black := LoftCar.solid(BLACK)
	var gun := LoftCar.solid(Color(0.16, 0.16, 0.17), PixelPaint.CHROME)
	var paint := LoftCar.solid(spec.paint)
	# Bumpers wrap round the corners; overriders; front valance. (Look-dev: the Blender body
	# brings blade bumpers and the exhaust valance, so these stay out.)
	if not geo_trim:
		LoftCar.part(root, LoftCar.bar(1.86, 0.11, 0.12, 0.04, 0.16), chrome, Vector3(0, 0.42, -2.27))
		LoftCar.part(root, LoftCar.bar(1.86, 0.11, 0.12, 0.04, -0.16), chrome, Vector3(0, 0.42, 2.61))
		for x in [-0.34, 0.34]:
			LoftCar.box(root, Vector3(x, 0.46, -2.33), Vector3(0.07, 0.20, 0.07), chrome)
			LoftCar.box(root, Vector3(x, 0.46, 2.67), Vector3(0.07, 0.20, 0.07), chrome)
	if CarParts.detail:
		CarParts.hero_front(root, spec)
		CarParts.hero_back(root, spec)
	# Hood scoop with a black mouth.
	LoftCar.box(root, Vector3(0, 0.965, -1.40), Vector3(0.36, 0.07, 0.42), paint, 0.03)
	LoftCar.box(root, Vector3(0, 0.97, -1.615), Vector3(0.30, 0.045, 0.02), black, 0.005)
	# Door mirror (driver's side), aerial, twin exhausts.
	# (Named GreenhouseMirror*: kept unmerged and hidden from the driver's own cockpit, which has its own live mirror here.)
	LoftCar.box(root, Vector3(-0.93, 0.96, -0.80), Vector3(0.10, 0.025, 0.03), chrome).name = "GreenhouseMirrorStalk"
	LoftCar.box(root, Vector3(-0.99, 1.00, -0.80), Vector3(0.05, 0.08, 0.11), chrome, 0.02).name = "GreenhouseMirrorHead"
	LoftCar.part(root, LoftCar.cylinder_x(0.006, 0.9, 4), chrome, Vector3(0.84, 1.30, 1.95), Vector3(0, 0, PI * 0.5 - 0.10))
	for x in [0.40, 0.55]:
		if geo_trim:
			CarParts.exhaust_tip(root, Vector3(x, 0.31, 2.60))
			continue
		LoftCar.part(root, LoftCar.cylinder_x(0.035, 0.22, 8), gun, Vector3(x, 0.27, 2.55), Vector3(0, PI * 0.5, 0))
		CarParts.exhaust_tip(root, Vector3(x, 0.27, 2.66))
	# Twin hood guns on a cowl mount (look-dev only: in the game the weapon system mounts guns).
	if not spec.get("show_guns", false):
		return
	for x in [-0.30, 0.30]:
		LoftCar.box(root, Vector3(x, 1.02, -1.05), Vector3(0.10, 0.10, 0.36), gun, 0.015)
		LoftCar.part(root, LoftCar.cylinder_x(0.032, 0.40, 8), gun, Vector3(x, 1.03, -1.42), Vector3(0, PI * 0.5, 0))
		LoftCar.part(root, LoftCar.cylinder_x(0.014, 0.30, 6), black, Vector3(x, 1.03, -1.74), Vector3(0, PI * 0.5, 0))
		LoftCar.box(root, Vector3(x + signf(x) * 0.09, 1.00, -1.00), Vector3(0.08, 0.10, 0.16), LoftCar.solid(Color(0.28, 0.30, 0.20)), 0.01)
	LoftCar.box(root, Vector3(0, 0.97, -1.02), Vector3(0.74, 0.03, 0.10), gun, 0.01)


# ---------------------------------------------------------------- beetle

static func beetle_spec(paint := Color(0.22, 0.40, 0.33)) -> Dictionary:
	return {
		"name": "Besouro", "paint": paint,
		"z": Vector2(-1.98, 2.08), "axles": Vector2(-1.18, 1.22), "wheel_r": 0.31, "wheel_w": 0.17,
		"track": 0.66, "clear": 0.24, "roof_hw": 0.56, "crown": 0.05, "tex_h": 1.56, "tex_hw": 0.92, "tuck": 0.9,
		"rim": "steel", "rim_col": paint, "arch_gap": 0.02,
		"hw": [Vector2(-1.98, 0.42), Vector2(-1.75, 0.58), Vector2(-1.2, 0.66), Vector2(0.9, 0.70), Vector2(1.6, 0.64), Vector2(2.08, 0.42)],
		"top": [Vector2(-1.98, 0.52), Vector2(-1.85, 0.78), Vector2(-1.4, 0.90), Vector2(-0.80, 0.99), Vector2(-0.70, 1.05),
			Vector2(-0.35, 1.42), Vector2(0.05, 1.50), Vector2(0.55, 1.45), Vector2(1.10, 1.24), Vector2(1.70, 1.00), Vector2(2.0, 0.80), Vector2(2.08, 0.55)],
		"belt": [Vector2(-1.98, 0.50), Vector2(-1.7, 0.80), Vector2(-0.7, 0.96), Vector2(0.9, 0.98), Vector2(1.7, 0.92), Vector2(2.08, 0.55)],
		"painter": beetle_paint, "extras": beetle_extras,
	}


static func beetle_paint(spec: Dictionary) -> Dictionary:
	var paint: Color = spec.paint
	var side := PixelPaint.new(224, 84, paint, PixelPaint.PAINT, 81)
	side_base(spec, side, paint)
	side_glass(spec, side, -0.62, 1.10, [0.42], paint)
	door_line(spec, side, -0.70, 0.40, 0.97)
	door_line(spec, side, 0.45, 0.40, 0.97)
	handle(spec, side, 0.30, 0.88)
	trim(spec, side, -1.5, 1.5, 0.93)
	side.grime(yy(spec, side, 0.7), yy(spec, side, 0.24), 0.6)
	# (Rust spots were texel blotches; wear is drawn by the shader now, 2026-12-07.)
	var fl := flanks(side, [])
	var top := PixelPaint.new(224, 64, paint, PixelPaint.PAINT, 82)
	top_base(spec, top, paint)
	top_glass(spec, top, -0.70, -0.36, true)
	top_glass(spec, top, 0.70, 1.10, false)
	for x in range(zx(spec, top, -1.85), zx(spec, top, -0.80)):          # hood centre spine
		top.px(x, xf(spec, top, 0.0), CHROME_C, PixelPaint.CHROME)
	for x in range(zx(spec, top, 1.45), zx(spec, top, 1.80)):            # engine lid louvres
		if x % 2 == 0:
			top.vline(x, xf(spec, top, -0.18), xf(spec, top, 0.18), BLACK)
	var front := PixelPaint.new(64, 84, paint, PixelPaint.PAINT, 83)
	front.rect(26, yy(spec, front, 0.80), 37, yy(spec, front, 0.73), Color(0.88, 0.80, 0.55), PixelPaint.CHROME)
	front.plate(32, yy(spec, front, 0.40), "BE-3311")
	var back := PixelPaint.new(64, 84, paint, PixelPaint.PAINT, 84)
	for x in range(20, 44):
		if x % 2 == 0:
			back.vline(x, yy(spec, back, 0.95), yy(spec, back, 0.88), BLACK)
	back.plate(32, yy(spec, back, 0.60), "BE-3311")
	back.grime(yy(spec, back, 0.6), yy(spec, back, 0.24), 0.8)
	return {"side": fl.side, "side_r": fl.side_r, "top": top.texture_car(), "front": front.texture_car(), "back": back.texture_car()}


## Separate fenders (lofted pods over each wheel), running boards, round lamps on the fenders.
static func beetle_extras(root: Node3D, spec: Dictionary) -> void:
	var paint: Color = spec.paint
	var chrome := LoftCar.solid(CHROME_C, PixelPaint.CHROME)
	var pmat := LoftCar.solid(paint)
	var r: float = spec.wheel_r
	for ax in [spec.axles.x, spec.axles.y]:
		var fz: float = ax
		var f := {
			"z": Vector2(fz - 0.52, fz + 0.52), "axles": Vector2(100, 100), "wheel_r": r, "clear": r - 0.02,
			"roof_hw": 0.10, "crown": 0.01, "tuck": 0.75,
			"hw": [Vector2(fz - 0.52, 0.10), Vector2(fz - 0.35, 0.155), Vector2(fz + 0.35, 0.155), Vector2(fz + 0.52, 0.10)],
			"top": [Vector2(fz - 0.52, r + 0.02), Vector2(fz - 0.38, r + 0.27), Vector2(fz - 0.15, r + 0.38), Vector2(fz + 0.15, r + 0.38), Vector2(fz + 0.38, r + 0.27), Vector2(fz + 0.52, r + 0.02)],
			"belt": [Vector2(fz - 0.52, r + 0.0), Vector2(fz - 0.38, r + 0.22), Vector2(fz, r + 0.33), Vector2(fz + 0.38, r + 0.22), Vector2(fz + 0.52, r + 0.0)],
		}
		var m := LoftCar.body_mesh(f)
		for sx in [-1.0, 1.0]:
			LoftCar.part(root, m, pmat, Vector3(sx * 0.67, 0, 0))
	for sx in [-1.0, 1.0]:
		LoftCar.box(root, Vector3(sx * 0.70, r - 0.02, 0.02), Vector3(0.16, 0.03, 1.40), LoftCar.solid(Color(0.12, 0.12, 0.12)))
		var lampm := LoftCar.solid(Color(1.0, 0.95, 0.75), PixelPaint.LAMP)
		if CarParts.detail:
			var lmb := CarParts.MB.new()
			CarParts.lamp(lmb, Vector3(sx * 0.67, 0.68, -1.53), 0.075, Color(1.0, 0.95, 0.78), -1.0, 10)
			var lmi := MeshInstance3D.new()
			lmi.name = "Lamp"
			lmi.mesh = lmb.commit()
			root.add_child(lmi)
		else:
			LoftCar.part(root, LoftCar.cylinder_x(0.085, 0.06, 12), chrome, Vector3(sx * 0.67, 0.68, -1.50), Vector3(0, PI * 0.5, 0))
			LoftCar.part(root, LoftCar.cylinder_x(0.07, 0.065, 12), lampm, Vector3(sx * 0.67, 0.68, -1.505), Vector3(0, PI * 0.5, 0))
		var tail := LoftCar.solid(Color(0.75, 0.06, 0.04), PixelPaint.LAMP)
		# Tail lamp on the rear wing's skin (it hung 3.7 cm out from the tapering wing, 2026-12-17).
		LoftCar.box(root, Vector3(sx * (LoftCar.prof(spec.hw, 1.72) * 0.97 + 0.01), 0.68, 1.72), Vector3(0.07, 0.16, 0.05), tail, 0.02)
	LoftCar.part(root, LoftCar.bar(1.50, 0.07, 0.06, 0.025, 0.06), chrome, Vector3(0, 0.40, -2.02))
	LoftCar.part(root, LoftCar.bar(1.50, 0.07, 0.06, 0.025, -0.06), chrome, Vector3(0, 0.40, 2.12))


# ---------------------------------------------------------------- four-door sedan, two-tone

static func sedan_spec(paint := Color(0.36, 0.20, 0.11), roof := Color(0.92, 0.88, 0.76)) -> Dictionary:
	return {
		"name": "Seda", "paint": paint, "roof": roof,
		"z": Vector2(-2.45, 2.55), "axles": Vector2(-1.42, 1.45), "wheel_r": 0.34, "wheel_w": 0.21,
		"track": 0.79, "clear": 0.19, "roof_hw": 0.74, "crown": 0.03, "tex_h": 1.45, "tex_hw": 0.98,
		"rim": "hubcap",
		"hw": [Vector2(-2.45, 0.86), Vector2(-2.25, 0.935), Vector2(2.25, 0.935), Vector2(2.55, 0.88)],
		"top": [Vector2(-2.45, 0.66), Vector2(-2.38, 0.80), Vector2(-1.0, 0.845), Vector2(-0.90, 0.875), Vector2(-0.38, 1.36),
			Vector2(0.85, 1.37), Vector2(1.32, 0.95), Vector2(1.45, 0.885), Vector2(2.45, 0.865), Vector2(2.55, 0.70)],
		"belt": [Vector2(-2.45, 0.62), Vector2(-2.32, 0.80), Vector2(2.42, 0.845), Vector2(2.55, 0.70)],
		"painter": sedan_paint, "extras": sedan_extras,
	}


static func sedan_paint(spec: Dictionary) -> Dictionary:
	var paint: Color = spec.paint
	var roof: Color = spec.roof
	var side := PixelPaint.new(256, 76, paint, PixelPaint.PAINT, 91)
	side_base(spec, side, paint)
	side_glass(spec, side, -0.84, 1.22, [0.22, 1.18], roof)
	for z in [-0.90, 0.22, 1.20]:
		door_line(spec, side, z, 0.30, 0.84)
	handle(spec, side, 0.05, 0.77)
	handle(spec, side, 1.02, 0.77)
	trim(spec, side, -2.30, 2.45, 0.60)          # side spear
	trim(spec, side, -1.80, 1.05, 0.30)
	side.grime(yy(spec, side, 0.55), yy(spec, side, 0.19), 0.45)
	var fl := flanks(side, [])
	var top := PixelPaint.new(256, 64, paint, PixelPaint.PAINT, 92)
	top_base(spec, top, paint)
	for x in range(zx(spec, top, -0.40), zx(spec, top, 0.88)):
		for row in top.h():
			if absf(x_of_top(spec, top, row)) < 0.78:
				top.px(x, row, roof.lightened(0.05 * float((x + row) % 7 == 0)))
	top_glass(spec, top, -0.90, -0.38, true)
	top_glass(spec, top, 0.86, 1.34, false, true)
	var front := PixelPaint.new(64, 76, paint, PixelPaint.PAINT, 93)
	front.rect(3, yy(spec, front, 0.76), 60, yy(spec, front, 0.52), Color(0.55, 0.55, 0.52), PixelPaint.CHROME)
	for row in range(yy(spec, front, 0.74), yy(spec, front, 0.54) + 1):
		if row % 2 == 0:
			front.hline(12, 51, row, BLACK)
	for cx in [7.5, 56.5]:
		lamp(front, cx, yy(spec, front, 0.64), 4.0, Color(1.0, 0.95, 0.75))
	front.plate(32, yy(spec, front, 0.30), "GD-2087")
	var back := PixelPaint.new(64, 76, paint, PixelPaint.PAINT, 94)
	for cx in [8, 55]:
		back.rect(cx - 5, yy(spec, back, 0.76), cx + 5, yy(spec, back, 0.56), CHROME_C, PixelPaint.CHROME)
		back.rect(cx - 4, yy(spec, back, 0.75), cx + 4, yy(spec, back, 0.57), Color(0.78, 0.06, 0.04), PixelPaint.LAMP)
	back.hline(14, 49, yy(spec, back, 0.66), CHROME_C, PixelPaint.CHROME)
	back.plate(32, yy(spec, back, 0.31), "GD-2087")
	return {"side": fl.side, "side_r": fl.side_r, "top": top.texture_car(), "front": front.texture_car(), "back": back.texture_car()}


static func sedan_extras(root: Node3D, _spec: Dictionary) -> void:
	var chrome := LoftCar.solid(CHROME_C, PixelPaint.CHROME)
	LoftCar.part(root, LoftCar.bar(1.90, 0.12, 0.12, 0.04, 0.10), chrome, Vector3(0, 0.40, -2.50))
	LoftCar.part(root, LoftCar.bar(1.90, 0.12, 0.12, 0.04, -0.10), chrome, Vector3(0, 0.40, 2.60))
	LoftCar.box(root, Vector3(-0.96, 0.92, -0.78), Vector3(0.08, 0.06, 0.10), chrome, 0.02)


# ---------------------------------------------------------------- police wagon ("RP")

static func police_spec() -> Dictionary:
	return {
		"name": "RadioPatrulha", "paint": Color(0.06, 0.06, 0.07), "upper": Color(0.93, 0.92, 0.88),
		"z": Vector2(-2.42, 2.42), "axles": Vector2(-1.45, 1.48), "wheel_r": 0.38, "wheel_w": 0.23,
		"track": 0.80, "clear": 0.27, "roof_hw": 0.86, "crown": 0.03, "tex_h": 1.95, "tex_hw": 1.02, "tuck": 0.9,
		"rim": "steel", "rim_col": Color(0.08, 0.08, 0.08),
		"hw": [Vector2(-2.42, 0.86), Vector2(-2.30, 0.97), Vector2(2.30, 0.97), Vector2(2.42, 0.92)],
		"top": [Vector2(-2.42, 0.92), Vector2(-2.34, 1.08), Vector2(-1.25, 1.13), Vector2(-1.12, 1.17), Vector2(-0.62, 1.78),
			Vector2(-0.45, 1.82), Vector2(2.30, 1.82), Vector2(2.42, 1.72)],
		"belt": [Vector2(-2.42, 0.86), Vector2(-2.30, 1.06), Vector2(2.42, 1.12)],
		"painter": police_paint, "extras": police_extras,
	}


static func police_paint(spec: Dictionary) -> Dictionary:
	var paint: Color = spec.paint
	var upper: Color = spec.upper
	var side := PixelPaint.new(256, 100, paint, PixelPaint.PAINT, 101)
	side_base(spec, side, paint)
	# White front doors (the classic two-tone patrol livery), black everywhere else.
	for x in range(zx(spec, side, -1.0), zx(spec, side, 0.55)):
		for row in range(yy(spec, side, 1.10), yy(spec, side, 0.42)):
			side.px(x, row, upper.darkened(0.12 * float(row) / side.h()))
	side_glass(spec, side, -1.10, 2.25, [-0.05, 0.60, 1.55], paint, false)
	for z in [-1.02, -0.05, 0.60]:
		door_line(spec, side, z, 0.40, 1.10, BLACK)
	handle(spec, side, -0.20, 1.02)
	handle(spec, side, 0.45, 1.02)
	side.grime(yy(spec, side, 0.7), yy(spec, side, 0.27), 0.5)
	var fl := flanks(side, [
		[zx(spec, side, -0.92), yy(spec, side, 0.95), "RÁDIO", Color(0.05, 0.05, 0.06), 1],
		[zx(spec, side, -0.92), yy(spec, side, 0.84), "PATRULHA", Color(0.05, 0.05, 0.06), 1],
		[zx(spec, side, 0.10), yy(spec, side, 0.70), "RP-12", Color(0.05, 0.05, 0.06), 1],
	])
	var top := PixelPaint.new(256, 64, upper, PixelPaint.PAINT, 102)
	top_base(spec, top, upper)
	for x in range(0, zx(spec, top, -1.12)):
		for row in top.h():
			top.px(x, row, paint.lightened(0.08))
	top_glass(spec, top, -1.12, -0.62, true)
	top.text_hi(zx(spec, top, 0.6) + PixelPaint.text_width("12", 3) * 0.5, xf(spec, top, -0.20), 15.0, "12", BLACK)
	var front := PixelPaint.new(64, 100, paint, PixelPaint.PAINT, 103)
	front.rect(4, yy(spec, front, 1.02), 59, yy(spec, front, 0.72), Color(0.5, 0.5, 0.48), PixelPaint.CHROME)
	for row in range(yy(spec, front, 1.00), yy(spec, front, 0.74) + 1):
		if row % 3 == 0:
			front.hline(14, 49, row, BLACK)
	for cx in [8.5, 55.5]:
		lamp(front, cx, yy(spec, front, 0.87), 4.0, Color(1.0, 0.95, 0.75))
	front.plate(32, yy(spec, front, 0.50), "PM-0174")
	var back := PixelPaint.new(64, 100, paint, PixelPaint.PAINT, 104)
	back.rect(6, yy(spec, back, 1.70), 57, yy(spec, back, 1.15), GLASS_C, PixelPaint.GLASS)
	back.vline(31, yy(spec, back, 1.70), yy(spec, back, 0.40), Color(0, 0, 0))
	for cx in [4, 59]:
		back.rect(cx - 2, yy(spec, back, 1.05), cx + 2, yy(spec, back, 0.80), Color(0.78, 0.06, 0.04), PixelPaint.LAMP)
	back.plate(32, yy(spec, back, 0.55), "PM-0174")
	return {"side": fl.side, "side_r": fl.side_r, "top": top.texture_car(), "front": front.texture_car(), "back": back.texture_car()}


static func police_extras(root: Node3D, _spec: Dictionary) -> void:
	var chrome := LoftCar.solid(CHROME_C, PixelPaint.CHROME)
	var black := LoftCar.solid(Color(0.08, 0.08, 0.08))
	LoftCar.part(root, LoftCar.bar(1.96, 0.14, 0.14, 0.04, 0.06), chrome, Vector3(0, 0.50, -2.47))
	LoftCar.part(root, LoftCar.bar(1.96, 0.14, 0.14, 0.04, -0.04), chrome, Vector3(0, 0.50, 2.47))
	# Push bar, roof beacon on a black plinth, siren horn, A-pillar spotlight.
	LoftCar.box(root, Vector3(0, 0.62, -2.60), Vector3(1.20, 0.06, 0.06), black, 0.02)
	for x in [-0.45, 0.45]:
		LoftCar.box(root, Vector3(x, 0.60, -2.55), Vector3(0.06, 0.30, 0.14), black, 0.02)
	LoftCar.box(root, Vector3(0, 1.86, -0.10), Vector3(0.42, 0.06, 0.30), black, 0.02)
	var beacon := LoftCar.solid(Color(0.95, 0.12, 0.08), PixelPaint.LAMP)
	LoftCar.part(root, LoftCar.cylinder_x(0.11, 0.16, 12, 0.13), beacon, Vector3(0, 1.97, -0.10), Vector3(0, 0, PI * 0.5))
	LoftCar.part(root, LoftCar.cylinder_x(0.05, 0.16, 8, 0.09), chrome, Vector3(0.24, 1.92, -0.40), Vector3(0, PI * 0.5, 0))
	LoftCar.part(root, LoftCar.cylinder_x(0.06, 0.08, 10), chrome, Vector3(-0.98, 1.25, -1.05), Vector3(0, PI * 0.5, 0))
	LoftCar.box(root, Vector3(-1.00, 0.98, -1.0), Vector3(0.08, 0.06, 0.10), chrome, 0.02)
