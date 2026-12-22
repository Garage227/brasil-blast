class_name VanityArt
extends RefCounted
## The garage vanity kit on the car (Gun Art Bible v1, "Vanity customisation", 2026-12-06).
## Everything is geometry from the cars' own materials, laid on the body by sampling its mesh
## (GunArt.body_tm / mounts); lettering is vector text. Nothing is painted into the pixel skin.

const C := preload("res://art/car_specs.gd")
const _OPALA := preload("res://art/opala_art.gd")
const PLATE_YELLOW := Color(0.96, 0.80, 0.18)
const BLACK := Color(0.05, 0.05, 0.05)



## Bolt a dressing piece to the car. `panel` is the CarDeform part it sits on ("" = the shell):
## it swings and flies with that part, and every piece soots over when the car burns.
static func _attach(v: BBVehicle, n: Node3D, panel: String) -> void:
	n.add_to_group(CarArt.ATTACH_GROUP)
	n.set_meta("panel", panel)
	v.add_child(n)


## Dress the player's car: call after the car is built (its "Model" child exists).
static func dress(v: BBVehicle, car := "") -> void:
	if car == "":
		car = Game.current_car
	var model := v.get_node_or_null("Model") as MeshInstance3D
	if model == null:
		return
	_skin(v, model, car)
	var mp := GunArt.mounts(v)
	var paint := LoftCar.solid(v.body_color)
	var mascot := Vanity.choice("mascot", car)
	if mascot != "mascot_none":
		var mi := GunArt.node(mascot_mesh(mascot), "Mascot")
		mi.position = _hood_point(mp, 0.12) + Vector3(0, -0.005, 0)
		_attach(v, mi, "bonnet")
	# One node per aero piece, each tagged with the body panel it is bolted to, so it rides that
	# panel when it springs loose and flies off with it (damage polish 2026-12-08).
	match Vanity.choice("aero_front", car):
		"front_queixo":
			var pf := CarParts.MB.new()
			_queixo(pf, mp)
			_attach(v, GunArt.node(pf, "Aero_front"), "bumper_f")
	match Vanity.choice("aero_rear", car):
		"rear_pato":
			var pr := CarParts.MB.new()
			_ducktail(pr, mp, paint)
			_attach(v, GunArt.node(pr, "Aero_rear"), "boot")
		"rear_asa":
			var pw := CarParts.MB.new()
			_wing(pw, mp)
			_attach(v, GunArt.node(pw, "Aero_rear"), "boot")
	match Vanity.choice("aero_hood", car):
		"hood_tomada":
			var ph := CarParts.MB.new()
			_scoop(ph, mp, paint)
			_attach(v, GunArt.node(ph, "Aero_hood"), "bonnet")
	match Vanity.choice("aero_window", car):
		"window_persiana":
			var pl := CarParts.MB.new()
			_louvres(pl, mp)
			_attach(v, GunArt.node(pl, "Aero_window"), "")
	# The mirror charm for the chase view, seen through the glass (the cockpit builds its own).
	var charm := Vanity.choice("charm", car)
	var cm := charm_mesh(charm)
	if cm:
		var ch := MeshInstance3D.new()
		ch.name = "Charm"
		ch.mesh = cm
		ch.position = _mirror_point(mp)
		ch.layers = 2                         # hidden in the cockpit view, like the driver
		_attach(v, ch, "")
	if v.deform:
		v.deform.seat_attachments()


# ---------------------------------------------------------------- plates and decals (geometry)
#
# Daniel 2026-12-07: no low-res pixel work on the vanity kit. Plates and decals are real
# geometry laid on the body skin (sampled from its mesh, 4-9 mm proud), with vector text
# (Label3D, the UI fonts), so edges stay clean at native 3440x1440.

const LIFT := 0.004
const STOCK_PLATES := {"coupe": "VT-1974", "besouro": "BB-1971", "sedan": "GD-2087"}


static func _skin(v: BBVehicle, model: MeshInstance3D, car: String) -> void:
	var body := GunArt.body_tm(v)
	if body.is_empty():
		return
	var spec := CarArt.spec_for(v.model_kind, v.body_color)
	var plate := Vanity.plate_text(car)
	if plate == "":
		plate = str(spec.get("plate", STOCK_PLATES.get(v.model_kind, "")))
	if plate != "":
		_plates(v, model, spec, body, plate)
	var decal := Vanity.choice("decal", car)
	if decal != "decal_none":
		var root := Node3D.new()
		root.name = "Decal"
		v.add_child(root)
		_decal(root, decal, spec, model, body)


## Where a surface is: from `from` along `dir`, the first body hit lifted off the skin.
static func _hit(tm: TriangleMesh, from: Vector3, dir: Vector3, lift := LIFT) -> Array:
	var h := tm.intersect_ray(from, dir)
	if h.is_empty():
		return []
	var n: Vector3 = (h.normal as Vector3).normalized()
	if n.dot(dir) > 0.0:
		n = -n
	return [(h.position as Vector3) + n * lift, n]


## Fill a 2D polygon projected onto the body by `proj` (Vector2 -> [pos, normal] or []).
## Triangles are split until their edges are under 6 cm so the patch hugs curved panels.
static func _fill(mb: CarParts.MB, m: Material, poly: PackedVector2Array, proj: Callable) -> void:
	var idx := Geometry2D.triangulate_polygon(poly)
	for i in range(0, idx.size(), 3):
		_tri(mb, m, poly[idx[i]], poly[idx[i + 1]], poly[idx[i + 2]], proj, 0)


static func _tri(mb: CarParts.MB, m: Material, a: Vector2, b: Vector2, c: Vector2, proj: Callable, depth: int) -> void:
	var la := a.distance_to(b)
	var lb := b.distance_to(c)
	var lc := c.distance_to(a)
	if maxf(la, maxf(lb, lc)) > 0.06 and depth < 6:
		if la >= lb and la >= lc:
			var m0 := (a + b) * 0.5
			_tri(mb, m, a, m0, c, proj, depth + 1)
			_tri(mb, m, m0, b, c, proj, depth + 1)
		elif lb >= lc:
			var m1 := (b + c) * 0.5
			_tri(mb, m, a, b, m1, proj, depth + 1)
			_tri(mb, m, a, m1, c, proj, depth + 1)
		else:
			var m2 := (c + a) * 0.5
			_tri(mb, m, a, b, m2, proj, depth + 1)
			_tri(mb, m, m2, b, c, proj, depth + 1)
		return
	var pa: Array = proj.call(a)
	var pb: Array = proj.call(b)
	var pc: Array = proj.call(c)
	if pa.is_empty() or pb.is_empty() or pc.is_empty():
		return
	mb.tri(m, pa[0], pb[0], pc[0], ((pa[1] as Vector3) + pb[1] + pc[1]).normalized())


static func _rect(x0: float, y0: float, x1: float, y1: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)])


static func _circle(c: Vector2, r: float, n := 40) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in n:
		p.append(c + Vector2(cos(TAU * i / n), sin(TAU * i / n)) * r)
	return p


## Vector text standing on the skin at `at` (facing `normal`), `height` metres tall.
static func _text(parent: Node3D, text: String, at: Vector3, normal: Vector3, height: float, col: Color, font := "head", up := Vector3.UP) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = UIStyle.font(font)
	l.font_size = 128
	l.pixel_size = height / 128.0
	l.modulate = col
	l.outline_size = 0
	l.double_sided = false
	l.shaded = true
	l.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var z := normal.normalized()
	var x := up.cross(z).normalized()
	if x.length() < 0.1:
		x = Vector3.RIGHT
	var y := z.cross(x).normalized()
	l.transform = Transform3D(Basis(x, y, z), at + z * 0.002)
	parent.add_child(l)
	return l


# ---- plates

## Find the painted plate on a page and return its centre (y, model space) and size.
static func _plate_rect(mat: ShaderMaterial, page: String, spec: Dictionary) -> Dictionary:
	var t := mat.get_shader_parameter(page) as Texture2D
	if t == null:
		return {}
	var im := t.get_image()
	if im == null:
		return {}
	if im.is_compressed():
		im.decompress()
	var lo := Vector2i(1 << 20, 1 << 20)
	var hi := Vector2i(-1, -1)
	for y in im.get_height():
		for x in im.get_width():
			var c := im.get_pixel(x, y)
			if absf(c.r - PLATE_YELLOW.r) < 0.03 and absf(c.g - PLATE_YELLOW.g) < 0.03 and absf(c.b - PLATE_YELLOW.b) < 0.04:
				lo = Vector2i(mini(lo.x, x), mini(lo.y, y))
				hi = Vector2i(maxi(hi.x, x), maxi(hi.y, y))
	if hi.x < 0:
		return {}
	var w := float(im.get_width())
	var h := float(im.get_height())
	var th := float(spec.tex_h)
	var hw := float(spec.tex_hw)
	return {"y": (1.0 - (lo.y + hi.y + 1) * 0.5 / h) * th, "w": (hi.x - lo.x + 3) / w * 2.0 * hw, "h": (hi.y - lo.y + 3) / h * th}


## 1969-90 private plate: yellow, black characters, two letters and four digits, the city on
## a strip along the top. Built over the painted plate on both ends.
static func _plates(v: BBVehicle, model: MeshInstance3D, spec: Dictionary, body: Dictionary, reg: String) -> void:
	var mat := model.material_override as ShaderMaterial
	if mat == null:
		return
	var tm: TriangleMesh = body.tm
	var aabb: AABB = body.aabb
	for end in [["front_tex", -1.0], ["back_tex", 1.0]]:
		var sd: float = end[1]
		var n := Vector3(0, 0, sd)
		var pw := 0.40
		var ph := 0.13
		var c := Vector3.ZERO
		if model.has_meta("opala"):
			# The hero Opala: its plate spots under the blade bumpers (look-dev 2026-12-18).
			c = model.transform * (_OPALA.PLATE_REAR if sd > 0.0 else _OPALA.PLATE_FRONT)
		else:
			var r := _plate_rect(mat, end[0], spec)
			if r.is_empty():
				continue
			var y := model.position.y + float(r.y)
			var from := Vector3(0.0, y, (aabb.end.z + 1.0) if sd > 0.0 else (aabb.position.z - 1.0))
			var hit := _hit(tm, from, Vector3(0, 0, -sd), 0.0)
			if hit.is_empty():
				continue
			pw = maxf(float(r.w) * model.scale.x + 0.02, 0.40)
			ph = maxf(float(r.h) + 0.02, 0.13)
			c = (hit[0] as Vector3) + n * 0.012
		_plate(v, reg, c, n, pw, ph)


## One plate, facing n.
static func _plate(v: Node3D, reg: String, c: Vector3, n: Vector3, pw := 0.40, ph := 0.13) -> void:
	var mb := CarParts.MB.new()
	var x := Vector3.RIGHT
	var up := Vector3.UP
	_slab(mb, LoftCar.solid(Color(0.10, 0.10, 0.09)), c - n * 0.004, x, up, n, pw + 0.012, ph + 0.012, 0.008)
	_slab(mb, LoftCar.solid(PLATE_YELLOW.lightened(0.05)), c, x, up, n, pw, ph, 0.006)
	_slab(mb, LoftCar.solid(Color(0.10, 0.10, 0.09)), c + up * (ph * 0.5 - 0.024) + n * 0.0035, x, up, n, pw - 0.02, 0.003, 0.001)   # strip rule
	for sx: float in [-1.0, 1.0]:
		GunArt.tube(mb, LoftCar.solid(Color(0.75, 0.75, 0.72), PixelPaint.CHROME), c + x * sx * (pw * 0.5 - 0.025) + up * (ph * 0.5 - 0.012), c + x * sx * (pw * 0.5 - 0.025) + up * (ph * 0.5 - 0.012) + n * 0.006, 0.006, 0.006, 6)
	var pm := GunArt.node(mb, "Plate")
	v.add_child(pm)
	var ink := Color(0.06, 0.06, 0.06)
	var face := c + n * 0.0035
	_text(pm, reg, face - up * 0.012, n, ph * 0.56, ink, "head")
	_text(pm, "RIO DE JANEIRO", face + up * (ph * 0.5 - 0.013), n, ph * 0.13, ink, "semi")


## The hero Opala's rear plate on a display car (cutscenes: display cars carry no vanity kit).
static func display_plate(car: Node3D, model: Node3D, reg: String) -> void:
	_plate(car, reg, model.transform * _OPALA.PLATE_REAR, Vector3.BACK)


## A thin box centred on `c`, spanned by x and up, `d` deep along n.
static func _slab(mb: CarParts.MB, m: Material, c: Vector3, x: Vector3, up: Vector3, n: Vector3, w: float, h: float, d: float) -> void:
	var b := Basis(x, up, n)
	GunArt.obox(mb, m, c, Vector3(w, h, d), b.get_euler())


# ---- decals

## Side projection for side `sd` (+1 right, -1 left): (z, y) in vehicle space onto the skin.
static func _side_proj(tm: TriangleMesh, aabb: AABB, sd: float, lift: float) -> Callable:
	return func(p: Vector2) -> Array:
		return _hit(tm, Vector3(sd * (aabb.end.x + 1.0), p.y, p.x), Vector3(-sd, 0, 0), lift)


static func _top_proj(tm: TriangleMesh, aabb: AABB, lift: float) -> Callable:
	return func(p: Vector2) -> Array:
		return _hit(tm, Vector3(p.x, aabb.end.y + 1.0, p.y), Vector3.DOWN, lift)


static func _decal(root: Node3D, id: String, spec: Dictionary, model: MeshInstance3D, body: Dictionary) -> void:
	var tm: TriangleMesh = body.tm
	var aabb: AABB = body.aabb
	var g := model.position.y
	var zs := func(z: float) -> float: return model.position.z + z * model.scale.z
	var ax: Vector2 = spec.axles
	var fa: float = zs.call(ax.x)
	var ra: float = zs.call(ax.y)
	var belt := g + LoftCar.prof(spec.belt, (ax.x + ax.y) * 0.5)
	var dz := (fa + ra) * 0.5 - 0.10
	var mb := CarParts.MB.new()
	var white := LoftCar.solid(Color(0.95, 0.94, 0.88))
	var black := LoftCar.solid(Color(0.05, 0.05, 0.05))
	for sd: float in [-1.0, 1.0]:
		var p1 := _side_proj(tm, aabb, sd, LIFT)
		var p2 := _side_proj(tm, aabb, sd, LIFT + 0.002)
		var p3 := _side_proj(tm, aabb, sd, LIFT + 0.004)
		var at := func(z: float, y: float) -> Array: return _hit(tm, Vector3(sd * (aabb.end.x + 1.0), y, z), Vector3(-sd, 0, 0), LIFT + 0.006)
		match id:
			"decal_suingue":
				var c := Vector2(ra - 0.55, belt - 0.12)
				_fill(mb, white, _rect(c.x - 0.20, c.y - 0.06, c.x + 0.20, c.y + 0.06), p1)
				_fill(mb, LoftCar.solid(Color(0.85, 0.15, 0.10)), _rect(c.x - 0.20, c.y - 0.06, c.x + 0.20, c.y - 0.045), p2)
				var h: Array = at.call(c.x, c.y + 0.005)
				if not h.is_empty():
					_text(root, "RÁDIO SUINGUE", h[0], h[1], 0.06, Color(0.85, 0.15, 0.10), "head")
			"decal_labaredas":
				var z0 := float(aabb.position.z) + 0.12
				var z1 := fa + 0.85
				var yc := (g + 0.42 + belt - 0.03) * 0.5
				var hh := (belt - 0.03 - (g + 0.42)) * 0.5
				for layer in 3:
					var k: float = [1.0, 0.72, 0.45][layer]
					var col: Color = [Color(0.80, 0.12, 0.05), Color(1.0, 0.50, 0.08), Color(1.0, 0.85, 0.20)][layer]
					_fill(mb, LoftCar.solid(col), _flame(z0, z1, yc, hh * k, layer), [p1, p2, p3][layer])
			"decal_71":
				var c := Vector2(dz, belt - 0.27)
				_fill(mb, black, _circle(c, 0.17), p1)
				_fill(mb, white, _circle(c, 0.15), p2)
				var h: Array = at.call(c.x, c.y)
				if not h.is_empty():
					_text(root, "71", (h[0] as Vector3) - Vector3.UP * 0.01, h[1], 0.22, Color(0.05, 0.05, 0.05), "display")
			"decal_tri":
				var c := Vector2(dz, belt - 0.24)
				_fill(mb, LoftCar.solid(Color(0.95, 0.80, 0.10)), _rect(c.x - 0.36, c.y - 0.085, c.x + 0.36, c.y + 0.085), p1)
				_fill(mb, LoftCar.solid(Color(0.10, 0.50, 0.22)), _rect(c.x - 0.35, c.y - 0.075, c.x + 0.35, c.y + 0.075), p2)
				var h: Array = at.call(c.x, c.y)
				if not h.is_empty():
					_text(root, "TRI 70", (h[0] as Vector3) - Vector3.UP * 0.008, h[1], 0.13, Color(0.98, 0.85, 0.12), "display")
			"decal_oficina":
				var c := Vector2(dz, belt - 0.20)
				var h1: Array = at.call(c.x, c.y)
				var h2: Array = at.call(c.x, c.y - 0.13)
				if not h1.is_empty():
					_text(root, "Oficina", h1[0], h1[1], 0.17, Color(0.96, 0.92, 0.78), "paper")
				if not h2.is_empty():
					_text(root, "DO DITO · CAJU", h2[0], h2[1], 0.065, Color(0.96, 0.92, 0.78), "head")
				_fill(mb, LoftCar.solid(Color(0.96, 0.92, 0.78)), _rect(c.x - 0.30, c.y - 0.085, c.x + 0.30, c.y - 0.077), p1)
	if id == "decal_xadrez":
		var pt := _top_proj(tm, aabb, LIFT)
		var pt2 := _top_proj(tm, aabb, LIFT + 0.002)
		var sq := 0.055
		var z0 := float(aabb.position.z) + 0.06
		var z1 := float(aabb.end.z) - 0.06
		for sx: float in [-1.0, 1.0]:
			var x0 := sx * 0.16
			var x1 := sx * 0.16 + sx * sq * 3.0
			_fill(mb, white, _rect(minf(x0, x1), z0, maxf(x0, x1), z1), pt)
			var nz := int((z1 - z0) / sq)
			for i in nz:
				for j in 3:
					if (i + j) % 2 == 0:
						var xa := minf(x0, x1) + j * sq
						_fill(mb, black, _rect(xa, z0 + i * sq, xa + sq, z0 + (i + 1) * sq), pt2)
	root.add_child(GunArt.node(mb, "DecalMesh"))


## Flame licks in (z, y): a smooth outline with tongues reaching toward the tail.
static func _flame(z0: float, z1: float, yc: float, hh: float, layer: int) -> PackedVector2Array:
	var top := PackedVector2Array()
	var bot := PackedVector2Array()
	var n := 64
	var tongues := 5.0
	for i in n + 1:
		var t := float(i) / n
		var z := lerpf(z0, z1, t)
		var env := sin(minf(t * 3.0, 1.0) * PI * 0.5) * (1.0 - 0.15 * t)
		var lick := 0.55 + 0.45 * absf(sin(t * tongues * PI + layer * 0.35))
		var reach := hh * env * lick
		top.append(Vector2(z, yc + reach))
		bot.append(Vector2(z, yc - reach * 0.75))
	var poly := PackedVector2Array()
	poly.append_array(top)
	bot.reverse()
	poly.append_array(bot)
	return poly


# ---------------------------------------------------------------- placement helpers

## A point on the hood centre line, `back` metres behind the nose.
static func _hood_point(mp: Dictionary, back: float) -> Vector3:
	var z := float(mp.nose_z) + back
	var y := float(mp.hood.y)
	for s in mp.get("hood_profile", []):
		if (s as Vector2).x >= z:
			y = (s as Vector2).y
			break
	return Vector3(0.0, y, z)


## Under the rear-view mirror: just behind the windscreen header, a hand below the roof.
static func _mirror_point(mp: Dictionary) -> Vector3:
	var prof: Array = mp.get("top_profile", [])
	var roof_y := float(mp.roof.y)
	var hz := float(mp.windscreen_z)
	for s in prof:
		if (s as Vector2).y > roof_y - 0.05:
			hz = (s as Vector2).x
			break
	return Vector3(-0.02, roof_y - 0.16, hz + 0.16)


## The deck (boot lid) just ahead of the tail.
static func _deck_point(mp: Dictionary, ahead: float) -> Vector3:
	var z := float(mp.tail_z) - ahead
	var y := float(mp.rear.y) + 0.4
	var best := INF
	for s in mp.get("top_profile", []):
		var d := absf((s as Vector2).x - z)
		if d < best:
			best = d
			y = (s as Vector2).y
	return Vector3(0.0, y, z)


# ---------------------------------------------------------------- aero

static func _queixo(mb: CarParts.MB, mp: Dictionary) -> void:
	var hw := float(mp.hw) * 0.92
	var y := float(mp.ground) + 0.01
	var z := float(mp.nose_z) + 0.10
	GunArt.obox(mb, LoftCar.solid(Color(0.06, 0.06, 0.06)), Vector3(0, y, z), Vector3(hw * 2.0, 0.035, 0.26), Vector3(-0.12, 0, 0))
	for sx: float in [-1.0, 1.0]:
		GunArt.box(mb, LoftCar.solid(Color(0.06, 0.06, 0.06)), Vector3(sx * hw, y + 0.04, z + 0.02), Vector3(0.02, 0.10, 0.24))


static func _ducktail(mb: CarParts.MB, mp: Dictionary, paint: Material) -> void:
	var p := _deck_point(mp, 0.10)
	var hw := float(mp.hw) * 0.86
	# A wedge rising toward the tail: front edge flush, back edge 9 cm up.
	var a := Vector3(-hw, p.y, p.z - 0.22)
	var b := Vector3(hw, p.y, p.z - 0.22)
	var c := Vector3(hw, p.y + 0.09, p.z + 0.06)
	var d := Vector3(-hw, p.y + 0.09, p.z + 0.06)
	mb.quad(paint, a, b, c, d, Vector3(0, 1, -0.5))
	mb.quad(paint, d, c, Vector3(hw, p.y - 0.02, p.z + 0.07), Vector3(-hw, p.y - 0.02, p.z + 0.07), Vector3(0, 0, 1))
	for sx: float in [-1.0, 1.0]:
		mb.tri(paint, Vector3(sx * hw, p.y, p.z - 0.22), Vector3(sx * hw, p.y + 0.09, p.z + 0.06), Vector3(sx * hw, p.y - 0.02, p.z + 0.07), Vector3(sx, 0, 0))


static func _wing(mb: CarParts.MB, mp: Dictionary) -> void:
	var p := _deck_point(mp, 0.28)
	var blk := LoftCar.solid(Color(0.06, 0.06, 0.06))
	var hw := float(mp.hw) * 0.82
	for sx: float in [-0.55, 0.55]:
		GunArt.obox(mb, blk, Vector3(sx, p.y + 0.12, p.z + 0.03), Vector3(0.03, 0.26, 0.10), Vector3(-0.25, 0, 0))
	GunArt.obox(mb, blk, Vector3(0, p.y + 0.25, p.z + 0.08), Vector3(hw * 2.0, 0.025, 0.28), Vector3(0.10, 0, 0))
	for sx: float in [-1.0, 1.0]:
		GunArt.box(mb, blk, Vector3(sx * hw, p.y + 0.25, p.z + 0.08), Vector3(0.02, 0.12, 0.32))


static func _scoop(mb: CarParts.MB, mp: Dictionary, paint: Material) -> void:
	var p := _hood_point(mp, (float(mp.windscreen_z) - float(mp.nose_z)) * 0.80)
	var w := 0.26
	var blk := LoftCar.solid(Color(0.03, 0.03, 0.03))
	# Low box with a raked top and a black mouth facing forward.
	var f := p.z - 0.24
	var bk := p.z + 0.16
	var h := 0.085
	mb.quad(paint, Vector3(-w, p.y + h, f), Vector3(w, p.y + h, f), Vector3(w, p.y + 0.01, bk), Vector3(-w, p.y + 0.01, bk), Vector3(0, 1, 0.3))
	for sx: float in [-1.0, 1.0]:
		mb.quad(paint, Vector3(sx * w, p.y - 0.01, f), Vector3(sx * w, p.y + h, f), Vector3(sx * w, p.y + 0.01, bk), Vector3(sx * w, p.y - 0.01, bk), Vector3(sx, 0, 0))
	mb.quad(blk, Vector3(-w + 0.02, p.y, f + 0.01), Vector3(w - 0.02, p.y, f + 0.01), Vector3(w - 0.02, p.y + h - 0.015, f + 0.01), Vector3(-w + 0.02, p.y + h - 0.015, f + 0.01), Vector3(0, 0, -1))
	GunArt.box(mb, LoftCar.solid(Color(0.80, 0.80, 0.78), PixelPaint.CHROME), Vector3(0, p.y + h * 0.5, f - 0.005), Vector3(w * 2.0, 0.012, 0.012))


## Rear-window louvres: black slats laid on the slope between the roof and the deck.
static func _louvres(mb: CarParts.MB, mp: Dictionary) -> void:
	var prof: Array = mp.get("top_profile", [])
	if prof.size() < 4:
		return
	var roof_y := float(mp.roof.y)
	var start := -INF
	var stop := INF
	for s in prof:
		var q := s as Vector2
		if q.x > float(mp.roof.z) and q.y < roof_y - 0.04 and start == -INF:
			start = q.x
		if start != -INF and q.y < roof_y - 0.34 and stop == INF:
			stop = q.x
	if start == -INF or stop == INF or stop - start < 0.25:
		return
	var blk := LoftCar.solid(Color(0.06, 0.06, 0.06))
	var hw := 0.56
	var n := 7
	var y_at := func(z: float) -> float:
		var best := INF
		var y := roof_y
		for s in prof:
			var d := absf((s as Vector2).x - z)
			if d < best:
				best = d
				y = (s as Vector2).y
		return y
	for i in n:
		var z := lerpf(start + 0.04, stop - 0.04, float(i) / (n - 1))
		var y: float = y_at.call(z)
		GunArt.obox(mb, blk, Vector3(0, y + 0.035, z), Vector3(hw * 2.0, 0.012, 0.07), Vector3(0.45, 0, 0))
	for sx: float in [-1.0, 1.0]:
		var a := Vector3(sx * hw, float(y_at.call(start)) + 0.03, start)
		var b := Vector3(sx * hw, float(y_at.call(stop)) + 0.03, stop)
		GunArt.tube(mb, blk, a, b, 0.012, 0.012, 4)


# ---------------------------------------------------------------- mascots (chrome, ~12 cm)

static func mascot_mesh(id: String) -> ArrayMesh:
	var mb := CarParts.MB.new()
	var cr := LoftCar.solid(Color(0.82, 0.82, 0.80), PixelPaint.CHROME)
	var dk := LoftCar.solid(Color(0.05, 0.05, 0.05))
	GunArt.tube(mb, cr, Vector3(0, 0, 0), Vector3(0, 0.02, 0), 0.03, 0.022, 8)     # chrome foot
	match id:
		"mascot_estrela":
			GunArt.tube(mb, cr, Vector3(0, 0.02, 0), Vector3(0, 0.06, 0), 0.006, 0.006, 6)
			_star(mb, cr, Vector3(0, 0.105, 0), 0.05, 0.016)
		"mascot_arara":
			GunArt.tube(mb, cr, Vector3(0, 0.02, 0.01), Vector3(0, 0.07, -0.02), 0.022, 0.016, 6)     # body
			GunArt.tube(mb, cr, Vector3(0, 0.07, -0.02), Vector3(0, 0.095, -0.04), 0.016, 0.014, 6)   # head
			GunArt.tube(mb, dk, Vector3(0, 0.09, -0.052), Vector3(0, 0.075, -0.07), 0.008, 0.002, 5)  # beak
			for sx: float in [-1.0, 1.0]:
				GunArt.obox(mb, cr, Vector3(sx * 0.03, 0.06, 0.02), Vector3(0.05, 0.006, 0.07), Vector3(0.3, 0, sx * 0.5))
			GunArt.obox(mb, cr, Vector3(0, 0.035, 0.06), Vector3(0.014, 0.006, 0.09), Vector3(0.35, 0, 0))   # tail
		"mascot_sereia":
			GunArt.obox(mb, cr, Vector3(0, 0.025, 0.0), Vector3(0.05, 0.012, 0.07), Vector3(0, 0, 0))         # wave
			GunArt.tube(mb, cr, Vector3(0, 0.03, 0.03), Vector3(0, 0.07, -0.005), 0.012, 0.018, 6)            # tail
			GunArt.obox(mb, cr, Vector3(0, 0.03, 0.05), Vector3(0.04, 0.005, 0.02), Vector3(0, 0, 0))         # fluke
			GunArt.tube(mb, cr, Vector3(0, 0.07, -0.005), Vector3(0, 0.10, -0.02), 0.018, 0.014, 6)           # torso
			GunArt.tube(mb, cr, Vector3(0, 0.10, -0.02), Vector3(0, 0.12, -0.03), 0.013, 0.010, 6)            # head
			GunArt.obox(mb, cr, Vector3(0, 0.11, -0.005), Vector3(0.012, 0.03, 0.03), Vector3(0.4, 0, 0))     # hair
			for sx: float in [-1.0, 1.0]:
				GunArt.tube(mb, cr, Vector3(sx * 0.014, 0.097, -0.02), Vector3(sx * 0.02, 0.125, -0.06), 0.005, 0.004, 4)   # arms forward
		"mascot_galo":
			GunArt.tube(mb, cr, Vector3(0, 0.02, 0), Vector3(0, 0.03, 0), 0.006, 0.006, 4)
			GunArt.tube(mb, cr, Vector3(0, 0.05, 0.02), Vector3(0, 0.06, -0.03), 0.024, 0.016, 6)              # body
			GunArt.tube(mb, cr, Vector3(0, 0.06, -0.03), Vector3(0, 0.095, -0.045), 0.012, 0.012, 6)           # neck/head
			GunArt.obox(mb, LoftCar.solid(Color(0.75, 0.08, 0.05)), Vector3(0, 0.107, -0.045), Vector3(0.006, 0.016, 0.025), Vector3(0, 0, 0))   # comb
			GunArt.tube(mb, dk, Vector3(0, 0.093, -0.056), Vector3(0, 0.09, -0.068), 0.005, 0.001, 4)
			for k in 3:
				GunArt.obox(mb, cr, Vector3(0, 0.08 + k * 0.01, 0.05), Vector3(0.006, 0.006, 0.06), Vector3(-0.6 - k * 0.3, 0, 0))   # tail plumes
			for sx: float in [-1.0, 1.0]:
				GunArt.tube(mb, cr, Vector3(sx * 0.01, 0.035, 0.0), Vector3(sx * 0.01, 0.02, 0.0), 0.004, 0.004, 4)
		"mascot_foguete":
			GunArt.tube(mb, cr, Vector3(0, 0.02, 0.02), Vector3(0, 0.10, -0.03), 0.016, 0.016, 8)
			GunArt.tube(mb, cr, Vector3(0, 0.10, -0.03), Vector3(0, 0.135, -0.05), 0.016, 0.001, 8)
			GunArt.tube(mb, LoftCar.solid(Color(1.0, 0.55, 0.12), PixelPaint.LAMP), Vector3(0, 0.02, 0.02), Vector3(0, 0.005, 0.03), 0.012, 0.004, 6)
			for k in 3:
				var a := TAU * k / 3.0
				GunArt.obox(mb, cr, Vector3(cos(a) * 0.02, 0.035, 0.012 + sin(a) * 0.02), Vector3(0.004, 0.03, 0.02), Vector3(0.5, a, 0))
		"mascot_caveira":
			GunArt.tube(mb, cr, Vector3(0, 0.02, 0), Vector3(0, 0.03, 0), 0.008, 0.008, 4)
			GunArt.tube(mb, cr, Vector3(0, 0.03, 0), Vector3(0, 0.09, 0), 0.032, 0.03, 8)     # cranium
			GunArt.box(mb, cr, Vector3(0, 0.035, -0.012), Vector3(0.036, 0.02, 0.03))        # jaw
			for sx: float in [-1.0, 1.0]:
				GunArt.box(mb, dk, Vector3(sx * 0.012, 0.062, -0.029), Vector3(0.016, 0.014, 0.006))   # eyes
			GunArt.box(mb, dk, Vector3(0, 0.048, -0.029), Vector3(0.006, 0.008, 0.006))
			for k in 4:
				GunArt.box(mb, dk, Vector3(-0.009 + k * 0.006, 0.033, -0.0275), Vector3(0.002, 0.012, 0.003))
	return mb.commit()


static func _star(mb: CarParts.MB, m: Material, c: Vector3, r: float, depth: float) -> void:
	var pts: Array[Vector3] = []
	for i in 10:
		var a := PI * 0.5 + TAU * i / 10.0
		var rr := r if i % 2 == 0 else r * 0.42
		pts.append(c + Vector3(cos(a) * rr, sin(a) * rr, 0))
	for i in 10:
		var a := pts[i]
		var b := pts[(i + 1) % 10]
		var f := Vector3(0, 0, -depth * 0.5)
		mb.tri(m, c + f * 1.6, a + f, b + f, Vector3(0, 0, -1))
		mb.tri(m, c - f * 1.6, a - f, b - f, Vector3(0, 0, 1))
		mb.quad(m, a + f, b + f, b - f, a - f, ((a + b) * 0.5 - c).normalized())


# ---------------------------------------------------------------- mirror charms (hang from origin)

static func charm_mesh(id: String) -> ArrayMesh:
	var mb := CarParts.MB.new()
	var cord := LoftCar.solid(Color(0.75, 0.10, 0.06))
	var chain := LoftCar.solid(Color(0.70, 0.62, 0.40), PixelPaint.CHROME)
	match id:
		"charm_figa":
			GunArt.box(mb, cord, Vector3(0, -0.03, 0), Vector3(0.003, 0.06, 0.003))
			GunArt.box(mb, LoftCar.solid(Color(0.45, 0.06, 0.04)), Vector3(0, -0.07, 0), Vector3(0.016, 0.022, 0.014))
			GunArt.box(mb, LoftCar.solid(Color(0.45, 0.06, 0.04)), Vector3(0.003, -0.055, 0.004), Vector3(0.008, 0.009, 0.008))
			GunArt.box(mb, LoftCar.solid(Color(0.85, 0.68, 0.25)), Vector3(0, -0.059, 0), Vector3(0.018, 0.004, 0.016))
		"charm_bonfim":
			var cols := [Color(0.85, 0.10, 0.08), Color(0.10, 0.45, 0.80), Color(0.95, 0.80, 0.10), Color(0.15, 0.60, 0.25), Color(0.95, 0.95, 0.92)]
			for i in cols.size():
				GunArt.obox(mb, LoftCar.solid(cols[i]), Vector3(-0.012 + i * 0.006, -0.06, 0), Vector3(0.004, 0.12, 0.0015), Vector3(0, 0, -0.12 + i * 0.06))
			GunArt.box(mb, LoftCar.solid(Color(0.9, 0.9, 0.85)), Vector3(0, -0.004, 0), Vector3(0.03, 0.008, 0.008))
		"charm_pimenta":
			GunArt.box(mb, cord, Vector3(0, -0.02, 0), Vector3(0.003, 0.04, 0.003))
			GunArt.tube(mb, LoftCar.solid(Color(0.20, 0.45, 0.12)), Vector3(0, -0.04, 0), Vector3(0, -0.05, 0), 0.005, 0.008, 5)
			GunArt.tube(mb, LoftCar.solid(Color(0.80, 0.06, 0.04)), Vector3(0, -0.05, 0), Vector3(0.006, -0.10, 0.004), 0.01, 0.002, 6)
		"charm_dados":
			GunArt.box(mb, cord, Vector3(0, -0.015, 0), Vector3(0.003, 0.03, 0.003))
			for sx: float in [-1.0, 1.0]:
				var c := Vector3(sx * 0.022, -0.05, 0)
				GunArt.obox(mb, LoftCar.solid(Color(0.94, 0.93, 0.90)), c, Vector3(0.036, 0.036, 0.036), Vector3(0.2 * sx, 0.4, 0.1))
				GunArt.box(mb, LoftCar.solid(Color(0.05, 0.05, 0.05)), c + Vector3(0, 0, -0.019), Vector3(0.007, 0.007, 0.002))
				GunArt.box(mb, LoftCar.solid(Color(0.05, 0.05, 0.05)), c + Vector3(0.009 * sx, 0.009, -0.019), Vector3(0.006, 0.006, 0.002))
		"charm_chuteira":
			GunArt.box(mb, LoftCar.solid(Color(0.92, 0.92, 0.88)), Vector3(0, -0.02, 0), Vector3(0.002, 0.04, 0.002))
			GunArt.box(mb, LoftCar.solid(Color(0.06, 0.06, 0.06)), Vector3(0, -0.055, 0.004), Vector3(0.02, 0.022, 0.05))   # boot
			GunArt.box(mb, LoftCar.solid(Color(0.06, 0.06, 0.06)), Vector3(0, -0.045, 0.018), Vector3(0.02, 0.03, 0.02))    # ankle
			GunArt.box(mb, LoftCar.solid(Color(0.92, 0.92, 0.88)), Vector3(0, -0.044, -0.004), Vector3(0.021, 0.004, 0.02))  # laces
			for k in 3:
				GunArt.box(mb, LoftCar.solid(Color(0.75, 0.75, 0.72), PixelPaint.CHROME), Vector3(0, -0.068, -0.014 + k * 0.014), Vector3(0.014, 0.004, 0.004))
		"charm_coelho":
			GunArt.box(mb, chain, Vector3(0, -0.02, 0), Vector3(0.002, 0.04, 0.002))
			GunArt.tube(mb, chain, Vector3(0, -0.04, 0), Vector3(0, -0.046, 0), 0.008, 0.008, 6)
			GunArt.tube(mb, LoftCar.solid(Color(0.93, 0.91, 0.86)), Vector3(0, -0.046, 0), Vector3(0, -0.10, 0.004), 0.012, 0.007, 6)
		"charm_medalha":
			GunArt.box(mb, chain, Vector3(0, -0.025, 0), Vector3(0.002, 0.05, 0.002))
			GunArt.tube(mb, LoftCar.solid(Color(0.80, 0.62, 0.22), PixelPaint.CHROME), Vector3(0, -0.068, -0.002), Vector3(0, -0.068, 0.002), 0.018, 0.018, 10)
			GunArt.tube(mb, LoftCar.solid(Color(0.55, 0.40, 0.12), PixelPaint.CHROME), Vector3(0, -0.068, -0.0028), Vector3(0, -0.068, -0.002), 0.011, 0.011, 8)
		"charm_terco":
			var bead := LoftCar.solid(Color(0.36, 0.22, 0.12))
			for i in 12:
				var a := TAU * i / 12.0
				GunArt.box(mb, bead, Vector3(sin(a) * 0.022, -0.03 - (1.0 - cos(a)) * 0.022, 0), Vector3(0.006, 0.006, 0.006))
			GunArt.box(mb, bead, Vector3(0, -0.09, 0), Vector3(0.004, 0.03, 0.004))
			GunArt.box(mb, bead, Vector3(0, -0.084, 0), Vector3(0.016, 0.004, 0.004))
		_:
			return null
	return mb.commit()
