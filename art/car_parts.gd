class_name CarParts
extends RefCounted
## LOOK-DEV (car geometry pass, 2026-12-06): real geometry where texture used to stand in.
## Wheels are a tyre (sidewall bulge, shoulder, tread blocks) plus a rim with real holes, a lip,
## lug nuts and a dark drum behind; front ends get a grille box with chrome surround and bars,
## and lamps as bezel + lens meshes. Faceted on purpose: few sides, hard edges, Bloco look.

static var detail := true   ## look-dev switch: CarArt uses these parts when on
static var round_sides := 10   ## sides on round lamps; the smooth look-dev (2026-12-17) uses 24


# ---------------------------------------------------------------- mesh builder

## Collects flat-shaded triangles per material; each triangle is wound to face `out`.
class MB:
	var surf := {}   # material -> SurfaceTool

	func tri(m: Material, a: Vector3, b: Vector3, c: Vector3, out: Vector3) -> void:
		var n := (c - a).cross(b - a)
		if n.dot(out) < 0.0:
			var t := b
			b = c
			c = t
			n = -n
		if n.length_squared() < 1e-14:
			return
		if not surf.has(m):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			surf[m] = st
		var s: SurfaceTool = surf[m]
		s.set_normal(n.normalized())
		for v in [a, b, c]:
			s.add_vertex(v)

	## A triangle with its own corner normals (smooth tubes, look-dev 2026-12-17).
	func tri_n(m: Material, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3) -> void:
		var n := (c - a).cross(b - a)
		if n.dot(na + nb + nc) < 0.0:
			var t := b
			b = c
			c = t
			var tn := nb
			nb = nc
			nc = tn
		if n.length_squared() < 1e-14:
			return
		if not surf.has(m):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			surf[m] = st
		var s: SurfaceTool = surf[m]
		for vn in [[a, na], [b, nb], [c, nc]]:
			s.set_normal((vn[1] as Vector3).normalized())
			s.add_vertex(vn[0])

	func quad(m: Material, a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3) -> void:
		tri(m, a, b, c, out)
		tri(m, a, c, d, out)

	func commit() -> ArrayMesh:
		var mesh := ArrayMesh.new()
		for m in surf:
			var st: SurfaceTool = surf[m]
			st.commit(mesh)
			mesh.surface_set_material(mesh.get_surface_count() - 1, m)
		return mesh


## Point on a wheel at axial offset x, radius r, angle a (axis = x).
static func _p(x: float, r: float, a: float) -> Vector3:
	return Vector3(x, cos(a) * r, sin(a) * r)


static func _radial(a: float) -> Vector3:
	return Vector3(0.0, cos(a), sin(a))


# ---------------------------------------------------------------- wheels

static func wheel(spec: Dictionary, radius: float) -> ArrayMesh:
	var w := float(spec.get("wheel_w", 0.21))
	var style := str(spec.get("rim", "hubcap"))
	var rim_col: Color = spec.get("rim_col", Color(0.3, 0.3, 0.3))
	var mb := MB.new()
	_tyre(mb, radius, w)
	for sd in [-1.0, 1.0]:
		_rim(mb, radius, w, sd, style, rim_col)
	return mb.commit()


static func _tyre(mb: MB, r: float, w: float) -> void:
	var rubber := LoftCar.solid(Color(0.075, 0.075, 0.075))
	var wall := LoftCar.solid(Color(0.10, 0.10, 0.10))
	var n := 36      # 20 sides with 12 mm blocks made a saw-toothed silhouette inside the arch at 3440x1440
	var hw := w * 0.5
	var bd := 0.004  # tread block step
	# Half profile from the bead out to the crown centre: (axial x, radius).
	var side := [Vector2(hw - 0.01, r * 0.64), Vector2(hw + 0.008, r * 0.80), Vector2(hw, r * 0.93), Vector2(hw - 0.03, r)]
	for i in n:
		var a0 := TAU * float(i) / float(n)
		var a1 := TAU * float(i + 1) / float(n)
		var am := (a0 + a1) * 0.5
		var block := 0.0 if i % 2 == 0 else -bd        # alternate tread blocks
		for sd in [-1.0, 1.0]:
			for k in side.size() - 1:
				var p: Vector2 = side[k]
				var q: Vector2 = side[k + 1]
				var rq := q.y + (block if k == side.size() - 2 else 0.0)
				var out: Vector3 = Vector3(sd, 0, 0) if k < 1 else _radial(am) + Vector3(sd * 0.6, 0, 0)
				mb.quad(wall if k < 2 else rubber, _p(sd * p.x, p.y, a0), _p(sd * p.x, p.y, a1), _p(sd * q.x, rq, a1), _p(sd * q.x, rq, a0), out)
		# Crown: two tread ribs either side of a centre groove.
		var rc := r + block
		var g := 0.022
		mb.quad(rubber, _p(-(hw - 0.03), rc, a0), _p(-(hw - 0.03), rc, a1), _p(-g, rc, a1), _p(-g, rc, a0), _radial(am))
		mb.quad(rubber, _p(g, rc, a0), _p(g, rc, a1), _p(hw - 0.03, rc, a1), _p(hw - 0.03, rc, a0), _radial(am))
		for sd in [-1.0, 1.0]:      # groove walls and floor
			mb.quad(rubber, _p(sd * g, rc, a0), _p(sd * g, rc, a1), _p(sd * g, rc - 0.018, a1), _p(sd * g, rc - 0.018, a0), Vector3(-sd, 0, 0))
		mb.quad(rubber, _p(-g, rc - 0.018, a0), _p(-g, rc - 0.018, a1), _p(g, rc - 0.018, a1), _p(g, rc - 0.018, a0), _radial(am))
		# Block ends (the step between a high and a low block).
		if i % 2 == 1:
			for ae in [a0, a1]:
				var t := Vector3(0, -sin(ae), cos(ae)) * (1.0 if ae == a1 else -1.0)
				mb.quad(rubber, _p(-(hw - 0.03), r, ae), _p(hw - 0.03, r, ae), _p(hw - 0.03, r - bd, ae), _p(-(hw - 0.03), r - bd, ae), t)


## One rim face on side `sd` (+1 = +x). Holes are real: the drum shows through them.
static func _rim(mb: MB, r: float, w: float, sd: float, style: String, rim_col: Color) -> void:
	var chrome := LoftCar.solid(Color(0.78, 0.78, 0.76), PixelPaint.CHROME)
	var face_m := LoftCar.solid(rim_col, PixelPaint.CHROME) if style == "mag" else (chrome if style == "hubcap" else LoftCar.solid(rim_col))
	var dark := LoftCar.solid(Color(0.03, 0.03, 0.03))
	var drum := LoftCar.solid(Color(0.16, 0.15, 0.14))
	var hw := w * 0.5
	var xl := sd * (hw - 0.012)          # lip, nearly flush with the tyre wall
	var xf := sd * (hw - 0.04)           # face, dished in
	var xd := sd * (hw - 0.10)           # drum behind the holes
	var r_l := r * 0.66
	var r_f := r * 0.60
	var r_h1 := r * 0.52
	var r_h0 := r * 0.26
	var r_c := r * 0.17
	var nsp := 5 if style == "mag" else (6 if style == "steel" else 9)
	var per := 6 if style == "mag" else 4
	var m := nsp * per
	var o := Vector3(sd, 0, 0)
	for i in m:
		var a0 := TAU * float(i) / float(m)
		var a1 := TAU * float(i + 1) / float(m)
		var am := (a0 + a1) * 0.5
		# Lip: a chrome ring, outer wall and the slope down to the face.
		mb.quad(chrome, _p(xl, r * 0.64, a0), _p(xl, r * 0.64, a1), _p(xl, r_l, a1), _p(xl, r_l, a0), o)
		mb.quad(chrome, _p(xl, r_l, a0), _p(xl, r_l, a1), _p(xf, r_f, a1), _p(xf, r_f, a0), o + _radial(am) * 0.3)
		mb.quad(chrome, _p(xl, r * 0.64, a0), _p(xl, r * 0.64, a1), _p(xf, r_f, a1), _p(xf, r_f, a0), o - _radial(am))
		# Drum disc behind everything.
		mb.tri(drum, Vector3(xd, 0, 0), _p(xd, r_f, a0), _p(xd, r_f, a1), o)
		# Outer face band and the hub band are always solid.
		var hole := false
		var k := i % per
		match style:
			"mag":
				hole = k >= 1 and k <= 3          # 5 big slots
			"steel":
				hole = k >= 1 and k <= 2          # 6 round-ish holes
			_:
				hole = false
		var xs := xf + sd * (0.006 if style == "hubcap" else 0.0)
		mb.quad(face_m, _p(xf, r_h1, a0), _p(xf, r_h1, a1), _p(xf, r_f, a1), _p(xf, r_f, a0), o)
		mb.quad(face_m, _p(xs, r_c, a0), _p(xs, r_c, a1), _p(xf, r_h0, a1), _p(xf, r_h0, a0), o)
		if hole:
			# Hole walls down to the drum: outer arc, inner arc, and the spoke sides.
			mb.quad(dark, _p(xf, r_h1, a0), _p(xf, r_h1, a1), _p(xd, r_h1, a1), _p(xd, r_h1, a0), -_radial(am))
			mb.quad(dark, _p(xf, r_h0, a0), _p(xf, r_h0, a1), _p(xd, r_h0, a1), _p(xd, r_h0, a0), _radial(am))
			if style == "mag" and k == 1 or style == "steel" and k == 1:
				mb.quad(face_m, _p(xf, r_h0, a0), _p(xf, r_h1, a0), _p(xd, r_h1, a0), _p(xd, r_h0, a0), Vector3(0, -sin(a0), cos(a0)))
			if style == "mag" and k == 3 or style == "steel" and k == 2:
				mb.quad(face_m, _p(xf, r_h0, a1), _p(xf, r_h1, a1), _p(xd, r_h1, a1), _p(xd, r_h0, a1), -Vector3(0, -sin(a1), cos(a1)))
		else:
			# Spoke: raised a little for a mag, ribs for the hubcap.
			# Hubcap ribs (2026-12-07): no 4 mm rib walls (sub-pixel slivers read as dashed lines at
			# native res); alternate two chrome tones on flat segments instead.
			var lift := sd * (0.012 if style == "mag" else 0.0)
			var seg_m := face_m
			if style == "hubcap" and k % 2 == 1:
				seg_m = LoftCar.solid(Color(0.62, 0.62, 0.60), PixelPaint.CHROME)
			mb.quad(seg_m, _p(xf + lift, r_h0, a0), _p(xf + lift, r_h0, a1), _p(xf + lift, r_h1, a1), _p(xf + lift, r_h1, a0), o)
			if lift != 0.0:
				mb.quad(face_m, _p(xf, r_h1, a0), _p(xf, r_h1, a1), _p(xf + lift, r_h1, a1), _p(xf + lift, r_h1, a0), _radial(am))
				mb.quad(face_m, _p(xf, r_h0, a0), _p(xf, r_h0, a1), _p(xf + lift, r_h0, a1), _p(xf + lift, r_h0, a0), -_radial(am))
				var prevk := (k - 1 + per) % per
				var nextk := (k + 1) % per
				var hole_prev := (style == "mag" and prevk >= 1 and prevk <= 3)
				var hole_next := (style == "mag" and nextk >= 1 and nextk <= 3)
				if hole_prev:
					mb.quad(face_m, _p(xf, r_h0, a0), _p(xf, r_h1, a0), _p(xf + lift, r_h1, a0), _p(xf + lift, r_h0, a0), -Vector3(0, -sin(a0), cos(a0)))
				if hole_next:
					mb.quad(face_m, _p(xf, r_h0, a1), _p(xf, r_h1, a1), _p(xf + lift, r_h1, a1), _p(xf + lift, r_h0, a1), Vector3(0, -sin(a1), cos(a1)))
	# Centre cap: a short faceted dome, and lug nuts round it.
	var cap_n := 8
	var xc := xf + sd * 0.03
	for i in cap_n:
		var a0 := TAU * float(i) / float(cap_n)
		var a1 := TAU * float(i + 1) / float(cap_n)
		mb.quad(chrome, _p(xf, r_c, a0), _p(xf, r_c, a1), _p(xc, r_c * 0.75, a1), _p(xc, r_c * 0.75, a0), _radial((a0 + a1) * 0.5) + o * 0.5)
		mb.tri(chrome, Vector3(xc + sd * 0.006, 0, 0), _p(xc, r_c * 0.75, a0), _p(xc, r_c * 0.75, a1), o)
	if style != "hubcap":
		for i in nsp:
			var a := TAU * (float(i) + 0.5) / float(nsp)
			_box(mb, chrome, _p(xf + sd * 0.008, r * 0.215, a), Vector3(0.016, 0.018, 0.018), sd)


static func _box(mb: MB, m: Material, c: Vector3, s: Vector3, _sd := 1.0) -> void:
	var h := s * 0.5
	for ax in 3:
		for sg in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[ax] = sg
			var u := Vector3.ZERO
			var t := Vector3.ZERO
			u[(ax + 1) % 3] = 1.0
			t[(ax + 2) % 3] = 1.0
			var p0: Vector3 = c + Vector3(n.x * h.x, n.y * h.y, n.z * h.z)
			var du := Vector3(u.x * h.x, u.y * h.y, u.z * h.z)
			var dt := Vector3(t.x * h.x, t.y * h.y, t.z * h.z)
			mb.quad(m, p0 - du - dt, p0 + du - dt, p0 + du + dt, p0 - du + dt, n)


# ---------------------------------------------------------------- lamps and grilles

## A round lamp facing -z (nose) or +z (tail): chrome bezel ring with depth, a recessed
## reflector cup and a faceted domed lens. `c` is the lens centre on the body face.
static func lamp(mb: MB, c: Vector3, r: float, lens_col: Color, facing := -1.0, sides := 10) -> void:
	sides = maxi(sides, round_sides)
	var chrome := LoftCar.solid(Color(0.82, 0.82, 0.80), PixelPaint.CHROME)
	var cup := LoftCar.solid(Color(0.55, 0.55, 0.52), PixelPaint.CHROME)
	var lens := LoftCar.solid(lens_col, PixelPaint.LAMP)
	var f := Vector3(0, 0, facing)
	var zo := c.z + facing * 0.035                 # bezel front
	var zi := c.z + facing * 0.012                 # lens rim, recessed in the bezel
	var zd := c.z + facing * 0.03                  # lens dome tip
	var rb := r * 1.22
	for i in sides:
		var a0 := TAU * float(i) / float(sides) + PI / float(sides)
		var a1 := TAU * float(i + 1) / float(sides) + PI / float(sides)
		var e0 := Vector3(cos(a0), sin(a0), 0)
		var e1 := Vector3(cos(a1), sin(a1), 0)
		var em := (e0 + e1).normalized()
		var p := func(rr: float, z: float, e: Vector3) -> Vector3: return Vector3(c.x + e.x * rr, c.y + e.y * rr, z)
		mb.quad(chrome, p.call(rb, c.z, e0), p.call(rb, c.z, e1), p.call(rb, zo, e1), p.call(rb, zo, e0), em)         # bezel outer wall
		mb.quad(chrome, p.call(rb, zo, e0), p.call(rb, zo, e1), p.call(r, zo, e1), p.call(r, zo, e0), f)                 # bezel front ring
		mb.quad(cup, p.call(r, zo, e0), p.call(r, zo, e1), p.call(r * 0.96, zi, e1), p.call(r * 0.96, zi, e0), -em)    # inner wall
		mb.quad(lens, p.call(r * 0.96, zi, e0), p.call(r * 0.96, zi, e1), p.call(r * 0.55, zd, e1), p.call(r * 0.55, zd, e0), f + em * 0.6)
		mb.tri(lens, Vector3(c.x, c.y, zd + facing * 0.006), p.call(r * 0.55, zd, e0), p.call(r * 0.55, zd, e1), f)


## Look-dev v4 nose (Daniel 2026-12-18: "more aero ... Dodge Charger or Firebird"; he picked
## "charger" 2026-12-18 12:19 UTC, then rejected it on seeing it: "a black radiator exposed").
## "opala" (default) is built from his Opala SS reference photos: grille with thin chrome bars
## between round lamps in square recesses, tall amber corner pods, chrome blade bumper. "" = the v4
## raked base, "charger" = near-upright full-width grille with hidden lamps, "beak" = raked
## pointed prow, body-colour chin, split grille and single lamps. Shapes only, no names or badges.
static var nose_style := "opala"


## Nose shaping that the Blender body was built with (same numbers as its extra json).
static func nose_spec() -> Dictionary:
	match nose_style:
		"opala":
			return {"nose_rake": [0.06, 0.46, 0.30], "tail_lamps": "round"}
		"charger":
			return {"nose_rake": [0.10, 0.44, 0.30]}
		"beak":
			return {"nose_rake": [0.50, 0.42, 0.45], "nose_prow": [0.16, 0.60]}
	return {"nose_rake": [0.40, 0.46, 0.40]}


## Lean a nose part back like the Blender body (look-dev nose_rake [shear, pivot y, length]),
## and pull its corners back for a beak (nose_prow [pull-back, length], build_car.prow_nose).
static func rake(mesh: ArrayMesh, zn: float, r: Array, prow: Array = []) -> ArrayMesh:
	var out := ArrayMesh.new()
	for si in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(si)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for i in vs.size():
			var v := vs[i]
			var w := clampf(1.0 - (v.z - zn) / float(r[2]), 0.0, 1.0)
			w = w * w * (3.0 - 2.0 * w)
			if v.y > float(r[1]):
				v.z += float(r[0]) * (v.y - float(r[1])) * w
			if prow.size() == 2:
				var wp := clampf(1.0 - (v.z - zn) / float(prow[1]), 0.0, 1.0)
				wp = wp * wp * (3.0 - 2.0 * wp)
				v.z += float(prow[0]) * minf(1.0, pow(v.x / 0.9, 2.0)) * wp
			vs[i] = v
		arr[Mesh.ARRAY_VERTEX] = vs
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.surface_set_material(si, mesh.surface_get_material(si))
	return out


## Axis-aligned box, all six faces.
static func box(mb: MB, m: Material, c: Vector3, s: Vector3) -> void:
	_box(mb, m, c, s)


## Hero front: recessed black grille box with a chrome surround, horizontal bars, centre
## badge, quad lamps and amber parking lamps. Values in body space (nose at spec.z.x).
static func hero_front(root: Node3D, spec: Dictionary) -> void:
	if CarSpecs.geo_trim and nose_style != "":
		_nose_v4(root, spec)
		return
	var mb := MB.new()
	var chrome := LoftCar.solid(Color(0.80, 0.80, 0.78), PixelPaint.CHROME)
	var black := LoftCar.solid(Color(0.02, 0.02, 0.02))
	var gold := LoftCar.solid(Color(0.9, 0.72, 0.2), PixelPaint.CHROME)
	var amber := LoftCar.solid(Color(1.0, 0.55, 0.1), PixelPaint.LAMP)
	var zn: float = float(spec.z.x)              # nose face
	var y0 := 0.50
	var y1 := 0.72
	var x1 := 0.80
	var zf := zn - 0.05                          # grille box front plane
	# Look-dev (Blender body, geo_trim): the grille and lamps sit IN an opening in the nose
	# (I'76 sets them into the body), inside the nose's own width.
	var ld := CarSpecs.geo_trim
	var k := 0.8 if ld else 1.0
	if ld:
		x1 = 0.69
		zf = zn + 0.005
		y0 = 0.48
		y1 = 0.70
	# Black grille box set into the nose, its floor and walls visible through the bars.
	box(mb, black, Vector3(0, (y0 + y1) * 0.5, zf + 0.03), Vector3(x1 * 2.0, y1 - y0, 0.04))
	# Chrome surround: top, bottom and end frames standing proud of the box.
	box(mb, chrome, Vector3(0, y1 + 0.012, zf + 0.005), Vector3(x1 * 2.0 + 0.04, 0.024, 0.05))
	box(mb, chrome, Vector3(0, y0 - 0.010, zf + 0.005), Vector3(x1 * 2.0 + 0.04, 0.02, 0.05))
	for sx in [-1.0, 1.0]:
		box(mb, chrome, Vector3(sx * (x1 + 0.01), (y0 + y1) * 0.5, zf + 0.005), Vector3(0.024, y1 - y0 + 0.04, 0.05))
		# Divider between the lamps and the centre grille.
		box(mb, chrome, Vector3(sx * 0.335 * (0.866 if ld else 1.0), (y0 + y1) * 0.5, zf + 0.012), Vector3(0.018, y1 - y0, 0.035))
	# Centre grille: four horizontal bars and a few vertical slats behind them.
	for y in [0.685, 0.640, 0.595, 0.550]:
		box(mb, chrome, Vector3(0, y - (0.02 if ld else 0.0), zf + 0.018), Vector3(0.65 * k, 0.014, 0.02))
	for x in [-0.24, -0.12, 0.0, 0.12, 0.24]:
		box(mb, LoftCar.solid(Color(0.10, 0.10, 0.10)), Vector3(x * k, (y0 + y1) * 0.5, zf + 0.03), Vector3(0.012, y1 - y0 - 0.02, 0.03))
	# Badge.
	var by := 0.60 if ld else 0.62
	box(mb, gold, Vector3(0, by, zf - 0.002), Vector3(0.09, 0.06, 0.02))
	box(mb, LoftCar.solid(Color(0.8, 0.1, 0.05)), Vector3(0, by, zf - 0.013), Vector3(0.04, 0.022, 0.004))
	# Quad lamps.
	for x in ([-0.59, -0.40, 0.40, 0.59] if ld else [-0.70, -0.47, 0.47, 0.70]):
		lamp(mb, Vector3(x, 0.592 if ld else 0.612, zf + 0.012), 0.068 if ld else 0.072, Color(1.0, 0.95, 0.78), -1.0, 10)
	# Parking lamps under the bumper.
	for sx in [-1.0, 1.0]:
		box(mb, chrome, Vector3(sx * 0.62, 0.325, zn - 0.015), Vector3(0.16, 0.06, 0.03))
		box(mb, amber, Vector3(sx * 0.62, 0.325, zn - 0.03), Vector3(0.14, 0.045, 0.012))
	var mi := MeshInstance3D.new()
	mi.name = "Front"
	mi.mesh = mb.commit()
	if ld and spec.has("nose_rake"):
		mi.mesh = rake(mi.mesh as ArrayMesh, zn, spec.nose_rake)
	root.add_child(mi)


## The two v4 look-dev noses (nose_style). Everything sits in the Blender body's nose opening
## (nose_open in tools/blender/hero_extra_<style>.json) and is raked and prowed with the body.
static func _nose_v4(root: Node3D, spec: Dictionary) -> void:
	var mb := MB.new()
	var chrome := LoftCar.solid(Color(0.80, 0.80, 0.78), PixelPaint.CHROME)
	var black := LoftCar.solid(Color(0.02, 0.02, 0.02))
	var dark := LoftCar.solid(Color(0.12, 0.12, 0.12), PixelPaint.CHROME)
	var paint := LoftCar.solid(spec.paint)
	var amber := LoftCar.solid(Color(1.0, 0.55, 0.1), PixelPaint.LAMP)
	var gold := LoftCar.solid(Color(0.9, 0.72, 0.2), PixelPaint.CHROME)
	var zn: float = float(spec.z.x)
	var zf := zn + 0.005
	if nose_style == "opala":
		# Measured off Daniel's straight-on Opala SS photo (body 1.76 m wide, scaled to ours) with
		# the 1976 standard coupe (his favourite) for the grille: centre out, a 1.0 m chrome-framed
		# grille of bright bars on black with a heavier middle bar, two small round driving lamps
		# and a centre badge; a chrome divider; the round lamp (r 9 cm) in a square chrome bezel
		# with a black recess; a 7 cm amber pod split in two right at the corner. Chrome rails tie
		# the whole fascia together.
		var y0 := 0.475
		var y1 := 0.728
		var yc := (y0 + y1) * 0.5
		var hh := y1 - y0
		var xo := 0.808
		box(mb, black, Vector3(0, yc, zf + 0.045), Vector3(xo * 2.0, hh, 0.05))
		box(mb, chrome, Vector3(0, y1 + 0.007, zf + 0.004), Vector3(xo * 2.0 + 0.012, 0.014, 0.04))
		box(mb, chrome, Vector3(0, y0 - 0.006, zf + 0.004), Vector3(xo * 2.0 + 0.012, 0.012, 0.04))
		var gx := 0.50
		var bar := LoftCar.solid(Color(0.52, 0.52, 0.50), PixelPaint.CHROME)
		# 7 bars, 13 mm: at 9-14 m in game (3440x1440) 11 hair-thin bars shimmered into moire.
		var n := 7
		for i in n:
			var y := y0 + 0.024 + (hh - 0.048) * float(i) / float(n - 1)
			box(mb, bar if i != 3 else chrome, Vector3(0, y, zf + 0.018), Vector3(gx * 2.0 - 0.01, 0.013 if i != 3 else 0.02, 0.012))
		for x in [-0.36, -0.12, 0.12, 0.36]:
			box(mb, LoftCar.solid(Color(0.10, 0.10, 0.10)), Vector3(x, yc, zf + 0.026), Vector3(0.008, hh - 0.02, 0.012))
		for sx in [-1.0, 1.0]:
			lamp(mb, Vector3(sx * 0.25, yc, zf + 0.036), 0.05, Color(0.92, 0.92, 0.86), -1.0, 12)
		box(mb, chrome, Vector3(0, yc, zf + 0.006), Vector3(0.10, 0.036, 0.016))
		box(mb, LoftCar.solid(Color(0.75, 0.08, 0.05)), Vector3(0, yc, zf - 0.003), Vector3(0.08, 0.022, 0.004))
		for sx in [-1.0, 1.0]:
			box(mb, chrome, Vector3(sx * gx, yc, zf + 0.004), Vector3(0.018, hh + 0.012, 0.04))
			# Lamp bezel: a chrome square frame around a black recess, lamp set 3 cm in.
			var lx: float = sx * 0.612
			for e in [[0.0, 0.098, 0.205, 0.014], [0.0, -0.098, 0.205, 0.014]]:
				box(mb, chrome, Vector3(lx, yc + float(e[1]), zf + 0.006), Vector3(float(e[2]), float(e[3]), 0.03))
			box(mb, chrome, Vector3(sx * 0.716, yc, zf + 0.004), Vector3(0.014, hh + 0.012, 0.04))
			lamp(mb, Vector3(lx, yc, zf + 0.05), 0.088, Color(1.0, 0.95, 0.80), -1.0, 16)
			# Amber pod: two lenses stacked, chrome edged, flush with the face.
			var px: float = sx * 0.763
			box(mb, chrome, Vector3(px, yc, zf + 0.004), Vector3(0.082, hh - 0.01, 0.03))
			box(mb, amber, Vector3(px, y1 - 0.062, zf - 0.013), Vector3(0.066, 0.10, 0.008))
			box(mb, amber, Vector3(px, y0 + 0.056, zf - 0.013), Vector3(0.066, 0.088, 0.008))
			# Black rubber overriders on the blade bumper (1976 standard coupe).
			box(mb, black, Vector3(sx * 0.36, 0.385, zn - 0.075), Vector3(0.055, 0.17, 0.05))
	elif nose_style == "charger":
		# One full-width grille mouth with a thin chrome loop; the lamps hide behind the bars
		# (dark discs set 5 cm deeper), a fine horizontal bar stack and a small centre badge.
		var x1 := 0.72
		var y0 := 0.455
		var y1 := 0.735
		box(mb, black, Vector3(0, (y0 + y1) * 0.5, zf + 0.04), Vector3(x1 * 2.0, y1 - y0, 0.05))
		box(mb, chrome, Vector3(0, y1 + 0.008, zf + 0.004), Vector3(x1 * 2.0 + 0.02, 0.014, 0.04))
		box(mb, chrome, Vector3(0, y0 - 0.006, zf + 0.004), Vector3(x1 * 2.0 + 0.02, 0.012, 0.04))
		for sx in [-1.0, 1.0]:
			box(mb, chrome, Vector3(sx * (x1 + 0.004), (y0 + y1) * 0.5, zf + 0.004), Vector3(0.014, y1 - y0 + 0.026, 0.04))
			for lx in [0.42, 0.59]:
				lamp(mb, Vector3(sx * lx, 0.595, zf + 0.06), 0.065, Color(0.20, 0.20, 0.19), -1.0, 10)
		var n := 9
		for i in n:
			var y := y0 + 0.018 + (y1 - y0 - 0.036) * float(i) / float(n - 1)
			box(mb, dark, Vector3(0, y, zf + 0.016), Vector3(x1 * 2.0 - 0.02, 0.010, 0.016))
		for i in 25:
			var x := -x1 + 0.03 + (x1 * 2.0 - 0.06) * float(i) / 24.0
			box(mb, black, Vector3(x, (y0 + y1) * 0.5, zf + 0.03), Vector3(0.008, y1 - y0 - 0.01, 0.02))
		box(mb, chrome, Vector3(0, (y0 + y1) * 0.5, zf + 0.008), Vector3(0.016, y1 - y0, 0.03))
		box(mb, gold, Vector3(0, 0.595, zf - 0.004), Vector3(0.08, 0.05, 0.02))
		# Parking lamps in the blade bumper's ends.
		for sx in [-1.0, 1.0]:
			box(mb, amber, Vector3(sx * 0.60, 0.40, zn - 0.035), Vector3(0.12, 0.03, 0.012))
	else:
		# Beak: a body-colour prow down the middle and a bridge across the top, a split grille
		# either side of the prow (fine mesh), one big lamp in a chrome cup at each corner, amber
		# parking lamps under the lamps.
		var y0 := 0.345
		var y1 := 0.635
		var x1 := 0.71
		box(mb, black, Vector3(0, (y0 + y1) * 0.5, zf + 0.04), Vector3(x1 * 2.0, y1 - y0, 0.05))
		box(mb, paint, Vector3(0, (y0 + y1) * 0.5, zf + 0.004), Vector3(0.20, y1 - y0, 0.03))
		box(mb, paint, Vector3(0, 0.595, zf + 0.004), Vector3(0.86, 0.08, 0.03))
		for sx in [-1.0, 1.0]:
			box(mb, paint, Vector3(sx * 0.445, (y0 + y1) * 0.5, zf + 0.004), Vector3(0.03, y1 - y0, 0.03))
			# Grille half: chrome lip, then a crossed mesh set 1.5 cm in.
			var gx: float = sx * 0.265
			box(mb, chrome, Vector3(gx, 0.555, zf + 0.002), Vector3(0.33, 0.008, 0.02))
			box(mb, chrome, Vector3(gx, 0.355, zf + 0.002), Vector3(0.33, 0.008, 0.02))
			for i in 6:
				box(mb, dark, Vector3(gx, 0.375 + 0.032 * float(i), zf + 0.02), Vector3(0.32, 0.007, 0.01))
			for i in 9:
				box(mb, dark, Vector3(sx * (0.11 + 0.038 * float(i)), 0.455, zf + 0.024), Vector3(0.007, 0.19, 0.01))
			# Lamp cup and lamp, parking lamp below.
			lamp(mb, Vector3(sx * 0.585, 0.530, zf + 0.03), 0.080, Color(1.0, 0.95, 0.78), -1.0, 12)
			box(mb, amber, Vector3(sx * 0.585, 0.385, zf + 0.01), Vector3(0.16, 0.04, 0.012))
		box(mb, gold, Vector3(0, 0.595, zf - 0.006), Vector3(0.07, 0.045, 0.012))
	var mi := MeshInstance3D.new()
	mi.name = "Front"
	mi.mesh = mb.commit()
	mi.mesh = rake(mi.mesh as ArrayMesh, zn, spec.nose_rake, spec.get("nose_prow", []))
	root.add_child(mi)


# ---------------------------------------------------------------- generic ends (fleet specs)

## Texture column (0..63 on the 64 px end pages) to body-space x.
## Record a tailpipe's open end (model space; pipes point down +z, out the back) so the nitro flame
## and backfire pops come out of the pipes the car really has (nitro v2, 2026-12-10).
## CarArt carries the list onto every copy as meta "exhaust_tips".
static func exhaust_tip(root: Node3D, tip: Vector3) -> void:
	var tips: PackedVector3Array = root.get_meta("exhaust_tips", PackedVector3Array())
	for o in tips:
		if Vector2(o.x - tip.x, o.z - tip.z).length() < 0.09:
			return
	tips.append(tip)
	root.set_meta("exhaust_tips", tips)


static func _px(spec: Dictionary, px: float) -> float:
	var tw: float = spec.get("tex_hw", 0.95)
	return ((px + 0.5) / 64.0 * 2.0 - 1.0) * tw


## Geometric front and back from the same fields the painter reads: grille kind/x/y, head
## lamps, indicators, tail kind/x/y. The painted page stays underneath as the base colour.
static func ends(root: Node3D, spec: Dictionary) -> void:
	var mb := MB.new()
	var chrome := LoftCar.solid(Color(0.80, 0.80, 0.78), PixelPaint.CHROME)
	var black := LoftCar.solid(Color(0.02, 0.02, 0.02))
	var slat := LoftCar.solid(Color(0.10, 0.10, 0.10))
	var amber := LoftCar.solid(Color(1.0, 0.55, 0.1), PixelPaint.LAMP)
	var red := LoftCar.solid(Color(0.78, 0.06, 0.04), PixelPaint.LAMP)
	var paint_m := LoftCar.solid(spec.get("upper", spec.paint))
	var zn: float = float(spec.z.x)
	var zb: float = float(spec.z.y)
	var nose_top := LoftCar.prof(spec.top, zn) + 0.02
	# ---- front
	var g := str(spec.get("grille", "bars"))
	var gy: Vector2 = spec.get("grille_y", Vector2(0.52, 0.74))
	var gx: Vector2i = spec.get("grille_x", Vector2i(4, 59))
	var x0 := _px(spec, gx.x)
	var x1 := _px(spec, gx.y)
	var y0 := gy.x
	var y1 := minf(gy.y, nose_top)
	var zf := zn - 0.045
	var cx := (x0 + x1) * 0.5
	var wx := x1 - x0
	match g:
		"bars", "slats", "egg":
			box(mb, black, Vector3(cx, (y0 + y1) * 0.5, zn - 0.008), Vector3(wx, y1 - y0, 0.016))
			box(mb, chrome, Vector3(cx, y1 + 0.01, zf + 0.005), Vector3(wx + 0.04, 0.02, 0.045))
			box(mb, chrome, Vector3(cx, y0 - 0.01, zf + 0.005), Vector3(wx + 0.04, 0.02, 0.045))
			for sx in [x0 - 0.01, x1 + 0.01]:
				box(mb, chrome, Vector3(sx, (y0 + y1) * 0.5, zf + 0.005), Vector3(0.02, y1 - y0 + 0.04, 0.045))
			if g == "bars":
				# Like the hero: proud horizontal bars over dark vertical slats set back in the box.
				for i in 4:
					box(mb, chrome, Vector3(cx, lerpf(y0 + 0.035, y1 - 0.035, float(i) / 3.0), zf + 0.018), Vector3(wx - 0.06, 0.016, 0.024))
				var nv := maxi(4, int(wx / 0.10))
				for i in nv + 1:
					box(mb, slat, Vector3(lerpf(x0 + 0.04, x1 - 0.04, float(i) / nv), (y0 + y1) * 0.5, zf + 0.032), Vector3(0.012, y1 - y0 - 0.02, 0.03))
			elif g == "slats":
				var n := int((y1 - y0) / 0.035)
				for i in n:
					box(mb, paint_m if i % 2 == 0 else slat, Vector3(cx, y0 + 0.02 + float(i) * 0.035, zf + 0.02), Vector3(wx - 0.02, 0.012, 0.022))
			else:   # egg crate
				for i in 3:
					box(mb, chrome, Vector3(cx, lerpf(y0 + 0.05, y1 - 0.05, float(i) / 2.0), zf + 0.02), Vector3(wx - 0.02, 0.01, 0.02))
				for i in 9:
					box(mb, chrome, Vector3(lerpf(x0 + 0.06, x1 - 0.06, float(i) / 8.0), (y0 + y1) * 0.5, zf + 0.02), Vector3(0.01, y1 - y0 - 0.02, 0.02))
		"truck":
			# Chrome surround standing proud, a black box behind, vertical chrome bars and a centre
			# rail with the badge: the hero's grille grammar in an upright shape.
			box(mb, black, Vector3(cx, (y0 + y1) * 0.5, zn - 0.008), Vector3(wx, y1 - y0, 0.016))
			box(mb, chrome, Vector3(cx, y1 + 0.012, zf + 0.002), Vector3(wx + 0.05, 0.026, 0.055))
			box(mb, chrome, Vector3(cx, y0 - 0.012, zf + 0.002), Vector3(wx + 0.05, 0.026, 0.055))
			for sx in [x0 - 0.012, x1 + 0.012]:
				box(mb, chrome, Vector3(sx, (y0 + y1) * 0.5, zf + 0.002), Vector3(0.026, y1 - y0 + 0.05, 0.055))
			var nb := maxi(5, int(wx / 0.07))
			for i in nb + 1:
				box(mb, chrome, Vector3(lerpf(x0 + 0.03, x1 - 0.03, float(i) / nb), (y0 + y1) * 0.5, zf + 0.02), Vector3(0.02, y1 - y0 - 0.01, 0.025))
			box(mb, chrome, Vector3(cx, (y0 + y1) * 0.5, zf + 0.008), Vector3(wx, 0.022, 0.03))
		"emblem":
			for i in 3:
				box(mb, slat, Vector3(0, y0 + 0.02 + float(i) * 0.04, zn - 0.006), Vector3(1.0, 0.018, 0.02))
			lamp(mb, Vector3(0, y1, zn + 0.004), 0.07, Color(0.75, 0.75, 0.72), -1.0, 10)
	var hy := float(spec.get("head_y", 0.63))
	var hr := float(spec.get("head_r", 3.0)) / 64.0 * 2.0 * float(spec.get("tex_hw", 0.95)) * 0.95
	for hx in spec.get("head_x", [8.5, 16.5, 47.5, 55.5]):
		# Lens set into the nose face, bezel standing proud of it (2026-12-17: at zf + 0.012 the whole
		# lamp hung 3.3 cm in front of the body on the sedan family).
		lamp(mb, Vector3(_px(spec, float(hx)), hy, zn + 0.004), hr, Color(1.0, 0.95, 0.78), -1.0, 10)
	if spec.has("badge") and g != "none":
		box(mb, LoftCar.solid(spec.badge, PixelPaint.CHROME), Vector3(0, hy + 0.005, zf - 0.004), Vector3(0.08, 0.055, 0.02))
	var iy := float(spec.get("ind_y", 0.33))
	for ix in spec.get("ind_x", [7, 56]):
		var x := _px(spec, float(ix))
		box(mb, chrome, Vector3(x, iy, zn - 0.012), Vector3(0.13, 0.05, 0.03))
		box(mb, amber, Vector3(x, iy, zn - 0.028), Vector3(0.11, 0.036, 0.01))
	# ---- back
	var ty: Vector2 = spec.get("tail_y", Vector2(0.56, 0.72))
	var tm := (ty.x + ty.y) * 0.5
	var zt := zb + 0.012
	match str(spec.get("tail", "rect")):
		"rect":
			for tx in spec.get("tail_x", [9, 54]):
				var x := _px(spec, float(tx))
				box(mb, chrome, Vector3(x, tm, zt), Vector3(0.36, ty.y - ty.x, 0.03))
				box(mb, red, Vector3(x, tm + 0.02, zt + 0.018), Vector3(0.31, (ty.y - ty.x) * 0.55, 0.012))
				box(mb, amber, Vector3(x, ty.x + 0.03, zt + 0.018), Vector3(0.31, 0.03, 0.012))
		"band":
			box(mb, black, Vector3(0, tm, zt), Vector3(_px(spec, 59) * 2.0, ty.y - ty.x, 0.025))
			for tx in [10, 22, 41, 53]:
				box(mb, red, Vector3(_px(spec, float(tx)), tm, zt + 0.016), Vector3(0.30, (ty.y - ty.x) * 0.7, 0.012))
		"round":
			for tx in spec.get("tail_x", [8.5, 55.5]):
				lamp(mb, Vector3(_px(spec, float(tx)), tm, zb - 0.004), 0.10, Color(0.78, 0.06, 0.04), 1.0, 10)
		"tall":
			for tx in spec.get("tail_x", [3, 60]):
				var x := _px(spec, float(tx))
				box(mb, chrome, Vector3(x, tm, zt), Vector3(0.14, ty.y - ty.x + 0.03, 0.03))
				box(mb, red, Vector3(x, tm + 0.03, zt + 0.018), Vector3(0.11, ty.y - ty.x - 0.08, 0.012))
				box(mb, amber, Vector3(x, ty.x + 0.03, zt + 0.018), Vector3(0.11, 0.04, 0.012))
	# ---- plates: a proud plate box wearing the body's own paint, so the painted plate (same
	# position on the end pages) lands on it exactly; a chrome lamp hood over the rear one.
	if spec.has("plate") and root is MeshInstance3D:
		var skin_m: Material = (root as MeshInstance3D).material_override
		var py := float(spec.get("plate_y", 0.31))
		var tpx := PixelPaint.text_width(str(spec.plate)) if PixelPaint.plate_px <= 0 else PixelPaint.plate_px - 4
		var pw := (float(tpx) + 6.0) / 64.0 * 2.0 * float(spec.get("tex_hw", 0.95))
		var ph := 9.5 / float(spec.get("tex_rows", 64)) * float(spec.tex_h) * float(spec.get("tex_rows", 64)) / 64.0
		ph = clampf(ph, 0.11, 0.17)
		if skin_m:
			box(mb, skin_m, Vector3(0, py, zn - 0.013), Vector3(pw, ph, 0.03))
			box(mb, skin_m, Vector3(0, py, zb + 0.013), Vector3(pw, ph, 0.03))
		box(mb, chrome, Vector3(0, py + ph * 0.5 + 0.02, zb + 0.03), Vector3(pw * 0.5, 0.03, 0.05))
	# ---- rear engine hatch (bus, van): framed louvre panel with handles
	if spec.has("rear_hatch"):
		var rh: Vector3 = spec.rear_hatch            # half width, y0, y1
		var dark := LoftCar.solid((spec.get("paint") as Color).darkened(0.55))
		var zh := zb + 0.012
		box(mb, black, Vector3(0, rh.z, zh), Vector3(rh.x * 2.0 + 0.04, 0.025, 0.02))
		box(mb, black, Vector3(0, rh.y, zh), Vector3(rh.x * 2.0 + 0.04, 0.025, 0.02))
		for sx: float in [-1.0, 1.0]:
			box(mb, black, Vector3(sx * rh.x, (rh.y + rh.z) * 0.5, zh), Vector3(0.025, rh.z - rh.y, 0.02))
		var nl := int((rh.z - rh.y - 0.12) / 0.045)
		for i in nl:
			var y := rh.z - 0.08 - float(i) * 0.045
			box(mb, dark, Vector3(0, y, zh + 0.004), Vector3(rh.x * 1.3, 0.022, 0.03))
		for sx: float in [-1.0, 1.0]:
			box(mb, chrome, Vector3(sx * rh.x * 0.75, rh.y + 0.06, zh + 0.006), Vector3(0.10, 0.025, 0.035))
	var mi := MeshInstance3D.new()
	mi.name = "Ends"
	mi.mesh = mb.commit()
	root.add_child(mi)
	# ---- exhaust: a chrome tailpipe under the right rear
	var ex := LoftCar.part(root, LoftCar.cylinder_x(0.035, 0.28, 10), chrome,
		Vector3(_px(spec, 46.0), float(spec.clear) + 0.02, zb - 0.06), Vector3(0, PI * 0.5, 0))
	ex.name = "Exhaust"
	exhaust_tip(root, Vector3(_px(spec, 46.0), float(spec.clear) + 0.02, zb + 0.08))


## Hero tail: four lamps in chrome bezels on a black panel, fuel filler.
static func hero_back(root: Node3D, spec: Dictionary) -> void:
	var mb := MB.new()
	var chrome := LoftCar.solid(Color(0.80, 0.80, 0.78), PixelPaint.CHROME)
	var black := LoftCar.solid(Color(0.02, 0.02, 0.02))
	var red := LoftCar.solid(Color(0.78, 0.06, 0.04), PixelPaint.LAMP)
	var zt: float = float(spec.z.y) + 0.012
	var ld := CarSpecs.geo_trim                  # look-dev: lamp panel set into the tail opening
	if ld and spec.get("tail_lamps", "") == "round":
		# Opala SS photos: two round lamps each side, chrome rimmed, straight in the flat body-
		# colour tail panel; a round chrome filler cap in the middle.
		var zr: float = float(spec.z.y)
		for x in [-0.67, -0.50, 0.50, 0.67]:
			lamp(mb, Vector3(x, 0.635, zr - 0.026), 0.066, Color(0.80, 0.06, 0.04), 1.0, 16)
		lamp(mb, Vector3(0, 0.635, zr - 0.026), 0.036, Color(0.75, 0.75, 0.72), 1.0, 14)
		var mr := MeshInstance3D.new()
		mr.name = "Back"
		mr.mesh = mb.commit()
		root.add_child(mr)
		return
	if ld:
		zt = float(spec.z.y) - 0.04
	box(mb, black, Vector3(0, 0.64, zt), Vector3(1.46 if ld else 1.72, 0.20, 0.02))
	for i in 4:
		var x := _px(spec, float([9, 21, 42, 54][i]))
		if ld:
			x = [-0.56, -0.23, 0.23, 0.56][i]
		box(mb, chrome, Vector3(x, 0.64, zt + 0.012), Vector3(0.33, 0.15, 0.03))
		box(mb, red, Vector3(x, 0.64, zt + 0.03), Vector3(0.29, 0.11, 0.012))
		box(mb, LoftCar.solid(Color(0.5, 0.03, 0.02), PixelPaint.LAMP), Vector3(x, 0.64, zt + 0.037), Vector3(0.29, 0.012, 0.004))
	var mi := MeshInstance3D.new()
	mi.name = "Back"
	mi.mesh = mb.commit()
	root.add_child(mi)


# ---------------------------------------------------------------- load beds (2026-12-06)

static func _sq(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3) -> void:
	for t in [[a, b, c], [a, c, d]]:
		var p0: Vector3 = t[0]
		var p1: Vector3 = t[1]
		var p2: Vector3 = t[2]
		var n := (p2 - p0).cross(p1 - p0)
		if n.length_squared() < 1e-14:
			continue
		if n.dot(out) < 0.0:
			var k := p1
			p1 = p2
			p2 = k
		st.set_normal(out.normalized())
		st.add_vertex(p0)
		st.set_normal(out.normalized())
		st.add_vertex(p1)
		st.set_normal(out.normalized())
		st.add_vertex(p2)


## Hollow load bed added to the body mesh, so it wears the body's own paint: the car shader
## projects the side, top and back pages by position, so the doors' trim, the planks, the plate
## and the tail lamps land where the painter put them. "tub" = pickup box (side walls with a
## real arch cut, inner walls, floor, bulkhead, tailgate); "deck" = truck flatbed slab on the
## chassis, open underneath, with a rear valance that carries the plate and lamps.
static func bed_shell(st: SurfaceTool, spec: Dictionary) -> void:
	var bs: Dictionary = spec.bed_shell
	var z0: float = bs.z0
	var z1: float = bs.z1
	var f: float = bs.floor
	var top: float = bs.top
	var clear: float = spec.clear
	if bs.kind == "deck":
		var hw: float = bs.hw
		var lo := f
		var c := [Vector3(-hw, lo, z0), Vector3(hw, lo, z0), Vector3(hw, top, z0), Vector3(-hw, top, z0),
			Vector3(-hw, lo, z1), Vector3(hw, lo, z1), Vector3(hw, top, z1), Vector3(-hw, top, z1)]
		_sq(st, c[3], c[2], c[6], c[7], Vector3.UP)
		_sq(st, c[0], c[1], c[5], c[4], Vector3.DOWN)
		_sq(st, c[1], c[2], c[6], c[5], Vector3.RIGHT)
		_sq(st, c[0], c[3], c[7], c[4], Vector3.LEFT)
		_sq(st, c[0], c[1], c[2], c[3], Vector3.FORWARD)
		_sq(st, c[4], c[5], c[6], c[7], Vector3.BACK)
		# Rear valance under the deck: plate and lamps (back page), a box 6 cm deep.
		var vy: float = bs.valance_y
		var vw: float = bs.valance_hw
		var zb := z1 - 0.06
		_sq(st, Vector3(-vw, vy, z1), Vector3(vw, vy, z1), Vector3(vw, lo, z1), Vector3(-vw, lo, z1), Vector3.BACK)
		_sq(st, Vector3(-vw, vy, zb), Vector3(vw, vy, zb), Vector3(vw, vy, z1), Vector3(-vw, vy, z1), Vector3.DOWN)
		_sq(st, Vector3(-vw, vy, zb), Vector3(vw, vy, zb), Vector3(vw, lo, zb), Vector3(-vw, lo, zb), Vector3.FORWARD)
		for s: float in [-1.0, 1.0]:
			_sq(st, Vector3(s * vw, vy, zb), Vector3(s * vw, vy, z1), Vector3(s * vw, lo, z1), Vector3(s * vw, lo, zb), Vector3(s, 0, 0))
		return
	var t: float = bs.t
	var zs: Array[float] = [z0]
	for z in LoftCar.ring_zs(spec):
		if z > z0 + 0.01 and z < z1 - 0.01:
			zs.append(z)
	zs.append(z1)
	var hwz := func(z: float) -> float: return LoftCar.prof(spec.hw, z)
	var ybz := func(z: float) -> float: return maxf(LoftCar.bottom(spec, z), clear)
	for i in zs.size() - 1:
		var za: float = zs[i]
		var zb: float = zs[i + 1]
		var ha: float = hwz.call(za)
		var hb: float = hwz.call(zb)
		var ya: float = ybz.call(za)
		var yb: float = ybz.call(zb)
		for s: float in [-1.0, 1.0]:
			_sq(st, Vector3(s * ha, ya, za), Vector3(s * hb, yb, zb), Vector3(s * hb, top, zb), Vector3(s * ha, top, za), Vector3(s, 0, 0))
			_sq(st, Vector3(s * (ha - t), f, za), Vector3(s * (hb - t), f, zb), Vector3(s * (hb - t), top, zb), Vector3(s * (ha - t), top, za), Vector3(-s, 0, 0))
			_sq(st, Vector3(s * (ha - t), top, za), Vector3(s * (hb - t), top, zb), Vector3(s * hb, top, zb), Vector3(s * ha, top, za), Vector3.UP)
		_sq(st, Vector3(-(ha - t), f, za), Vector3(-(hb - t), f, zb), Vector3(hb - t, f, zb), Vector3(ha - t, f, za), Vector3.UP)
		_sq(st, Vector3(-ha, ya, za), Vector3(-hb, yb, zb), Vector3(hb, yb, zb), Vector3(ha, ya, za), Vector3.DOWN)
	for e in [[z0, z0 + t, -1.0], [z1, z1 - t, 1.0]]:
		var zo: float = e[0]
		var zi: float = e[1]
		var dir := Vector3(0, 0, e[2])
		var ho: float = hwz.call(zo)
		var yo: float = ybz.call(zo)
		var hi: float = (hwz.call(zi) as float) - t
		_sq(st, Vector3(-ho, yo, zo), Vector3(ho, yo, zo), Vector3(ho, top, zo), Vector3(-ho, top, zo), dir)
		_sq(st, Vector3(-hi, f, zi), Vector3(hi, f, zi), Vector3(hi, top, zi), Vector3(-hi, top, zi), -dir)
		_sq(st, Vector3(-ho, top, zo), Vector3(ho, top, zo), Vector3(hi, top, zi), Vector3(-hi, top, zi), Vector3.UP)


## Running gear under a flatbed: chassis rails, cross-members, mudguards over the rear wheels,
## fuel tank, toolbox and a dark cover on the cab's back panel.
static func bed_parts(root: Node3D, spec: Dictionary) -> void:
	var bs: Dictionary = spec.bed_shell
	var z0: float = bs.z0
	var z1: float = bs.z1
	var f: float = bs.floor
	var dark := LoftCar.solid(Color(0.08, 0.08, 0.08))
	var mud := LoftCar.solid(Color(0.06, 0.06, 0.06))
	var r: float = spec.wheel_r
	var rail_y := f - 0.14
	for x: float in [-0.45, 0.45]:
		LoftCar.box(root, Vector3(x, rail_y, (z0 + z1) * 0.5 - 0.3), Vector3(0.10, 0.22, z1 - z0 + 0.4), dark, 0.01)
	for k in 5:
		var z := lerpf(z0 + 0.3, z1 - 0.2, float(k) / 4.0)
		LoftCar.box(root, Vector3(0, f - 0.06, z), Vector3(2.0 * float(bs.hw) - 0.1, 0.10, 0.08), dark, 0.01)
	LoftCar.box(root, Vector3(0, (float(spec.clear) + f) * 0.5, z0 - 0.025), Vector3(1.7, f - float(spec.clear), 0.02), dark, 0.0)
	var ax: float = spec.axles.y
	var tw: float = spec.track
	for s: float in [-1.0, 1.0]:
		var x := s * tw
		LoftCar.box(root, Vector3(x, 2.0 * r + 0.08, ax), Vector3(float(spec.wheel_w) + 0.12, 0.04, 2.0 * r + 0.2), mud, 0.01)
		LoftCar.box(root, Vector3(x, r + 0.42, ax + r + 0.12), Vector3(float(spec.wheel_w) + 0.12, 0.62, 0.02), mud, 0.0)
		# Brackets up to the chassis rail: the guards hung 14 cm under the deck on nothing (2026-12-17).
		for bz: float in [ax - r * 0.6, ax + r * 0.6]:
			var bx := lerpf(x, s * 0.45, 0.5)
			LoftCar.box(root, Vector3(bx, (2.0 * r + 0.08 + rail_y) * 0.5, bz), Vector3(absf(x - s * 0.45) + 0.06, 0.04, 0.04), dark, 0.0)
			LoftCar.box(root, Vector3(x, (2.0 * r + 0.08 + rail_y) * 0.5, bz), Vector3(0.04, rail_y - 2.0 * r - 0.06, 0.04), dark, 0.0)
	LoftCar.part(root, LoftCar.cylinder_x(0.22, 0.75, 12), LoftCar.solid(Color(0.55, 0.55, 0.52), PixelPaint.CHROME), Vector3(-0.72, f - 0.42, z0 + 0.9), Vector3(0, PI * 0.5, 0))
	LoftCar.box(root, Vector3(0.70, f - 0.38, z0 + 1.0), Vector3(0.40, 0.36, 0.7), LoftCar.solid(Color(0.20, 0.22, 0.20)), 0.02)
	LoftCar.part(root, LoftCar.cylinder_x(r * 0.95, float(spec.wheel_w), 14), dark, Vector3(0, f - 0.26, z1 - 0.9), Vector3(0, 0, PI * 0.5))
