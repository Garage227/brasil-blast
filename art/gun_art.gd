class_name GunArt
extends RefCounted
## The guns in the approved E3 car look (Gun Art Bible v1, 2026-12-06,
## https://claude.ai/artifact/7E6MhKdmVjfcMaBmu8cyzM): welded backyard steel bolted to a street
## car. Built from CarParts.MB with the cars' own LoftCar.solid materials, so the guns take the
## car's facets, glint, horizon line and grade. Every round part has 6 to 12 sides.
##
## Each gun is two meshes: a static mount (base plate, pedestal, rack, bracket) fixed to the car,
## and the moving gun on its pivot (barrel along -Z, origin at the trunnion). Turrets split the
## moving part again into yaw (drum) and pitch (guns). Mount points come from the car's own
## body mesh (GunArt.mounts), so a gun sits on the hood skin of every model.

# ---------------------------------------------------------------- palette (bible "Look rules")

const _GPU := preload("res://art/people/people_gpu.gd")
const GUNMETAL := Color(0.15, 0.15, 0.14)
const PARK := Color(0.08, 0.08, 0.08)
const EDGE := Color(0.54, 0.54, 0.52)
const OLIVE := Color(0.46, 0.48, 0.30)
const BRASS := Color(0.79, 0.63, 0.21)
const HAZARD := Color(0.92, 0.74, 0.12)
const PRIMER := Color(0.48, 0.18, 0.12)
const CANVAS := Color(0.55, 0.50, 0.36)
const WHITE := Color(0.88, 0.87, 0.82)


## Look-dev 2026-12-17 (hero clean-up): `chamfer` breaks every box edge with a small bevel so the
## guns catch a light line instead of reading as untrimmed blocks; `fine` doubles the sides on
## round parts and shades them smooth (option A, smooth panels). Both off = the shipped guns.
static var chamfer := 0.0
static var fine := false


static func _m(c: Color, id := PixelPaint.PAINT) -> Material:
	return LoftCar.solid(c, id)


static func _chrome() -> Material:
	return LoftCar.solid(Color(0.80, 0.80, 0.78), PixelPaint.CHROME)


static func _steel() -> Material:
	return LoftCar.solid(EDGE, PixelPaint.CHROME)


# ---------------------------------------------------------------- primitives

## A faceted tube from a to b: radius r0 at a, r1 at b, `sides` facets, capped both ends.
static func tube(mb: CarParts.MB, m: Material, a: Vector3, b: Vector3, r0: float, r1 := -1.0, sides := 8, caps := true, cap_m: Material = null) -> void:
	if r1 < 0.0:
		r1 = r0
	var ax := b - a
	if ax.length() < 1e-5:
		return
	var w := ax.normalized()
	var u := w.cross(Vector3.UP if absf(w.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := w.cross(u).normalized()
	var cm := cap_m if cap_m else m
	if fine:
		sides = maxi(sides * 2, 12)
	for i in sides:
		var a0 := TAU * float(i) / sides + PI / sides
		var a1 := TAU * float(i + 1) / sides + PI / sides
		var e0 := u * cos(a0) + v * sin(a0)
		var e1 := u * cos(a1) + v * sin(a1)
		if fine:
			mb.tri_n(m, a + e0 * r0, a + e1 * r0, b + e1 * r1, e0, e1, e1)
			mb.tri_n(m, a + e0 * r0, b + e1 * r1, b + e0 * r1, e0, e1, e0)
		else:
			mb.quad(m, a + e0 * r0, a + e1 * r0, b + e1 * r1, b + e0 * r1, (e0 + e1).normalized())
		if caps:
			mb.tri(cm, a, a + e0 * r0, a + e1 * r0, -w)
			mb.tri(cm, b, b + e0 * r1, b + e1 * r1, w)


static func box(mb: CarParts.MB, m: Material, c: Vector3, s: Vector3) -> void:
	if chamfer > 0.0:
		cbox(mb, m, c, s, Basis())
		return
	CarParts.box(mb, m, c, s)


## A box with every edge chamfered by `chamfer` (clamped to a third of its thinnest side):
## six inset faces, twelve bevel strips, eight corner triangles.
static func cbox(mb: CarParts.MB, m: Material, c: Vector3, s: Vector3, b: Basis) -> void:
	var h := s * 0.5
	var k := minf(chamfer, minf(h.x, minf(h.y, h.z)) * 0.66)
	if k < 0.0015:
		for ax in 3:
			for sg in [-1.0, 1.0]:
				var n := Vector3.ZERO
				n[ax] = sg
				var uu := Vector3.ZERO
				var tt := Vector3.ZERO
				uu[(ax + 1) % 3] = 1.0
				tt[(ax + 2) % 3] = 1.0
				var p0 := Vector3(n.x * h.x, n.y * h.y, n.z * h.z)
				var du := Vector3(uu.x * h.x, uu.y * h.y, uu.z * h.z)
				var dt := Vector3(tt.x * h.x, tt.y * h.y, tt.z * h.z)
				mb.quad(m, c + b * (p0 - du - dt), c + b * (p0 + du - dt), c + b * (p0 + du + dt), c + b * (p0 - du + dt), b * n)
		return
	var hi := h - Vector3(k, k, k)
	# Point on the chamfered box for a corner sign triple, pushed out along axis `ax`.
	var P := func(sx: float, sy: float, sz: float, ax: int) -> Vector3:
		var q := Vector3(sx * hi.x, sy * hi.y, sz * hi.z)
		q[ax] = [sx, sy, sz][ax] * h[ax]
		return c + b * q
	for ax in 3:
		for sg in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[ax] = sg
			var a1 := (ax + 1) % 3
			var a2 := (ax + 2) % 3
			var cs := []
			for t in [[-1.0, -1.0], [1.0, -1.0], [1.0, 1.0], [-1.0, 1.0]]:
				var sv := [0.0, 0.0, 0.0]
				sv[ax] = sg
				sv[a1] = t[0]
				sv[a2] = t[1]
				cs.append(P.call(sv[0], sv[1], sv[2], ax))
			mb.quad(m, cs[0], cs[1], cs[2], cs[3], b * n)
	# Edge strips: along each axis, for the four sign pairs of the other two.
	for ax in 3:
		var a1 := (ax + 1) % 3
		var a2 := (ax + 2) % 3
		for s1 in [-1.0, 1.0]:
			for s2 in [-1.0, 1.0]:
				var sv0 := [0.0, 0.0, 0.0]
				var sv1 := [0.0, 0.0, 0.0]
				sv0[ax] = -1.0
				sv1[ax] = 1.0
				sv0[a1] = s1
				sv1[a1] = s1
				sv0[a2] = s2
				sv1[a2] = s2
				var p00: Vector3 = P.call(sv0[0], sv0[1], sv0[2], a1)
				var p01: Vector3 = P.call(sv1[0], sv1[1], sv1[2], a1)
				var p10: Vector3 = P.call(sv0[0], sv0[1], sv0[2], a2)
				var p11: Vector3 = P.call(sv1[0], sv1[1], sv1[2], a2)
				var n := Vector3.ZERO
				n[a1] = s1
				n[a2] = s2
				mb.quad(m, p00, p01, p11, p10, b * n)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				mb.tri(m, P.call(sx, sy, sz, 0), P.call(sx, sy, sz, 1), P.call(sx, sy, sz, 2), b * Vector3(sx, sy, sz))


## A box turned by `rot` (Euler, radians) about its centre.
static func obox(mb: CarParts.MB, m: Material, c: Vector3, s: Vector3, rot: Vector3) -> void:
	var b := Basis.from_euler(rot)
	if chamfer > 0.0:
		cbox(mb, m, c, s, b)
		return
	var h := s * 0.5
	for ax in 3:
		for sg in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[ax] = sg
			var uu := Vector3.ZERO
			var tt := Vector3.ZERO
			uu[(ax + 1) % 3] = 1.0
			tt[(ax + 2) % 3] = 1.0
			var p0 := Vector3(n.x * h.x, n.y * h.y, n.z * h.z)
			var du := Vector3(uu.x * h.x, uu.y * h.y, uu.z * h.z)
			var dt := Vector3(tt.x * h.x, tt.y * h.y, tt.z * h.z)
			mb.quad(m, c + b * (p0 - du - dt), c + b * (p0 + du - dt), c + b * (p0 + du + dt), c + b * (p0 - du + dt), b * n)


static func _bolts(mb: CarParts.MB, c: Vector3, hx: float, hz: float) -> void:
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			tube(mb, _chrome(), c + Vector3(sx * hx, 0, sz * hz), c + Vector3(sx * hx, 0.018, sz * hz), 0.012, 0.012, 6)


## A MeshInstance3D from a builder (CarParts.MB) or a finished mesh.
static func node(src: Variant, name := "Gun") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = src.commit() if src is CarParts.MB else src as Mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return mi


# ---------------------------------------------------------------- mount points

static var _tm_cache := {}


## The car's body and glasshouse as one TriangleMesh in vehicle space, with its bounds:
## {tm, aabb}, or {} before the model exists. Cached per model kind and size.
## `model` stands in for the vehicle's "Model" child (a CarArt.display() car's underbody, 2026-12-09).
static func body_tm(v: BBVehicle, model: MeshInstance3D = null) -> Dictionary:
	var t := v.tuning
	var key := "%s|%s|%.3f|%.3f|%.3f|%s" % [v.model_kind, t.size, t.wheelbase, t.com_behind_front_axle(), t.com_height, v.get_meta("opala", "")]
	if _tm_cache.has(key):
		return _tm_cache[key]
	if model == null:
		model = v.get_node_or_null("Model") as MeshInstance3D
	if model == null or model.mesh == null:
		return {}
	var faces := PackedVector3Array()
	var parts: Array = [[model.mesh, model.transform]]
	var gh := model.get_node_or_null("Greenhouse") as MeshInstance3D
	if gh and gh.mesh:
		parts.append([gh.mesh, model.transform * gh.transform])
	if model.has_meta("panels"):
		# The Opala's skin is split: bonnet, boot, doors and the glass are their own meshes.
		for c in model.get_children():
			var cn := String(c.name)
			if c is MeshInstance3D and (c as MeshInstance3D).mesh and (cn.begins_with("Panel") or cn.begins_with("Glass")):
				parts.append([(c as MeshInstance3D).mesh, model.transform * (c as MeshInstance3D).transform])
	for p in parts:
		var f: PackedVector3Array = (p[0] as Mesh).get_faces()
		var xf: Transform3D = p[1]
		for i in f.size():
			f[i] = xf * f[i]
		faces.append_array(f)
	var tm := TriangleMesh.new()
	if faces.is_empty() or not tm.create_from_faces(faces):
		return {}
	var aabb := AABB(faces[0], Vector3.ZERO)
	for q in faces:
		aabb = aabb.expand(q)
	_tm_cache[key] = {"tm": tm, "aabb": aabb}
	return _tm_cache[key]

static var _mount_cache := {}
const HOOD_GUN_X := 0.36           ## passenger side of the centre line (m, +x)
const HOOD_GUN_Z := 0.42           ## fraction of the hood length from the nose


## Hardpoint positions on this car, in vehicle space, sampled from its body mesh:
## hood (on the skin, 55% nose→windscreen), roof (top of the cabin), rear (under the bumper,
## at the tail), side (x = outer sill, positive side), sill_y, belt_y, nose_z, tail_z, hw.
static func mounts(v: BBVehicle, model: MeshInstance3D = null) -> Dictionary:
	var t := v.tuning
	var key := "%s|%s|%.3f|%.3f|%.3f|%s" % [v.model_kind, t.size, t.wheelbase, t.com_behind_front_axle(), t.com_height, v.get_meta("opala", "")]
	if _mount_cache.has(key):
		return _mount_cache[key]
	var g := -t.com_height
	var out := {"hood_gun": Vector3(HOOD_GUN_X, g + 0.88, -2.0), "hood": Vector3(0, g + 0.90, -1.9), "roof": Vector3(0, g + 1.40, 0.1), "rear": Vector3(0, g + 0.35, t.size.z * 0.5),
		"side_x": t.size.x * 0.5, "sill_y": g + 0.45, "belt_y": g + 0.85, "nose_z": -t.size.z * 0.5, "tail_z": t.size.z * 0.5,
		"windscreen_z": -0.8, "hood_y_at": {}}
	var body := body_tm(v, model)
	if body.is_empty():
		return out
	var tm: TriangleMesh = body.tm
	var aabb: AABB = body.aabb
	var nose := aabb.position.z
	var tail := aabb.end.z
	out.nose_z = nose
	out.tail_z = tail
	var top := aabb.end.y + 1.0
	var down := func(x: float, z: float) -> float:
		var h := tm.intersect_ray(Vector3(x, top, z), Vector3.DOWN)
		return float((h.position as Vector3).y) if not h.is_empty() else NAN
	# Hood profile at the centre line from the nose back: the windscreen starts where the skin
	# climbs 12 cm above the hood.
	var hood_y := NAN
	var ws_z := nose + (tail - nose) * 0.35
	var z := nose + 0.30
	var hood_ys := []
	while z < nose + (tail - nose) * 0.6:
		var y: float = down.call(0.0, z)
		if not is_nan(y):
			if is_nan(hood_y):
				hood_y = y
			elif y > hood_y + 0.12:
				ws_z = z
				break
			else:
				hood_y = maxf(hood_y, y)
			hood_ys.append(Vector2(z, y))
		z += 0.04
	out.windscreen_z = ws_z
	var hz := nose + (ws_z - nose) * 0.55
	var hy: float = down.call(0.0, hz)
	if ws_z - nose < 0.7 or is_nan(hy):
		# No real hood (van, bus): the gun goes on the roof's front edge.
		hz = ws_z + 0.35
		hy = down.call(0.0, hz)
	if not is_nan(hy):
		out.hood = Vector3(0.0, hy, hz)
	out.hood_gun = out.hood
	# The hood gun stands off the driver's line (launch review Phase 0, 2026-12-18: in the
	# default cockpit view the centre MG covered the lane). Passenger side and further toward
	# the nose, so from the driver's eye (x -0.38) it sits low and right of the road ahead.
	if ws_z - nose >= 0.7:
		var gz := nose + (ws_z - nose) * HOOD_GUN_Z
		var gx := minf(HOOD_GUN_X, aabb.end.x * 0.42)
		var gy: float = down.call(gx, gz)
		if not is_nan(gy):
			out.hood_gun = Vector3(gx, gy, gz)
	out.hood_profile = hood_ys
	# Roof: the highest skin along the centre line, mid of the flat run.
	var best := -INF
	var zs := []
	z = nose
	var samples := []
	while z < tail:
		var y: float = down.call(0.0, z)
		if not is_nan(y):
			samples.append(Vector2(z, y))
			best = maxf(best, y)
		z += 0.05
	for s in samples:
		if (s as Vector2).y > best - 0.05:
			zs.append((s as Vector2).x)
	if not zs.is_empty():
		var rz := (float(zs.front()) + float(zs.back())) * 0.5
		out.roof = Vector3(0.0, float(down.call(0.0, rz)), rz)
	out.top_profile = samples
	# Rear: the tail skin at bumper height.
	# Rear: hanging under the tail valance, just proud of the bottom edge.
	var ry := aabb.position.y
	var rh := tm.intersect_ray(Vector3(0.0, aabb.position.y - 0.5, tail - 0.12), Vector3.UP)
	if not rh.is_empty():
		ry = float((rh.position as Vector3).y)
	out.rear = Vector3(0.0, ry - 0.02, tail)
	# Side: outer skin at sill height under the front door.
	var dz := (hz + float((out.roof as Vector3).z)) * 0.5
	var sy := aabb.position.y + 0.32
	var hit := tm.intersect_ray(Vector3(aabb.end.x + 1.0, sy, dz), Vector3.LEFT)
	out.side_x = float((hit.position as Vector3).x) if not hit.is_empty() else aabb.end.x
	out.sill_y = sy
	out.side_z = dz
	out.hw = aabb.end.x
	out.ground = aabb.position.y
	_mount_cache[key] = out
	return out


# ---------------------------------------------------------------- hood guns

## Hood pedestal: four-bolt base plate, post and yoke. Origin on the hood skin; the gun's
## trunnion sits `h` above it.
static func pedestal(h: float) -> ArrayMesh:
	var mb := CarParts.MB.new()
	var dark := _m(PARK)
	box(mb, dark, Vector3(0, 0.008, 0), Vector3(0.26, 0.016, 0.22))
	_bolts(mb, Vector3(0, 0.012, 0), 0.10, 0.085)
	tube(mb, _m(GUNMETAL), Vector3(0, 0.016, 0), Vector3(0, h - 0.05, 0), 0.038, 0.032, 8)
	tube(mb, _m(GUNMETAL), Vector3(0, 0.016, 0), Vector3(0, 0.05, 0), 0.06, 0.04, 8)          # weld fillet
	box(mb, _m(GUNMETAL), Vector3(0, h - 0.045, 0), Vector3(0.20, 0.02, 0.06))                 # yoke
	for sx: float in [-1.0, 1.0]:
		box(mb, _m(GUNMETAL), Vector3(sx * 0.095, h - 0.01, 0), Vector3(0.016, 0.07, 0.05))
	return mb.commit()


## MG capô: twin air-cooled guns on one cradle. Perforated jackets (dark rings for the cooling
## holes), flash hiders, receiver with cocking handle, brass belt from an olive can on the left.
## Mk II adds a second can; Mk III chrome hiders and a taller shield.
static func mg(level := 1) -> ArrayMesh:
	var mb := CarParts.MB.new()
	var gm := _m(GUNMETAL)
	var dark := _m(PARK)
	box(mb, gm, Vector3(0, 0.0, 0.06), Vector3(0.20, 0.11, 0.30))                       # receiver
	box(mb, dark, Vector3(0, 0.062, 0.06), Vector3(0.16, 0.014, 0.26))                  # top cover
	box(mb, _steel(), Vector3(0.108, 0.01, 0.10), Vector3(0.016, 0.022, 0.07))          # cocking handle
	for sx: float in [-1.0, 1.0]:
		var x := sx * 0.055
		tube(mb, gm, Vector3(x, 0.0, -0.09), Vector3(x, 0.0, -0.52), 0.029, 0.029, 8)   # jacket
		for k in 5:
			var zz := -0.15 - k * 0.075
			tube(mb, dark, Vector3(x, 0.0, zz), Vector3(x, 0.0, zz - 0.025), 0.0305, 0.0305, 8, false)
		tube(mb, dark, Vector3(x, 0.0, -0.52), Vector3(x, 0.0, -0.63), 0.013, 0.013, 6)   # barrel
		var hm := _chrome() if level >= 3 else gm
		tube(mb, hm, Vector3(x, 0.0, -0.63), Vector3(x, 0.0, -0.69), 0.018, 0.026, 8, true, dark)
	# Shield: two hand-cut plates either side of the barrels, raked back.
	var sh := 0.15 if level < 3 else 0.21
	var shield := _m(OLIVE.darkened(0.15)) if level < 3 else _m(Color(0.22, 0.23, 0.16))
	for sx: float in [-1.0, 1.0]:
		obox(mb, shield, Vector3(sx * 0.13, 0.02 + sh * 0.25, -0.10), Vector3(0.12, sh, 0.012), Vector3(-0.18, 0, 0))
	box(mb, shield, Vector3(0, -0.05, -0.10), Vector3(0.38, 0.03, 0.012))
	# Ammo can and belt.
	_can(mb, Vector3(-0.17, -0.03, 0.06), "FV")
	obox(mb, _m(BRASS, PixelPaint.CHROME), Vector3(-0.105, 0.03, 0.06), Vector3(0.06, 0.016, 0.07), Vector3(0, 0, 0.5))
	if level >= 2:
		_can(mb, Vector3(0.17, -0.03, 0.06), "")
		obox(mb, _m(BRASS, PixelPaint.CHROME), Vector3(0.105, 0.03, 0.06), Vector3(0.06, 0.016, 0.07), Vector3(0, 0, -0.5))
	# Sight post for the cockpit view.
	box(mb, dark, Vector3(0, 0.10, -0.06), Vector3(0.012, 0.05, 0.012))
	return mb.commit()


static func _can(mb: CarParts.MB, c: Vector3, stencil: String) -> void:
	box(mb, _m(OLIVE), c, Vector3(0.10, 0.12, 0.17))
	box(mb, _m(OLIVE.darkened(0.25)), c + Vector3(0, 0.064, 0), Vector3(0.105, 0.012, 0.175))     # lid seam
	box(mb, _steel(), c + Vector3(0, 0.074, 0), Vector3(0.03, 0.01, 0.08))                         # handle
	if stencil != "":
		box(mb, _m(HAZARD), c + Vector3(-0.051, 0.0, 0), Vector3(0.004, 0.03, 0.10))


## Ponto 50: one heavy barrel, slotted muzzle brake, long receiver with hinged top cover,
## spade grips back toward the windscreen, red-lidded ammo box on the right.
static func ponto50(level := 1) -> ArrayMesh:
	var mb := CarParts.MB.new()
	var gm := _m(GUNMETAL)
	var dark := _m(PARK)
	box(mb, gm, Vector3(0, 0.0, 0.08), Vector3(0.15, 0.14, 0.42))
	box(mb, dark, Vector3(0, 0.075, 0.08), Vector3(0.13, 0.012, 0.38))
	tube(mb, _chrome(), Vector3(-0.07, 0.07, -0.08), Vector3(0.07, 0.07, -0.08), 0.012, 0.012, 6)   # cover hinge
	tube(mb, gm, Vector3(0, 0, -0.13), Vector3(0, 0, -0.30), 0.05, 0.042, 10)                       # barrel support
	tube(mb, gm, Vector3(0, 0, -0.30), Vector3(0, 0, -0.98), 0.033, 0.03, 10)
	var bl := 0.10 if level < 3 else 0.15
	tube(mb, dark, Vector3(0, 0, -0.98), Vector3(0, 0, -0.98 - bl), 0.052, 0.052, 8, true)          # brake
	for k in 2 + (1 if level >= 3 else 0):
		var zz := -1.0 - k * 0.04
		box(mb, _m(Color(0.02, 0.02, 0.02)), Vector3(0, 0, zz), Vector3(0.112, 0.02, 0.016))      # brake slots
	for sx: float in [-1.0, 1.0]:
		tube(mb, dark, Vector3(sx * 0.06, -0.04, 0.30), Vector3(sx * 0.06, 0.06, 0.32), 0.016, 0.016, 6)   # spade grips
	box(mb, dark, Vector3(0, 0.0, 0.31), Vector3(0.13, 0.03, 0.02))
	box(mb, _m(OLIVE), Vector3(0.15, -0.02, 0.06), Vector3(0.12, 0.15, 0.20))
	box(mb, _m(PRIMER), Vector3(0.15, 0.058, 0.06), Vector3(0.125, 0.012, 0.205))
	obox(mb, _m(BRASS, PixelPaint.CHROME), Vector3(0.085, 0.04, 0.06), Vector3(0.05, 0.02, 0.06), Vector3(0, 0, -0.4))
	if level >= 2:
		box(mb, _m(OLIVE), Vector3(-0.15, -0.02, 0.06), Vector3(0.12, 0.15, 0.20))
		box(mb, _m(PRIMER), Vector3(-0.15, 0.058, 0.06), Vector3(0.125, 0.012, 0.205))
	if level >= 3:
		for sx: float in [-1.0, 1.0]:
			obox(mb, _m(Color(0.62, 0.15, 0.08)), Vector3(sx * 0.13, 0.08, -0.12), Vector3(0.12, 0.20, 0.012), Vector3(-0.15, 0, 0))
	return mb.commit()


# ---------------------------------------------------------------- roof

## Turret ring: a 12-sided bolted roof flange (gunmetal with a bright worn edge, no flat black
## plate) and the race the drum turns on. The part that never turns.
static func turret_ring() -> ArrayMesh:
	var mb := CarParts.MB.new()
	tube(mb, _m(GUNMETAL), Vector3(0, 0.0, 0), Vector3(0, 0.018, 0), 0.43, 0.42, 12)
	tube(mb, _steel(), Vector3(0, 0.018, 0), Vector3(0, 0.024, 0), 0.42, 0.40, 12, false)
	for k in 12:
		var a := TAU * (k + 0.5) / 12.0
		var c := Vector3(cos(a) * 0.405, 0.018, sin(a) * 0.405)
		tube(mb, _chrome(), c, c + Vector3(0, 0.016, 0), 0.012, 0.012, 6)
	tube(mb, _m(PARK), Vector3(0, 0.02, 0), Vector3(0, 0.07, 0), 0.38, 0.37, 12)
	tube(mb, _m(HAZARD), Vector3(0, 0.03, 0), Vector3(0, 0.045, 0), 0.382, 0.382, 12, false)
	return mb.commit()


## Turret drum (yaw): 10-sided armoured drum, riveted front plate with a vision slit, a hazard
## ring band to read where it points, rolled canvas at the back. Mk II side plates.
static func turret_drum(level := 1) -> ArrayMesh:
	var mb := CarParts.MB.new()
	var od := _m(OLIVE)
	tube(mb, od, Vector3(0, 0.0, 0), Vector3(0, 0.20, 0), 0.34, 0.30, 10)
	tube(mb, _m(OLIVE.darkened(0.3)), Vector3(0, 0.20, 0), Vector3(0, 0.215, 0), 0.30, 0.26, 10)
	tube(mb, _m(HAZARD) if level >= 3 else _m(OLIVE.darkened(0.25)), Vector3(0, 0.02, 0), Vector3(0, 0.05, 0), 0.345, 0.345, 10, false)
	obox(mb, od, Vector3(0, 0.12, -0.30), Vector3(0.44, 0.22, 0.03), Vector3(-0.25, 0, 0))   # front plate
	box(mb, _m(Color(0.02, 0.02, 0.02)), Vector3(0, 0.18, -0.325), Vector3(0.20, 0.022, 0.02))   # slit
	for sx: float in [-0.18, -0.06, 0.06, 0.18]:
		tube(mb, _steel(), Vector3(sx, 0.05, -0.31), Vector3(sx, 0.05, -0.33), 0.010, 0.010, 6)
	tube(mb, _m(CANVAS), Vector3(-0.22, 0.20, 0.24), Vector3(0.22, 0.20, 0.24), 0.05, 0.05, 8)
	for sx: float in [-1.0, 1.0]:
		box(mb, _m(Color(0.20, 0.17, 0.10)), Vector3(sx * 0.12, 0.20, 0.24), Vector3(0.02, 0.105, 0.105))
	if level >= 2:
		for sx: float in [-1.0, 1.0]:
			obox(mb, _m(OLIVE.darkened(0.12)), Vector3(sx * 0.33, 0.11, -0.05), Vector3(0.03, 0.18, 0.36), Vector3(0, 0, sx * 0.15))
	return mb.commit()


## Turret guns (pitch): mantlet and twin short guns.
static func turret_guns(level := 1) -> ArrayMesh:
	var mb := CarParts.MB.new()
	box(mb, _m(OLIVE.darkened(0.2)), Vector3(0, 0, -0.02), Vector3(0.24, 0.12, 0.10))
	var ln := 0.55 if level < 3 else 0.68
	for sx: float in [-1.0, 1.0]:
		tube(mb, _m(GUNMETAL), Vector3(sx * 0.06, 0, -0.06), Vector3(sx * 0.06, 0, -ln), 0.024, 0.02, 8)
		tube(mb, _m(PARK), Vector3(sx * 0.06, 0, -ln), Vector3(sx * 0.06, 0, -ln - 0.05), 0.022, 0.028, 8)
	return mb.commit()


## Roof rack for the rocket pod: two bars on rubber feet, straps.
static func roof_rack() -> ArrayMesh:
	var mb := CarParts.MB.new()
	var steel := _m(Color(0.16, 0.16, 0.15))
	for z: float in [-0.28, 0.28]:
		box(mb, steel, Vector3(0, 0.05, z), Vector3(0.66, 0.035, 0.05))
		for x: float in [-0.30, 0.30]:
			box(mb, _m(Color(0.06, 0.06, 0.06)), Vector3(x, 0.017, z), Vector3(0.09, 0.034, 0.10))
	box(mb, steel, Vector3(0, 0.085, 0), Vector3(0.30, 0.04, 0.62))
	return mb.commit()


## Rocket pod: welded olive box, weld bands, hazard stencil band, tube mouths with bright rims
## and dark bores at the front, soot at the back, straps. Mk II nine tubes, Mk III red tips.
static func rocket_pod(level := 1) -> ArrayMesh:
	if chamfer > 0.0:
		return _rocket_pod_tubes(level)
	var mb := CarParts.MB.new()
	var rows := 3 if level >= 2 else 2
	var hh := 0.13 * rows + 0.03
	var od := _m(OLIVE)
	var seam := _m(OLIVE.darkened(0.25))
	box(mb, od, Vector3(0, 0, 0), Vector3(0.42, hh, 0.80))
	for z: float in [-0.30, 0.0, 0.30]:
		box(mb, seam, Vector3(0, 0, z), Vector3(0.43, hh + 0.012, 0.035))
	box(mb, _m(HAZARD), Vector3(0, hh * 0.5 + 0.004, 0.14), Vector3(0.425, 0.008, 0.10))
	for k in 4:
		box(mb, _m(PARK), Vector3(-0.15 + k * 0.1, hh * 0.5 + 0.009, 0.14), Vector3(0.04, 0.004, 0.10))
	for i in 3 * rows:
		var x := -0.13 + (i % 3) * 0.13
		var y := -0.13 * (rows - 1) * 0.5 + floori(i / 3.0) * 0.13
		tube(mb, _steel(), Vector3(x, y, -0.40), Vector3(x, y, -0.43), 0.055, 0.055, 8, false)
		tube(mb, _m(Color(0.03, 0.03, 0.03)), Vector3(x, y, -0.39), Vector3(x, y, -0.395), 0.045, 0.045, 8)
		if level >= 3:
			tube(mb, _m(PRIMER.lightened(0.2)), Vector3(x, y, -0.36), Vector3(x, y, -0.40), 0.03, 0.005, 6)
		tube(mb, _m(Color(0.10, 0.08, 0.06)), Vector3(x, y, 0.40), Vector3(x, y, 0.41), 0.045, 0.045, 8)
	for z: float in [-0.28, 0.28]:
		for sx: float in [-1.0, 1.0]:
			box(mb, _m(Color(0.20, 0.17, 0.10)), Vector3(sx * 0.215, -0.02, z), Vector3(0.01, hh + 0.04, 0.05))
	return mb.commit()


## Look-dev 2026-12-17: the pod as what it is, a bundle of launch tubes clamped in three welded
## frames (fore, middle, aft), not an olive box with circles on the front. Same footprint and
## height as the box pod, so the mount, pivot and muzzles stay where WeaponSystem puts them.
static func _rocket_pod_tubes(level := 1) -> ArrayMesh:
	var mb := CarParts.MB.new()
	var rows := 3 if level >= 2 else 2
	var hh := 0.13 * rows + 0.03
	var od := _m(OLIVE)
	var frame := _m(OLIVE.darkened(0.3))
	var bore := _m(Color(0.03, 0.03, 0.03))
	var y0 := -0.13 * (rows - 1) * 0.5
	for i in 3 * rows:
		var x := -0.13 + (i % 3) * 0.13
		var y := y0 + floori(i / 3.0) * 0.13
		tube(mb, od, Vector3(x, y, -0.385), Vector3(x, y, 0.385), 0.058, 0.058, 10, false)
		tube(mb, _steel(), Vector3(x, y, -0.40), Vector3(x, y, -0.385), 0.062, 0.062, 10, false)      # muzzle ring
		tube(mb, bore, Vector3(x, y, -0.36), Vector3(x, y, -0.40), 0.05, 0.05, 10, false)            # bore wall
		tube(mb, bore, Vector3(x, y, -0.36), Vector3(x, y, -0.361), 0.05, 0.05, 10)                   # bore floor
		# Loaded: a warhead nose sits in every bore (Daniel 2026-12-17: "needs rocket holes").
		tube(mb, _m(PRIMER.lightened(0.2) if level >= 3 else Color(0.62, 0.60, 0.52)), Vector3(x, y, -0.36), Vector3(x, y, -0.385), 0.036, 0.008, 10)
		tube(mb, _m(HAZARD), Vector3(x, y, -0.358), Vector3(x, y, -0.362), 0.040, 0.040, 10)
		# Tube joint band halfway down.
		tube(mb, _m(OLIVE.darkened(0.22)), Vector3(x, y, 0.10), Vector3(x, y, 0.13), 0.060, 0.060, 10, false)
		tube(mb, _m(Color(0.10, 0.08, 0.06)), Vector3(x, y, 0.385), Vector3(x, y, 0.40), 0.05, 0.045, 10)  # sooty breech
	# Three clamp frames round the bundle, the fore one wider with the hazard band on top.
	for z: float in [-0.30, 0.0, 0.30]:
		var t := 0.045 if z != -0.30 else 0.06
		box(mb, frame, Vector3(0, hh * 0.5 - 0.012, z), Vector3(0.44, 0.024, t))
		box(mb, frame, Vector3(0, -hh * 0.5 + 0.012, z), Vector3(0.44, 0.024, t))
		for sx: float in [-1.0, 1.0]:
			box(mb, frame, Vector3(sx * 0.208, 0, z), Vector3(0.024, hh, t))
	box(mb, _m(HAZARD), Vector3(0, hh * 0.5 + 0.002, -0.30), Vector3(0.40, 0.006, 0.05))
	for k in 4:
		box(mb, _m(PARK), Vector3(-0.15 + k * 0.1, hh * 0.5 + 0.0055, -0.30), Vector3(0.04, 0.004, 0.05))
	# Firing junction box on the right with a conduit to the breech, a stencil plate on the
	# left, and two lifting handles on top.
	box(mb, frame, Vector3(0.232, 0.0, 0.16), Vector3(0.03, 0.09, 0.12))
	box(mb, _m(PARK), Vector3(0.249, 0.02, 0.16), Vector3(0.006, 0.02, 0.05))
	tube(mb, _m(PARK), Vector3(0.235, -0.03, 0.22), Vector3(0.235, -0.03, 0.40), 0.009, 0.009, 6)
	box(mb, _m(Color(0.80, 0.72, 0.42)), Vector3(-0.222, 0.0, -0.14), Vector3(0.004, 0.07, 0.16))
	box(mb, _m(PARK), Vector3(-0.2245, 0.012, -0.14), Vector3(0.002, 0.008, 0.12))
	box(mb, _m(PARK), Vector3(-0.2245, -0.012, -0.16), Vector3(0.002, 0.008, 0.08))
	for z: float in [-0.15, 0.15]:
		for sx: float in [-1.0, 1.0]:
			box(mb, _steel(), Vector3(sx * 0.06, hh * 0.5 + 0.025, z), Vector3(0.012, 0.05, 0.012))
		box(mb, _steel(), Vector3(0, hh * 0.5 + 0.05, z), Vector3(0.132, 0.012, 0.012))
	# Feet on the rack rails and a cable to the cabin.
	for z: float in [-0.28, 0.28]:
		box(mb, frame, Vector3(0, -hh * 0.5 - 0.01, z), Vector3(0.30, 0.02, 0.06))
	tube(mb, _m(PARK), Vector3(0.15, -hh * 0.5, 0.36), Vector3(0.22, -hh * 0.5 - 0.02, 0.44), 0.008, 0.008, 6)
	return mb.commit()


## The rocket in flight: 8-sided body, pointed nose, four fins, nozzle (+Z is the tail).
static func rocket_round() -> ArrayMesh:
	var mb := CarParts.MB.new()
	tube(mb, _m(Color(0.72, 0.70, 0.62)), Vector3(0, 0, -0.22), Vector3(0, 0, 0.30), 0.055, 0.055, 8)
	tube(mb, _m(PRIMER), Vector3(0, 0, -0.22), Vector3(0, 0, -0.36), 0.055, 0.004, 8)
	tube(mb, _m(PARK), Vector3(0, 0, 0.30), Vector3(0, 0, 0.35), 0.045, 0.035, 8)
	for k in 4:
		var a := k * PI * 0.5 + PI * 0.25
		obox(mb, _m(OLIVE), Vector3(cos(a) * 0.08, sin(a) * 0.08, 0.22), Vector3(0.06, 0.008, 0.14), Vector3(0, 0, a))
	box(mb, _m(HAZARD), Vector3(0, 0, -0.1), Vector3(0.112, 0.112, 0.02))
	return mb.commit()


# ---------------------------------------------------------------- side cannon

## One side cannon, barrel along -Z (the caller turns it outward): 10-sided tube, a two-ring
## muzzle brake (three at Mk III), recoil cylinder over the barrel (two at Mk II), breech block,
## and a triangular sill bracket with a hose-clamped elbow.
static func cannon(level := 1) -> ArrayMesh:
	var mb := CarParts.MB.new()
	var gm := _m(GUNMETAL)
	var dark := _m(PARK)
	box(mb, gm, Vector3(0, 0, 0.12), Vector3(0.16, 0.16, 0.20))                               # breech
	tube(mb, gm, Vector3(0, 0, 0.02), Vector3(0, 0, -0.62), 0.06, 0.05, 10)
	var rings := 3 if level >= 3 else 2
	for k in rings:
		var zz := -0.62 - k * 0.06
		tube(mb, dark, Vector3(0, 0, zz), Vector3(0, 0, zz - 0.04), 0.085, 0.085, 10)
		tube(mb, gm, Vector3(0, 0, zz - 0.04), Vector3(0, 0, zz - 0.06), 0.055, 0.055, 10, false)
	tube(mb, _m(Color(0.02, 0.02, 0.02)), Vector3(0, 0, -0.62 - rings * 0.06), Vector3(0, 0, -0.625 - rings * 0.06), 0.04, 0.04, 8)
	tube(mb, _steel(), Vector3(0, 0.085, 0.10), Vector3(0, 0.085, -0.30), 0.026, 0.026, 8)   # recoil cylinder
	if level >= 2:
		tube(mb, _steel(), Vector3(0, -0.085, 0.10), Vector3(0, -0.085, -0.30), 0.026, 0.026, 8)
	box(mb, _m(HAZARD), Vector3(0, 0.062, -0.45), Vector3(0.05, 0.005, 0.10))
	# Bracket (toward +Z/-Y of the barrel, i.e. into the car once turned): plate and gusset.
	box(mb, dark, Vector3(0, -0.10, 0.12), Vector3(0.20, 0.03, 0.22))
	obox(mb, dark, Vector3(0, -0.06, 0.24), Vector3(0.03, 0.16, 0.10), Vector3(0, 0, 0))
	tube(mb, _chrome(), Vector3(-0.07, -0.10, 0.02), Vector3(0.07, -0.10, 0.02), 0.07, 0.07, 8, false)   # hose clamp
	return mb.commit()


# ---------------------------------------------------------------- rear devices

## The visible kit under the rear bumper. `kind` is the weapon id; origin under the bumper on
## the tail, +Z backward.
static func rear_kit(kind: String, level := 1) -> ArrayMesh:
	var mb := CarParts.MB.new()
	match kind:
		"mines":
			var n := 2 if level >= 2 else 1
			for i in n:
				var x := (float(i) - (n - 1) * 0.5) * 0.24
				box(mb, _m(PARK), Vector3(x, 0, -0.06), Vector3(0.22, 0.10, 0.20))
				obox(mb, _m(GUNMETAL), Vector3(x, -0.035, 0.05), Vector3(0.20, 0.012, 0.08), Vector3(0.6, 0, 0))   # spring flap
				var lip := _m(PRIMER.lightened(0.15)) if level >= 3 else _m(HAZARD)
				box(mb, lip, Vector3(x, 0.045, 0.045), Vector3(0.22, 0.012, 0.01))
				for k in 3:
					box(mb, _m(PARK), Vector3(x - 0.07 + k * 0.07, 0.045, 0.0505), Vector3(0.025, 0.013, 0.002))
		"oil":
			var n := 2 if level >= 2 else 1
			for i in n:
				var x := (float(i) - (n - 1) * 0.5) * 0.30
				tube(mb, _m(Color(0.12, 0.20, 0.30)), Vector3(x - 0.13, 0.0, -0.12), Vector3(x + 0.13, 0.0, -0.12), 0.09, 0.09, 10)
				tube(mb, _m(Color(0.08, 0.13, 0.2)), Vector3(x - 0.05, 0.0, -0.12), Vector3(x - 0.04, 0.0, -0.12), 0.093, 0.093, 10, false)
			tube(mb, _m(GUNMETAL), Vector3(0, -0.02, -0.06), Vector3(0, -0.05, 0.08), 0.022, 0.022, 6)
			tube(mb, _chrome(), Vector3(-0.04, -0.03, 0.0), Vector3(0.04, -0.03, 0.0), 0.012, 0.012, 6)   # valve handle
			tube(mb, _m(PARK), Vector3(0, -0.05, 0.08), Vector3(0, -0.06, 0.12), 0.03 if level < 3 else 0.05, 0.04 if level < 3 else 0.07, 8)
		"smoke":
			var n := 4 if level >= 2 else 2
			for i in n:
				var sx := -1.0 if i % 2 == 0 else 1.0
				var x := sx * (0.42 + float(i / 2) * 0.11)
				tube(mb, _m(WHITE), Vector3(x, 0, -0.14), Vector3(x, 0, 0.06), 0.045, 0.045, 8)
				tube(mb, _m(Color(0.75, 0.12, 0.08)), Vector3(x, 0, -0.06), Vector3(x, 0, -0.03), 0.047, 0.047, 8, false)
				tube(mb, _m(Color(0.75, 0.12, 0.08)) if level >= 3 else _m(GUNMETAL), Vector3(x, 0, 0.06), Vector3(x, 0, 0.075), 0.04, 0.03, 8)
				box(mb, _steel(), Vector3(x, 0.05, -0.04), Vector3(0.02, 0.02, 0.10))
		"estrepes":
			var w := 0.30 if level < 2 else 0.40
			box(mb, _m(OLIVE.darkened(0.3)), Vector3(0, 0, -0.06), Vector3(w, 0.12, 0.18))
			box(mb, _m(HAZARD) if level >= 3 else _m(OLIVE), Vector3(0, 0.065, -0.06), Vector3(w + 0.01, 0.012, 0.19))
			for k in 3:
				obox(mb, _steel(), Vector3(-w * 0.3 + k * w * 0.3, -0.07, 0.0), Vector3(0.01, 0.05, 0.01), Vector3(0.5, 0, 0.6))
	return mb.commit()


## A dropped mine: squat 8-sided disc, domed top, raised pressure plate, yellow stencil ring.
static func mine_body() -> ArrayMesh:
	var mb := CarParts.MB.new()
	tube(mb, _m(Color(0.14, 0.16, 0.11)), Vector3(0, 0, 0), Vector3(0, 0.07, 0), 0.30, 0.27, 8)
	tube(mb, _m(Color(0.12, 0.14, 0.10)), Vector3(0, 0.07, 0), Vector3(0, 0.11, 0), 0.27, 0.16, 8)
	tube(mb, _m(HAZARD), Vector3(0, 0.035, 0), Vector3(0, 0.05, 0), 0.292, 0.29, 8, false)
	tube(mb, _m(GUNMETAL), Vector3(0, 0.11, 0), Vector3(0, 0.135, 0), 0.08, 0.07, 8)
	for k in 4:
		var a := k * PI * 0.5
		box(mb, _steel(), Vector3(cos(a) * 0.2, 0.09, sin(a) * 0.2), Vector3(0.03, 0.02, 0.03))
	return mb.commit()


## One caltrop: four bent rebar spikes from a welded knot (one always points up).
static func caltrop() -> ArrayMesh:
	var mb := CarParts.MB.new()
	var st := _m(Color(0.30, 0.22, 0.16))
	var c := Vector3(0, 0.05, 0)
	for d: Vector3 in [Vector3(0, 1, 0), Vector3(0.94, -0.33, 0), Vector3(-0.47, -0.33, 0.82), Vector3(-0.47, -0.33, -0.82)]:
		tube(mb, st, c, c + (d as Vector3) * 0.085, 0.012, 0.003, 5)
	return mb.commit()


# ---------------------------------------------------------------- bed gun (enemy pickups)

## Pintle post welded to the bed floor (static).
static func bed_post(h: float) -> ArrayMesh:
	var mb := CarParts.MB.new()
	box(mb, _m(PARK), Vector3(0, 0.01, 0), Vector3(0.30, 0.02, 0.30))
	tube(mb, _m(GUNMETAL), Vector3(0, 0.02, 0), Vector3(0, h, 0), 0.045, 0.04, 8)
	return mb.commit()


## The bed gun (yaw + pitch together, it's light): long barrel, flat shield, spade grips.
static func bed_gun() -> ArrayMesh:
	var mb := CarParts.MB.new()
	var gm := _m(GUNMETAL)
	box(mb, gm, Vector3(0, 0, 0.08), Vector3(0.12, 0.12, 0.34))
	tube(mb, gm, Vector3(0, 0, -0.09), Vector3(0, 0, -0.80), 0.028, 0.024, 8)
	tube(mb, _m(PARK), Vector3(0, 0, -0.80), Vector3(0, 0, -0.88), 0.03, 0.036, 8)
	obox(mb, _m(Color(0.20, 0.21, 0.18)), Vector3(0, 0.06, -0.14), Vector3(0.46, 0.30, 0.014), Vector3(-0.1, 0, 0))
	box(mb, _m(Color(0.02, 0.02, 0.02)), Vector3(0.09, 0.10, -0.15), Vector3(0.08, 0.03, 0.02))   # sight cut
	for sx: float in [-1.0, 1.0]:
		tube(mb, _m(PARK), Vector3(sx * 0.05, -0.04, 0.26), Vector3(sx * 0.05, 0.05, 0.28), 0.014, 0.014, 6)
	box(mb, _m(OLIVE), Vector3(-0.12, -0.03, 0.05), Vector3(0.09, 0.11, 0.15))
	return mb.commit()


static var _gunner: ArrayMesh


## The gunner standing behind the bed gun (character bible, Bloco+), shared.
static func bed_gunner() -> ArrayMesh:
	if _gunner == null:
		var spec := PeopleCast.by_name("Homem do Major (gunner)")
		if spec.is_empty():
			return null
		var sp := spec.duplicate()
		sp.erase("prop")
		# GPU-skinned with the gunner clips (people_gpu.gd); weapon_system plays them.
		_gunner = _GPU.mesh(sp, "gun", true, _GPU.GUNNER)
	return _gunner


# ---------------------------------------------------------------- empty hardpoints

## What an EMPTY hardpoint looks like (bible: every hardpoint reads as a mount, fitted or not):
## welded adapter steel with bolts and a capped socket, in the car's own materials.
## kind: hood (on the skin), roof (cross bars + socket flange), side (sill lug, +X side, turn
## it for the other side), rear (hitch plate hanging under the tail, +Z back).
static func hardpoint(kind: String) -> ArrayMesh:
	var mb := CarParts.MB.new()
	var gm := _m(GUNMETAL)
	var cap := _m(HAZARD)
	match kind:
		"hood":
			# Adapter plate with a chamfered bright edge, four bolts, a short socket with a
			# yellow dust cap: you can see a gun goes here.
			tube(mb, gm, Vector3(0, 0.0, 0), Vector3(0, 0.014, 0), 0.15, 0.14, 8)
			tube(mb, _steel(), Vector3(0, 0.014, 0), Vector3(0, 0.018, 0), 0.14, 0.13, 8, false)
			_bolts(mb, Vector3(0, 0.016, 0), 0.085, 0.085)
			tube(mb, gm, Vector3(0, 0.016, 0), Vector3(0, 0.05, 0), 0.045, 0.042, 8)
			tube(mb, cap, Vector3(0, 0.05, 0), Vector3(0, 0.062, 0), 0.047, 0.040, 8)
		"roof":
			# Two cross bars on rubber feet and a bolted socket flange between them.
			var bar := _m(Color(0.16, 0.16, 0.15))
			for z: float in [-0.30, 0.30]:
				tube(mb, bar, Vector3(-0.42, 0.055, z), Vector3(0.42, 0.055, z), 0.02, 0.02, 8)
				for x: float in [-0.40, 0.40]:
					box(mb, _m(Color(0.06, 0.06, 0.06)), Vector3(x, 0.022, z), Vector3(0.07, 0.044, 0.08))
					tube(mb, _chrome(), Vector3(x, 0.044, z), Vector3(x, 0.08, z), 0.012, 0.012, 6)
			for x: float in [-0.12, 0.12]:
				box(mb, gm, Vector3(x, 0.06, 0), Vector3(0.04, 0.025, 0.64))
			tube(mb, gm, Vector3(0, 0.06, 0), Vector3(0, 0.085, 0), 0.13, 0.12, 10)
			tube(mb, _steel(), Vector3(0, 0.085, 0), Vector3(0, 0.09, 0), 0.12, 0.11, 10, false)
			for k in 6:
				var a := TAU * k / 6.0
				var c := Vector3(cos(a) * 0.10, 0.087, sin(a) * 0.10)
				tube(mb, _chrome(), c, c + Vector3(0, 0.012, 0), 0.01, 0.01, 6)
			tube(mb, cap, Vector3(0, 0.085, 0), Vector3(0, 0.10, 0), 0.05, 0.045, 8)
		"side":
			# Sill lug: a gusseted bracket bolted under the door with a pin boss (+X = outward).
			box(mb, gm, Vector3(0.0, 0.0, 0), Vector3(0.025, 0.12, 0.30))
			_side_bolts(mb)
			box(mb, gm, Vector3(0.05, -0.04, 0), Vector3(0.10, 0.025, 0.18))
			obox(mb, gm, Vector3(0.04, -0.005, 0.0), Vector3(0.012, 0.07, 0.09), Vector3(0, 0, 0.6))
			tube(mb, _steel(), Vector3(0.09, -0.027, 0), Vector3(0.09, 0.0, 0), 0.03, 0.03, 8)
			tube(mb, cap, Vector3(0.09, 0.0, 0), Vector3(0.09, 0.01, 0), 0.032, 0.028, 8)
		"rear":
			# Hitch plate under the valance with a square receiver pointing back.
			box(mb, gm, Vector3(0, -0.02, -0.04), Vector3(0.36, 0.03, 0.12))
			_bolts(mb, Vector3(0, -0.005, -0.04), 0.15, 0.04)
			box(mb, gm, Vector3(0, -0.07, 0.02), Vector3(0.09, 0.08, 0.16))
			box(mb, _m(Color(0.02, 0.02, 0.02)), Vector3(0, -0.07, 0.101), Vector3(0.05, 0.045, 0.004))
			box(mb, cap, Vector3(0, -0.032, 0.06), Vector3(0.09, 0.004, 0.06))
	return mb.commit()


static func _side_bolts(mb: CarParts.MB) -> void:
	for y: float in [-0.035, 0.035]:
		for z: float in [-0.11, 0.11]:
			tube(mb, _chrome(), Vector3(0.012, y, z), Vector3(0.026, y, z), 0.011, 0.011, 6)


# ---------------------------------------------------------------- bullet impacts

## A bullet impact on the paint: a dark punched hole, a ring of bare steel and a faint chipped
## halo, flat on the skin (normal +Y). Built per size bucket and cached.
static var _impact_cache := {}

static func impact(size: float) -> ArrayMesh:
	var key := snappedf(size, 0.01)
	if _impact_cache.has(key):
		return _impact_cache[key]
	var mb := CarParts.MB.new()
	var r := key * 0.5
	tube(mb, _m(Color(0.30, 0.28, 0.25)), Vector3(0, 0.0, 0), Vector3(0, 0.001, 0), r * 1.9, r * 1.9, 10)
	tube(mb, _steel(), Vector3(0, 0.001, 0), Vector3(0, 0.002, 0), r * 1.25, r * 1.25, 10)
	tube(mb, _m(Color(0.015, 0.015, 0.015)), Vector3(0, 0.002, 0), Vector3(0, 0.003, 0), r * 0.75, r * 0.75, 8)
	_impact_cache[key] = mb.commit()
	return _impact_cache[key]
