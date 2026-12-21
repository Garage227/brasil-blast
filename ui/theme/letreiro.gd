class_name Letreiro
extends RefCounted
## LETREIRO: the game's UI look (approved by Daniel 2026-12-18, plan doc Ge73HPqhEhDThefcz9yLtJ).
## Every piece of UI is a real 1970s Rio object, lettered like a hand-painted carioca sign: tin
## plates with rolled edges and rivets, enamel, the bus destination blind, a Guia de Ruas page,
## Dymo tape, banknote moiré, work orders, switch-box toggles and lamps, Arauto dials.
## Six rules: every surface is a material with an edge; painted headings in Alfa Slab One; data in
## Barlow Condensed; numbers move like machines (drums, needles); no default shapes (no skew, no
## underline stripes, no pills); the centre third of the screen is road only.
## Everything here is drawn with vector calls (anti-aliased), so it stays sharp at 3440x1440.

const AMARELO := Color("f2b705")       ## Amarelo Placa
const LARANJA := Color("e8601c")       ## Laranja Orelhão
const VERMELHO := Color("c8301e")
const CREME := Color("f4efe4")
const ASFALTO := Color("0f0f10")
const TINTA := Color("17140f")         ## sign-painter's ink
const PAPEL := Color("efe6cf")         ## Guia de Ruas / work-order paper
const PAPEL_SOMBRA := Color("d9ccab")
const CROMO := Color("b9b6ad")
const MARTELADO := Color("2b2a27")     ## hammertone switch-box grey
const BAQUELITE := Color("1b1714")
const FITA := Color("121212")          ## Dymo tape
const AZUL_ESMALTE := Color("1f3f78")  ## enamel street-sign blue
const LAMP_OFF := Color(0.22, 0.20, 0.18)


static func font(name := "body") -> Font:
	return UIStyle.font(name)


# ---------------------------------------------------------------- surfaces

static func _sb(col: Color, edge: Color, bw: float, radius: float, shadow := 0.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.border_color = edge
	sb.set_border_width_all(int(round(bw)))
	sb.set_corner_radius_all(int(round(radius)))
	sb.corner_detail = 6
	sb.anti_aliasing = true
	sb.anti_aliasing_size = 0.8
	if shadow > 0.0:
		sb.shadow_color = Color(0, 0, 0, 0.45 * col.a)
		sb.shadow_size = int(round(shadow))
		sb.shadow_offset = Vector2(shadow * 0.4, shadow * 0.7)
	return sb


## A painted tin plate: rolled darker edge, a soft sheen on the top half, rivets in the corners.
static func tin(c: CanvasItem, r: Rect2, col: Color, k := 1.0, rivets := true, shadow := true) -> void:
	if r.size.x <= 1.0 or r.size.y <= 1.0:
		return
	var rad := minf(5.0 * k, r.size.y * 0.25)
	_sb(col, col.darkened(0.38), maxf(1.0, 2.0 * k), rad, 4.0 * k if shadow else 0.0).draw(c.get_canvas_item(), r)
	var sheen := Rect2(r.position + Vector2(3, 3) * k, Vector2(r.size.x - 6 * k, r.size.y * 0.42))
	if sheen.size.x > 0.0 and sheen.size.y > 0.0:
		_sb(Color(1, 1, 1, 0.07 * col.a), Color(0, 0, 0, 0), 0, rad * 0.6).draw(c.get_canvas_item(), sheen)
	if rivets and r.size.y >= 22.0 * k and r.size.x >= 40.0 * k:
		var ins := 6.5 * k
		for p in [r.position + Vector2(ins, ins), Vector2(r.end.x - ins, r.position.y + ins),
				Vector2(r.position.x + ins, r.end.y - ins), r.end - Vector2(ins, ins)]:
			rivet(c, p, 2.2 * k, col)


static func rivet(c: CanvasItem, p: Vector2, r: float, ground: Color) -> void:
	c.draw_circle(p + Vector2(0.4, 0.6) * r, r, Color(0, 0, 0, 0.35 * ground.a))
	c.draw_circle(p, r, ground.darkened(0.25))
	c.draw_circle(p - Vector2(0.3, 0.3) * r, r * 0.55, Color(ground.lightened(0.45), ground.a))


## A chrome-headed screw with a slot.
static func screw(c: CanvasItem, p: Vector2, r: float, a := 1.0, ang := 0.6) -> void:
	c.draw_circle(p + Vector2(0.5, 0.7) * r * 0.4, r, Color(0, 0, 0, 0.4 * a))
	c.draw_circle(p, r, Color(CROMO.darkened(0.2), a))
	c.draw_circle(p - Vector2(0.25, 0.25) * r, r * 0.7, Color(CROMO.lightened(0.15), a))
	var d := Vector2(cos(ang), sin(ang)) * r * 0.8
	c.draw_line(p - d, p + d, Color(0.15, 0.15, 0.14, a), maxf(1.0, r * 0.28), true)


## The bus destination blind: black cloth behind a chrome frame.
static func blind(c: CanvasItem, r: Rect2, k := 1.0, a := 1.0) -> void:
	var fw := 6.0 * k
	_sb(Color(CROMO, a), Color(CROMO.darkened(0.45), a), maxf(1.0, 1.5 * k), 4.0 * k, 5.0 * k).draw(c.get_canvas_item(), r)
	var inner := r.grow(-fw)
	c.draw_rect(inner, Color(0.075, 0.072, 0.07, 0.97 * a))
	# cloth weave and the roller's shading top and bottom
	var y := inner.position.y + 3.0 * k
	while y < inner.end.y:
		c.draw_line(Vector2(inner.position.x, y), Vector2(inner.end.x, y), Color(1, 1, 1, 0.025 * a), 1.0)
		y += 3.0 * k
	c.draw_rect(Rect2(inner.position, Vector2(inner.size.x, inner.size.y * 0.16)), Color(0, 0, 0, 0.35 * a))
	c.draw_rect(Rect2(inner.position + Vector2(0, inner.size.y * 0.86), Vector2(inner.size.x, inner.size.y * 0.14)), Color(0, 0, 0, 0.3 * a))
	# chrome highlight on the frame's top edge
	c.draw_line(r.position + Vector2(5 * k, 1.5 * k), Vector2(r.end.x - 5 * k, r.position.y + 1.5 * k), Color(1, 1, 1, 0.45 * a), maxf(1.0, k), true)


## A paper strip, optionally torn on its right and bottom edges (seeded so it doesn't flicker).
static func paper(c: CanvasItem, r: Rect2, col := PAPEL, k := 1.0, torn := true, seed_i := 7, a := 1.0) -> void:
	var pts := PackedVector2Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_i
	pts.append(r.position)
	pts.append(Vector2(r.end.x, r.position.y))
	if torn:
		var y := r.position.y
		while y < r.end.y:
			y = minf(r.end.y, y + rng.randf_range(4.0, 9.0) * k)
			pts.append(Vector2(r.end.x - rng.randf_range(0.0, 5.0) * k, y))
		var x := r.end.x
		while x > r.position.x:
			x = maxf(r.position.x, x - rng.randf_range(5.0, 11.0) * k)
			pts.append(Vector2(x, r.end.y - rng.randf_range(0.0, 4.0) * k))
	else:
		pts.append(r.end)
		pts.append(Vector2(r.position.x, r.end.y))
	var sh := PackedVector2Array()
	for p in pts:
		sh.append(p + Vector2(3, 4) * k)
	c.draw_colored_polygon(sh, Color(0, 0, 0, 0.32 * a))
	c.draw_colored_polygon(pts, Color(col, a))
	# fibre: a few faint horizontal streaks and an age shade at the bottom
	for i in 5:
		var yy := r.position.y + r.size.y * (0.15 + i * 0.17)
		c.draw_line(Vector2(r.position.x + 4 * k, yy), Vector2(r.end.x - 8 * k, yy + 0.5), Color(0.45, 0.38, 0.25, 0.05 * a), 1.0)
	c.draw_rect(Rect2(r.position + Vector2(0, r.size.y * 0.8), Vector2(r.size.x - 6 * k, r.size.y * 0.15)), Color(0.55, 0.45, 0.25, 0.07 * a))


## Pegboard (Eucatex) for menu panels: brown board with a hole grid and a chrome edge strip.
static func pegboard(c: CanvasItem, r: Rect2, k := 1.0) -> void:
	_sb(Color(0.20, 0.16, 0.12), Color(0.10, 0.08, 0.06), maxf(1.0, 2 * k), 3 * k, 5 * k).draw(c.get_canvas_item(), r)
	var step := 22.0 * k
	var y := r.position.y + step * 0.75
	while y < r.end.y - step * 0.4:
		var x := r.position.x + step * 0.75
		while x < r.end.x - step * 0.4:
			c.draw_circle(Vector2(x, y), 2.4 * k, Color(0.07, 0.055, 0.04))
			x += step
		y += step


# ---------------------------------------------------------------- lettering

## Hand-painted slab lettering: the sign-painter's ink drop under the colour, offset down-right.
static func painted(c: CanvasItem, pos: Vector2, text: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT,
		width := -1.0, drop := TINTA, fname := "slab") -> void:
	var f := font(fname)
	var o := maxf(1.5, size * 0.06)
	c.draw_string(f, pos + Vector2(o, o), text, align, width, size, Color(drop, drop.a * col.a))
	c.draw_string(f, pos, text, align, width, size, col)


static func text(c: CanvasItem, pos: Vector2, s: String, size: int, col: Color, fname := "body", align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	c.draw_string(font(fname), pos, s, align, width, size, col)


static func width_of(s: String, size: int, fname := "body") -> float:
	return font(fname).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


## Dymo label: embossed cream capitals on glossy tape. Returns the tape's rect.
static func dymo(c: CanvasItem, pos: Vector2, s: String, size: int, k := 1.0, tape := FITA, a := 1.0) -> Rect2:
	var t := s.to_upper()
	var tw := width_of(t, size, "semi") + size * 0.18 * t.length() * 0.35
	var r := Rect2(pos, Vector2(tw + size * 0.9, size * 1.35))
	_sb(Color(tape, a), Color(tape.lightened(0.15), a), maxf(1.0, 0.8 * k), size * 0.12, 2.0 * k).draw(c.get_canvas_item(), r)
	c.draw_line(r.position + Vector2(size * 0.2, 1.4 * k), Vector2(r.end.x - size * 0.2, r.position.y + 1.4 * k), Color(1, 1, 1, 0.18 * a), 1.0)
	var f := font("semi")
	var x := r.position.x + size * 0.45
	var base := r.position.y + size * 1.02
	for ch in t:
		# embossed: a dark notch above, the raised white letter
		c.draw_string(f, Vector2(x, base - 0.8 * k), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0, 0, 0, 0.5 * a))
		c.draw_string(f, Vector2(x, base), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0.93, 0.91, 0.86, a))
		x += f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + size * 0.18 * 0.35
	return r


## A dash lamp: chrome bezel, coloured lens, glow when lit.
static func lamp(c: CanvasItem, p: Vector2, r: float, col: Color, on: bool, a := 1.0) -> void:
	if on:
		c.draw_circle(p, r * 2.1, Color(col, 0.16 * a))
		c.draw_circle(p, r * 1.5, Color(col, 0.22 * a))
	c.draw_circle(p, r * 1.28, Color(CROMO.darkened(0.15), a))
	c.draw_circle(p, r * 1.12, Color(0.08, 0.08, 0.08, a))
	c.draw_circle(p, r, Color(col if on else col.darkened(0.72), a))
	c.draw_circle(p - Vector2(0.3, 0.35) * r, r * 0.32, Color(1, 1, 1, (0.55 if on else 0.18) * a))


## Number drum (odometer / ammo counter): cream cells with ink digits and shading on the roll.
static func drum(c: CanvasItem, r: Rect2, digits: String, k := 1.0, cell := CREME, ink := TINTA, a := 1.0) -> void:
	var n := digits.length()
	if n == 0:
		return
	c.draw_rect(r.grow(1.5 * k), Color(0.05, 0.05, 0.05, a))
	var cw := r.size.x / n
	var fs := int(r.size.y * 0.86)
	for i in n:
		var cr := Rect2(r.position.x + i * cw + 0.75 * k, r.position.y, cw - 1.5 * k, r.size.y)
		c.draw_rect(cr, Color(cell, a))
		c.draw_rect(Rect2(cr.position, Vector2(cr.size.x, cr.size.y * 0.2)), Color(0, 0, 0, 0.22 * a))
		c.draw_rect(Rect2(cr.position + Vector2(0, cr.size.y * 0.8), Vector2(cr.size.x, cr.size.y * 0.2)), Color(0, 0, 0, 0.22 * a))
		c.draw_string(font("head"), Vector2(cr.position.x, cr.position.y + r.size.y * 0.8), digits[i], HORIZONTAL_ALIGNMENT_CENTER, cr.size.x, fs, Color(ink, a))


## Banknote moiré: a guilloche plate (interlaced sine bands) behind money.
static func moire(c: CanvasItem, r: Rect2, col: Color, k := 1.0, a := 1.0) -> void:
	_sb(Color(col.lightened(0.55), a), Color(col.darkened(0.2), a), maxf(1.0, 1.5 * k), 3 * k, 3 * k).draw(c.get_canvas_item(), r)
	var lines := 9
	for j in lines:
		var pts := PackedVector2Array()
		var steps := 48
		for i in steps + 1:
			var t := float(i) / steps
			var x := r.position.x + 4 * k + t * (r.size.x - 8 * k)
			var y := r.position.y + r.size.y * (0.5 + 0.38 * sin(t * TAU * 2.0 + j * 0.7) * cos(t * PI + j * 0.33))
			pts.append(Vector2(x, y))
		c.draw_polyline(pts, Color(col, 0.28 * a), maxf(1.0, 0.8 * k), true)


# ---------------------------------------------------------------- the Arauto dial

## One dial face, shared by the chase-view cluster (canvas) and the cockpit dash (baked into a
## texture). spec: {max, major, minor, red_from, label, unit, mult, numbers:[...] (optional),
## cream_face (Besouro)}. value 0..1 sets the needle; needle=false leaves it to a 3D mesh.
static func dial(c: CanvasItem, ctr: Vector2, r: float, spec: Dictionary, value := 0.0, needle := true, a := 1.0) -> void:
	var cream: bool = spec.get("cream_face", false)
	var face := Color(0.93, 0.90, 0.80) if cream else Color(0.055, 0.052, 0.05)
	var ink := TINTA if cream else Color(0.95, 0.93, 0.86)
	# chrome bezel: two rings and a highlight arc
	c.draw_circle(ctr + Vector2(0.03, 0.05) * r, r * 1.12, Color(0, 0, 0, 0.45 * a))
	c.draw_circle(ctr, r * 1.12, Color(CROMO.darkened(0.35), a))
	c.draw_arc(ctr, r * 1.07, deg_to_rad(200), deg_to_rad(340), 32, Color(1, 1, 1, 0.55 * a), r * 0.05, true)
	c.draw_circle(ctr, r * 1.02, Color(0.03, 0.03, 0.03, a))
	c.draw_circle(ctr, r, Color(face, a))
	var a0 := deg_to_rad(135.0)       # 0 at 7:30 o'clock, sweeping 270 degrees clockwise
	var sweep := deg_to_rad(270.0)
	var majors: int = spec.get("major", 10)
	var minors: int = spec.get("minor", 2)
	var red_from: float = spec.get("red_from", 2.0)
	var n := majors * minors
	for i in n + 1:
		var t := float(i) / n
		var ang := a0 + sweep * t
		var d := Vector2(cos(ang), sin(ang))
		var major := i % minors == 0
		var l := r * (0.15 if major else 0.08)
		var col := VERMELHO if t >= red_from else ink
		c.draw_line(ctr + d * (r * 0.93 - l), ctr + d * r * 0.93, Color(col, a), maxf(1.0, r * (0.03 if major else 0.016)), true)
	if red_from <= 1.0:
		c.draw_arc(ctr, r * 0.95, a0 + sweep * red_from, a0 + sweep, 24, Color(VERMELHO, a), r * 0.035, true)
	var nums: Array = spec.get("numbers", [])
	var fs := int(r * (0.22 if majors <= 8 else 0.18))
	for i in majors + 1:
		var lab := ""
		if nums.size() > 0:
			lab = str(nums[i]) if i < nums.size() else ""
		else:
			lab = str(int(round(float(spec.get("max", 200)) * i / majors / float(spec.get("mult", 1)))))
		if lab == "":
			continue
		var t := float(i) / majors
		var ang := a0 + sweep * t
		var p := ctr + Vector2(cos(ang), sin(ang)) * r * 0.62
		var tw := width_of(lab, fs, "semi")
		c.draw_string(font("semi"), p + Vector2(-tw * 0.5, fs * 0.36), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
			Color(VERMELHO if t >= red_from else ink, a))
	var lab2: String = spec.get("label", "")
	if lab2 != "":
		c.draw_string(font("head"), ctr + Vector2(-r, r * 0.42), lab2, HORIZONTAL_ALIGNMENT_CENTER, r * 2, int(r * 0.15), Color(ink, 0.85 * a))
	var unit: String = spec.get("unit", "")
	if unit != "":
		c.draw_string(font("semi"), ctr + Vector2(-r, r * 0.62), unit, HORIZONTAL_ALIGNMENT_CENTER, r * 2, int(r * 0.12), Color(ink, 0.7 * a))
	if spec.get("maker", true):
		c.draw_string(font("body"), ctr + Vector2(-r, r * 0.80), "ARAUTO", HORIZONTAL_ALIGNMENT_CENTER, r * 2, int(r * 0.09), Color(ink, 0.5 * a))
	if needle:
		dial_needle(c, ctr, r, value, a)


static func dial_needle(c: CanvasItem, ctr: Vector2, r: float, value: float, a := 1.0) -> void:
	var ang := deg_to_rad(135.0) + deg_to_rad(270.0) * clampf(value, 0.0, 1.0)
	var d := Vector2(cos(ang), sin(ang))
	var s := Vector2(-d.y, d.x)
	var tip := ctr + d * r * 0.88
	var tail := ctr - d * r * 0.18
	c.draw_colored_polygon(PackedVector2Array([tip + Vector2(1, 2), tail + s * r * 0.035 + Vector2(1, 2), tail - s * r * 0.035 + Vector2(1, 2)]), Color(0, 0, 0, 0.4 * a))
	c.draw_colored_polygon(PackedVector2Array([tip, tail + s * r * 0.035, tail - s * r * 0.035]), Color(LARANJA, a))
	c.draw_circle(ctr, r * 0.09, Color(0.08, 0.08, 0.08, a))
	c.draw_circle(ctr - Vector2(0.02, 0.02) * r, r * 0.04, Color(CROMO, a))


## Dial specs by family (see LetreiroDash). Speed in km/h, revs x1000.
static func spec_speed(max_kmh := 200.0, cream := false) -> Dictionary:
	return {"max": max_kmh, "major": int(max_kmh / 20.0), "minor": 2, "label": "", "unit": "KM/H", "cream_face": cream}


static func spec_tach(redline_rpm: float, max_rpm := 6000.0) -> Dictionary:
	return {"max": max_rpm, "major": int(max_rpm / 1000.0), "minor": 4, "mult": 1000, "red_from": redline_rpm / max_rpm,
		"label": "", "unit": "RPM x1000"}


static func spec_fuel() -> Dictionary:
	return {"max": 1, "major": 4, "minor": 2, "numbers": ["V", "¼", "½", "¾", "C"], "label": "GASOLINA", "unit": "", "maker": false}


# ---------------------------------------------------------------- the switch box

## The aftermarket armament box (shared by the chase HUD corner and the cockpit's 3D box face).
## data: {armour:{front,rear,left,right,top}, tyres:{fl,fr,rl,rr}, weapons:[{name, ammo, armed,
## primary, glyph}], nitro (0..1), boosting, boiled, no_weapons (text)}. Drawn in r.
static func switch_box(c: CanvasItem, r: Rect2, data: Dictionary, k := 1.0, glyphs := false, xf := Transform2D.IDENTITY) -> void:
	_sb(MARTELADO, Color(0.1, 0.1, 0.09), maxf(1.0, 2 * k), 6 * k, 6 * k).draw(c.get_canvas_item(), r)
	# hammertone: faint mottling
	var rng := RandomNumberGenerator.new()
	rng.seed = 227
	for i in 60:
		var p := r.position + Vector2(rng.randf() * r.size.x, rng.randf() * r.size.y)
		c.draw_circle(p, rng.randf_range(2.0, 6.0) * k, Color(1, 1, 1, 0.018))
	var si := 9.0 * k
	for p in [r.position + Vector2(si, si), Vector2(r.end.x - si, r.position.y + si), Vector2(r.position.x + si, r.end.y - si), r.end - Vector2(si, si)]:
		screw(c, p, 4.0 * k)
	var h := r.size.y
	# --- enamel armour plate (left): the car from above, four facing lamps, tyre marks.
	var pr := Rect2(r.position + Vector2(20 * k, 16 * k), Vector2(h * 0.62, h - 32 * k))
	_sb(CREME, Color(0.55, 0.52, 0.45), maxf(1.0, 1.5 * k), 5 * k).draw(c.get_canvas_item(), pr)
	var arm: Dictionary = data.get("armour", {})
	var car := Rect2(pr.get_center() - Vector2(pr.size.x * 0.17, pr.size.y * 0.31), Vector2(pr.size.x * 0.34, pr.size.y * 0.50))
	_sb(Color(0.25, 0.24, 0.22), Color(0, 0, 0, 0), 0, car.size.x * 0.3).draw(c.get_canvas_item(), car)
	c.draw_rect(Rect2(car.position + Vector2(car.size.x * 0.18, car.size.y * 0.28), Vector2(car.size.x * 0.64, car.size.y * 0.42)), Color(0.42, 0.40, 0.36))
	var lr := 5.2 * k
	var lamps := {"front": car.get_center() - Vector2(0, car.size.y * 0.5 + lr * 2.2), "rear": car.get_center() + Vector2(0, car.size.y * 0.5 + lr * 2.2),
		"left": car.get_center() - Vector2(car.size.x * 0.5 + lr * 2.4, 0), "right": car.get_center() + Vector2(car.size.x * 0.5 + lr * 2.4, 0)}
	for side in lamps:
		var f: float = arm.get(side, 100.0)
		lamp(c, lamps[side], lr, armour_col(f), f > 0.0)
	var top: float = arm.get("top", 100.0)
	c.draw_circle(car.get_center(), lr * 0.8, armour_col(top))
	var ty: Dictionary = data.get("tyres", {})
	for id in ["fl", "fr", "rl", "rr"]:
		var tc: float = ty.get(id, 100.0)
		var tx: float = car.position.x - 5.5 * k if id.ends_with("l") else car.end.x + 1.5 * k
		var tyy: float = car.position.y + car.size.y * 0.12 if id.begins_with("f") else car.end.y - car.size.y * 0.30
		var tcol := Color(0.12, 0.12, 0.12) if tc >= Tyres.LEAK else (LARANJA if tc > 0.0 else VERMELHO)
		c.draw_rect(Rect2(tx, tyy, 4 * k, car.size.y * 0.18), tcol)
	c.draw_string(font("head"), Vector2(pr.position.x, pr.end.y - 5 * k), "BLINDAGEM", HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, int(10 * k), Color(TINTA, 0.8))
	# --- toggles: one column per weapon, Dymo label, lamp, ammo drum.
	var x := pr.end.x + 16 * k
	var wl: Array = data.get("weapons", [])
	var nt: String = data.get("no_weapons", "")
	var room := r.end.x - x - (110.0 * k if data.has("nitro") else 20.0 * k)
	var colw := clampf(room / maxf(1.0, wl.size()), 56.0 * k, 86.0 * k)
	if wl.is_empty() and nt != "":
		dymo(c, Vector2(x, r.position.y + h * 0.36), nt, int(15 * k), k, VERMELHO.darkened(0.25))
	for w in wl:
		var armed: bool = w.get("armed", true)
		var am: int = w.get("ammo", -1)
		var lit := armed and am != 0
		var lcol: Color = AMARELO if w.get("primary", false) else LARANJA
		lamp(c, Vector2(x + colw * 0.5, r.position.y + 22 * k), 6 * k, lcol, lit)
		_toggle(c, Vector2(x + colw * 0.5, r.position.y + h * 0.46), 15 * k, lit)
		var nm: String = w.get("name", "")
		var fs := int(13 * k)
		var lw := minf(colw - 4 * k, width_of(nm.to_upper(), fs, "semi") + fs * 1.2)
		var lt := dymo(c, Vector2(x + (colw - lw) * 0.5, r.position.y + h * 0.62), _fit(nm, fs, colw - 14 * k), fs, k)
		var dg := "∞" if am < 0 else ("%04d" % am if w.get("primary", false) else "%02d" % am)
		if am < 0:
			c.draw_string(font("head"), Vector2(x, lt.end.y + 20 * k), "∞", HORIZONTAL_ALIGNMENT_CENTER, colw, int(20 * k), CREME)
		else:
			var dw := dg.length() * 13.0 * k
			drum(c, Rect2(x + (colw - dw) * 0.5, lt.end.y + 5 * k, dw, 20 * k), dg, k, CREME if am != 0 else Color(0.55, 0.52, 0.47))
		if glyphs and w.has("glyph"):
			UIGlyph.paint(c, Vector2(x + colw - 22 * k, r.position.y + h * 0.46 - 11 * k), w.glyph, int(20 * k), xf)
		x += colw
	# --- nitro: a red flip cover over the toggle, lamp shows the bottle.
	if data.has("nitro"):
		var nf: float = data.nitro
		var boiled: bool = data.get("boiled", false)
		var boosting: bool = data.get("boosting", false)
		var nx := r.end.x - 60 * k
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012)
		var on := nf > 0.05 and not boiled
		lamp(c, Vector2(nx, r.position.y + 22 * k), 6 * k, VERMELHO if boiled else LARANJA.lerp(CREME, pulse * 0.6 if nf >= 0.999 else 0.0), on or (boiled and pulse > 0.5))
		var cv := Rect2(Vector2(nx - 15 * k, r.position.y + h * 0.30), Vector2(30 * k, 42 * k))
		_toggle(c, Vector2(nx, r.position.y + h * 0.46), 15 * k, boosting)
		_sb(Color(VERMELHO, 0.55 if boosting else 0.82), VERMELHO.darkened(0.4), maxf(1.0, k), 4 * k).draw(c.get_canvas_item(), cv)
		dymo(c, Vector2(nx - 30 * k, r.position.y + h * 0.62), "FERVEU" if boiled else "NITRO", int(13 * k), k, VERMELHO.darkened(0.35))
		# bottle gauge: a short vertical tube of segments
		var gx := nx + 30 * k
		var gh := h * 0.55
		var gy := r.position.y + h * 0.22
		c.draw_rect(Rect2(gx - 4 * k, gy, 8 * k, gh), Color(0.05, 0.05, 0.05))
		var segs := 8
		for i in segs:
			var t := (i + 0.5) / segs
			var sy := gy + gh - (i + 1) * gh / segs
			c.draw_rect(Rect2(gx - 3 * k, sy + 1 * k, 6 * k, gh / segs - 2 * k), LARANJA if nf >= t else Color(0.22, 0.2, 0.18))
	var nm2: String = data.get("plate", "")
	if nm2 != "":
		c.draw_string(font("body"), Vector2(r.position.x, r.end.y - 4 * k), nm2, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, int(8 * k), Color(CROMO, 0.55))


static func _fit(s: String, fs: int, w: float) -> String:
	var t := s.to_upper()
	while t.length() > 3 and width_of(t, fs, "semi") * 1.2 > w:
		t = t.substr(0, t.length() - 1)
	return t


static func _toggle(c: CanvasItem, p: Vector2, r: float, up: bool) -> void:
	c.draw_circle(p, r * 0.8, Color(CROMO.darkened(0.3)))
	c.draw_circle(p, r * 0.62, Color(0.09, 0.09, 0.09))
	var tip := p + Vector2(0, -r * 1.25 if up else r * 1.25)
	c.draw_line(p, tip, Color(CROMO.lightened(0.1)), r * 0.32, true)
	c.draw_circle(tip, r * 0.24, Color(CROMO.lightened(0.25)))


static func armour_col(f: float) -> Color:
	# Enamel lamp colours: cream-white full, amber, orange, red, dark when gone. No green.
	if f <= 0.0:
		return Color(0.15, 0.14, 0.13)
	if f > 70.0:
		return CREME
	if f > 45.0:
		return AMARELO
	if f > 20.0:
		return LARANJA
	return VERMELHO


## The switch box's data from a car (BBVehicle + WeaponSystem), for both views.
static func switch_data(v: BBVehicle, ws: WeaponSystem, nitro_f := -1.0, no_weapons := "") -> Dictionary:
	var c: Dictionary = v.condition
	var d := {"armour": {"front": c.armour_front, "rear": c.armour_rear, "left": c.armour_left, "right": c.armour_right, "top": c.armour_top},
		"tyres": {"fl": c.tyre_fl, "fr": c.tyre_fr, "rl": c.tyre_rl, "rr": c.tyre_rr}, "weapons": []}
	if ws:
		for id in ws.weapons:
			var spec: Dictionary = WeaponSystem.SPECS[id]
			var rear: bool = id in WeaponSystem.REAR
			var heavy: bool = id in WeaponSystem.HEAVY
			d.weapons.append({"name": String(spec.get("short", spec.name)), "ammo": ws.ammo(id), "primary": not (rear or heavy),
				"armed": not (rear or heavy) or id == ws.rear_sel or id == ws.heavy_sel,
				"glyph": "fire_secondary" if rear else ("fire_heavy" if heavy else "fire_primary")})
	elif no_weapons != "":
		d["no_weapons"] = no_weapons
	if nitro_f >= 0.0:
		d["nitro"] = nitro_f
		d["boosting"] = v.boosting
		d["boiled"] = v.nitro != null and v.nitro.boiled()
	return d
