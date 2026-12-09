class_name PeopleTex
extends RefCounted
## LOOK-DEV (characters): the painted texture pages for Gibi (32 px) and Retrato (64 px) people.
## Pages wrap around a loft: u runs around the body with the front at u = 0.5, v runs top to
## bottom. Painted the way a 1998 artist would: flat fills, 1 px lines, a few dithered shades.

static var _cache := {}


static func _hi(f) -> bool:
	return f.tex_n >= 64


## Face page: skin, side shade, brows, eyes, nose shade, mouth, facial hair, make-up, hairline.
static func face(f, w: int, h: int) -> ImageTexture:
	if f.st.get("block", false):
		return face_block(f, w, h)
	if f.st.get("hard", false):
		return face_hard(f, w, h)
	var s: Dictionary = f.s
	var key := "face|%s|%s|%d" % [s.get("name", ""), f.style, w]
	if _cache.has(key):
		return _cache[key]
	var skin: Color = f.skin
	var p := PixelPaint.new(w, h, skin, PixelPaint.PAINT, hash(s.get("name", "")))
	var hi := _hi(f)
	var cx := w / 2
	var X := func(u: float) -> int: return int(round(u * w))
	var Y := func(v: float) -> int: return int(round(v * h))
	var dark := skin.darkened(0.22)
	var deep := skin.darkened(0.42)
	var hair: Color = s.get("hair_col", Color(0.08, 0.06, 0.05))
	var age := float(s.get("age", 0.3))
	# Shade toward the sides and the back of the head (Retrato), a hard band (Gibi).
	for y in h:
		for x in w:
			var du := absf(float(x) / w - 0.5)
			var t := 0.0
			if hi:
				t = clampf((du - 0.12) / 0.18, 0.0, 1.0) * 0.22
				if PixelPaint.bayer(x, y) < t * 3.0 - 0.3:
					t += 0.04
			else:
				t = 0.16 if du > 0.17 else 0.0
			if t > 0.0:
				p.px(x, y, skin.darkened(t))
	# Hair colour over the top and back of the head (under the hair mesh, so gaps read as hair).
	var hair_style: String = s.get("hair", "short")
	if hair_style != "bald" and hair_style != "none":
		for x in w:
			var du := absf(float(x) / w - 0.5)
			var line := 0.30 if du < 0.12 else (0.33 if du < 0.2 else (0.42 if s.get("hat", "") != "" else 0.62))
			if hair_style in ["long", "long_wavy", "medium"]:
				line = 0.30 if du < 0.12 else 0.95
			for y in Y.call(line):
				p.px(x, y, hair.lightened(0.04 * (x % 2)))
	# Brows.
	var ey: int = Y.call(0.48)
	var eo: int = X.call(0.074)
	var bc: Color = s.get("brow_col", hair if hair_style != "bald" else Color(0.15, 0.12, 0.1))
	if age > 0.75:
		bc = Color(0.75, 0.74, 0.72)
	var bw := 2 if not hi else 4
	for sd in [-1, 1]:
		var bx: int = cx + sd * eo
		if hi:
			p.hline(bx - bw, bx + bw - 1, ey - 4, bc)
			p.px(bx + sd * bw, ey - 3, bc)
			p.hline(bx - bw + 1, bx + bw - 2, ey - 5, bc.lightened(0.1))
		else:
			p.hline(bx - 1 - (1 if sd < 0 else 0), bx + 1 - (1 if sd < 0 else 0), ey - 2, bc)
	# Eyes.
	var iris: Color = s.get("eye_col", Color(0.22, 0.13, 0.07))
	for sd in [-1, 1]:
		var ex: int = cx + sd * eo
		if hi:
			# Lid shadow, white, iris, pupil, lower lid.
			p.hline(ex - 3, ex + 2, ey - 2, deep)
			p.rect(ex - 3, ey - 1, ex + 2, ey, Color(0.93, 0.9, 0.84))
			p.rect(ex - 1, ey - 1, ex, ey, iris)
			p.px(ex - 1, ey - 1, Color(0.05, 0.04, 0.04))
			p.hline(ex - 2, ex + 1, ey + 1, dark)
			if s.get("makeup", false):
				p.hline(ex - 4, ex + 3, ey - 2, Color(0.08, 0.06, 0.08))
				p.hline(ex - 3, ex + 2, ey - 3, s.get("shadow_col", Color(0.35, 0.55, 0.62)))
			if age > 0.6:
				p.px(ex + sd * 4, ey + 1, dark)
				p.px(ex + sd * 4, ey - 1, dark)
		else:
			var exl: int = ex - (1 if sd < 0 else 0)
			p.px(exl, ey, Color(0.95, 0.93, 0.88))
			p.px(exl - sd, ey, Color(0.95, 0.93, 0.88))
			p.px(exl + (0 if sd < 0 else 0), ey, Color(0.05, 0.04, 0.04))
			p.px(exl, ey - 1, deep)
			p.px(exl - sd, ey - 1, deep)
			if s.get("makeup", false):
				p.px(exl + sd, ey - 1, Color(0.05, 0.04, 0.06))
	# Nose shade and cheeks.
	var ny: int = Y.call(0.58)
	if hi:
		p.vline(cx - 2, ey + 1, ny, dark)
		p.hline(cx - 2, cx + 1, ny + 1, deep)
		if s.get("sex", "m") == "f" or s.get("blush", false):
			for sd in [-1, 1]:
				p.disc(cx + sd * (eo + 1), ny, 2.0, skin.lerp(Color(0.85, 0.35, 0.35), 0.25))
		if age > 0.55:
			for sd in [-1, 1]:
				p.line(Vector2i(cx + sd * 3, ny + 1), Vector2i(cx + sd * 5, ny + 5), dark)
	else:
		p.px(cx - 1, ny, deep)
	# Mouth.
	var my: int = Y.call(0.72)
	var lip: Color = s.get("lip_col", skin.darkened(0.3).lerp(Color(0.55, 0.2, 0.18), 0.25))
	if hi:
		p.hline(cx - 4, cx + 3, my, lip.darkened(0.3))
		p.hline(cx - 3, cx + 2, my + 1, lip)
		if s.get("smile", false):
			p.px(cx - 5, my - 1, lip.darkened(0.3))
			p.px(cx + 4, my - 1, lip.darkened(0.3))
		if s.get("frown", false):
			p.px(cx - 5, my + 1, lip.darkened(0.3))
			p.px(cx + 4, my + 1, lip.darkened(0.3))
		p.hline(cx - 2, cx + 1, my + 4, dark)
	else:
		p.hline(cx - 2, cx + 1, my, lip.darkened(0.35))
		if s.get("smile", false):
			p.px(cx - 3, my - 1, lip.darkened(0.35))
			p.px(cx + 2, my - 1, lip.darkened(0.35))
	# Facial hair.
	var fh: String = s.get("facial", "")
	var bcol: Color = s.get("beard_col", hair)
	if fh in ["mustache", "walrus", "pencil"]:
		var mw := 4 if not hi else (7 if fh != "pencil" else 6)
		var mh := 1 if (not hi or fh == "pencil") else (2 if fh == "mustache" else 3)
		p.rect(cx - mw, my - 1 - mh, cx + mw - 1, my - 2 + (0 if hi else 1), bcol)
		if fh != "pencil" and hi:
			p.vline(cx - mw, my - 1, my + 1, bcol)
			p.vline(cx + mw - 1, my - 1, my + 1, bcol)
	if fh in ["beard", "goatee"]:
		var bw2 := (w / 5) if fh == "beard" else 3
		for y in range(my + 1, h):
			for x in range(cx - bw2, cx + bw2):
				p.px(x, y, bcol)
		if fh == "beard":
			for x in range(cx - bw2 - 4, cx + bw2 + 4):
				for y in range(Y.call(0.6), h):
					if absi(x - cx) >= bw2 and (x + y) % 2 == 0:
						p.px(x, y, bcol)
	if s.get("stubble", false):
		for y in range(my - 2, h):
			for x in range(cx - w / 5, cx + w / 5):
				if PixelPaint.bayer(x, y) < 0.2:
					p.px(x, y, skin.darkened(0.16))
	if s.get("sideburns", false):
		for sd in [-1, 1]:
			var sx: int = cx + sd * X.call(0.17)
			p.rect(sx - 1, Y.call(0.3), sx + 1, Y.call(0.62), bcol)
	if s.get("scar", false):
		p.line(Vector2i(cx + eo - 2, ey - 5), Vector2i(cx + eo + 3, ny + 2), skin.lerp(Color(0.7, 0.4, 0.4), 0.6))
	var tex := p.texture_hi()
	_cache[key] = tex
	return tex


## Hard face (Bloco+): no cartoon eyes. Shadowed sockets, heavy brows, hollow cheeks, a mouth
## line, stubble and age lines; facial hair as in Gibi. 32 px, planes rather than features.
## Final pass (Daniel 2026-12-06): I'76 blockiness. The geometry carries the face (brow block, nose
## wedge, jaw); paint only the hairline, one dark eye band per side and a mouth line. Nothing else.
static func face_block(f, w: int, h: int) -> ImageTexture:
	var s: Dictionary = f.s
	var key := "faceb|%s|%s|%d" % [s.get("name", ""), f.style, w]
	if _cache.has(key):
		return _cache[key]
	var skin: Color = f.skin
	var p := PixelPaint.new(w, h, skin, PixelPaint.PAINT, 1)
	var cx := w / 2
	var fem: bool = s.get("sex", "m") == "f"
	var hair: Color = s.get("hair_col", Color(0.08, 0.06, 0.05))
	var ey := int(h * 0.47)
	var eo := int(round(w * 0.078))
	var my := int(h * 0.72)
	var hs: String = s.get("hair", "short")
	if hs != "bald" and hs != "none":
		for x in w:
			var du := absf(float(x) / w - 0.5)
			var line := 0.30 if du < 0.2 else (0.42 if s.get("hat", "") != "" else 0.6)
			if hs in ["long", "long_wavy", "medium"]:
				line = 0.30 if du < 0.12 else 0.95
			for y in int(line * h):
				p.px(x, y, hair)
	# One dark slot per eye, under the brow block. Women get it darker (lashes / make-up).
	var sock := skin.darkened(0.55 if not fem else 0.7)
	for sd in [-1, 1]:
		var ex: int = cx + sd * eo - (1 if sd < 0 else 0)
		# 3 px wide: the hi-res upscale rounds a 2x2 block into a round "button" eye (2026-12-07).
		p.rect(ex - (2 if sd < 0 else 0), ey, ex + (2 if sd > 0 else 0), ey + 1, sock)
	# Mouth: one line. Women: the lip colour, two rows.
	if fem:
		var lip: Color = s.get("lip_col", Color(0.62, 0.16, 0.16))
		p.rect(cx - 2, my, cx + 1, my + 1, lip)
	else:
		p.hline(cx - 2, cx + 1, my, skin.darkened(0.32))
	var tex := p.texture_hi()
	_cache[key] = tex
	return tex


static func face_hard(f, w: int, h: int) -> ImageTexture:
	var s: Dictionary = f.s
	var key := "faceh|%s|%s|%d" % [s.get("name", ""), f.style, w]
	if _cache.has(key):
		return _cache[key]
	var skin: Color = f.skin
	var p := PixelPaint.new(w, h, skin, PixelPaint.PAINT, hash(s.get("name", "")))
	var cx := w / 2
	var fem: bool = s.get("sex", "m") == "f"
	var age := float(s.get("age", 0.3))
	var hair: Color = s.get("hair_col", Color(0.08, 0.06, 0.05))
	var bcol: Color = s.get("beard_col", hair)
	var ey := int(h * 0.48)
	var eo := int(round(w * 0.074))
	var ny := int(h * 0.58)
	var my := int(h * 0.72)
	# Planes: darker sides, hollow under the cheekbones, a lit forehead.
	for y in h:
		for x in w:
			var du := absf(float(x) / w - 0.5)
			var c := skin
			if du > 0.2:
				c = skin.darkened(0.26)
			elif du > 0.14:
				c = skin.darkened(0.12)
			if y > ny and y < my + 2 and du > 0.08 and du < 0.17:
				c = c.darkened(0.14)
			if y < ey - 3 and du < 0.12:
				c = c.lightened(0.05)
			p.px(x, y, c)
	var hs: String = s.get("hair", "short")
	if hs != "bald" and hs != "none":
		for x in w:
			var du := absf(float(x) / w - 0.5)
			var line := 0.30 if du < 0.12 else (0.33 if du < 0.2 else (0.42 if s.get("hat", "") != "" else 0.62))
			if hs in ["long", "long_wavy", "medium"]:
				line = 0.30 if du < 0.12 else 0.95
			for y in int(line * h):
				p.px(x, y, hair.lightened(0.04 * (x % 2)))
	# Eye sockets: a dark band under the brow, the eye a slightly lighter slit in it.
	var sock := skin.darkened(0.5)
	for sd in [-1, 1]:
		var ex: int = cx + sd * eo - (1 if sd < 0 else 0)
		p.rect(ex - 1, ey - 1, ex + 1, ey, sock)
		p.px(ex, ey, s.get("eye_col", Color(0.22, 0.13, 0.07)).darkened(0.2))
		p.px(ex - sd, ey, skin.darkened(0.2) if not fem else Color(0.06, 0.05, 0.06))
		# Brows: two rows, slanted down to the nose when the character frowns.
		var bc: Color = s.get("brow_col", hair if hs != "bald" else Color(0.15, 0.12, 0.1))
		if age > 0.75:
			bc = Color(0.7, 0.69, 0.67)
		var inner := 1 if s.get("frown", false) else 0
		p.hline(ex - 1, ex + 1, ey - 2, bc)
		p.px(ex - sd, ey - 2 + inner, bc)
		if not fem:
			p.hline(ex - 1, ex + 1, ey - 3, bc.lerp(skin, 0.5))
	# Nose: shadow down one side, dark nostrils.
	p.vline(cx - 1, ey + 1, ny, skin.darkened(0.3))
	p.hline(cx - 1, cx, ny + 1, skin.darkened(0.5))
	# Mouth: a hard line, lower lip catching light.
	var lip: Color = s.get("lip_col", skin.darkened(0.45))
	p.hline(cx - 2, cx + 1, my, lip.darkened(0.25) if not fem else lip)
	p.hline(cx - 1, cx, my + 1, skin.lightened(0.06) if not fem else lip.lightened(0.1))
	if s.get("smile", false):
		p.px(cx + 2, my - 1, lip.darkened(0.3))
	# Age: lines from nose to mouth, under the eyes.
	if age > 0.4:
		for sd in [-1, 1]:
			p.px(cx + sd * 2 - (1 if sd < 0 else 0), ny + 1, skin.darkened(0.3))
			p.px(cx + sd * 3 - (1 if sd < 0 else 0), my - 1, skin.darkened(0.3))
	if age > 0.65:
		for sd in [-1, 1]:
			p.hline(cx + sd * eo - 1, cx + sd * eo + 1, ey + 2, skin.darkened(0.2))
	# Facial hair.
	var fh: String = s.get("facial", "")
	if fh in ["mustache", "walrus", "pencil"]:
		var mw := 3 if fh != "walrus" else 4
		p.rect(cx - mw, my - 2, cx + mw - 1, my - 1, bcol)
		if fh == "walrus":
			p.vline(cx - mw, my - 1, my + 2, bcol)
			p.vline(cx + mw - 1, my - 1, my + 2, bcol)
	if fh in ["beard", "goatee"]:
		var bw2 := (w / 5) if fh == "beard" else 2
		for y in range(my + 1, h):
			for x in range(cx - bw2, cx + bw2):
				p.px(x, y, bcol)
	if s.get("sideburns", false):
		for sd in [-1, 1]:
			var sx: int = cx + sd * int(w * 0.17)
			p.rect(sx - 1, int(h * 0.3), sx + 1, int(h * 0.64), bcol)
	if not fem and (s.get("stubble", false) or age > 0.3):
		for y in range(my - 3, h):
			for x in range(cx - w / 5, cx + w / 5):
				if PixelPaint.bayer(x, y) < 0.28 and p.img.get_pixel(x, y).is_equal_approx(Color(skin, 1.0)):
					p.px(x, y, skin.darkened(0.18))
	if s.get("scar", false):
		p.line(Vector2i(cx + eo - 1, ey - 4), Vector2i(cx + eo + 2, ny + 2), skin.lerp(Color(0.75, 0.45, 0.42), 0.6))
	var tex := p.texture_hi()
	_cache[key] = tex
	return tex


## Torso page: the shirt's fabric plus collar, placket, buttons, pockets, chain and belt.
static func torso(f, w: int, h: int) -> ImageTexture:
	var s: Dictionary = f.s
	var key := "torso|%s|%s|%d" % [s.get("name", ""), f.style, w]
	if _cache.has(key):
		return _cache[key]
	var hi := _hi(f)
	var p := _fabric_page(f, w, h, false, false)
	var top: String = s.get("top", "tshirt")
	var tc: Color = s.get("top_col", Color(0.9, 0.9, 0.85))
	var cx := w / 2
	var skin: Color = f.skin
	var rows := float(h)
	if w >= 128 and top in ["shirt_open", "jacket", "suit", "safari", "vest", "shirt", "suit_tie"]:
		# v5: the open collar as a clean antialiased V (the collar points are geometry).
		var vd := rows * (0.42 if top in ["shirt_open", "jacket", "safari", "vest"] else (0.2 if top == "shirt" else 0.45))
		var vw := w * 0.075
		var inner: Color = skin if top != "suit_tie" else s.get("shirt_col", Color(0.92, 0.9, 0.86))
		_v_aa(p, float(cx), 0.0, vw, vd, inner)
		if top == "suit_tie":
			_v_aa(p, float(cx), 0.0, w * 0.012, rows * 0.62, s.get("tie_col", Color(0.5, 0.1, 0.12)), true)
		if top == "shirt":
			p.rect(cx - 1, int(vd), cx, h - 2, tc.darkened(0.2))
		_torso_v6(f, p, top, tc, skin, vd)
	elif top in ["shirt_open", "jacket", "suit", "safari", "vest", "shirt"]:
		# Open collar: a V of skin, collar points either side.
		var depth := int(rows * (0.42 if top != "shirt" else 0.2))
		for y in depth:
			var half := int((1.0 - float(y) / depth) * w * 0.07) + (1 if hi else 0)
			for x in range(cx - half, cx + half):
				p.px(x, y, skin)
			if hi:
				p.px(cx - half - 1, y, tc.darkened(0.3))
				p.px(cx + half, y, tc.darkened(0.3))
		var cc := tc.lightened(0.15) if s.get("pattern", "plain") == "plain" else tc
		for sd in [-1, 1]:
			for y in int(rows * 0.18):
				for x in range(int(w * 0.07)):
					var xx: int = cx + sd * (int(w * 0.07) + x - int(float(y) * 0.6))
					p.px(xx, y, cc)
		if top == "shirt":
			p.vline(cx, depth, h - 2, tc.darkened(0.25))
		if s.get("chest_hair", false) and w < 128:
			for y in range(2, depth - 1):
				for x in range(cx - 3, cx + 3):
					if PixelPaint.bayer(x, y) < 0.4:
						p.px(x, y, skin.darkened(0.45))
		# Chain: gold dots around the V.
		if "chain" in s.get("extras", []) and w < 128:
			for i in 9:
				var t := float(i) / 8.0
				var x := int(lerpf(cx - w * 0.09, cx + w * 0.09, t))
				var y := int(sin(t * PI) * rows * 0.22) + 1
				p.px(x, y, Color(0.98, 0.82, 0.35))
	elif top == "tshirt":
		for x in range(cx - int(w * 0.08), cx + int(w * 0.08)):
			p.px(x, 0, tc.darkened(0.25))
	elif top in ["uniform"]:
		# Two breast pockets with flaps, buttons, a badge, a name tape.
		p.vline(cx, 1, h - 3, tc.darkened(0.25))
		for y in range(2, h - 3, maxi(3, h / 8)):
			p.px(cx + 1, y, Color(0.85, 0.75, 0.4))
		for sd in [-1, 1]:
			var px0: int = cx + sd * int(w * 0.07)
			var pw := int(w * 0.06)
			p.rect(px0 - pw / 2 if sd > 0 else px0 - pw, int(rows * 0.3), px0 + pw if sd > 0 else px0 + pw / 2, int(rows * 0.45), tc.darkened(0.12))
			p.hline(px0 - pw / 2 if sd > 0 else px0 - pw, px0 + pw if sd > 0 else px0 + pw / 2, int(rows * 0.3), tc.darkened(0.35))
		p.disc(cx - int(w * 0.09), rows * 0.22, maxf(1.0, w / 40.0), Color(0.9, 0.78, 0.35))
		if s.get("tie", false):
			for y in int(rows * 0.6):
				p.hline(cx - 1, cx, y, s.get("tie_col", Color(0.1, 0.1, 0.12)))
	elif top in ["suit_tie"] and w < 128:
		for y in int(rows * 0.45):
			var half := int((1.0 - float(y) / (rows * 0.45)) * w * 0.07) + 1
			for x in range(cx - half, cx + half):
				p.px(x, y, s.get("shirt_col", Color(0.92, 0.9, 0.86)))
		for y in int(rows * 0.6):
			p.hline(cx - (1 if hi else 0), cx, y, s.get("tie_col", Color(0.5, 0.1, 0.12)))
	elif top == "turtleneck":
		for y in 3:
			p.hline(0, w - 1, y, tc.darkened(0.12 * (y % 2)))
	elif top in ["tank", "dress_sleeveless"]:
		for x in range(cx - int(w * 0.09), cx + int(w * 0.09)):
			for y in int(rows * 0.12):
				p.px(x, y, skin)
	if top == "overalls" or s.get("bottom", "") == "overalls":
		pass
	if f.st.get("hard", false) and top != "farda" and w < 128:   # the Major's shirt is pressed and clean
		# Sweat under the arms and down the back, road dirt at the hem.
		for y in range(int(rows * 0.2), int(rows * 0.55)):
			for x in w:
				var du := absf(float(x) / w - 0.5)
				if absf(du - 0.25) < 0.05 and PixelPaint.bayer(x, y) < 0.6:
					var c := p.img.get_pixel(x, y)
					p.px(x, y, c.darkened(0.12))
		for y in range(int(rows * 0.8), h):
			for x in w:
				if PixelPaint.bayer(x * 3, y) < 0.18:
					p.px(x, y, p.img.get_pixel(x, y).darkened(0.15))
	# Belt (shirts tucked in), with a buckle at the front.
	if s.get("bottom", "") in ["jeans", "flares", "suit", "shorts"] and top not in ["dress", "dress_sleeveless", "bikini"]:
		var bc: Color = s.get("belt_col", Color(0.18, 0.11, 0.06))
		for y in range(h - (2 if hi else 1), h):
			p.hline(0, w - 1, y, bc)
		p.rect(cx - 1, h - (3 if hi else 1), cx + (1 if hi else 0), h - 1, Color(0.85, 0.75, 0.4))
	var tex := p.texture_native() if w >= 128 else p.texture_hi()
	_cache[key] = tex
	return tex


## A plain fabric page with the spec's pattern, used by sleeves and skirts.
static func fabric(f, w: int, h: int, sleeve := false, skirt := false) -> ImageTexture:
	var s: Dictionary = f.s
	var key := "fab|%s|%s|%d|%s|%s" % [s.get("name", ""), f.style, w, sleeve, skirt]
	if _cache.has(key):
		return _cache[key]
	var pp := _fabric_page(f, w, h, sleeve, skirt)
	var tex := pp.texture_native() if w >= 64 and f.st.get("block", false) else pp.texture_hi()
	_cache[key] = tex
	return tex


static func _fabric_page(f, w: int, h: int, sleeve: bool, skirt: bool) -> PixelPaint:
	var s: Dictionary = f.s
	var tc: Color = s.get("top_col", Color(0.9, 0.9, 0.85))
	if skirt and s.get("bottom", "") != "dress":
		tc = s.get("bottom_col", tc)
	var t2: Color = s.get("top_col2", tc.darkened(0.3))
	var pat: String = s.get("pattern", "plain")
	if f.st.get("block", false) and not (pat in ["plain", "stripe", "vstripe"]):
		# Nothing from Gibi (Daniel 2026-12-06): no printed fabrics. Like the cars, people carry
		# solid colour, two-tone and stripes; identity comes from silhouette, colour and props.
		pat = "plain"
	var hi := _hi(f)
	var p := PixelPaint.new(w, h, tc, PixelPaint.PAINT, hash(s.get("name", "")) + w)
	var mul := t2
	var t3: Color = s.get("top_col3", Color(0, 0, 0, 0))
	var mul3 := Color(t3, 1.0)
	match pat:
		"stripe":
			var period := 4 if hi else 3
			var band := 1 if hi else 0
			if w >= 64 and f.st.get("block", false):
				period = maxi(6, h / 8)            # v5: bold bands like a car's livery stripes
				band = period / 2 - 1
			for y in h:
				if y % period <= band:
					p.hline(0, w - 1, y, mul)
		"vstripe":
			var vp := maxi(4, w / 16) if w >= 64 else 4
			for x in w:
				if x % vp < maxi(1, vp / 3):
					p.vline(x, 0, h - 1, mul)
		"floral":
			var n := 9 if hi else 5
			for i in n:
				var x := p.rng.randi_range(0, w - 1)
				var y := p.rng.randi_range(0, h - 1)
				var r := 3.2 if hi else 1.6
				p.disc(x, y, r, mul)
				if t3.a > 0.0:
					p.px(x, y, mul3)
				if hi:
					p.px(x + 3, y + 1, mul.lightened(0.1))
		"geo":
			# 70s chevrons.
			var step := 16 if hi else 8
			for y in h:
				for x in w:
					var m := (x + absi((y % step) - step / 2) * 2) % step
					if m == 0 or (hi and m == 1):
						p.px(x, y, mul)
					elif t3.a > 0.0 and m == step / 2:
						p.px(x, y, mul3)
		"check":
			var step2 := 12 if hi else 6
			for y in h:
				for x in w:
					var a := (x / (step2 / 2)) % 2 == 0
					var b := (y / (step2 / 2)) % 2 == 0
					if a and b:
						p.px(x, y, mul)
					elif a or b:
						p.px(x, y, tc.lerp(mul, 0.5))
		"dots":
			for y in range(1, h, 4 if hi else 3):
				for x in range((y / 3) % 2, w, 4 if hi else 3):
					p.px(x, y, mul)
		"camo":
			for i in 10:
				p.disc(p.rng.randi_range(0, w), p.rng.randi_range(0, h), 3.0 if hi else 1.5, mul)
		"sequins":
			for y in h:
				for x in w:
					if (x * 7 + y * 13) % 5 == 0:
						p.px(x, y, tc.lightened(0.5))
	return p


## Jacket shell page: lapels at the open edges, pockets, stitching.
static func jacket(f) -> ImageTexture:
	var s: Dictionary = f.s
	var key := "jacket|%s|%s" % [s.get("name", ""), f.style]
	if _cache.has(key):
		return _cache[key]
	var w: int = f.tex_n
	var h: int = f.tex_n
	var hi := _hi(f)
	var jc: Color = s.get("jacket_col", Color(0.3, 0.2, 0.12))
	var p := PixelPaint.new(w, h, jc, PixelPaint.PAINT, 7)
	var top: String = s.get("top", "")
	var lap := jc.darkened(0.2)
	# u 0.56..1 and 0..0.44 (front edges near 0.44 and 0.56).
	var lw := int(w * 0.06)
	for y in int(h * 0.5):
		var wid := maxi(1, lw - int(float(y) / (h * 0.5) * lw * 0.6))
		for i in wid:
			p.px(int(w * 0.44) - i, y, lap)
			p.px(int(w * 0.56) + i, y, lap)
	if hi:
		p.vline(int(w * 0.44) - lw, 0, int(h * 0.5), jc.darkened(0.4))
		p.vline(int(w * 0.56) + lw, 0, int(h * 0.5), jc.darkened(0.4))
	# Pockets.
	for sd in [-1, 1]:
		var x0 := int(w * (0.5 + sd * 0.16))
		var y0 := int(h * 0.68)
		p.hline(x0 - 3, x0 + 3, y0, jc.darkened(0.45))
		if top == "safari":
			p.rect(x0 - 3, y0, x0 + 3, y0 + int(h * 0.18), jc.darkened(0.1))
			p.rect(x0 - 2, int(h * 0.2), x0 + 2, int(h * 0.32), jc.darkened(0.1))
			p.hline(x0 - 2, x0 + 2, int(h * 0.2), jc.darkened(0.4))
	if top == "safari":
		for y in range(int(h * 0.80), int(h * 0.86)):
			p.hline(0, w - 1, y, jc.darkened(0.25))
	var tex := p.texture_hi()
	_cache[key] = tex
	return tex


static func denim(f) -> ImageTexture:
	var bc: Color = f.s.get("bottom_col", Color(0.2, 0.25, 0.4))
	var key := "denim|%s|%s" % [f.style, bc.to_html()]
	if _cache.has(key):
		return _cache[key]
	var w: int = f.tex_n
	var p := PixelPaint.new(w, w, bc, PixelPaint.PAINT, 3)
	for y in w:
		for x in w:
			var n := PixelPaint.bayer(x, y * 3)
			if n < 0.3:
				p.px(x, y, bc.lightened(0.1))
			elif n > 0.85:
				p.px(x, y, bc.darkened(0.14))
	# Outer seam (u = 0.25 and 0.75) in gold thread.
	for y in w:
		p.px(w / 4, y, Color(0.75, 0.6, 0.3))
		p.px(3 * w / 4, y, Color(0.75, 0.6, 0.3))
	var tex := p.texture_hi(true)       # grain tile: smooth, or the stipple turns to dots
	_cache[key] = tex
	return tex


static func hair(f, hc: Color, style_: String) -> ImageTexture:
	var key := "hair|%s|%s|%d|%s" % [f.style, style_, f.tex_n, hc.to_html()]
	if _cache.has(key):
		return _cache[key]
	var w: int = f.tex_n
	var p := PixelPaint.new(w, w, hc, PixelPaint.PAINT, 5)
	var curly := style_ in ["afro", "afro_big", "curly", "crop"]
	# 2026-12-07: was a lattice of single light/dark pixels, which the native-res upscale turned
	# into polka dots. Straight hair is now strands (a tone per column, drifting down the page),
	# curly hair a soft low-contrast grain.
	var strand := PackedFloat32Array()
	for x in w:
		strand.append(p.rng.randf_range(-1.0, 1.0))
	for y in w:
		for x in w:
			if curly:
				var g := p.rng.randf_range(-1.0, 1.0)
				p.px(x, y, hc.lightened(0.07 * g) if g > 0.0 else hc.darkened(-0.10 * g))
			else:
				var v := strand[x] * 0.7 + 0.3 * sin(float(y) * 0.35 + float(x) * 1.7)
				p.px(x, y, hc.lightened(0.16 * v) if v > 0.0 else hc.darkened(-0.22 * v))
	var tex := p.texture_hi(true)       # grain tile: smooth, or the stipple turns to dots
	_cache[key] = tex
	return tex


## v6 (2026-12-08, Daniel: "shapes better, details worse"): the v4 identity details, painted at
## native resolution with soft edges instead of dither: chest hair in the open V, the gold chain and
## medallion, breast pockets and buttons, sweat and road dirt on the hard crowd.
static func _torso_v6(f, p: PixelPaint, top: String, tc: Color, skin: Color, vd: float) -> void:
	var s: Dictionary = f.s
	var w := p.w()
	var h := p.h()
	var cx := float(w) * 0.5
	var open := top in ["shirt_open", "jacket", "safari", "vest"]
	if open and s.get("chest_hair", false):
		var hc: Color = s.get("hair_col", Color(0.08, 0.06, 0.05))
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(s.get("name", ""))
		# Tufts: short soft strokes, denser down the middle, inside the V only.
		for i in 160:
			var t := pow(rng.randf(), 0.8)
			var y := 3.0 + t * (vd - 6.0)
			var half := float(w) * 0.075 * (1.0 - y / vd) * 0.85
			var x := cx + rng.randf_range(-half, half) * (0.55 + 0.45 * t)
			_line_aa(p, Vector2(x, y), Vector2(x + rng.randf_range(-1.2, 1.2), y + rng.randf_range(1.5, 3.0)), 0.45, skin.lerp(hc, 0.7), 0.55)
	if "chain" in s.get("extras", []) and open:
		var gold := Color(0.98, 0.80, 0.33)
		var prev := Vector2.ZERO
		for i in 25:
			var t := float(i) / 24.0
			var pt := Vector2(lerpf(cx - w * 0.085, cx + w * 0.085, t), sin(t * PI) * vd * 0.55 + 1.0)
			if i > 0:
				_line_aa(p, prev, pt, 0.7, gold, 1.0)
			prev = pt
		_disc_aa(p, Vector2(cx, vd * 0.55 + 4.5), 3.2, gold)
		_disc_aa(p, Vector2(cx - 0.8, vd * 0.55 + 3.8), 1.2, gold.lightened(0.4))
	if top in ["shirt", "shirt_open", "safari"]:
		# A breast pocket (wearer's left) with its top seam, and the button line.
		var px0 := cx + w * 0.11
		_rect_aa(p, Rect2(px0, h * 0.30, w * 0.075, h * 0.16), tc.darkened(0.10))
		_rect_aa(p, Rect2(px0, h * 0.30, w * 0.075, 1.2), tc.darkened(0.32))
		var bx := cx - 1.0 if top != "shirt" else cx - 0.5
		if top == "shirt_open":
			bx = cx + w * 0.03
		for k in 4:
			var by := vd + 6.0 + k * (h - vd - 12.0) / 4.0
			if by < h - 6:
				_disc_aa(p, Vector2(bx, by), 1.3, tc.lightened(0.35).lerp(Color(0.9, 0.88, 0.82), 0.5))
	if f.st.get("hard", false) and top != "farda":
		# Sweat at the armpits and down the back, dirt at the hem: soft, no dither.
		for y in h:
			for x in w:
				var du := absf(float(x) / w - 0.5)
				var a := 0.0
				var v := float(y) / h
				if v > 0.2 and v < 0.55:
					a = maxf(a, (1.0 - absf(du - 0.25) / 0.06) * 0.13 * (1.0 - absf(v - 0.36) / 0.2))
				if v > 0.78:
					a = maxf(a, (v - 0.78) / 0.22 * 0.14 * (0.6 + 0.4 * sin(float(x) * 0.31 + float(y) * 0.07)))
				if a > 0.0:
					var c := p.img.get_pixel(x, y)
					p.px(x, y, c.darkened(clampf(a, 0.0, 0.2)))


static func _blend(p: PixelPaint, x: int, y: int, c: Color, a: float) -> void:
	if x < 0 or y < 0 or x >= p.w() or y >= p.h() or a <= 0.0:
		return
	var old := p.img.get_pixel(x, y)
	p.px(x, y, old.lerp(Color(c, 1.0), clampf(a, 0.0, 1.0)))


static func _line_aa(p: PixelPaint, a: Vector2, b: Vector2, half: float, c: Color, alpha := 1.0) -> void:
	var lo := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2(half + 1, half + 1)
	var hi := Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2(half + 1, half + 1)
	for y in range(floori(lo.y), ceili(hi.y) + 1):
		for x in range(floori(lo.x), ceili(hi.x) + 1):
			var q := Vector2(x + 0.5, y + 0.5)
			var ab := b - a
			var t := clampf((q - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
			var d := q.distance_to(a + ab * t)
			_blend(p, x, y, c, clampf(half + 0.5 - d, 0.0, 1.0) * alpha)


static func _disc_aa(p: PixelPaint, c0: Vector2, r: float, c: Color, alpha := 1.0) -> void:
	for y in range(floori(c0.y - r - 1), ceili(c0.y + r + 1) + 1):
		for x in range(floori(c0.x - r - 1), ceili(c0.x + r + 1) + 1):
			var d := Vector2(x + 0.5, y + 0.5).distance_to(c0)
			_blend(p, x, y, c, clampf(r + 0.5 - d, 0.0, 1.0) * alpha)


static func _rect_aa(p: PixelPaint, r: Rect2, c: Color, alpha := 1.0) -> void:
	for y in range(floori(r.position.y), ceili(r.end.y) + 1):
		for x in range(floori(r.position.x), ceili(r.end.x) + 1):
			var cx := clampf(minf(x + 1.0, r.end.x) - maxf(float(x), r.position.x), 0.0, 1.0)
			var cy := clampf(minf(y + 1.0, r.end.y) - maxf(float(y), r.position.y), 0.0, 1.0)
			_blend(p, x, y, c, cx * cy * alpha)


## v6 face page (native, smooth): only what geometry can't carry. The hairline down the temples and
## sideburns (the v4 identity read), soft stubble and beard shadow, blush, age lines, a scar.
## Eyes, brows, mouth and lips stay geometry (PeopleKit._face_v5). Same UV layout as face_block.
static func face_v6(f, w: int) -> ImageTexture:
	var s: Dictionary = f.s
	var key := "face6|%s|%s|%d" % [s.get("name", ""), f.style, w]
	if _cache.has(key):
		return _cache[key]
	var h := w
	var skin: Color = f.skin
	var p := PixelPaint.new(w, h, skin, PixelPaint.PAINT, 1)
	var fem: bool = s.get("sex", "m") == "f"
	var age := float(s.get("age", 0.3))
	var hair: Color = s.get("hair_col", Color(0.08, 0.06, 0.05))
	var bcol: Color = s.get("beard_col", hair)
	var hs: String = s.get("hair", "short")
	var cx := float(w) * 0.5
	var ey := h * 0.47
	var eo := w * 0.078
	var ny := h * 0.58
	var my := h * 0.72
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(s.get("name", ""))
	var jag := PackedFloat32Array()
	for x in w:
		jag.append(rng.randf_range(-1.0, 1.0))
	for x in w:
		var du := absf((float(x) + 0.5) / w - 0.5)
		var hat_on: bool = s.get("hat", "") != ""
		if hs in ["bald"]:
			# A close-cropped fringe round the back and sides only: a soft shadow of hair, no hard band.
			if du > 0.24:
				for y in range(int(h * 0.34), int(h * 0.56)):
					var v := (float(y) - h * 0.34) / (h * 0.22)
					var a := 0.30 * sin(v * PI) * clampf((du - 0.24) / 0.06, 0.0, 1.0)
					_blend(p, x, y, skin.lerp(hair, 0.6), a)
			continue
		if hs == "none":
			continue
		var line := 0.30 if du < 0.2 else (0.42 if hat_on else 0.60)
		if hs in ["long", "long_wavy", "medium"]:
			line = 0.30 if du < 0.12 else 0.95
		elif hs in ["afro", "afro_big", "curly"]:
			line = 0.29 if du < 0.2 else 0.52
		# Soft, slightly ragged hairline: a 2-3 px fade, curls a rounder edge.
		var edge := (line + jag[x] * 0.006) * h
		for y in int(minf(edge + 3.0, h)):
			_blend(p, x, y, hair, clampf(edge - float(y), 0.0, 1.0))
		# Smooth transition between the forehead and temple steps.
	if s.get("sideburns", false) or (not fem and hs in ["short", "crop", "curly", "medium"] and age < 0.7):
		var long_sb: bool = s.get("sideburns", false)
		for sd: float in [-1.0, 1.0]:
			var sx := cx + sd * w * 0.17
			_rect_aa(p, Rect2(sx - (2.2 if long_sb else 1.4), h * 0.3, 4.4 if long_sb else 2.8, h * (0.34 if long_sb else 0.22)), hair, 0.9)
	var fh: String = s.get("facial", "")
	if not fem and fh != "beard" and (s.get("stubble", false) or (f.st.get("hard", false) and age > 0.3)):
		# Shadow of the beard: jaw and upper lip, soft edged.
		for y in range(int(my - h * 0.06), h):
			for x in w:
				var du := absf((float(x) + 0.5) / w - 0.5)
				if du > 0.24:
					continue
				var a := 0.30 * clampf((float(y) - (my - h * 0.06)) / (h * 0.04), 0.0, 1.0) * clampf((0.24 - du) / 0.04, 0.0, 1.0)
				_blend(p, x, y, skin.lerp(bcol, 0.35), a)
	if fh in ["beard", "goatee"]:
		var bw2 := w * (0.2 if fh == "beard" else 0.05)
		for y in range(int(my + 1), h):
			for x in w:
				var dx := absf(float(x) + 0.5 - cx)
				_blend(p, x, y, bcol, clampf(bw2 - dx, 0.0, 1.0))
	if fem or s.get("blush", false):
		for sd: float in [-1.0, 1.0]:
			for y in range(int(ny - h * 0.05), int(ny + h * 0.05)):
				for x in range(int(cx + sd * (eo + w * 0.01) - w * 0.05), int(cx + sd * (eo + w * 0.01) + w * 0.05)):
					var d := Vector2(float(x) - (cx + sd * (eo + w * 0.01)), float(y) - ny).length() / (w * 0.05)
					_blend(p, x, y, skin.lerp(Color(0.85, 0.32, 0.32), 0.5), 0.35 * clampf(1.0 - d, 0.0, 1.0))
	if age > 0.55:
		for sd: float in [-1.0, 1.0]:
			_line_aa(p, Vector2(cx + sd * w * 0.035, ny + 1), Vector2(cx + sd * w * 0.06, my + 2), 0.6, skin.darkened(0.3), 0.7)
			_line_aa(p, Vector2(cx + sd * (eo - w * 0.03), ey + h * 0.035), Vector2(cx + sd * (eo + w * 0.03), ey + h * 0.03), 0.5, skin.darkened(0.25), 0.6)
	if s.get("scar", false):
		_line_aa(p, Vector2(cx + eo - w * 0.02, ey - h * 0.07), Vector2(cx + eo + w * 0.035, ny + h * 0.03), 0.9, skin.lerp(Color(0.78, 0.45, 0.42), 0.65))
	var tex := p.texture_native()
	_cache[key] = tex
	return tex


## An antialiased V (or a straight strip with `strip`) from the neckline down: 4x4 samples a pixel.
static func _v_aa(p: PixelPaint, cx: float, y0: float, half: float, depth: float, c: Color, strip := false) -> void:
	var x0 := maxi(0, floori(cx - half - 1.0))
	var x1 := mini(p.w() - 1, ceili(cx + half + 1.0))
	for y in range(int(y0), mini(p.h(), ceili(y0 + depth) + 1)):
		for x in range(x0, x1 + 1):
			var cov := 0.0
			for sy in 4:
				for sx in 4:
					var fx := float(x) + (sx + 0.5) / 4.0
					var fy := float(y) + (sy + 0.5) / 4.0
					var t := (fy - y0) / depth
					if t < 0.0 or t > 1.0:
						continue
					var hw := half if strip else half * (1.0 - t)
					if absf(fx - cx) <= hw:
						cov += 1.0
			if cov > 0.0:
				var old := p.img.get_pixel(x, y)
				p.px(x, y, old.lerp(Color(c, 1.0), cov / 16.0))

