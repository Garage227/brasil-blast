class_name CarModel
extends RefCounted
## Procedural low-poly greybox models, flat-shaded with vertex colour.
## The hero car is a late-60s fastback-coupé lookalike with an invented badge;
## no manufacturer shapes or logos are copied. Real art replaces this in the art pass.

static func flat_material() -> Material:
	return RetroMaterials.vertex_colour()


## Extrude a side profile (points as (z, y), counter-clockwise) across x from -hw to +hw.
## Extrudes a side profile (z, y) across the car, x in [-hw, hw]. With bevel > 0 the long
## edges get a 45° chamfer: the side caps shrink inward by `bevel` and a slanted strip joins
## them to the full-width surfaces, so the flat shading catches a highlight along every edge.
static func _prism(st: SurfaceTool, profile: PackedVector2Array, hw: float, col: Color, x_off := 0.0, bevel := 0.0) -> void:
	st.set_color(col)
	var n := profile.size()
	var cap := profile
	var b := minf(bevel, hw * 0.45)
	if b > 0.0:
		cap = _inset(profile, b)
		if Geometry2D.triangulate_polygon(cap).is_empty():
			cap = profile
			b = 0.0
	var tris := Geometry2D.triangulate_polygon(cap)
	for side in [-1.0, 1.0]:
		var x: float = hw * side + x_off
		for i in range(0, tris.size(), 3):
			var a := cap[tris[i]]
			var bb := cap[tris[i + 1]]
			var c := cap[tris[i + 2]]
			var pts := [Vector3(x, a.y, a.x), Vector3(x, bb.y, bb.x), Vector3(x, c.y, c.x)]
			if side > 0.0:
				pts.reverse()
			for p in pts:
				st.add_vertex(p)
	var iw := hw - b
	for i in n:
		var a := profile[i]
		var bp := profile[(i + 1) % n]
		var a0 := Vector3(-iw + x_off, a.y, a.x)
		var a1 := Vector3(iw + x_off, a.y, a.x)
		var b0 := Vector3(-iw + x_off, bp.y, bp.x)
		var b1 := Vector3(iw + x_off, bp.y, bp.x)
		for p in [a0, b0, b1, a0, b1, a1]:
			st.add_vertex(p)
		if b > 0.0:
			var ca := cap[i]
			var cb := cap[(i + 1) % n]
			var la := Vector3(-hw + x_off, ca.y, ca.x)
			var lb := Vector3(-hw + x_off, cb.y, cb.x)
			var ra := Vector3(hw + x_off, ca.y, ca.x)
			var rb := Vector3(hw + x_off, cb.y, cb.x)
			for p in [la, lb, b0, la, b0, a0]:
				st.add_vertex(p)
			for p in [a1, b1, rb, a1, rb, ra]:
				st.add_vertex(p)


## Per-vertex miter inset of a polygon by d (either winding), miters clamped at 2.5 d.
static func _inset(poly: PackedVector2Array, d: float) -> PackedVector2Array:
	var n := poly.size()
	var area := 0.0
	for i in n:
		area += poly[i].x * poly[(i + 1) % n].y - poly[(i + 1) % n].x * poly[i].y
	var sgn := 1.0 if area > 0.0 else -1.0
	var out := PackedVector2Array()
	for i in n:
		var p0 := poly[(i - 1 + n) % n]
		var p1 := poly[i]
		var p2 := poly[(i + 1) % n]
		var e0 := (p1 - p0).normalized()
		var e1 := (p2 - p1).normalized()
		var n0 := Vector2(e0.y, -e0.x) * sgn
		var n1 := Vector2(e1.y, -e1.x) * sgn
		var m := (n0 + n1)
		if m.length() < 0.001:
			m = n1
		m = m.normalized()
		var dist := minf(d / maxf(m.dot(n1), 0.4), d * 2.5)
		out.append(p1 - m * dist)
	return out


static func _box(st: SurfaceTool, centre: Vector3, size: Vector3, col: Color) -> void:
	var h := size * 0.5
	var prof := PackedVector2Array([
		Vector2(centre.z - h.z, centre.y - h.y), Vector2(centre.z + h.z, centre.y - h.y),
		Vector2(centre.z + h.z, centre.y + h.y), Vector2(centre.z - h.z, centre.y + h.y)])
	_prism(st, prof, h.x, col, centre.x)


## ground: y of the road relative to the body origin (the CoM). axles: (front z, rear z).
## Late-60s fastback lookalike with an invented "Ventania" badge: wheel-arch cut-outs, shoulder
## crease, power bulge with twin stripes, quad round lamps in a black grille, chrome bumpers with
## overriders, rectangular twin tail-lights, vinyl roof, side mirror. No real maker's shapes or logos.
static func build_coupe(paint: Color, ground: float, axles := Vector2(-1.20, 1.47), stripe := Color(0.05, 0.05, 0.05), vinyl := true) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var g := ground
	var chrome := Color(0.64, 0.64, 0.62)
	var black := Color(0.05, 0.05, 0.05)
	var hw := 0.90
	# --- Lower body side profile with arch cut-outs (z forward is negative).
	var lower := PackedVector2Array()
	lower.append(Vector2(-2.17, g + 0.62))
	lower.append(Vector2(-2.12, g + 0.33))
	lower.append_array(_arch(axles.x, g, 0.43))
	lower.append_array(_arch(axles.y, g, 0.43))
	for p in [Vector2(2.50, g + 0.33), Vector2(2.54, g + 0.62), Vector2(2.46, g + 0.82), Vector2(1.60, g + 0.86),
			Vector2(-1.00, g + 0.86), Vector2(-2.02, g + 0.81)]:
		lower.append(p)
	_prism(st, _ccw(lower), hw, paint, 0.0, 0.07)
	# Shoulder crease and rear haunches (coke-bottle line).
	_box(st, Vector3(0, g + 0.80, 0.25), Vector3(hw * 2.0 + 0.04, 0.06, 4.40), paint.darkened(0.08))
	_box(st, Vector3(0, g + 0.69, 1.55), Vector3(hw * 2.0 + 0.06, 0.16, 1.5), paint.lightened(0.04))
	# Power bulge with twin stripes running over the roof line and the deck.
	_box(st, Vector3(0, g + 0.88, -1.55), Vector3(0.72, 0.05, 1.05), paint.lightened(0.05))
	for x in [-0.20, 0.20]:
		_box(st, Vector3(x, g + 0.908, -1.55), Vector3(0.14, 0.012, 1.06), stripe)
		_box(st, Vector3(x, g + 0.865, 2.0), Vector3(0.14, 0.012, 0.9), stripe)
	_box(st, Vector3(0, g + 0.92, -1.30), Vector3(0.30, 0.05, 0.22), black)            # hood scoop
	# Chrome: rocker trim between the arches, beltline, wheel-arch lips.
	_box(st, Vector3(0, g + 0.37, (axles.x + axles.y) * 0.5), Vector3(hw * 2.0 + 0.02, 0.04, axles.y - axles.x - 0.9), chrome)
	_box(st, Vector3(0, g + 0.855, 0.30), Vector3(hw * 2.0 + 0.015, 0.012, 2.6), chrome)
	# Door gaps, handles, invented fender badge.
	for side in [-1.0, 1.0]:
		var x: float = side * (hw + 0.004)
		for z in [-0.95, 0.42]:
			_box(st, Vector3(x, g + 0.60, z), Vector3(0.01, 0.46, 0.012), black)
		_box(st, Vector3(x + side * 0.006, g + 0.75, 0.30), Vector3(0.012, 0.03, 0.14), chrome)
		_box(st, Vector3(x + side * 0.004, g + 0.62, -1.78), Vector3(0.01, 0.05, 0.16), Color(0.85, 0.68, 0.2))
		_box(st, Vector3(x + side * 0.006, g + 0.62, -1.78), Vector3(0.01, 0.025, 0.06), Color(0.75, 0.08, 0.05))
	# Front: black grille, quad round lamps with chrome rings, bumper with overriders, valance.
	_box(st, Vector3(0, g + 0.62, -2.15), Vector3(1.56, 0.24, 0.05), black)
	for y in [0.58, 0.66]:
		_box(st, Vector3(0, g + y, -2.18), Vector3(0.72, 0.012, 0.012), chrome)
	for x in [-0.66, -0.43, 0.43, 0.66]:
		_disc_z(st, Vector3(x, g + 0.62, -2.18), 0.085, chrome, -1.0)
		_disc_z(st, Vector3(x, g + 0.62, -2.186), 0.068, Color(1.0, 0.93, 0.65), -1.0)
	_box(st, Vector3(0, g + 0.62, -2.185), Vector3(0.14, 0.07, 0.01), Color(0.85, 0.68, 0.2))   # grille badge
	_box(st, Vector3(0, g + 0.42, -2.22), Vector3(1.86, 0.11, 0.10), chrome)
	for x in [-0.32, 0.32]:
		_box(st, Vector3(x, g + 0.47, -2.27), Vector3(0.06, 0.20, 0.06), chrome)
	_box(st, Vector3(0, g + 0.33, -2.12), Vector3(1.70, 0.08, 0.06), black)
	for x in [-0.70, 0.70]:
		_box(st, Vector3(x, g + 0.335, -2.155), Vector3(0.18, 0.05, 0.02), Color(1.0, 0.55, 0.1))
	# Rear: black tail panel, twin rectangular lamps a side, bumper, twin exhausts.
	_box(st, Vector3(0, g + 0.64, 2.535), Vector3(1.66, 0.22, 0.03), black)
	for x in [-0.66, -0.40, 0.40, 0.66]:
		_box(st, Vector3(x, g + 0.64, 2.555), Vector3(0.22, 0.11, 0.02), Color(0.80, 0.06, 0.05))
	_box(st, Vector3(0, g + 0.64, 2.556), Vector3(0.22, 0.09, 0.02), Color(0.85, 0.68, 0.2))
	_box(st, Vector3(0, g + 0.42, 2.58), Vector3(1.86, 0.11, 0.10), chrome)
	for x in [0.38, 0.52]:
		_box(st, Vector3(x, g + 0.30, 2.58), Vector3(0.07, 0.07, 0.20), Color(0.25, 0.25, 0.25))
	# Driver's door mirror.
	_box(st, Vector3(-hw - 0.05, g + 0.90, -0.80), Vector3(0.10, 0.03, 0.03), chrome)
	_box(st, Vector3(-hw - 0.10, g + 0.95, -0.80), Vector3(0.05, 0.08, 0.12), chrome)
	st.generate_normals()
	# --- Greenhouse (layer 2: hidden from the cockpit camera).
	var gst := SurfaceTool.new()
	gst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cabin := PackedVector2Array([
		Vector2(-0.97, g + 0.86), Vector2(1.60, g + 0.86), Vector2(0.80, g + 1.34),
		Vector2(-0.20, g + 1.36), Vector2(-0.50, g + 1.31)])
	_glasshouse(gst, cabin, 0.74, paint, [cabin[0], cabin[4]], [cabin[2], cabin[1]], [0.42])
	var roof_col := Color(0.06, 0.06, 0.06) if vinyl else paint
	var roof := PackedVector2Array([
		Vector2(-0.46, g + 1.315), Vector2(0.78, g + 1.32), Vector2(0.72, g + 1.365), Vector2(-0.22, g + 1.375)])
	_prism(gst, _ccw(roof), 0.70, roof_col, 0.0, 0.05)
	# Chrome drip rail along the roof edge.
	for side in [-1.0, 1.0]:
		_box(gst, Vector3(side * 0.742, g + 1.33, 0.15), Vector3(0.012, 0.02, 1.2), chrome)
	gst.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = flat_material()
	var gh := MeshInstance3D.new()
	gh.name = "Greenhouse"
	gh.mesh = gst.commit()
	gh.material_override = flat_material()
	gh.layers = 1   # the player's own shell moves to layer 2 (CarCameras), hidden from the cockpit
	mi.add_child(gh)
	return mi


const GLASS := Color(0.27, 0.34, 0.41)
const GLASS_SHINE := Color(0.52, 0.60, 0.66)


## A cabin that reads as a car's and not a black slab: painted shell, side windows inset by
## the pillar width with a B-pillar (and a C-pillar on four-doors), windscreen and rear glass
## laid on the slopes with a lighter sky reflection along their top edge.
## ws = [windscreen base, windscreen top], rw = [rear glass top, rear glass base], as (z, y).
static func _glasshouse(gst: SurfaceTool, cabin: PackedVector2Array, hw: float, shell: Color, ws: Array, rw: Array, pillars: Array) -> void:
	_prism(gst, _ccw(cabin), hw, shell, 0.0, 0.05)
	var win := _inset(_ccw(cabin), 0.075)
	var lo := INF
	var hi := -INF
	for p in win:
		lo = minf(lo, p.y)
		hi = maxf(hi, p.y)
	for side in [-1.0, 1.0]:
		_prism(gst, win, 0.004, GLASS, side * (hw + 0.002))
		for z in pillars:
			_box(gst, Vector3(side * (hw + 0.008), (lo + hi) * 0.5, z), Vector3(0.012, hi - lo + 0.02, 0.075), shell)
	for pair in [ws, rw]:
		var a: Vector2 = pair[0]
		var b: Vector2 = pair[1]
		if a.y > b.y:
			var t := a
			a = b
			b = t
		# a = low end, b = high end of the slope.
		var d := b - a
		var nrm := Vector2(d.y, -d.x).normalized()
		var mid := (a + b) * 0.5
		var centre := Vector2(0.0, 0.0)
		for p in cabin:
			centre += p
		centre /= cabin.size()
		if nrm.dot(mid - centre) < 0.0:
			nrm = -nrm
		var w := hw - 0.08
		var a2 := a + d * 0.05 + nrm * 0.008
		var b2 := b - d * 0.05 + nrm * 0.008
		_quad_glass(gst, a2, b2, w, GLASS)
		_quad_glass(gst, a2 + (b2 - a2) * 0.78 + nrm * 0.003, b2 + nrm * 0.003, w * 0.97, GLASS_SHINE)


static func _quad_glass(st: SurfaceTool, a: Vector2, b: Vector2, w: float, col: Color) -> void:
	st.set_color(col)
	var p := [Vector3(-w, a.y, a.x), Vector3(w, a.y, a.x), Vector3(w, b.y, b.x), Vector3(-w, b.y, b.x)]
	for t in [[0, 1, 2], [0, 2, 3], [2, 1, 0], [3, 2, 0]]:
		for i in t:
			st.add_vertex(p[i])


## Bottom edge of the side profile going rearward, over a wheel arch centred on axle_z.
static func _arch(axle_z: float, g: float, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.append(Vector2(axle_z - r, g + 0.33))
	for i in range(1, 8):
		var a := PI * i / 8.0
		pts.append(Vector2(axle_z - r * cos(a), g + 0.33 + r * sin(a) * 0.95))
	pts.append(Vector2(axle_z + r, g + 0.33))
	return pts


## A flat 10-sided disc facing along z (dir -1 = forward).
static func _disc_z(st: SurfaceTool, c: Vector3, r: float, col: Color, dir: float) -> void:
	st.set_color(col)
	var seg := 10
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var p0 := c + Vector3(cos(a0) * r, sin(a0) * r, 0)
		var p1 := c + Vector3(cos(a1) * r, sin(a1) * r, 0)
		var tri := [c, p0, p1] if dir < 0.0 else [c, p1, p0]
		for p in tri:
			st.add_vertex(p)


## One entry point for every body. coupe/rival = the hero fastback; the others are generic
## lookalikes with invented names: "perua" estate (wagon), "besouro" police bug (beetle) and its civilian hot-rod twin (besouro),
## "sedã" four-door (sedan).
static func build(kind: String, paint: Color, ground: float, size := Vector3(1.8, 1.3, 4.6), axles := Vector2(-1.20, 1.47)) -> MeshInstance3D:
	var key := "%s|%s|%.3f|%.3f|%.3f" % [kind, paint.to_html(), ground, axles.x, axles.y]
	if _cache.has(key):
		var c: Array = _cache[key]
		var mi := MeshInstance3D.new()
		mi.mesh = c[0]
		mi.material_override = flat_material()
		var gh := MeshInstance3D.new()
		gh.name = "Greenhouse"
		gh.mesh = c[1]
		gh.material_override = flat_material()
		mi.add_child(gh)
		return mi
	var raw := _build_raw(kind, paint, ground, size, axles)
	if not kind in ["bus", "truck"]:
		_sculpt_model(raw, kind, ground, axles)
	var gh2 := raw.get_node("Greenhouse") as MeshInstance3D
	_cache[key] = [raw.mesh, gh2.mesh]
	return raw


## Built meshes by kind + paint, so a street full of traffic doesn't re-sculpt the same car.
static var _cache := {}


## The extruded greybox bodies are slab-sided. Sculpting rounds them into car shapes: every
## triangle is split until no edge is longer than 0.28 m (edge-consistent, so no cracks), then
## the nose and tail taper in plan, the flanks tuck under at the sills and swell over the
## wheels, the hood and deck crown, and the cabin leans in (tumblehome). Lamps, chrome and
## badges ride along with the panels they sit on.
static func _sculpt_model(mi: MeshInstance3D, kind: String, g: float, axles: Vector2) -> void:
	var aabb := mi.mesh.get_aabb()
	var gh := mi.get_node("Greenhouse") as MeshInstance3D
	var bug := kind in ["beetle", "besouro", "besouro_civ"]
	var p := {
		"front": aabb.position.z, "rear": aabb.end.z, "hw": 0.80 if bug else 0.90, "g": g,
		"belt": g + (0.90 if bug else 0.86), "axles": axles,
		"taper_f": 0.20 if bug else 0.12, "taper_r": 0.16 if bug else 0.08, "ramp": 0.9 if bug else 0.75,
		"crown": 0.07 if bug else 0.045, "flare": 0.035 if bug else 0.025,
	}
	if kind == "van":
		p.merge({"belt": g + 1.95, "taper_f": 0.06, "taper_r": 0.03, "ramp": 0.5, "crown": 0.05, "flare": 0.0}, true)
	elif kind == "pickup":
		p.merge({"hw": 0.92, "belt": g + 0.90, "taper_f": 0.09, "taper_r": 0.0, "crown": 0.03, "flare": 0.02}, true)
	mi.mesh = _sculpt(mi.mesh, p, false)
	gh.mesh = _sculpt(gh.mesh, p, true)


static func _sculpt(mesh: Mesh, p: Dictionary, cabin: bool) -> ArrayMesh:
	var arr := mesh.surface_get_arrays(0)
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var cs: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	var tris := PackedVector3Array()
	var cols := PackedColorArray()
	var n := idx.size() if idx.size() > 0 else vs.size()
	for i in range(0, n, 3):
		var ia := idx[i] if idx.size() > 0 else i
		var ib := idx[i + 1] if idx.size() > 0 else i + 1
		var ic := idx[i + 2] if idx.size() > 0 else i + 2
		_split(vs[ia], vs[ib], vs[ic], cs[ia] if cs.size() > 0 else Color.WHITE, tris, cols, 0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in tris.size():
		st.set_color(cols[i])
		st.add_vertex(_bend(tris[i], p, cabin))
	st.generate_normals()
	var m := st.commit()
	return m


const SPLIT_LEN := 0.5


static func _split(a: Vector3, b: Vector3, c: Vector3, col: Color, out: PackedVector3Array, cols: PackedColorArray, depth: int) -> void:
	var lab := a.distance_to(b) > SPLIT_LEN and depth < 7
	var lbc := b.distance_to(c) > SPLIT_LEN and depth < 7
	var lca := c.distance_to(a) > SPLIT_LEN and depth < 7
	var d := depth + 1
	if not (lab or lbc or lca):
		out.append_array([a, b, c])
		cols.append_array([col, col, col])
		return
	if lab and lbc and lca:
		var m1 := (a + b) * 0.5
		var m2 := (b + c) * 0.5
		var m3 := (c + a) * 0.5
		_split(a, m1, m3, col, out, cols, d)
		_split(m1, b, m2, col, out, cols, d)
		_split(m3, m2, c, col, out, cols, d)
		_split(m1, m2, m3, col, out, cols, d)
		return
	# One or two long edges: rotate so the long edge (or the first of two) is a-b.
	if lbc and not lab:
		if lca:
			_split(c, a, b, col, out, cols, depth)          # long: c-a, b-c -> becomes a-b, c-a after rotation
		else:
			_split(b, c, a, col, out, cols, depth)
		return
	if lca and not lab:
		_split(c, a, b, col, out, cols, depth)
		return
	# Here a-b is long.
	var m := (a + b) * 0.5
	if lbc:
		var m2 := (b + c) * 0.5
		_split(a, m, m2, col, out, cols, d)
		_split(m, b, m2, col, out, cols, d)
		_split(a, m2, c, col, out, cols, d)
	elif lca:
		var m3 := (c + a) * 0.5
		_split(a, m, m3, col, out, cols, d)
		_split(m, b, c, col, out, cols, d)
		_split(m, c, m3, col, out, cols, d)
	else:
		_split(a, m, c, col, out, cols, d)
		_split(m, b, c, col, out, cols, d)


static func _bend(v: Vector3, p: Dictionary, cabin: bool) -> Vector3:
	var g: float = p.g
	var hw: float = p.hw
	var belt: float = p.belt
	var ax: Vector2 = p.axles
	var x0 := v.x
	# Plan view: taper toward nose and tail.
	var tf := clampf((v.z - float(p.front)) / float(p.ramp), 0.0, 1.0)
	var tr := clampf((float(p.rear) - v.z) / float(p.ramp), 0.0, 1.0)
	var k := 1.0 - float(p.taper_f) * pow(1.0 - tf, 2.0) - float(p.taper_r) * pow(1.0 - tr, 2.0)
	# Section: tuck under below the sill, swell over the wheels, lean the cabin in.
	if v.y < g + 0.45:
		k *= 1.0 - 0.07 * clampf((g + 0.45 - v.y) / 0.25, 0.0, 1.0)
	var near_axle := minf(absf(v.z - ax.x), absf(v.z - ax.y))
	k *= 1.0 + float(p.flare) * clampf(1.0 - near_axle / 0.6, 0.0, 1.0) * clampf((v.y - g - 0.3) / 0.3, 0.0, 1.0) * clampf((belt + 0.05 - v.y) / 0.2, 0.0, 1.0)
	if cabin and v.y > belt:
		k *= 1.0 - 0.22 * clampf((v.y - belt) / 0.55, 0.0, 1.0)
	v.x = x0 * k
	# Crown: hood, deck and roof rise toward the centre line.
	var c := clampf(1.0 - pow(x0 / hw, 2.0), 0.0, 1.0)
	if not cabin and v.y > belt - 0.06:
		v.y += float(p.crown) * c * clampf((v.y - belt + 0.06) / 0.06, 0.0, 1.0)
	elif cabin and v.y > belt + 0.35:
		v.y += 0.035 * c
	return v


static func _build_raw(kind: String, paint: Color, ground: float, _size := Vector3(1.8, 1.3, 4.6), axles := Vector2(-1.20, 1.47)) -> MeshInstance3D:
	match kind:
		"wagon":
			return _build_generic(paint, ground, "wagon")
		"beetle", "besouro", "besouro_civ":
			return _build_generic(paint, ground, kind)
		"sedan", "cab", "police_sedan":
			return _build_generic(paint, ground, kind)
		"bus", "truck", "van", "pickup":
			return BigModels.build(kind, paint, ground, axles)
		"rival", "cometa", "furacao", "viuva":
			return build_coupe(paint, ground, axles, Color(0.05, 0.05, 0.05), false)
	return build_coupe(paint, ground, axles)


static func _build_generic(paint: Color, ground: float, kind: String) -> MeshInstance3D:
	var g := ground
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gst := SurfaceTool.new()
	gst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var chrome := Color(0.60, 0.61, 0.60)
	var lower: PackedVector2Array
	var cabin: PackedVector2Array
	var roof: PackedVector2Array
	var hw := 0.90
	match kind:
		"wagon":
			lower = PackedVector2Array([Vector2(-2.15, g + 0.30), Vector2(2.45, g + 0.30), Vector2(2.48, g + 0.86),
				Vector2(-2.00, g + 0.84), Vector2(-2.17, g + 0.62)])
			cabin = PackedVector2Array([Vector2(-0.90, g + 0.84), Vector2(2.42, g + 0.86), Vector2(2.38, g + 1.42),
				Vector2(-0.20, g + 1.44), Vector2(-0.50, g + 1.36)])
			roof = PackedVector2Array([Vector2(-0.40, g + 1.40), Vector2(2.36, g + 1.40), Vector2(2.34, g + 1.47), Vector2(-0.18, g + 1.48)])
		"beetle", "besouro", "besouro_civ":
			hw = 0.80
			lower = PackedVector2Array([Vector2(-1.95, g + 0.32), Vector2(1.95, g + 0.32), Vector2(2.02, g + 0.58),
				Vector2(1.80, g + 0.86), Vector2(1.10, g + 0.92), Vector2(-1.25, g + 0.90), Vector2(-1.85, g + 0.70)])
			cabin = PackedVector2Array([Vector2(-1.00, g + 0.90), Vector2(1.15, g + 0.92), Vector2(0.70, g + 1.36),
				Vector2(-0.10, g + 1.44), Vector2(-0.60, g + 1.34)])
			roof = PackedVector2Array([Vector2(-0.50, g + 1.36), Vector2(0.62, g + 1.36), Vector2(0.50, g + 1.44), Vector2(-0.10, g + 1.47)])
		_:
			lower = PackedVector2Array([Vector2(-2.20, g + 0.30), Vector2(2.40, g + 0.30), Vector2(2.42, g + 0.84),
				Vector2(1.55, g + 0.86), Vector2(-1.05, g + 0.84), Vector2(-2.10, g + 0.82), Vector2(-2.22, g + 0.62)])
			cabin = PackedVector2Array([Vector2(-1.00, g + 0.84), Vector2(1.50, g + 0.86), Vector2(1.10, g + 1.36),
				Vector2(-0.30, g + 1.38), Vector2(-0.62, g + 1.30)])
			roof = PackedVector2Array([Vector2(-0.52, g + 1.33), Vector2(1.06, g + 1.34), Vector2(1.00, g + 1.40), Vector2(-0.30, g + 1.41)])
	_prism(st, _ccw(lower), hw, paint, 0.0, 0.07)
	var roof_col := paint
	if kind == "police_sedan":
		roof_col = Color(0.93, 0.93, 0.90)
	if kind == "beetle":
		roof_col = Color(0.92, 0.92, 0.90)      # two-tone police livery
	var pillars: Array = [0.35] if kind in ["beetle", "besouro", "besouro_civ"] else ([0.22, 1.35] if kind == "wagon" else [0.22])
	_glasshouse(gst, cabin, hw - 0.12, roof_col, [cabin[0], cabin[4]], [cabin[2], cabin[1]], pillars)
	if kind == "beetle":
		_box(st, Vector3(0, g + 0.70, 0.0), Vector3(hw * 2.0 + 0.01, 0.10, 2.6), Color(0.92, 0.92, 0.90))
	_prism(gst, _ccw(roof), hw - 0.14, roof_col, 0.0, 0.05)
	if kind == "beetle":
		# Roof light bar: red and blue.
		_box(gst, Vector3(-0.22, g + 1.53, 0.1), Vector3(0.30, 0.10, 0.18), Color(0.95, 0.08, 0.05))
		_box(gst, Vector3(0.22, g + 1.53, 0.1), Vector3(0.30, 0.10, 0.18), Color(0.10, 0.25, 0.95))
		_box(gst, Vector3(0.0, g + 1.49, 0.1), Vector3(0.9, 0.04, 0.14), Color(0.1, 0.1, 0.1))
	if kind == "besouro":
		# Civilian hot-rod bug: twin black stripes nose to tail, slotted engine lid, fat exhaust.
		for x in [-0.16, 0.16]:
			_box(st, Vector3(x, g + 0.925, 0.0), Vector3(0.12, 0.01, 3.4), Color(0.05, 0.05, 0.05))
			_box(gst, Vector3(x, g + 1.48, -0.05), Vector3(0.12, 0.01, 0.95), Color(0.05, 0.05, 0.05))
		for i in 4:
			_box(st, Vector3(0.0, g + 0.86 - i * 0.05, 1.86 + i * 0.04), Vector3(0.6, 0.015, 0.03), chrome)
		_box(st, Vector3(0.45, g + 0.34, 2.02), Vector3(0.09, 0.09, 0.2), chrome)
	if kind == "wagon":
		_box(gst, Vector3(0.0, g + 1.52, 0.9), Vector3(1.4, 0.04, 1.8), Color(0.25, 0.22, 0.2))  # roof rack
	if kind == "cab":
		# Táxi: blue band along the flanks and a lit roof sign.
		for side in [-1.0, 1.0]:
			_box(st, Vector3(side * (hw + 0.006), g + 0.66, 0.1), Vector3(0.012, 0.10, 4.2), Color(0.12, 0.28, 0.70))
		_box(gst, Vector3(0.0, g + 1.49, 0.25), Vector3(0.55, 0.14, 0.22), Color(0.98, 0.92, 0.55))
		_box(gst, Vector3(0.0, g + 1.43, 0.25), Vector3(0.62, 0.03, 0.26), Color(0.1, 0.1, 0.1))
	if kind == "police_sedan":
		# Rádio-patrulha: black body, white doors and roof, long light bar, spotlight.
		_box(st, Vector3(0, g + 0.62, 0.15), Vector3(hw * 2.0 + 0.03, 0.42, 1.9), Color(0.93, 0.93, 0.90))
		_box(gst, Vector3(0.0, g + 1.47, 0.25), Vector3(1.10, 0.10, 0.20), Color(0.1, 0.1, 0.1))
		_box(gst, Vector3(-0.32, g + 1.53, 0.25), Vector3(0.40, 0.10, 0.18), Color(0.95, 0.08, 0.05))
		_box(gst, Vector3(0.32, g + 1.53, 0.25), Vector3(0.40, 0.10, 0.18), Color(0.10, 0.25, 0.95))
		_box(gst, Vector3(-hw + 0.05, g + 1.32, -0.95), Vector3(0.10, 0.10, 0.14), chrome)
	var front_z := lower[0].x if lower[0].x < lower[1].x else lower[1].x
	var rear_z := lower[1].x if lower[1].x > lower[0].x else lower[0].x
	_box(st, Vector3(0.0, g + 0.40, front_z - 0.04), Vector3(hw * 2.0, 0.09, 0.08), chrome)
	_box(st, Vector3(0.0, g + 0.40, rear_z + 0.04), Vector3(hw * 2.0, 0.09, 0.08), chrome)
	var dark := Color(0.04, 0.04, 0.04)
	var bug := kind in ["beetle", "besouro", "besouro_civ"]
	if not bug:
		# Black grille between the lamps, chrome surround.
		_box(st, Vector3(0, g + 0.62, front_z - 0.015), Vector3(hw * 1.1, 0.16, 0.03), dark)
		_box(st, Vector3(0, g + 0.715, front_z - 0.02), Vector3(hw * 1.16, 0.025, 0.035), chrome)
	for x in [-hw * 0.68, hw * 0.68]:
		# Round lamps with chrome rings (the bug's sit up on the wings).
		var ly := g + (0.72 if bug else 0.62)
		var lz := front_z + (0.25 if bug else 0.0) - 0.03
		_disc_z(st, Vector3(x, ly, lz - 0.005), 0.11, chrome, -1.0)
		_disc_z(st, Vector3(x, ly, lz - 0.012), 0.085, Color(1.0, 0.92, 0.6), -1.0)
		_box(st, Vector3(x, g + 0.62, rear_z + 0.02), Vector3(0.28, 0.10, 0.04), Color(0.75, 0.05, 0.05))
		_box(st, Vector3(x * 0.8, g + 0.49, front_z - 0.08), Vector3(0.06, 0.16, 0.06), chrome)   # overriders
	for side in [-1.0, 1.0]:
		var sx: float = side * (hw + 0.004)
		var len := rear_z - front_z
		# Chrome beltline, black rocker, two door gaps, handle, mirror.
		_box(st, Vector3(sx, g + 0.80, (front_z + rear_z) * 0.5), Vector3(0.012, 0.025, len * 0.86), chrome)
		_box(st, Vector3(sx, g + 0.36, (front_z + rear_z) * 0.5), Vector3(0.012, 0.08, len * 0.6), dark)
		for z in [cabin[0].x + 0.05, cabin[0].x + (1.05 if kind == "wagon" or kind == "sedan" else 1.2)]:
			_box(st, Vector3(sx, g + 0.60, z), Vector3(0.012, 0.42, 0.015), paint.darkened(0.5))
		_box(st, Vector3(sx + side * 0.01, g + 0.74, cabin[0].x + 0.95), Vector3(0.02, 0.03, 0.14), chrome)
		_box(gst, Vector3(side * (hw - 0.02), g + 0.99, cabin[0].x + 0.12), Vector3(0.10, 0.07, 0.03), chrome)
		_box(gst, Vector3(side * (hw - 0.06), g + 0.95, cabin[0].x + 0.14), Vector3(0.06, 0.02, 0.02), dark)
	st.generate_normals()
	gst.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = flat_material()
	var gh := MeshInstance3D.new()
	gh.name = "Greenhouse"
	gh.mesh = gst.commit()
	gh.material_override = flat_material()
	gh.layers = 1   # the player's own shell moves to layer 2 (CarCameras), hidden from the cockpit
	mi.add_child(gh)
	return mi


static func wheel_mesh(radius: float) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 10
	var hw := 0.11
	var tyre := Color(0.13, 0.13, 0.13)
	var rim := Color(0.72, 0.72, 0.68)
	var ring := []
	for i in seg:
		var a := TAU * i / seg
		ring.append(Vector2(cos(a), sin(a)) * radius)
	for i in seg:
		var a: Vector2 = ring[i]
		var b: Vector2 = ring[(i + 1) % seg]
		st.set_color(tyre)
		for p in [Vector3(-hw, a.y, a.x), Vector3(hw, a.y, a.x), Vector3(hw, b.y, b.x),
				Vector3(-hw, a.y, a.x), Vector3(hw, b.y, b.x), Vector3(-hw, b.y, b.x)]:
			st.add_vertex(p)
		for side in [-1.0, 1.0]:
			var x: float = hw * side
			var inner := 0.6 if side != 0.0 else 1.0
			st.set_color(rim if (i % 2 == 0) else tyre.lightened(0.15))
			var tri := [Vector3(x, 0, 0), Vector3(x, a.y * inner, a.x * inner), Vector3(x, b.y * inner, b.x * inner)]
			if side > 0.0:
				tri.reverse()
			for p in tri:
				st.add_vertex(p)
			st.set_color(tyre)
			var quad := [Vector3(x, a.y * inner, a.x * inner), Vector3(x, a.y, a.x), Vector3(x, b.y, b.x),
				Vector3(x, a.y * inner, a.x * inner), Vector3(x, b.y, b.x), Vector3(x, b.y * inner, b.x * inner)]
			if side > 0.0:
				quad.reverse()
			for p in quad:
				st.add_vertex(p)
	st.generate_normals()
	var m := st.commit()
	m.surface_set_material(0, flat_material())
	return m


static func _ccw(p: PackedVector2Array) -> PackedVector2Array:
	# Ensure consistent winding so both side faces point outward.
	var area := 0.0
	for i in p.size():
		var a := p[i]
		var b := p[(i + 1) % p.size()]
		area += a.x * b.y - b.x * a.y
	if area < 0.0:
		var r := p.duplicate()
		r.reverse()
		return r
	return p
