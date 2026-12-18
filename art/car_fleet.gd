class_name CarFleet
extends RefCounted
## Every car in the game as a LoftCar spec: the four look-dev cars plus the rest of the
## street (rival fastback, wagon, taxi, patrol sedan, beetles, van, pickup, truck, bus).
## Most are painted by one data-driven painter (`paint`), so a new car is a spec, not code.
## All shapes are generic to their class and era; every badge, name and livery is invented.

const C := preload("res://art/car_specs.gd")
const WHITE := Color(0.93, 0.92, 0.88)
const LAMP_W := Color(1.0, 0.95, 0.75)
const LAMP_R := Color(0.78, 0.06, 0.04)
const LAMP_A := Color(1.0, 0.55, 0.1)


## The spec for a game model kind, painted `paint`.
static func for_kind(kind: String, paint: Color) -> Dictionary:
	match kind:
		"coupe":
			var s := C.hero_spec(paint)
			return s
		"rival":
			return rival_spec(paint)
		"cometa":
			return cometa_spec(paint)
		"furacao":
			return furacao_spec(paint)
		"viuva":
			return viuva_spec(paint)
		"sedan":
			return sedan_spec(paint)
		"cab":
			return cab_spec(paint)
		"wagon":
			return wagon_spec(paint)
		"police_sedan":
			return patrol_spec(paint)
		"beetle":
			return beetle_police_spec(paint)
		"besouro":
			return besouro_spec(paint)
		"besouro_civ":
			return beetle_civ_spec(paint)
		"van":
			return van_spec(paint)
		"pickup":
			return pickup_spec(paint)
		"truck":
			return truck_spec(paint)
		"bus":
			return bus_spec(paint)
	return sedan_spec(paint)


# =============================================================================
# Data-driven painter
# =============================================================================

## Paints side, side_r, top, front and back from spec fields. Everything is optional:
## glass/pillars/doors/handles/trims/stripes/letters on the flanks; roof colour, stripes, glass,
## bed and roof lettering on top; grille, lamps, windscreen and plates on the ends.
static func paint(spec: Dictionary) -> Dictionary:
	var base: Color = spec.paint
	var sw := int(spec.get("tex_w", 256))
	var sh := int(spec.get("tex_rows", 80))
	var seed_ := absi(hash(str(spec.name) + base.to_html())) % 9973
	var upper: Color = spec.get("upper", base)
	# ---------------------------------------------------------------- side
	var side := PixelPaint.new(sw, sh, base, PixelPaint.PAINT, seed_)
	C.side_base(spec, side, base)
	if spec.has("upper"):
		var off := float(spec.get("upper_off", 0.0))
		for x in side.w():
			var z := C.z_of(spec, side, x)
			var lim := LoftCar.prof(spec.belt, z) + off
			for row in side.h():
				var y := C.y_of(spec, side, row)
				if y > lim:
					side.px(x, row, upper.darkened(0.10 * clampf((y - lim) / 0.8, 0.0, 1.0)))
	for b in spec.get("bands", []):                 # [z0, z1, y0, y1, colour]
		for x in range(C.zx(spec, side, b[0]), C.zx(spec, side, b[1]) + 1):
			var z := C.z_of(spec, side, x)
			for row in range(C.yy(spec, side, b[3]), C.yy(spec, side, b[2]) + 1):
				if C.y_of(spec, side, row) > LoftCar.bottom(spec, z) + 0.02:
					side.px(x, row, (b[4] as Color).darkened(0.06 * float(row % 9 == 0)))
	if spec.has("glass"):
		var g: Vector2 = spec.glass
		C.side_glass(spec, side, g.x, g.y, spec.get("pillars", []), spec.get("pillar_col", upper), spec.get("frame", true))
	var dy: Vector2 = spec.get("door_y", Vector2(0.32, 0.90))
	for z in spec.get("doors", []):
		C.door_line(spec, side, z, dy.x, dy.y)
	for h in spec.get("handles", []):
		C.handle(spec, side, h.x, h.y)
	for t in spec.get("trims", []):                 # [z0, z1, y, thick]
		C.trim(spec, side, t[0], t[1], t[2], t[3] if t.size() > 3 else 1)
	for s in spec.get("stripes", []):               # [z0, z1, y, colour, rows]
		for x in range(C.zx(spec, side, s[0]), C.zx(spec, side, s[1]) + 1):
			for k in int(s[4]):
				side.px(x, C.yy(spec, side, s[2]) + k, s[3])
	for m in spec.get("markers", []):               # [z, y, colour]
		var mx := C.zx(spec, side, m[0])
		var my := C.yy(spec, side, m[1])
		side.rect(mx - 2, my - 1, mx + 2, my + 1, m[2], PixelPaint.LAMP)
	for r in spec.get("roundels", []):              # [z, y, radius px, ring colour, text]
		var cx := float(C.zx(spec, side, r[0]))
		var cy := float(C.yy(spec, side, r[1]))
		side.disc(cx, cy, r[2], r[3])
		side.disc(cx, cy, float(r[2]) - 2.0, WHITE)
	var dirt := float(spec.get("dirt", 0.4))
	side.grime(C.yy(spec, side, float(spec.clear) + 0.45), C.yy(spec, side, float(spec.clear)), dirt)
	# spec rust: texel rust spots read as blotches at native res (2026-12-07). Old cars get their
	# damage from the shader's wear instead (CarArt.set_wear).
	var letters: Array = []
	for l in spec.get("letters", []):               # [z, y, text, colour, scale]
		letters.append([C.zx(spec, side, l[0]), C.yy(spec, side, l[1]), l[2], l[3], l[4]])
	for r in spec.get("roundels", []):
		var tw := PixelPaint.text_width(str(r[4]), 1)
		letters.append([C.zx(spec, side, r[0]) - tw / 2, C.yy(spec, side, r[1]) - 2, r[4], Color(0.05, 0.05, 0.05), 1])
	var fl := C.flanks(side, letters)
	# ---------------------------------------------------------------- top
	var top := PixelPaint.new(sw, 64, base, PixelPaint.PAINT, seed_ + 1)
	C.top_base(spec, top, spec.get("top_col", base))
	if spec.has("upper") and spec.get("upper_top", true):
		var cab: Vector2 = spec.get("upper_z", spec.z)
		for x in range(C.zx(spec, top, cab.x), C.zx(spec, top, cab.y) + 1):
			for row in top.h():
				top.px(x, row, upper.lightened(0.06 - 0.06 * absf(C.x_of_top(spec, top, row))))
	if spec.has("roof"):
		var rz: Vector2 = spec.roof_z
		var rc: Color = spec.roof
		for x in range(C.zx(spec, top, rz.x), C.zx(spec, top, rz.y) + 1):
			for row in top.h():
				if absf(C.x_of_top(spec, top, row)) < float(spec.roof_hw) + 0.04:
					top.px(x, row, rc.lightened(0.05 * float((x * 7 + row * 13) % 5 == 0)))
	for s in spec.get("top_stripes", []):          # [x centre, half width, colour, z0, z1]
		for x in range(C.zx(spec, top, s[3]), C.zx(spec, top, s[4]) + 1):
			for row in range(C.xf(spec, top, s[0] - s[1]), C.xf(spec, top, s[0] + s[1]) + 1):
				top.px(x, row, s[2])
	if spec.has("bed"):                              # pickup/truck load floor: planks
		var bz: Vector2 = spec.bed
		var wood := Color(0.36, 0.24, 0.14)
		for x in range(C.zx(spec, top, bz.x), C.zx(spec, top, bz.y) + 1):
			for row in top.h():
				var xx := absf(C.x_of_top(spec, top, row))
				if xx < float(spec.get("bed_hw", 0.8)):
					var c := wood.darkened(0.25 * float(row % 5 == 0)).lightened(0.05 * float((x * 3 + row) % 11 == 0))
					top.px(x, row, c)
			if x == C.zx(spec, top, bz.x):
				top.vline(x, 0, top.h() - 1, base.darkened(0.3))
	if spec.has("ws"):
		var ws: Vector2 = spec.ws
		C.top_glass(spec, top, ws.x, ws.y, true)
	if spec.has("rw"):
		var rw: Vector2 = spec.rw
		C.top_glass(spec, top, rw.x, rw.y, false, spec.get("defrost", false), float(spec.get("rw_inset", 0.07)))
	for l in spec.get("top_letters", []):          # [z, x, text, colour, scale]
		var tsc: int = l[4]
		top.text_hi(C.zx(spec, top, l[0]) + PixelPaint.text_width(l[2], tsc) * 0.5, C.xf(spec, top, l[1]), 5.0 * tsc, l[2], l[3])
	if spec.has("hood_spine"):
		var hs: Vector2 = spec.hood_spine
		for x in range(C.zx(spec, top, hs.x), C.zx(spec, top, hs.y)):
			top.px(x, C.xf(spec, top, 0.0), C.CHROME_C, PixelPaint.CHROME)
	if spec.has("louvres"):
		var lv: Vector2 = spec.louvres
		for x in range(C.zx(spec, top, lv.x), C.zx(spec, top, lv.y)):
			if x % 2 == 0:
				top.vline(x, C.xf(spec, top, -0.18), C.xf(spec, top, 0.18), C.BLACK)
	# ---------------------------------------------------------------- ends
	var front := _end(spec, true, seed_ + 2)
	var back := _end(spec, false, seed_ + 3)
	return {"side": fl.side, "side_r": fl.side_r, "top": top.texture_car(), "front": front.texture_car(), "back": back.texture_car()}


## Front or back texture: upper colour above the belt, then grille/lamps/glass/plate.
static func _end(spec: Dictionary, is_front: bool, seed_: int) -> PixelPaint:
	var base: Color = spec.paint
	var upper: Color = spec.get("upper", base)
	var rows := int(spec.get("tex_rows", 80))
	var pp := PixelPaint.new(64, rows, base, PixelPaint.PAINT, seed_)
	var zend: float = spec.z.x if is_front else spec.z.y
	var belt := LoftCar.prof(spec.belt, zend + (0.15 if is_front else -0.15)) + float(spec.get("upper_off", 0.0))
	if spec.has("upper"):
		pp.rect(0, 0, 63, C.yy(spec, pp, belt), upper)
	var pre := "f_" if is_front else "b_"
	# V-front (van): the upper colour dips into a point over the emblem.
	if is_front and spec.has("vee"):
		var vy: float = spec.vee
		for x in 64:
			var d := absf(float(x) - 31.5) / 31.5
			var yv := lerpf(vy, belt, d)
			pp.vline(x, C.yy(spec, pp, belt), C.yy(spec, pp, yv), upper)
	if spec.has(pre + "glass"):                      # vertical windscreen / rear window
		var g: Vector2 = spec[pre + "glass"]
		var inset := int(spec.get(pre + "glass_inset", 5))
		pp.rect(inset - 1, C.yy(spec, pp, g.y) - 1, 64 - inset, C.yy(spec, pp, g.x) + 1, C.CHROME_C.darkened(0.3), PixelPaint.CHROME)
		for row in range(C.yy(spec, pp, g.y), C.yy(spec, pp, g.x) + 1):
			for x in range(inset, 64 - inset):
				var gc := C.GLASS_C.lightened(0.15 * float(row - C.yy(spec, pp, g.y)) / maxf(1.0, float(C.yy(spec, pp, g.x) - C.yy(spec, pp, g.y))))
				if (x + row * 2) % 15 < 1:
					gc = gc.lightened(0.12)
				pp.px(x, row, gc, PixelPaint.GLASS)
		if spec.get(pre + "split", false):
			pp.vline(31, C.yy(spec, pp, g.y), C.yy(spec, pp, g.x), upper.darkened(0.2))
			pp.vline(32, C.yy(spec, pp, g.y), C.yy(spec, pp, g.x), upper.darkened(0.2))
	if spec.has(pre + "sign"):                       # destination board / roof sign: [y, text]
		var sg: Array = spec[pre + "sign"]
		var sy := C.yy(spec, pp, sg[0])
		pp.rect(6, sy - 4, 57, sy + 4, Color(0.05, 0.05, 0.05))
		pp.text_hi(32.0, sy - 2.6, 5.2, str(sg[1]), Color(1.0, 0.82, 0.30), PixelPaint.LAMP, 48.0)
	if is_front:
		var gy: Vector2 = spec.get("grille_y", Vector2(0.52, 0.74))
		var gx: Vector2i = spec.get("grille_x", Vector2i(4, 59))
		match str(spec.get("grille", "bars")):
			"bars":
				pp.rect(gx.x, C.yy(spec, pp, gy.y), gx.y, C.yy(spec, pp, gy.x), C.BLACK)
				var n := 4
				for i in n:
					var y := lerpf(gy.x + 0.03, gy.y - 0.03, float(i) / float(n - 1))
					pp.hline(gx.x + 10, gx.y - 10, C.yy(spec, pp, y), Color(0.55, 0.55, 0.52), PixelPaint.CHROME)
			"egg":
				pp.rect(gx.x, C.yy(spec, pp, gy.y), gx.y, C.yy(spec, pp, gy.x), Color(0.55, 0.55, 0.52), PixelPaint.CHROME)
				for row in range(C.yy(spec, pp, gy.y) + 1, C.yy(spec, pp, gy.x)):
					for x in range(gx.x + 1, gx.y):
						if row % 2 == 0 or x % 3 == 0:
							pp.px(x, row, C.BLACK)
			"slats":
				for row in range(C.yy(spec, pp, gy.y), C.yy(spec, pp, gy.x) + 1):
					pp.hline(gx.x, gx.y, row, C.BLACK if row % 2 == 0 else base.darkened(0.3))
			"truck":
				pp.rect(gx.x, C.yy(spec, pp, gy.y), gx.y, C.yy(spec, pp, gy.x), C.CHROME_C.darkened(0.2), PixelPaint.CHROME)
				for x in range(gx.x + 2, gx.y - 1):
					if x % 3 == 0:
						pp.vline(x, C.yy(spec, pp, gy.y) + 2, C.yy(spec, pp, gy.x) - 2, C.BLACK)
			"emblem":
				var ey := float(C.yy(spec, pp, gy.y))
				pp.disc(31.5, ey, 5.5, C.CHROME_C, PixelPaint.CHROME)
				pp.disc(31.5, ey, 4.0, upper)
				pp.ring(31.5, ey, 2.5, 1.0, C.CHROME_C, PixelPaint.CHROME)
				for row in range(C.yy(spec, pp, gy.x) - 2, C.yy(spec, pp, gy.x) + 1):
					pp.hline(14, 49, row, C.BLACK if row % 2 == 0 else base.darkened(0.25))
		var hy := float(spec.get("head_y", 0.63))
		var hr := float(spec.get("head_r", 3.0))
		for cx in spec.get("head_x", [8.5, 16.5, 47.5, 55.5]):
			C.lamp(pp, cx, C.yy(spec, pp, hy), hr, LAMP_W)
		if spec.has("badge"):
			pp.rect(29, C.yy(spec, pp, hy + 0.04), 34, C.yy(spec, pp, hy - 0.03), spec.badge, PixelPaint.CHROME)
		var iy := float(spec.get("ind_y", 0.33))
		for cx in spec.get("ind_x", [7, 56]):
			pp.rect(cx - 3, C.yy(spec, pp, iy + 0.015), cx + 3, C.yy(spec, pp, iy - 0.015), LAMP_A, PixelPaint.LAMP)
	else:
		var ty: Vector2 = spec.get("tail_y", Vector2(0.56, 0.72))
		match str(spec.get("tail", "rect")):
			"rect":
				for cx in spec.get("tail_x", [9, 54]):
					pp.rect(cx - 5, C.yy(spec, pp, ty.y), cx + 5, C.yy(spec, pp, ty.x), C.CHROME_C, PixelPaint.CHROME)
					pp.rect(cx - 4, C.yy(spec, pp, ty.y) + 1, cx + 4, C.yy(spec, pp, ty.x) - 1, LAMP_R, PixelPaint.LAMP)
					pp.hline(cx - 4, cx + 4, C.yy(spec, pp, (ty.x + ty.y) * 0.5), LAMP_A, PixelPaint.LAMP)
			"band":
				pp.rect(4, C.yy(spec, pp, ty.y), 59, C.yy(spec, pp, ty.x), C.BLACK)
				for cx in [10, 22, 41, 53]:
					pp.rect(cx - 5, C.yy(spec, pp, ty.y) + 2, cx + 5, C.yy(spec, pp, ty.x) - 2, LAMP_R, PixelPaint.LAMP)
			"round":
				for cx in spec.get("tail_x", [8.5, 55.5]):
					pp.disc(cx, C.yy(spec, pp, (ty.x + ty.y) * 0.5), 3.5, C.CHROME_C, PixelPaint.CHROME)
					pp.disc(cx, C.yy(spec, pp, (ty.x + ty.y) * 0.5), 2.6, LAMP_R, PixelPaint.LAMP)
			"tall":
				for cx in spec.get("tail_x", [3, 60]):
					pp.rect(cx - 2, C.yy(spec, pp, ty.y), cx + 2, C.yy(spec, pp, ty.x), LAMP_R, PixelPaint.LAMP)
					pp.rect(cx - 2, C.yy(spec, pp, ty.x) + 1, cx + 2, C.yy(spec, pp, ty.x) + 3, LAMP_A, PixelPaint.LAMP)
		if spec.has("tail_band"):                    # painted band across the tail (rival)
			var tb: Array = spec.tail_band
			pp.rect(0, C.yy(spec, pp, tb[1]), 63, C.yy(spec, pp, tb[0]), tb[2])
		for l in spec.get("back_letters", []):     # [y, text, colour]
			pp.text_hi(32.0, C.yy(spec, pp, l[0]), 5.0, str(l[1]), l[2], PixelPaint.PAINT, 56.0)
	if spec.has("plate"):
		var py := float(spec.get("plate_y", 0.31))
		pp.plate(32, C.yy(spec, pp, py), spec.plate, bool(spec.get("plate_hire", false)))
	pp.grime(C.yy(spec, pp, float(spec.clear) + 0.3), C.yy(spec, pp, float(spec.clear)), float(spec.get("dirt", 0.4)) + 0.2)
	return pp


# =============================================================================
# Shared extras
# =============================================================================

## Bumpers front and back, a driver's mirror, and anything listed in spec.extra_list.
static func extras(root: Node3D, spec: Dictionary) -> void:
	if CarParts.detail and spec.get("grille", "bars") != "none":
		CarParts.ends(root, spec)
	var chrome := LoftCar.solid(C.CHROME_C, PixelPaint.CHROME)
	var black := LoftCar.solid(Color(0.08, 0.08, 0.08))
	var hw := 0.0
	for p in spec.hw:
		hw = maxf(hw, (p as Vector2).y)
	var by := float(spec.get("bumper_y", 0.42))
	var bm: Material = chrome if spec.get("bumper", "chrome") == "chrome" else black
	if spec.get("bumper", "chrome") != "none":
		LoftCar.part(root, LoftCar.bar(hw * 2.0 + 0.04, 0.11, 0.12, 0.04, 0.12), bm, Vector3(0, by, float(spec.z.x) - 0.04))
		LoftCar.part(root, LoftCar.bar(hw * 2.0 + 0.04, 0.11, 0.12, 0.04, -0.12), bm, Vector3(0, by, float(spec.z.y) + 0.04))
	if spec.has("mirror"):
		var m: Vector3 = spec.mirror
		# Kept as its own mesh (CarArt doesn't merge it): the driver's own cockpit and door-mirror
		# cameras hide it, since the cockpit has a live mirror in this spot and the door-mirror
		# camera sits right behind it.
		LoftCar.box(root, m + Vector3(0.05, 0, 0), Vector3(0.10, 0.025, 0.03), chrome).name = "GreenhouseMirrorStalk"
		LoftCar.box(root, m + Vector3(-0.01, 0.04, 0), Vector3(0.05, 0.08, 0.11), chrome, 0.02).name = "GreenhouseMirrorHead"
	for e in spec.get("extra_list", []):
		match str(e):
			"beacon":
				var ry := LoftCar.prof(spec.top, -0.1) + 0.03
				LoftCar.box(root, Vector3(0, ry, -0.10), Vector3(0.40, 0.05, 0.28), black, 0.02)
				LoftCar.part(root, LoftCar.cylinder_x(0.10, 0.15, 12, 0.12), LoftCar.solid(Color(0.95, 0.12, 0.08), PixelPaint.LAMP), Vector3(0, ry + 0.10, -0.10), Vector3(0, 0, PI * 0.5))
				# Spot lamp sits on the roof skin where it is (the beetle's roof falls away here).
				LoftCar.part(root, LoftCar.cylinder_x(0.045, 0.14, 8, 0.08), chrome, Vector3(0.22, LoftCar.prof(spec.top, -0.35) - 0.03 * float(spec.get("crown", 0.025)) / 0.025 + 0.04, -0.35), Vector3(0, PI * 0.5, 0))
			"push_bar":
				LoftCar.box(root, Vector3(0, by + 0.20, float(spec.z.x) - 0.16), Vector3(1.10, 0.06, 0.06), black, 0.02)
				for x in [-0.42, 0.42]:
					LoftCar.box(root, Vector3(x, by + 0.12, float(spec.z.x) - 0.12), Vector3(0.06, 0.30, 0.12), black, 0.02)
			"taxi_sign":
				var ty := LoftCar.prof(spec.top, 0.2) + 0.02
				LoftCar.box(root, Vector3(0, ty + 0.07, 0.2), Vector3(0.46, 0.14, 0.10), LoftCar.solid(Color(0.95, 0.90, 0.70), PixelPaint.LAMP), 0.03)
				LoftCar.box(root, Vector3(0, ty + 0.005, 0.2), Vector3(0.50, 0.02, 0.14), black, 0.005)
			"aerial":
				LoftCar.part(root, LoftCar.cylinder_x(0.006, 0.9, 4), chrome, Vector3(0.80, 1.25, float(spec.z.y) - 0.6), Vector3(0, 0, PI * 0.5 - 0.10))
			"exhausts":
				# Under the tail, inside its plan taper (the beetles' pipe hung 5 cm out in the air).
				var tail_hw := LoftCar.prof(spec.hw, float(spec.z.y) - 0.12)
				for x0 in [0.40, 0.55]:
					var x := minf(x0, tail_hw * 0.72 + (x0 - 0.40))
					LoftCar.part(root, LoftCar.cylinder_x(0.035, 0.22, 8), LoftCar.solid(Color(0.16, 0.16, 0.17), PixelPaint.CHROME), Vector3(x, 0.27, float(spec.z.y) - 0.01), Vector3(0, PI * 0.5, 0))
					CarParts.exhaust_tip(root, Vector3(x, 0.27, float(spec.z.y) + 0.10))
			"roof_rack":
				var ry := LoftCar.prof(spec.top, 0.6) + 0.03
				for x in [-0.55, 0.55]:
					LoftCar.box(root, Vector3(x, ry, 0.6), Vector3(0.04, 0.04, 1.6), chrome, 0.01)
				for z in [0.0, 0.6, 1.2]:
					LoftCar.box(root, Vector3(0, ry + 0.02, z), Vector3(1.14, 0.025, 0.04), chrome, 0.01)
			"spare":
				LoftCar.part(root, LoftCar.cylinder_x(0.30, 0.18, 14), black, Vector3(0, 1.05, float(spec.z.y) + 0.10), Vector3(0, PI * 0.5, 0))
			"bed_rails":
				if CarParts.detail and spec.has("bed_shell"):
					continue
				var bz: Vector2 = spec.bed
				var ry := LoftCar.prof(spec.top, (bz.x + bz.y) * 0.5)
				for x in [-0.86, 0.86]:
					LoftCar.box(root, Vector3(x, ry + 0.05, (bz.x + bz.y) * 0.5), Vector3(0.06, 0.10, bz.y - bz.x), LoftCar.solid(spec.paint), 0.02)
				LoftCar.box(root, Vector3(0, ry + 0.05, bz.y - 0.03), Vector3(1.78, 0.10, 0.06), LoftCar.solid(spec.paint), 0.02)
			"stakes":                                    # truck: wooden side gates of the carroceria
				if CarParts.detail and spec.has("bed_shell"):
					CarParts.bed_parts(root, spec)
				var bz: Vector2 = spec.bed
				var wood := LoftCar.solid(Color(0.45, 0.30, 0.16))
				var ry := LoftCar.prof(spec.top, (bz.x + bz.y) * 0.5)
				for x in [-1.10, 1.10]:
					for k in 3:
						LoftCar.box(root, Vector3(x, ry + 0.12 + k * 0.20, (bz.x + bz.y) * 0.5), Vector3(0.05, 0.12, bz.y - bz.x - 0.05), wood, 0.01)
					var n := 6
					for i in n:
						var z := lerpf(bz.x + 0.05, bz.y - 0.05, float(i) / float(n - 1))
						LoftCar.box(root, Vector3(x, ry + 0.30, z), Vector3(0.07, 0.62, 0.08), wood, 0.01)
				for k in 3:
					LoftCar.box(root, Vector3(0, ry + 0.12 + k * 0.20, bz.y - 0.03), Vector3(2.20, 0.12, 0.05), wood, 0.01)
			"cargo_box":                                 # armoured box body on the truck
				if CarParts.detail and spec.has("bed_shell"):
					CarParts.bed_parts(root, spec)
				var bz: Vector2 = spec.bed
				var ry := LoftCar.prof(spec.top, (bz.x + bz.y) * 0.5)
				var plate := LoftCar.solid((spec.paint as Color).darkened(0.1))
				LoftCar.box(root, Vector3(0, ry + 0.75, (bz.x + bz.y) * 0.5), Vector3(2.26, 1.50, bz.y - bz.x), plate, 0.05)
				for z in range(0, 6):
					var zz := lerpf(bz.x + 0.2, bz.y - 0.2, z / 5.0)
					LoftCar.box(root, Vector3(0, ry + 0.75, zz), Vector3(2.30, 1.52, 0.05), LoftCar.solid((spec.paint as Color).darkened(0.35)), 0.01)
				for x in [-0.5, 0.5]:
					LoftCar.box(root, Vector3(x, ry + 1.15, bz.x + 0.02), Vector3(0.30, 0.06, 0.02), black, 0.005)
			"fenders":
				C.beetle_extras(root, spec)
			"ducktail":                                  # Cometa: raised lip on the tail deck
				var ty := LoftCar.prof(spec.top, float(spec.z.y) - 0.12)
				LoftCar.box(root, Vector3(0, ty + 0.035, float(spec.z.y) - 0.10), Vector3(1.62, 0.05, 0.16), LoftCar.solid(Color(0.05, 0.05, 0.05)), 0.01)
			"blower":                                    # Furacão: supercharger through the hood, chrome stacks
				var hy2 := LoftCar.prof(spec.top, -1.45)
				LoftCar.box(root, Vector3(0, hy2 + 0.07, -1.45), Vector3(0.36, 0.14, 0.50), LoftCar.solid(Color(0.16, 0.16, 0.17), PixelPaint.CHROME), 0.02)
				for x in [-0.09, 0.09]:
					LoftCar.part(root, LoftCar.cylinder_x(0.055, 0.16, 8), chrome, Vector3(x, hy2 + 0.22, -1.50), Vector3(0, 0, PI * 0.5))
					LoftCar.part(root, LoftCar.cylinder_x(0.04, 0.02, 8), black, Vector3(x, hy2 + 0.305, -1.50), Vector3(0, 0, PI * 0.5))
			"side_pipes":
				for sx in [-1.0, 1.0]:
					var px := LoftCar.prof(spec.hw, -0.15) + 0.008     # pipe against the tucked sill, not 7 mm off it
					LoftCar.part(root, LoftCar.cylinder_x(0.05, 1.5, 8), chrome, Vector3(sx * px, 0.26, -0.15), Vector3(0, PI * 0.5, 0))
					CarParts.exhaust_tip(root, Vector3(sx * px, 0.26, 0.60))
			"armour":                                    # Viúva Negra: bolted steel over doors and flanks
				var steel := LoftCar.solid(Color(0.13, 0.13, 0.14), PixelPaint.CHROME)
				var bolt := LoftCar.solid(Color(0.45, 0.45, 0.44), PixelPaint.CHROME)
				for sx in [-1.0, 1.0]:
					LoftCar.box(root, Vector3(sx * 0.925, 0.60, -0.20), Vector3(0.03, 0.36, 2.10), steel, 0.005)
					for i in 8:
						for yy2 in [0.47, 0.73]:
							LoftCar.box(root, Vector3(sx * 0.943, yy2, -1.15 + i * 0.27), Vector3(0.012, 0.022, 0.022), bolt, 0.002)
				LoftCar.box(root, Vector3(0, 0.62, float(spec.z.y) + 0.03), Vector3(1.50, 0.08, 0.03), steel, 0.005)
			"slit_screen":                               # bars over the windscreen
				var w0: Vector2 = spec.ws
				for i in 6:
					var z := lerpf(w0.x, w0.y, (float(i) + 0.5) / 6.0)
					var yy3 := LoftCar.prof(spec.top, z) + 0.02
					LoftCar.box(root, Vector3(0, yy3, z), Vector3(1.20, 0.025, 0.035), LoftCar.solid(Color(0.10, 0.10, 0.11), PixelPaint.CHROME), 0.004)


# =============================================================================
# Specs
# =============================================================================

## Rival "Corsário GT": long-hood fastback, sloping all the way to a cut-off tail, twin round
## lamps in a black mesh grille, a bumblebee band over the tail.
static func rival_spec(p := Color(0.85, 0.82, 0.10)) -> Dictionary:
	var dark := p.get_luminance() < 0.2
	var stripe := Color(0.92, 0.90, 0.84) if dark else Color(0.05, 0.05, 0.05)
	return {
		"name": "CorsarioGT", "paint": p, "painter": paint, "extras": extras,
		"z": Vector2(-2.30, 2.45), "axles": Vector2(-1.30, 1.40), "wheel_r": 0.335, "wheel_w": 0.24,
		"track": 0.78, "clear": 0.20, "roof_hw": 0.70, "crown": 0.03, "tex_h": 1.42, "tex_hw": 0.96,
		"rim": "mag", "rim_col": Color(0.55, 0.55, 0.56) if dark else Color(0.18, 0.18, 0.19),
		"hw": [Vector2(-2.30, 0.82), Vector2(-2.15, 0.90), Vector2(-1.4, 0.92), Vector2(0.6, 0.90), Vector2(1.35, 0.935), Vector2(2.3, 0.90), Vector2(2.45, 0.85)],
		"top": [Vector2(-2.30, 0.72), Vector2(-2.24, 0.84), Vector2(-1.9, 0.88), Vector2(-0.85, 0.94), Vector2(-0.78, 0.96),
			Vector2(-0.30, 1.28), Vector2(-0.10, 1.31), Vector2(0.30, 1.28), Vector2(2.20, 0.97), Vector2(2.38, 0.95), Vector2(2.45, 0.80)],
		"belt": [Vector2(-2.30, 0.66), Vector2(-2.20, 0.84), Vector2(-0.8, 0.90), Vector2(1.5, 0.93), Vector2(2.38, 0.93), Vector2(2.45, 0.80)],
		"glass": Vector2(-0.78, 1.25), "pillars": [0.40], "pillar_col": p,
		"doors": [-0.80, 0.42], "door_y": Vector2(0.32, 0.90), "handles": [Vector2(0.28, 0.83)],
		"trims": [[-1.6, 1.0, 0.33, 2]],
		"stripes": [[-2.2, 2.35, 0.48, stripe, 3]],
		"letters": [[-1.75, 0.66, "GT", stripe, 1]],
		"top_stripes": [[0.0, 0.10, stripe, -2.3, -0.80]],
		"ws": Vector2(-0.80, -0.28), "rw": Vector2(0.36, 1.30), "rw_inset": 0.16,   # 2026-12-06: was 0.32-1.95 with defrost lines; read as a huge striped pane
		"grille": "egg", "grille_y": Vector2(0.50, 0.75), "head_x": [9.5, 54.5], "head_r": 4.0, "head_y": 0.63,
		"tail": "band", "tail_y": Vector2(0.56, 0.74), "tail_band": [0.76, 0.86, stripe],
		"plate": "CG-6610", "markers": [[-2.05, 0.64, LAMP_A], [2.30, 0.64, LAMP_R]],
		"mirror": Vector3(-0.93, 0.95, -0.70), "extra_list": ["exhausts"], "dirt": 0.3,
	}


## Cometa GT (Tião): the Corsário body in bumblebee, chrome mags, ducktail.
static func cometa_spec(p := Color(0.85, 0.82, 0.10)) -> Dictionary:
	var s := rival_spec(p)
	s.merge({"name": "CometaGT", "rim_col": Color(0.78, 0.78, 0.76), "letters": [[-1.75, 0.66, "COMETA", C.BLACK, 1]],
		"extra_list": ["exhausts", "ducktail"]}, true)
	return s


## Furacão V8 (Marcão): blower through the hood, side pipes, fat rear tyres, white stripes.
static func furacao_spec(p := Color(0.42, 0.12, 0.55)) -> Dictionary:
	var s := rival_spec(p)
	var w := Color(0.95, 0.93, 0.88)
	s.merge({"name": "FuracaoV8", "wheel_w": 0.28, "rim_col": Color(0.78, 0.78, 0.76),
		"stripes": [[-2.2, 2.35, 0.48, w, 3]], "letters": [[-1.80, 0.66, "V8", w, 1]],
		"top_stripes": [[-0.22, 0.08, w, -2.3, 2.45], [0.22, 0.08, w, -2.3, 2.45]],
		"tail_band": [0.76, 0.86, w], "plate": "FV-0008", "extra_list": ["blower", "side_pipes"]}, true)
	return s


## Viúva Negra (the Major): armoured fastback. Black, bolted steel flanks, barred windscreen,
## push bar, black bumpers, one thin red line.
static func viuva_spec(p := Color(0.07, 0.07, 0.08)) -> Dictionary:
	var s := rival_spec(p)
	var red := Color(0.62, 0.05, 0.04)
	s.merge({"name": "ViuvaNegra", "rim": "steel", "rim_col": Color(0.10, 0.10, 0.11), "wheel_w": 0.26,
		"stripes": [[-2.2, 2.35, 0.88, red, 1]], "letters": [], "top_stripes": [], "tail_band": [0.76, 0.78, red],
		"grille": "truck", "grille_y": Vector2(0.48, 0.74), "grille_x": Vector2i(14, 49), "head_x": [6.5, 57.5], "head_r": 3.5,
		"bumper": "black", "plate": "", "dirt": 0.2,
		"extra_list": ["exhausts", "armour", "slit_screen", "push_bar"]}, true)
	s.erase("plate")
	return s


static func sedan_spec(p := Color(0.36, 0.20, 0.11)) -> Dictionary:
	var s := C.sedan_spec(p, WHITE.darkened(0.04))
	s.merge({
		"name": "Seda", "painter": paint, "extras": extras,
		"glass": Vector2(-0.84, 1.22), "pillars": [0.22, 1.18], "pillar_col": s.roof,
		"doors": [-0.90, 0.22, 1.20], "door_y": Vector2(0.30, 0.84), "handles": [Vector2(0.05, 0.77), Vector2(1.02, 0.77)],
		"trims": [[-2.30, 2.45, 0.60, 1], [-1.80, 1.05, 0.30, 1]],
		"roof_z": Vector2(-0.40, 0.88),
		"ws": Vector2(-0.90, -0.38), "rw": Vector2(0.86, 1.34),
		"grille": "slats", "grille_y": Vector2(0.52, 0.76), "grille_x": Vector2i(14, 49), "head_x": [7.5, 56.5], "head_r": 4.0, "head_y": 0.64,
		"tail": "rect", "tail_y": Vector2(0.56, 0.76), "tail_x": [8, 55],
		"plate": "GD-2087", "bumper_y": 0.40, "mirror": Vector3(-0.96, 0.92, -0.78), "rust": 6, "dirt": 0.45,
	}, true)
	return s


## Taxi: the sedan in its yellow-and-blue city livery with a roof sign.
static func cab_spec(p := Color(0.95, 0.78, 0.12)) -> Dictionary:
	var s := sedan_spec(p)
	s.erase("roof")
	s.merge({
		"name": "Taxi", "pillar_col": p,
		"stripes": [[-2.40, 2.50, 0.66, Color(0.10, 0.22, 0.55), 3]],
		"letters": [[-0.70, 0.55, "TÁXI", Color(0.10, 0.22, 0.55), 1]],
		"extra_list": ["taxi_sign"], "plate": "TX-1047", "plate_hire": true, "rust": 3, "dirt": 0.5,
	}, true)
	return s


## Wagon ("perua"): sedan nose, long roof to an upright tailgate, roof rack.
static func wagon_spec(p := Color(0.30, 0.42, 0.26)) -> Dictionary:
	return {
		"name": "Perua", "paint": p, "painter": paint, "extras": extras,
		"z": Vector2(-2.35, 2.35), "axles": Vector2(-1.35, 1.40), "wheel_r": 0.34, "wheel_w": 0.21,
		"track": 0.78, "clear": 0.20, "roof_hw": 0.76, "crown": 0.03, "tex_h": 1.55, "tex_hw": 0.98, "tuck": 0.9,
		"rim": "hubcap",
		"hw": [Vector2(-2.35, 0.86), Vector2(-2.20, 0.93), Vector2(2.20, 0.93), Vector2(2.35, 0.89)],
		"top": [Vector2(-2.35, 0.68), Vector2(-2.28, 0.82), Vector2(-1.0, 0.86), Vector2(-0.90, 0.89), Vector2(-0.40, 1.42),
			Vector2(2.10, 1.42), Vector2(2.30, 1.30), Vector2(2.35, 1.0)],
		"belt": [Vector2(-2.35, 0.62), Vector2(-2.22, 0.82), Vector2(2.30, 0.88), Vector2(2.35, 0.80)],
		"glass": Vector2(-0.86, 2.18), "pillars": [0.22, 1.20, 2.15], "pillar_col": p,
		"doors": [-0.92, 0.22, 1.22], "door_y": Vector2(0.30, 0.86), "handles": [Vector2(0.05, 0.80), Vector2(1.02, 0.80)],
		"trims": [[-2.20, 2.25, 0.58, 1]],
		"bands": [[-1.9, 2.2, 0.40, 0.56, Color(0.40, 0.25, 0.13)]],     # wood-grain flank panel
		"ws": Vector2(-0.90, -0.40), "rw": Vector2(2.18, 2.34),
		"grille": "bars", "grille_y": Vector2(0.52, 0.76), "head_x": [8.5, 55.5], "head_r": 4.0, "head_y": 0.64,
		"tail": "tall", "tail_y": Vector2(0.50, 0.90), "b_glass": Vector2(1.00, 1.32), "b_glass_inset": 8,
		"plate": "PE-3982", "plate_y": 0.36, "bumper_y": 0.40, "mirror": Vector3(-0.96, 0.92, -0.78),
		"extra_list": ["roof_rack"], "rust": 5, "dirt": 0.5,
	}


## Patrol sedan ("RP"): black with white doors and roof, lettered, beacon and push bar.
static func patrol_spec(p := Color(0.06, 0.06, 0.07)) -> Dictionary:
	var s := sedan_spec(p)
	s.merge({
		"name": "RadioPatrulha", "roof": WHITE, "pillar_col": WHITE,
		"bands": [[-0.88, 1.18, 0.40, 0.84, WHITE]],
		"trims": [],
		"letters": [[-0.80, 0.74, "RÁDIO", C.BLACK, 1], [-0.80, 0.65, "PATRULHA", C.BLACK, 1], [0.35, 0.53, "RP-12", C.BLACK, 1]],
		"top_letters": [[0.0, -0.20, "12", C.BLACK, 3]],
		"grille": "bars", "plate": "PM-0174", "rust": 0, "dirt": 0.35,
		"extra_list": ["beacon", "push_bar"],
	}, true)
	return s


static func _beetle_base(p: Color) -> Dictionary:
	var s := C.beetle_spec(p)
	s.merge({
		"painter": paint, "extras": extras, "tex_w": 224, "tex_rows": 84,
		"glass": Vector2(-0.62, 1.10), "pillars": [0.42], "pillar_col": p,
		"doors": [-0.70, 0.45], "door_y": Vector2(0.40, 0.97), "handles": [Vector2(0.30, 0.88)],
		"trims": [[-1.5, 1.5, 0.93, 1]],
		"ws": Vector2(-0.70, -0.36), "rw": Vector2(0.70, 1.10),
		"hood_spine": Vector2(-1.85, -0.80), "louvres": Vector2(1.45, 1.80),
		"grille": "none", "head_x": [], "badge": Color(0.88, 0.80, 0.55), "head_y": 0.78,
		"ind_y": 0.55, "ind_x": [10, 53],
		"tail": "none", "back_letters": [],
		"plate": "BE-3311", "plate_y": 0.45, "bumper": "none", "extra_list": ["fenders"],
		"dirt": 0.6, "rust": 7,
	}, true)
	return s


static func beetle_civ_spec(p := Color(0.22, 0.40, 0.33)) -> Dictionary:
	return _beetle_base(p)


## Police beetle: blue with white doors, lettered, small beacon.
static func beetle_police_spec(p := Color(0.16, 0.32, 0.68)) -> Dictionary:
	var s := _beetle_base(p)
	s.merge({
		"name": "BesouroPM", "bands": [[-0.68, 0.44, 0.42, 0.95, WHITE]],
		"letters": [[-0.62, 0.70, "POLÍCIA", p.darkened(0.3), 1]],
		"top_letters": [[0.1, -0.15, "07", C.BLACK, 2]],
		"plate": "PM-2208", "rust": 0, "dirt": 0.4, "extra_list": ["fenders", "beacon"],
	}, true)
	return s


## The player's hot beetle: lowered, mag wheels, racing roundel, hood stripes.
static func besouro_spec(p := Color(0.35, 0.72, 0.20)) -> Dictionary:
	var s := _beetle_base(p)
	s.merge({
		"name": "BesouroEnvenenado", "clear": 0.19, "rim": "mag", "rim_col": Color(0.25, 0.25, 0.26), "wheel_w": 0.21,
		"roundels": [[-0.12, 0.70, 7.0, C.BLACK, "71"]],
		"top_stripes": [[-0.12, 0.05, C.BLACK, -1.98, 2.08], [0.12, 0.05, C.BLACK, -1.98, 2.08]],
		"plate": "BB-1971", "rust": 0, "dirt": 0.25, "extra_list": ["fenders", "exhausts"],
	}, true)
	return s


## Van ("furgão"): boxy with a round nose, split windscreen, two-tone with a V on the front.
static func van_spec(p := Color(0.30, 0.36, 0.26)) -> Dictionary:
	return {
		"name": "Furgao", "paint": p, "upper": WHITE.darkened(0.05), "painter": paint, "extras": extras,
		"z": Vector2(-2.05, 2.05), "axles": Vector2(-1.15, 1.25), "wheel_r": 0.33, "wheel_w": 0.19,
		"track": 0.70, "clear": 0.22, "roof_hw": 0.80, "crown": 0.05, "tex_h": 2.05, "tex_hw": 0.95, "tuck": 0.93,
		"rim": "steel", "rim_col": WHITE.darkened(0.1), "tex_rows": 100,
		"hw": [Vector2(-2.05, 0.78), Vector2(-1.92, 0.87), Vector2(1.95, 0.87), Vector2(2.05, 0.80)],
		"top": [Vector2(-2.05, 1.70), Vector2(-1.95, 1.90), Vector2(-1.7, 1.96), Vector2(1.85, 1.96), Vector2(2.0, 1.88), Vector2(2.05, 1.70)],
		"belt": [Vector2(-2.05, 1.05), Vector2(-1.9, 1.12), Vector2(1.9, 1.12), Vector2(2.05, 1.05)],
		"upper_off": 0.0, "upper_z": Vector2(-2.05, 2.05),
		"glass": Vector2(-1.75, 1.85), "pillars": [-1.35, -0.60, 0.20, 1.0], "pillar_col": WHITE, "frame": false,
		"doors": [-1.40, -0.60], "door_y": Vector2(0.30, 1.85), "handles": [Vector2(-0.80, 1.02)],
		"trims": [[-1.6, 1.9, 1.10, 1]],
		"f_glass": Vector2(1.22, 1.78), "f_split": true, "f_glass_inset": 6, "vee": 0.80,
		"grille": "emblem", "grille_y": Vector2(0.28, 0.98), "head_x": [8.5, 55.5], "head_r": 4.0, "head_y": 0.80,
		"ind_y": 0.95, "ind_x": [8, 55],
		"tail": "round", "tail_y": Vector2(0.80, 0.98), "tail_x": [6.5, 57.5],
		"b_glass": Vector2(1.30, 1.70), "b_glass_inset": 14, "louvres": Vector2(1.6, 1.9),
		"plate": "FU-5520", "plate_y": 0.55, "bumper_y": 0.42, "bumper": "black", "rear_hatch": Vector3(0.50, 0.66, 0.98),
		"mirror": Vector3(-0.90, 1.20, -1.75), "extra_list": [], "rust": 8, "dirt": 0.55,
	}


## Pickup ("picape"): bonneted cab, plank bed behind with rails.
static func pickup_spec(p := Color(0.12, 0.12, 0.12)) -> Dictionary:
	return {
		"name": "Picape", "paint": p, "painter": paint, "extras": extras,
		"z": Vector2(-2.55, 2.55), "axles": Vector2(-1.45, 1.45), "wheel_r": 0.36, "wheel_w": 0.22,
		"track": 0.78, "clear": 0.26, "roof_hw": 0.76, "crown": 0.03, "tex_h": 1.65, "tex_hw": 0.98, "tuck": 0.9,
		"rim": "steel", "rim_col": Color(0.85, 0.85, 0.80), "tex_rows": 84,
		"hw": [Vector2(-2.55, 0.86), Vector2(-2.40, 0.93), Vector2(2.45, 0.93), Vector2(2.55, 0.90)],
		"top": [Vector2(-2.55, 0.80), Vector2(-2.45, 0.95), Vector2(-0.95, 1.02), Vector2(-0.85, 1.05), Vector2(-0.45, 1.58),
			Vector2(0.10, 1.58), Vector2(0.14, 1.04), Vector2(0.20, 1.02), Vector2(2.55, 1.02)],
		"belt": [Vector2(-2.55, 0.76), Vector2(-2.40, 0.95), Vector2(2.55, 1.00)],
		"glass": Vector2(-0.82, 0.10), "pillars": [], "pillar_col": p,
		"doors": [-0.88, 0.10], "door_y": Vector2(0.36, 0.98), "handles": [Vector2(-0.05, 0.92)],
		"trims": [[-2.3, 2.4, 0.70, 1]],
		"ws": Vector2(-0.88, -0.45), "bed": Vector2(0.22, 2.50), "bed_hw": 0.82,
		"grille": "bars", "grille_y": Vector2(0.58, 0.88), "head_x": [8.5, 55.5], "head_r": 4.5, "head_y": 0.73,
		"tail": "tall", "tail_y": Vector2(0.62, 0.90), "back_letters": [[0.82, "CARGA", WHITE]],
		"plate": "PC-8814", "plate_y": 0.44, "bumper_y": 0.46,
		"mirror": Vector3(-0.98, 1.05, -0.72), "extra_list": ["bed_rails"], "rust": 9, "dirt": 0.7,
		"body_end": 0.20, "bed_shell": {"kind": "tub", "z0": 0.22, "z1": 2.55, "floor": 0.84, "top": 1.07, "t": 0.06},
	}


## Truck ("caminhão"): bonneted cab with a long nose; wooden stake body, or an armoured box
## when painted dark.
static func truck_spec(p := Color(0.62, 0.20, 0.10)) -> Dictionary:
	var armoured := p.s < 0.35 and p.v < 0.45
	return {
		"name": "Caminhao", "paint": p, "painter": paint, "extras": extras,
		"z": Vector2(-3.55, 3.60), "axles": Vector2(-2.30, 1.90), "wheel_r": 0.48, "wheel_w": 0.28,
		"track": 0.95, "clear": 0.55, "roof_hw": 1.02, "crown": 0.05, "tex_h": 2.95, "tex_hw": 1.20, "tuck": 0.96,
		"rim": "steel", "rim_col": Color(0.55, 0.10, 0.08) if not armoured else Color(0.12, 0.12, 0.10), "tex_rows": 100,
		"hw": [Vector2(-3.55, 0.88), Vector2(-3.40, 0.92), Vector2(-1.55, 0.98), Vector2(-1.35, 1.12), Vector2(3.60, 1.12)],
		"top": [Vector2(-3.55, 1.55), Vector2(-3.42, 1.72), Vector2(-1.60, 1.80), Vector2(-1.50, 1.85), Vector2(-1.25, 2.62),
			Vector2(-0.30, 2.64), Vector2(-0.20, 1.35), Vector2(3.60, 1.35)],
		"belt": [Vector2(-3.55, 1.40), Vector2(-3.42, 1.68), Vector2(-1.60, 1.78), Vector2(-1.40, 1.90), Vector2(-0.30, 1.92), Vector2(-0.20, 1.35), Vector2(3.60, 1.35)],
		"glass": Vector2(-1.40, -0.35), "pillars": [], "pillar_col": p,
		"doors": [-1.35, -0.32], "door_y": Vector2(0.75, 1.90), "handles": [Vector2(-0.50, 1.82)],
		"trims": [[-3.4, -1.6, 1.62, 1]],
		"ws": Vector2(-1.50, -1.20), "bed": Vector2(-0.10, 3.55), "bed_hw": 1.05,
		"letters": [[-1.20, 1.45, "TRANSPORTES", WHITE, 1], [-1.20, 1.33, "ARPOADOR", WHITE, 1]] if not armoured else [[-1.20, 1.45, "VALORES", Color(0.85, 0.80, 0.30), 1]],
		"grille": "truck", "grille_y": Vector2(0.95, 1.55), "grille_x": Vector2i(14, 49), "head_x": [8.5, 55.5], "head_r": 4.0, "head_y": 1.25,
		"ind_y": 1.05, "ind_x": [8, 55],
		"tail": "rect", "tail_y": Vector2(0.80, 0.95), "tail_x": [6, 57],
		"plate": "CM-4410", "plate_y": 0.75, "bumper_y": 0.62, "bumper": "black",
		"mirror": Vector3(-1.15, 2.10, -1.30), "extra_list": ["cargo_box"] if armoured else ["stakes"], "rust": 12, "dirt": 0.8,
		"body_end": -0.20, "bed_shell": {"kind": "deck", "z0": -0.15, "z1": 3.60, "floor": 1.20, "top": 1.35, "hw": 1.13, "valance_y": 0.62, "valance_hw": 1.0},
	}


## City bus ("ônibus"): long box, window band, destination board, two-tone livery.
static func bus_spec(p := Color(0.20, 0.38, 0.62)) -> Dictionary:
	var pillars: Array = []
	for i in 9:
		pillars.append(-3.85 + i * 1.10)
	return {
		"name": "Onibus", "paint": p, "upper": WHITE, "painter": paint, "extras": extras,
		"z": Vector2(-5.20, 5.20), "axles": Vector2(-2.70, 2.80), "wheel_r": 0.50, "wheel_w": 0.30,
		"track": 1.00, "clear": 0.40, "roof_hw": 1.14, "crown": 0.06, "tex_h": 3.05, "tex_hw": 1.30, "tuck": 0.97,
		"rim": "steel", "rim_col": Color(0.80, 0.78, 0.72), "tex_w": 256, "tex_rows": 100,
		"hw": [Vector2(-5.20, 1.12), Vector2(-5.05, 1.22), Vector2(5.05, 1.22), Vector2(5.20, 1.15)],
		"top": [Vector2(-5.20, 2.70), Vector2(-5.10, 2.92), Vector2(-4.8, 2.98), Vector2(4.9, 2.98), Vector2(5.12, 2.90), Vector2(5.20, 2.70)],
		"belt": [Vector2(-5.20, 1.60), Vector2(-5.05, 1.68), Vector2(5.05, 1.68), Vector2(5.20, 1.60)],
		"upper_off": 0.0, "upper_z": Vector2(-5.20, 5.20),
		"glass": Vector2(-4.70, 4.90), "pillars": pillars, "pillar_col": WHITE, "frame": false,
		"bands": [[-5.20, 5.20, 1.30, 1.42, Color(0.92, 0.70, 0.12)]],
		"doors": [-4.95, -4.15, 0.40, 1.20], "door_y": Vector2(0.45, 2.60),
		"letters": [[-2.40, 1.05, "VIAÇÃO ATLÂNTICA", WHITE, 1], [3.6, 2.70, "415", Color(0.1, 0.1, 0.1), 2]],
		"top_col": WHITE.darkened(0.08),
		"f_glass": Vector2(1.55, 2.55), "f_split": true, "f_glass_inset": 4, "f_sign": [2.76, "415 LEBLON"],
		"grille": "slats", "grille_y": Vector2(0.70, 0.95), "grille_x": Vector2i(16, 47), "head_x": [7.5, 56.5], "head_r": 4.0, "head_y": 0.82,
		"ind_y": 1.05, "ind_x": [7, 56],
		"tail": "tall", "tail_y": Vector2(0.65, 1.20), "b_glass": Vector2(2.05, 2.70), "b_glass_inset": 10,
		"back_letters": [[1.55, "415", Color(0.1, 0.1, 0.1)]],
		"plate": "ON-0415", "plate_y": 0.55, "bumper_y": 0.52, "bumper": "black", "rear_hatch": Vector3(0.78, 0.70, 1.22),
		"mirror": Vector3(-1.30, 2.20, -5.30), "extra_list": [], "rust": 6, "dirt": 0.6,
	}
